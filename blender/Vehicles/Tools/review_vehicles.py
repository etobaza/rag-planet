import math
from math import radians
from pathlib import Path
import json
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

FIT = json.loads((Path(__file__).resolve().parents[1] / "References/Fit.json").read_text(encoding="utf-8"))
ANGLES = {
    "Hero": (0.8, -1.35, 0.83),
    "Side": (1, 0, 0),
    "Front": (0, -1, 0),
    "Top": (0, 0, 1),
    "Rear": (-0.78, 1.35, 0.78),
    "Fit": (0.72, -0.92, 1.02),
}


def blender(point):
    x, y, z = point
    return Vector((-x, z, y))


def paint(obj, rgb):
    attr = obj.data.color_attributes.active_color
    if not attr:
        return
    rgb = [(c / 236) ** 2.2 for c in rgb]
    for entry in attr.data:
        channels = entry.color[:3]
        if max(channels) - min(channels) < 0.025 and min(channels) > 0.44:
            entry.color = (*[c * tint for c, tint in zip(channels, rgb)], 1)


def glazing():
    material = bpy.data.materials.get("Cabin Glazing")
    if material:
        return material
    material = bpy.data.materials.new("Cabin Glazing")
    material.diffuse_color = (0.37, 0.54, 0.62, 0.17)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = material.diffuse_color
    shader.inputs["Roughness"].default_value = 0.29
    shader.inputs["Alpha"].default_value = 0.17
    material.surface_render_method = "BLENDED"
    return material


def animate(obj, axis, degrees):
    axis = Vector(axis).normalized()
    obj.rotation_mode = "AXIS_ANGLE"
    for frame, angle in zip((1, 21, 41, 61, 81), degrees):
        obj.rotation_axis_angle = (radians(angle), *axis)
        obj.keyframe_insert(data_path="rotation_axis_angle", frame=frame)
    obj.rotation_axis_angle = (0, *axis)


def animate_belt(obj, x):
    sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "tools/blender"))
    from special_rework import TANK_SCALE, track_belt

    def vertices(travel):
        geometry = track_belt(x, travel)
        points = [blender(vertex.co) * TANK_SCALE for vertex in geometry.verts]
        geometry.free()
        return points

    rest = vertices(0)
    tree = KDTree(len(rest))
    for index, point in enumerate(rest):
        tree.insert(point, index)
    tree.balance()
    nearest = [tree.find(vertex.co) for vertex in obj.data.vertices]
    if any(distance > 1e-4 for _, _, distance in nearest):
        raise ValueError(f"{obj.name}: tread topology differs from procedural belt")
    obj.shape_key_add(name="Rest")
    for phase in (1, 2, 3, 4):
        key = obj.shape_key_add(name=f"TreadQuarter{phase}")
        pose = vertices(phase / 4)
        for vertex, (_, index, _) in zip(key.data, nearest):
            vertex.co = pose[index]
        for step in range(41):
            frame = 1 + step * 2
            if step and step % 4 == 0:
                key.value = 1.0 if phase == 4 else 0.0
                key.keyframe_insert("value", frame=frame)
            if step != 40:
                key.value = 1.0 if step % 4 == phase else 0.0
                key.keyframe_insert("value", frame=frame + (0.001 if step and step % 4 == 0 else 0))


def parent(obj, anchor):
    origin = obj.location.copy()
    obj.parent = anchor
    obj.location = origin - anchor.location


def assemble(source, scene, kind):
    fit = FIT[kind]
    meshes = {}
    for base in source.all_objects:
        part = base.name.removeprefix(kind + "_")
        mesh = base.data.copy()
        obj = bpy.data.objects.new(f"{kind}Preview_{part}", mesh)
        scene.collection.objects.link(obj)
        obj.location = base.location
        if "Glass" in part:
            mesh.materials.clear()
            mesh.materials.append(glazing())
        door_glazing = part.startswith("Door") and part.endswith(("Frame", "Glass"))
        if not door_glazing and not part.startswith(("Glass", "Lamp", "Tail")) and part not in {"Wheel", "Roller", "Caster", "CasterFork", "Steering",
                        "Glow", "Trim", "BumperF", "BumperR", "Crank", "PedalL", "PedalR", "ForkTrim", "TrackL", "TrackR"}:
            paint(obj, fit["color"])
        meshes[part] = obj

    for part, obj in meshes.items():
        if part.startswith("Door") and part.endswith(("Frame", "Glass")):
            parent(obj, meshes[part[:-5]])

    def clone(part, name, position, mirror=False):
        template = meshes[part]
        mesh = template.data
        if mirror:
            mesh = mesh.copy()
            mesh.transform(Matrix.Rotation(math.pi, 4, "Z"))
        obj = bpy.data.objects.new(f"{kind}Preview_{name}", mesh)
        scene.collection.objects.link(obj)
        obj.location = blender(position)
        meshes[name] = obj
        return obj

    rollers = fit.get("rollers")
    if rollers and "Roller" in meshes:
        x, y, start, step, count = rollers
        for side in (-1, 1):
            for i in range(count):
                if side < 0 and i == 0:
                    roller = meshes["Roller"]
                else:
                    roller = clone("Roller", f"Roller{side}_{i}", (side*x, y, start + i*step), side > 0)
                animate(roller, (1, 0, 0), (0, 90, 180, 270, 360))

    for i, location in enumerate(fit["axles"]):
        wheel = meshes["Wheel"] if i == 0 else clone("Wheel", f"Wheel{i+1}", location, location[0] > 0)
        hub = bpy.data.objects.new(f"{kind}Preview_Hub{i+1}", None)
        hub.location = blender(location)
        hub.empty_display_size = 0.10
        scene.collection.objects.link(hub)
        parent(wheel, hub)
        animate(wheel, (1, 0, 0), (0, 90, 180, 270, 360))
        if i == 0 and "Fork" in meshes:
            parent(hub, meshes["Fork"])
        elif fit.get("steer") and (i == 0 or (i == 1 and kind in ("Car", "Truck"))):
            angle = fit["steer"]
            animate(hub, (0, 0, 1), (0, angle, 0, -angle, 0))

    if "Fork" in meshes:
        if "ForkTrim" in meshes:
            parent(meshes["ForkTrim"], meshes["Fork"])
        angle = fit["steer"]
        axis = blender(fit["fork"]) - blender(fit["axles"][0])
        animate(meshes["Fork"], axis, (0, angle, 0, -angle, 0))
    if "Steering" in meshes:
        angle = 110 if kind in ("Car", "Truck") else 22
        animate(meshes["Steering"], (0, 1, 0.45), (0, angle, 0, -angle, 0))
    if "Turret" in meshes:
        animate_belt(meshes["TrackL"], -4.4)
        animate_belt(meshes["TrackR"], 4.4)
        parent(meshes["Barrel"], meshes["Turret"])
        animate(meshes["Turret"], (0, 0, 1), (0, 90, 180, 270, 360))
        animate(meshes["Barrel"], (-1, 0, 0), (0, 22, 0, -10, 0))
    if "Crank" in meshes:
        animate(meshes["Crank"], (1, 0, 0), (0, 90, 180, 270, 360))
        for name in ("PedalL", "PedalR"):
            parent(meshes[name], meshes["Crank"])
            animate(meshes[name], (1, 0, 0), (0, -90, -180, -270, -360))
    if "Caster" in meshes and "CasterFork" in meshes:
        for i, location in enumerate(fit["casters"]):
            swivel = fit["swivel"]
            center = (location[0], swivel[1], swivel[2])
            fork = meshes["CasterFork"] if i == 0 else clone("CasterFork", "CasterForkR", center)
            wheel = meshes["Caster"] if i == 0 else clone("Caster", "CasterR", location)
            parent(wheel, fork)
            animate(fork, (0, 0, 1), (0, 55, 0, -55, 0))
            animate(wheel, (1, 0, 0), (0, 90, 180, 270, 360))
    scene.frame_end = 81
    scene.frame_set(1)
    return meshes


def set_viewport(screen, center, span):
    look = Vector(ANGLES["Hero"]).to_track_quat("Z", "Y")
    for area in screen.areas:
        if area.type == "VIEW_3D":
            space = area.spaces.active
            space.region_3d.view_location = center
            space.region_3d.view_distance = span
            space.region_3d.view_rotation = look
            space.region_3d.view_perspective = "ORTHO"
            space.shading.color_type = "VERTEX"
            space.overlay.show_floor = False


def add_review_scenes(export_scene, names):
    export_scene.name = "Export"
    for name in names:
        scene = bpy.data.scenes.new(f"{name} Assembly")
        scene.unit_settings.system = "NONE"
        bpy.context.window.scene = scene
        meshes = assemble(export_scene.collection.children[name], scene, name)
        bpy.context.view_layer.update()
        occupants = add_occupants(scene, meshes, name)
        occupants.hide_viewport = True
        occupants.hide_render = True
    bpy.context.window.scene = export_scene
    for screen in bpy.data.screens:
        set_viewport(screen, Vector((0, 0, 3.5)), 29)


def block(scene, group, name, at, size, color, rotation=None):
    import bmesh

    mesh = bpy.data.meshes.new(name)
    cube = bmesh.new()
    bmesh.ops.create_cube(cube, size=1)
    cube.to_mesh(mesh)
    cube.free()
    mesh.transform(Matrix.Diagonal((*size, 1)))
    attr = mesh.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for entry in attr.data:
        entry.color = (*[c ** 2.2 for c in color], 1)
    mesh.color_attributes.active_color = attr
    obj = bpy.data.objects.new(name, mesh)
    obj.location = blender(at)
    if rotation:
        obj.rotation_mode = "QUATERNION"
        obj.rotation_quaternion = rotation
    group.objects.link(obj)
    return obj


def limb(scene, group, name, first, last, length, color):
    direction = blender(last) - blender(first)
    middle = (Vector(first) + Vector(last)) / 2
    return block(scene, group, name, middle, (1, 1, length), color, direction.to_track_quat("Z", "Y"))


def add_occupants(scene, meshes, kind):
    fit = FIT[kind]
    group = bpy.data.collections.new(f"{kind} Seated R15")
    scene.collection.children.link(group)
    colors = [(0.24, 0.63, 0.81), (0.61, 0.43, 0.72)]
    skin = (0.83, 0.68, 0.52)
    for index, seat in enumerate(fit["seats"]):
        x, y, z = seat
        name = f"{kind} Rider {index + 1}"
        coat = colors[index]
        pants = tuple(channel * 0.72 for channel in coat)
        body_z = z - 0.11 * index
        block(scene, group, name + " Pelvis", (x, y + 0.58, body_z), (2, 1, 0.40), coat)
        block(scene, group, name + " Torso", (x, y + 1.55, body_z), (2, 1, 1.60), coat)
        block(scene, group, name + " Head", (x, y + 2.94, body_z - 0.03), (1.20, 1.21, 1.20), skin)
        grip_pair = fit.get("grips")
        if index == 0 and "Steering" in meshes and grip_pair is None:
            steer = meshes["Steering"]
            position = steer.location
            spread = steer.dimensions.x * 0.40
            grip_pair = [(x + side * spread, position.z, position.y + 0.06) for side in (-1, 1)]
        for i, side in enumerate((-1, 1)):
            hand = " Left" if side < 0 else " Right"
            grip_x, grip_y, grip_z = (grip_pair[i] if grip_pair and index == 0 else
                                     (x + side * 0.83, y + 0.79, z - 1.06))
            shoulder = Vector((x + side * 1.43, y + 2.08, body_z))
            grip = Vector((grip_x, grip_y + 0.13, grip_z + 0.21))
            wrist = grip + Vector((0, 0.07, 0.20 if index else 0.49))
            direction = wrist - shoulder
            span = direction.length
            if span > 2.23:
                raise ValueError(f"{kind} {index + 1}{hand} grip out of reach ({span:.2f} studs)")
            down = Vector((side * 0.83, -0.55, 0)) if kind == "Wheelchair" else Vector((-side * 0.42, -1, 0))
            down -= direction.normalized() * down.dot(direction.normalized())
            forward = max(0.1, (1.1687**2 - 1.0519**2 + span**2) / (2 * span))
            bend = math.sqrt(max(0, 1.1687**2 - forward**2))
            elbow = shoulder + direction.normalized() * forward + down.normalized() * bend
            limb(scene, group, name + hand + " Upper Arm", shoulder, elbow, 1.1687, coat)
            limb(scene, group, name + hand + " Lower Arm", elbow, wrist, 1.0519, coat)
            block(scene, group, name + hand + " Hand", grip, (0.93, 0.30, 0.97), skin)
            foot_dx, foot_dy, foot_dz = fit["feet"]
            if kind == "Bicycle" and f"Pedal{'L' if side < 0 else 'R'}" in meshes:
                pedal = meshes[f"Pedal{'L' if side < 0 else 'R'}"]
                at = pedal.matrix_world.translation
                foot_dx, foot_dy, foot_dz = abs(at.x) + 0.30, at.z + 0.22 - y, at.y - z
            is_cycle = kind in ("Bicycle", "Scooter")
            hip_width = 0.78 if kind == "Scooter" else 0.68 if is_cycle else 0.51
            hip = (x + side * hip_width, y + 0.63, body_z - 0.08)
            foot = (x + side * foot_dx, y + foot_dy, z + foot_dz)
            ankle = (foot[0], foot[1] + 0.20, foot[2] + 0.26)
            delta = Vector(ankle) - Vector(hip)
            distance = delta.length
            path = delta.normalized()
            toward = Vector((side * 0.96, 0, -0.75)) if is_cycle else Vector((0, -0.42, -1))
            bend_dir = (toward - path * toward.dot(path)).normalized()
            knee_offset = min(1.2166, (1.2166**2 - 1.1931**2 + distance**2) / (2 * distance))
            knee = Vector(hip) + path * knee_offset + bend_dir * math.sqrt(1.2166**2 - knee_offset**2)
            limb(scene, group, name + hand + " Thigh", hip, knee, 1.2166, pants)
            limb(scene, group, name + hand + " Shin", knee, ankle, 1.1931, pants)
            block(scene, group, name + hand + " Foot", foot, (1, 1, 0.30), (0.17, 0.20, 0.24))
    return group


def sheet(scene, kind, path):
    bpy.context.window.scene = scene
    occupants = scene.collection.children[f"{kind} Seated R15"]
    occupants.hide_viewport = False
    scene.frame_set(1)
    bpy.context.view_layer.update()
    source = [obj for obj in scene.objects if obj.type == "MESH"]
    body = [obj for obj in source if obj.name.startswith(kind + "Preview_")]
    seats = [obj for obj in source if obj not in body]
    def bounds(objects):
        return [obj.matrix_world @ Vector(corner) for obj in objects for corner in obj.bound_box]

    def projection(angles):
        look = Vector(angles).to_track_quat("Z", "Y").to_matrix().to_4x4().inverted()
        return Matrix.Rotation(math.pi / 2, 4, "X") @ look

    def scale_for(points, center, orientations):
        projected = [orient @ (point - center) for orient in orientations for point in points]
        return 0.97 / max(max(abs(point.x), abs(point.z)) for point in projected)

    corners = bounds(body)
    low = Vector([min(p[i] for p in corners) for i in range(3)])
    high = Vector([max(p[i] for p in corners) for i in range(3)])
    center = (low + high) / 2
    scale = scale_for(corners, center, [projection(angles) for name, angles in ANGLES.items() if name != "Fit"])
    view = bpy.data.scenes.new("Vehicle Sheet")
    for i, (name, angles) in enumerate(ANGLES.items()):
        col, row = i % 3, i // 3
        at = Matrix.Translation(((col - 1) * 2.28, 0.0, (0.5 - row) * 2.28))
        orient = projection(angles)
        shown = body
        view_scale = scale
        view_center = center
        if name == "Fit":
            shown = [obj for obj in body if not obj.name.startswith(kind + "Preview_Door") and
                     not obj.name.removeprefix(kind + "Preview_").startswith(("Glass", "Roof"))] + seats
            fit_bounds = bounds(shown)
            view_center = Vector([(min(p[i] for p in fit_bounds) + max(p[i] for p in fit_bounds)) / 2
                                  for i in range(3)])
            view_scale = scale_for(fit_bounds, view_center, [orient])
        for obj in shown:
            copy = bpy.data.objects.new(obj.name + name, obj.data)
            view.collection.objects.link(copy)
            copy.matrix_world = at @ orient @ Matrix.Scale(view_scale, 4) @ Matrix.Translation(-view_center) @ obj.matrix_world
    camera_data = bpy.data.cameras.new("Reference")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 6.84
    camera = bpy.data.objects.new("Reference", camera_data)
    camera.rotation_euler = (math.pi / 2, 0, 0)
    camera.location = (0, -20, 0)
    view.collection.objects.link(camera)
    view.camera = camera
    view.render.engine = "BLENDER_WORKBENCH"
    view.render.resolution_x = 2040
    view.render.resolution_y = 1360
    view.render.filepath = str(path)
    view.view_settings.view_transform = "Standard"
    shading = view.display.shading
    shading.light = "STUDIO"
    shading.color_type = "VERTEX"
    shading.show_cavity = True
    shading.cavity_type = "BOTH"
    shading.show_backface_culling = True
    shading.show_shadows = True
    view.display.render_aa = "8"
    view.world = bpy.data.worlds.new("Reference Background")
    view.world.color = (0.48, 0.50, 0.54)
    bpy.ops.render.render(write_still=True, scene=view.name)
    for obj in list(view.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    world = view.world
    bpy.data.scenes.remove(view)
    bpy.data.worlds.remove(world)
    bpy.data.cameras.remove(camera_data)
    occupants.hide_viewport = True
    print(f"[reference] {kind}  WxHxL {tuple(round(v, 2) for v in (high-low).xzy)}", flush=True)


if __name__ == "__main__":
    arg = Path(sys.argv[sys.argv.index("--") + 1])
    arg.mkdir(parents=True, exist_ok=True)
    for kind in sys.argv[sys.argv.index("--") + 2:] or FIT:
        assembly = bpy.data.scenes[f"{kind} Assembly"]
        sheet(assembly, kind, arg / f"{kind}Measured.png")
