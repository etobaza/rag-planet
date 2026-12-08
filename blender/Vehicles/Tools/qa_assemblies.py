import math
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from review_vehicles import FIT, blender

DETAILS = {
    "Car": [
        ((0, 4.95, -3.0), (0.18, -1, 0.32), 9.7),
        ((3.4, 2.2, -5.8), (-1, -0.20, 0.10), 5.9),
        ((0, 3.15, 7.6), (0.34, 1, 0.76), 9.8),
        ((-3.7, 3.4, 1.36), (1, -0.27, 0.31), 7.6),
    ],
    "Truck": [
        ((0, 9.27, -3.78), (0.20, -1, 0.35), 10.2),
        ((0, 7.11, 6.33), (0.63, 1, 0.91), 10.0),
        ((0, 4.0, -6.6), (0.2, -1, 0.16), 12.85),
        ((4.25, 5.77, 6.36), (-1, 0.24, 0.28), 7.4),
    ],
    "Tank": [
        ((-1, 3, -5.9), (0.31, -0.65, 1), 7.6),
        ((0, 5.85, -3.0), (0.87, -0.65, 0.49), 6.6),
        ((-4.4, 1.4, 0.7), (1, -0.05, 0.17), 10.6),
        ((0, 3.85, 7.0), (0.28, 1, 0.69), 11.5),
    ],
    "Bicycle": [
        ((0, 3.06, -1.88), (1, -0.3, 0.35), 2.6),
        ((0, 1.26, 0.22), (1, -0.27, 0.34), 2.6),
        ((0, 1.48, 2.05), (-1, 0.25, 0.2), 2.85),
        ((0, 3.39, -0.08), (0.8, 0.55, 0.53), 4.4),
    ],
    "Scooter": [
        ((0, 3.46, -1.60), (0.21, -1, 0.31), 3.15),
        ((0, 1.51, -0.76), (0.86, 0.64, 0.47), 3.8),
        ((0, 1.65, 1.84), (-1, 0.26, 0.34), 2.9),
        ((0, 0.98, -2.02), (-1, -0.24, 0.20), 2.85),
    ],
    "Wheelchair": [
        ((0, 2.43, 0.80), (0.32, -1, 0.46), 4.1),
        ((0, 3.46, 1.20), (-0.6, 1, 0.33), 3.8),
        ((1.16, 0.58, -1.67), (-1, -0.39, 0.36), 1.95),
        ((-1.79, 1.42, 0.5), (1, 0.33, 0.28), 3.1),
    ],
}


def meshes(scene, kind):
    prefix = f"{kind}Preview_"
    return {obj.name.removeprefix(prefix): obj for obj in scene.objects if obj.name.startswith(prefix)}


def mesh_geometry(obj):
    return [vertex.co.copy() for vertex in obj.data.vertices], [polygon.vertices[:] for polygon in obj.data.polygons]


def bvh(points, faces):
    return BVHTree.FromPolygons(points, faces)


def fits(points, low, high):
    return all(min(point[i] for point in points) <= high[i] and max(point[i] for point in points) >= low[i] for i in range(3))


def verify_turret(scene, parts):
    bpy.context.view_layer.update()
    rider = []
    for occupant in scene.collection.children["Tank Seated R15"].objects:
        points, faces = mesh_geometry(occupant)
        points = [occupant.matrix_world @ point for point in points]
        rider.append((bvh(points, faces), points))
    points = [point for _, base in rider for point in base]
    low = [min(point[i] for point in points) for i in range(3)]
    high = [max(point[i] for point in points) for i in range(3)]
    turret = parts["Turret"]
    barrel = parts["Barrel"]
    hull = parts["Hull"]
    hull_points, hull_faces = mesh_geometry(hull)
    hull_bvh = bvh([hull.matrix_world @ point for point in hull_points], hull_faces)
    pivot = turret.matrix_world.translation
    hinge = barrel.matrix_world.translation - pivot
    turret_points, turret_faces = mesh_geometry(turret)
    barrel_points, barrel_faces = mesh_geometry(barrel)
    pitch_steps = []
    for pitch in range(-10, 23):
        rotation = Matrix.Rotation(-math.radians(pitch), 3, "X")
        pitch_steps.append((pitch, [hinge + rotation @ point for point in barrel_points], rotation @ Vector((0, 1, 0))))
    for yaw in range(360):
        turn = Matrix.Rotation(math.radians(yaw), 3, "Z")
        inside = [pivot + turn @ point for point in turret_points]
        if fits(inside, low, high):
            rotated = bvh(inside, turret_faces)
            if any(rotated.overlap(occupant) for occupant, _ in rider):
                raise ValueError(f"Tank turret hits the Blocky seat proxy at {yaw} degrees yaw")
        for pitch, articulated, recoil_axis in pitch_steps:
            tube = [pivot + turn @ point for point in articulated]
            direction = turn @ recoil_axis
            distances = (0, .55, 1.10, 1.65, 2.20) if yaw % 3 == 0 and pitch % 2 == 0 else (0,)
            for recoil in distances:
                shift = direction * recoil
                inside = [point + shift for point in tube]
                rotated = bvh(inside, barrel_faces)
                if rotated.overlap(hull_bvh):
                    raise ValueError(f"Tank tube hits the hull at yaw {yaw}, pitch {pitch}, recoil {recoil:.2f}")
                if fits(inside, low, high) and any(rotated.overlap(occupant) for occupant, _ in rider):
                    raise ValueError(f"Tank tube hits the Blocky proxy at yaw {yaw}, pitch {pitch}, recoil {recoil:.2f}")
    print("[motion] Tank clears the seated proxy and hull through aim and sampled recoil", flush=True)


def verify_road_wheels(kind, parts):
    fit = FIT[kind]
    surfaces = []
    for name, obj in parts.items():
        if name not in {"Body", "DoorL", "DoorR", "DoorRearL", "DoorRearR", "BumperF", "BumperR", "Hood", "Trim"}:
            continue
        points, faces = mesh_geometry(obj)
        world = [obj.matrix_world @ point for point in points]
        if kind == "Truck" and name == "Trim":
            axle = fit["axles"][0]
            faces = [face for face in faces if not all(
                abs(abs(world[index].y) - abs(axle[2])) < 0.52 and abs(world[index].z - axle[1]) < 0.55
                for index in face
            )]
        surfaces.append((name, bvh(world, faces), world, faces))
    for index in range(4):
        wheel = parts["Wheel" if index == 0 else f"Wheel{index+1}"]
        center = wheel.matrix_world.translation
        points, faces = mesh_geometry(wheel)
        limit = fit["steer"] if index < 2 else 0
        angles = tuple(limit * i / 4 for i in range(-4, 5)) if limit else (0,)
        for level in (-1, -0.5, 0, 0.5, 0.75, 1):
            travel = level * fit["travel"]
            for angle in angles:
                joint = Matrix.Rotation(math.radians(angle), 3, "Z")
                for roll in (0, 11.25, 21.6):
                    motion = joint @ Matrix.Rotation(math.radians(roll), 3, "X")
                    projected = [center + Vector((0, 0, travel)) + motion @ point for point in points]
                    moving = bvh(projected, faces)
                    for name, body, world, body_faces in surfaces:
                        contacts = moving.overlap(body)
                        if contacts:
                            contact = world[body_faces[contacts[0][1]][0]]
                            raise ValueError(
                                f"{kind} wheel {index+1} meets {name} near {tuple(round(v, 2) for v in contact)} "
                                f"at {travel:.2f} studs and {angle:.1f} degrees"
                            )
    print(f"[motion] {kind} road wheels clear their body and panels in 360 steer, roll and travel poses", flush=True)


def verify_road_cabin(kind, parts):
    names = {"Body", "Trim", "Roof", "DoorL", "DoorR", "DoorRearL", "DoorRearR"}
    trees = {}
    for name in names & parts.keys():
        obj = parts[name]
        points, faces = mesh_geometry(obj)
        trees[name] = bvh([obj.matrix_world @ point for point in points], faces)

    seams = (-3.573, .70, 4.043) if kind == "Car" else (-3.17, 1.65)
    levels = (1.50, 2.30, 3.28) if kind == "Car" else (5.50, 6.55, 7.60)
    for side in (-1, 1):
        for y in levels:
            for z in seams:
                start = blender((side * 3.60, y, z))
                direction = blender((side, 0, 0))
                if not any(tree.ray_cast(start, direction, 1.2)[0] is not None for tree in trees.values()):
                    raise ValueError(f"{kind} door seam leaks daylight at {(side, y, z)}")
    side_x, gap_min, gap_max, fender_depth = (4.19, .19, .28, .49) if kind == "Car" else (4.39, 1.14, 1.33, .93)
    up = Vector((0, 0, 1))
    for x, y, z in FIT[kind]["axles"]:
        arch_line = blender((math.copysign(side_x, x), y, z))
        crown, _, _, _ = trees["Body"].ray_cast(arch_line, up, 7)
        outer, _, _, _ = trees["Body"].ray_cast(arch_line + 7*up, -up, 7)
        if crown is None or outer is None or not gap_min <= crown.z - 2*y <= gap_max or outer.z - crown.z < fender_depth:
            raise ValueError(f"{kind} arch at {(x, z)} loses nominal tire fill or fender depth")
    print(f"[cabin] {kind} panel seam backing and fender proportions verified", flush=True)


def verify_door_windows(kind, parts):
    def surface(name):
        obj = parts[name]
        points, faces = mesh_geometry(obj)
        return [obj.matrix_world @ point for point in points], faces

    shell = [bvh(*surface(name)) for name in parts if name == "Roof" or name.startswith("Glass")]
    for door in ("DoorL", "DoorR", "DoorRearL", "DoorRearR"):
        if door not in parts:
            continue
        frame, glass = door+"Frame", door+"Glass"
        if any(parts[name].parent != parts[door] for name in (frame,glass)):
            raise ValueError(f"{kind} {door} glazing must follow the door")
        sash = bvh(*surface(frame))
        points, faces = surface(glass)
        if not sash.overlap(bvh(points, faces)):
            raise ValueError(f"{kind} {glass} has no support from its sash")
        if not sash.overlap(bvh(*surface(door))):
            raise ValueError(f"{kind} {frame} has no support from its door")
        center = sum(points, Vector()) / len(points)
        outward = Vector((math.copysign(1,center.x),0,0))
        if any(tree.ray_cast(center-outward*.8,outward,1.6)[0] is not None for tree in shell):
            raise ValueError(f"{kind} {door} leaves a fixed surface in its window opening")
    print(f"[damage] {kind} side glazing belongs to each breakaway door", flush=True)


def verify_preview_motion(scene, kind, parts):
    moving = {
        "Car": ("Wheel", "Wheel4", "Steering"),
        "Truck": ("Wheel", "Wheel4", "Steering"),
        "Tank": ("Wheel", "Roller", "Turret", "Barrel"),
        "Bicycle": ("Wheel", "Wheel2", "Fork", "ForkTrim", "Crank", "PedalL"),
        "Scooter": ("Wheel", "Wheel2", "Fork", "ForkTrim"),
        "Wheelchair": ("Wheel", "Wheel2", "Caster", "CasterR", "CasterFork", "CasterForkR"),
    }
    rest = {name: parts[name].matrix_world.copy() for name in moving[kind]}
    scene.frame_set(21)
    if any(parts[name].matrix_world == base for name, base in rest.items()):
        absent = [name for name, base in rest.items() if parts[name].matrix_world == base]
        raise ValueError(f"{kind}: still parts at frame 21: {absent}")
    if kind == "Tank":
        scene.frame_set(3)
        depsgraph = bpy.context.evaluated_depsgraph_get()
        for name in ("TrackL", "TrackR"):
            track = parts[name]
            evaluated = track.evaluated_get(depsgraph)
            if max((a.co - b.co).length for a, b in zip(track.data.vertices, evaluated.data.vertices)) < 0.05:
                raise ValueError(f"{kind}: {name} has no track circulation")
    scene.frame_set(1)


def verify_small_vehicle_clearance(scene, kind, parts):
    pairs = {
        "Bicycle": (("Wheel", "Frame"), ("PedalL", "Frame"), ("PedalR", "Frame"), ("Wheel2", "Crank")),
        "Scooter": (("Wheel", "Body"), ("Wheel", "Trim"), ("Wheel2", "Cover"),
                    ("Fork", "Body"), ("Fork", "Trim"), ("Fork", "Wheel")),
        "Wheelchair": (("Caster", "Frame"), ("CasterR", "Frame")),
    }[kind]
    geometry = {name: mesh_geometry(parts[name]) for name in {name for pair in pairs for name in pair}}
    if kind == "Scooter":
        points, faces = geometry["Fork"]
        world = [parts["Fork"].matrix_world @ point for point in points]
        seam = FIT[kind]["axles"][0][1] * 2.25
        mudguard = [face for face in faces if all(world[index].z < seam for index in face)]
        if not mudguard or max(world[i].z for face in mudguard for i in face) < seam - .07:
            raise ValueError("Scooter front mudguard crown is missing from the clearance sweep")
        geometry["Fork"] = points, mudguard
    if kind in ("Bicycle", "Scooter"):
        axle, bearing = map(blender, (FIT[kind]["axles"][0], FIT[kind]["fork"]))
    for frame in range(1, 82):
        scene.frame_set(frame)
        if kind in ("Bicycle", "Scooter"):
            if (parts["Fork"].matrix_world.translation - bearing).length > .001:
                raise ValueError(f"{kind} fork travels through its bearing at frame {frame}")
            if (parts["Wheel"].matrix_world.translation - axle).length > .001:
                raise ValueError(f"{kind} steering moves the front hub at frame {frame}")
        trees = {}
        for name, (points, faces) in geometry.items():
            world = [parts[name].matrix_world @ point for point in points]
            trees[name] = bvh(world, faces)
        for moving, body in pairs:
            if trees[moving].overlap(trees[body]):
                raise ValueError(f"{kind} {moving} intersects {body} at frame {frame}")
    scene.frame_set(1)
    print(f"[motion] {kind} wheel and linkage clearances pass at all 81 frames", flush=True)


def verify_caster_swivels(parts):
    frame = parts["Frame"]
    points, faces = mesh_geometry(frame)
    fixed = bvh([frame.matrix_world @ point for point in points], faces)
    for name in ("Caster", "CasterR"):
        wheel = parts[name]
        points, faces = mesh_geometry(wheel)
        pivot = wheel.parent.matrix_world.translation
        offset = [wheel.matrix_world @ point - pivot for point in points]
        for degrees in range(0, 360, 5):
            turn = Matrix.Rotation(math.radians(degrees), 3, "Z")
            if fixed.overlap(bvh([pivot + turn @ point for point in offset], faces)):
                raise ValueError(f"Wheelchair {name} contacts its frame at swivel angle {degrees} degrees")
    print("[motion] Wheelchair casters clear a full swivel in 5-degree steps", flush=True)


def render_kind(scene, kind, folder):
    tile = 800
    camera_data = bpy.data.cameras.new("Close-up Camera")
    camera_data.type = "ORTHO"
    camera = bpy.data.objects.new("Close-up Camera", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = tile
    scene.render.resolution_y = tile
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "Standard"
    shading = scene.display.shading
    shading.light = "STUDIO"
    shading.color_type = "VERTEX"
    shading.show_cavity = True
    shading.cavity_type = "BOTH"
    shading.show_backface_culling = True
    scene.display.render_aa = "8"
    if scene.world is None:
        scene.world = bpy.data.worlds.new("Close-up Background")
    scene.world.color = (0.48, 0.50, 0.54)
    gutter = 6
    grid = np.full((2*tile + gutter, 2*tile + gutter, 4), (0.24, 0.25, 0.28, 1), dtype=np.float32)
    with TemporaryDirectory(dir=folder) as raw_dir:
        for index, (center, from_camera, scale) in enumerate(DETAILS[kind]):
            if kind == "Tank":
                scene.frame_set(41 if index == 0 else 1)
                ratio = FIT[kind]["axles"][0][1] / 1.60
                center = Vector(center) * ratio
                scale *= ratio
            direction = Vector(from_camera).normalized()
            camera.location = blender(center) + direction * 32
            camera.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
            camera_data.ortho_scale = scale
            path = Path(raw_dir) / f"{index}.png"
            scene.render.filepath = str(path)
            bpy.ops.render.render(write_still=True)
            frame = bpy.data.images.load(str(path))
            pixels = np.empty(tile * tile * 4, dtype=np.float32)
            frame.pixels.foreach_get(pixels)
            x, y = index % 2 * (tile + gutter), (1 - index // 2) * (tile + gutter)
            grid[y:y+tile, x:x+tile] = pixels.reshape((tile, tile, 4))
            bpy.data.images.remove(frame)
    name = f"{kind}Closeups"
    image = bpy.data.images.new(name, width=grid.shape[1], height=grid.shape[0])
    image.pixels.foreach_set(grid.ravel())
    image.filepath_raw = str(folder / f"{name}.png")
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)
    bpy.data.objects.remove(camera, do_unlink=True)
    bpy.data.cameras.remove(camera_data)
    print(f"[close-ups] {kind} {folder / (name + '.png')}", flush=True)


def render_cabin(scene, kind, folder, parts):
    camera_data = bpy.data.cameras.new("Driver Eye")
    camera = bpy.data.objects.new("Driver Eye", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.frame_set(1)
    camera_data.lens = 24
    camera_data.clip_start = .06
    seat = Vector(FIT[kind]["seats"][0])
    eye = seat + Vector((0, 3.25, -.77))
    panes = [obj for name,obj in parts.items() if "Glass" in name]
    for pane in panes:
        pane.hide_render = True
    scene.render.resolution_y = 560
    for label, look in (("DriverEye", eye + Vector((.18, -1.05, -7))),
                        ("CabinRear", seat + Vector((2.80, 1.30, 4.80)))):
        camera.location = blender(eye)
        camera.rotation_euler = (camera.location - blender(look)).to_track_quat("Z", "Y").to_euler()
        scene.render.filepath = str(folder / f"{kind}{label}.png")
        bpy.ops.render.render(write_still=True)
    for pane in panes:
        pane.hide_render = False
    bpy.data.objects.remove(camera, do_unlink=True)
    bpy.data.cameras.remove(camera_data)


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    folder = Path(args[0]).resolve()
    folder.mkdir(parents=True, exist_ok=True)
    for kind in args[1:] or FIT:
        scene = bpy.data.scenes[f"{kind} Assembly"]
        bpy.context.window.scene = scene
        scene.frame_set(1)
        bpy.context.view_layer.update()
        parts = meshes(scene, kind)
        verify_preview_motion(scene, kind, parts)
        if kind in ("Car", "Truck"):
            verify_road_wheels(kind, parts)
            verify_road_cabin(kind, parts)
            verify_door_windows(kind, parts)
        if kind in ("Bicycle", "Scooter", "Wheelchair"):
            verify_small_vehicle_clearance(scene, kind, parts)
        if kind == "Wheelchair":
            verify_caster_swivels(parts)
        if kind == "Tank":
            occupants = scene.collection.children["Tank Seated R15"]
            occupants.hide_viewport = False
            verify_turret(scene, parts)
            occupants.hide_viewport = True
        render_kind(scene, kind, folder)
        if kind in ("Car", "Truck"):
            render_cabin(scene, kind, folder, parts)


main()
