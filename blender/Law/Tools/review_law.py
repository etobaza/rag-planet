import json
import math
import re
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE))

import lawkit  # noqa: E402
from lawkit import TO_BLENDER  # noqa: E402

ASSET = HERE.parent
RECORDS = json.loads((ASSET / "Source" / "Law.json").read_text(encoding="utf-8"))
CELLS = lawkit.ROOT / ".cache" / "law-build" / "cells"
HEADGEAR = ("PoliceCap", "SwatHelmet", "ArmyHelmet", "Beret", "Beanie", "Balaclava", "Bandana", "Shades")
SKIN = ("Head", "LeftLowerArm", "RightLowerArm")
SIZE = 512
LIGHT = "--light" in sys.argv
OUT = CELLS.parent / "light" if LIGHT else ASSET / "QA"


def centre(record):
    return [record["Low"][i] + record["Size"][i] / 2 for i in range(3)]


def part(record, role):
    return next(item for item in record["Parts"] if item["Role"] == role)


def road_cells(record):
    size, low, mid, marks = record["Size"], record["Low"], centre(record), record["Markers"]
    whole = 0.5 * math.sqrt(sum(v * v for v in size))
    wheels, radius, seats, engine = marks["Wheels"], marks["Radius"], marks["Seats"], marks["Engine"]
    rear, front = low[2] + size[2], low[2]
    driver, back = seats[0], seats[2]
    cabin = (0, driver[1] + 1.4, (driver[2] + back[2]) / 2 - 0.6)
    left, right, lids = r"Door\w*L\w*", r"Door\w*R\w*", "Roof|@Frame|Canvas|@LightRed|@LightBlue"
    return [
        (mid, whole, 18, -38, False, {"glass": "clear", "riders": True}),
        (mid, whole, 18, 142, False, {"glass": "clear", "riders": True}),
        (cabin, 5.4, 4, -90, True, {"hide": left, "riders": True}),
        (cabin, 6.2, 78, -90, True, {"hide": lids, "riders": True}),
        ((0, driver[1] + 2.0, driver[2]), 4.6, 8, 0, True, {"riders": True}),
        ((driver[0], driver[1] + 1.5, driver[2] - 1.0), 3.0, 24, 128, True, {"hide": f"{right}|{lids}", "riders": True}),
        ((back[0], back[1] + 1.2, back[2] - 0.6), 3.4, 14, -122, True, {"hide": f"{left}|Canvas", "riders": True}),
        ((driver[0], driver[1] + 1.2, driver[2] - 1.4), 2.6, 10, -75, True, {"hide": left}),
        ((0, engine[1], engine[2]), 5.2, 34, -28, False, {"hide": "Hood|BumperF"}),
        (mid, whole * 0.85, 16, -52, False, {"hide": "Door.*", "riders": True}),
        ((0, size[1] * 0.5, rear - 3.5), whole * 0.62, 18, 152, False, {"hide": "BumperR|Gate.*|Tailgate|Canvas", "riders": True}),
        (mid, whole, 20, -38, False, {"hide": "@Panel|@Fitting|Door.*"}),
        (mid, whole, 14, -38, False, {"only": "@Glass|@Frame"}),
        ((wheels[0][0], radius * 1.25, wheels[0][2]), radius * 1.9, 6, -68, False),
        ((0, size[1] * 0.45, front), size[0] * 0.56, 10, -16, False),
        ((0, size[1] * 0.45, rear), size[0] * 0.56, 14, 164, False),
        ((wheels[2][0], radius * 1.25, wheels[2][2]), radius * 1.9, 6, -112, False),
        ((0, size[1] * 0.42, mid[2]), whole * 0.6, 3, -90, False),
        (mid, whole, -32, -48, False),
        (mid, whole * 0.92, 62, 180, False, {"glass": "clear", "riders": True}),
    ]


def air_cells(record):
    size, mid, marks = record["Size"], centre(record), record["Markers"]
    whole = 0.5 * math.sqrt(sum(v * v for v in size))
    glass = part(record, "Glass")
    pilot = marks["Seats"][0]
    cockpit = (0, pilot[1] + 1.4, pilot[2] - 0.9)
    return [
        (mid, whole, 16, -38, False, {"glass": "clear", "riders": True}),
        (mid, whole, 16, 142, False, {"glass": "clear", "riders": True}),
        (glass["Center"], 5.2, 12, -40, False, {"glass": "clear", "riders": True}),
        (glass["Center"], 5.2, 10, 0, False, {"glass": "clear", "riders": True}),
        (cockpit, 4.4, 4, -90, True, {"riders": True}),
        (cockpit, 4.6, 8, 0, True, {"riders": True}),
        (cockpit, 4.8, 80, 0, True, {"riders": True}),
        (cockpit, 4.2, 26, -140, True, {"riders": True}),
        (cockpit, 4.4, 20, -50, True),
        (glass["Center"], 5.2, 12, -40, False, {"only": "@Glass"}),
        (glass["Center"], 5.2, 12, -40, False),
        ((0, 4.2, 0.2), 4.4, 6, -90, True),
        (marks["Mast"], 2.6, 12, -60, False),
        (marks["Tail"], 3.2, 8, -100, False),
        ((0, 8.0, 17.0), 4.6, 18, 150, False),
        ((0, 1.4, -1.5), 5.6, -24, -40, False),
        ((0, 3.0, -8.0), 4.8, -4, 22, False, {"glass": "clear", "riders": True}),
        (mid, whole, -34, 132, False),
        (mid, whole, 88, 0, False, {"glass": "clear", "riders": True}),
        ((0, 6.0, 4.0), 5.4, 22, 110, False),
    ]


def head_cells(record):
    return [((0, 0.1, 0), 1.25, elevation, azimuth, False) for elevation, azimuth in ((15, -38), (4, -90), (15, 142), (-28, -18))]


def gear_cells(name, record):
    mid = centre(record)
    whole = max(0.55 * math.sqrt(sum(v * v for v in record["Size"])), 0.6)
    table = {
        "Vest": [((0, 0.1, 0), 1.7, e, a, False) for e, a in ((12, -38), (12, 142), (4, -90), (62, 0), (-34, -30), (8, 180))],
        "Shield": [(mid, whole, 12, -38, False), (mid, whole, 12, 150, False), (mid, whole, 4, -90, False), (mid, whole, 84, 0, False)],
        "Baton": [(mid, whole, 12, -38, False), ((0, 0.4, 0), 0.7, 10, 120, False)],
        "LootBag": [(mid, whole * 1.25, 12, -38, False), (mid, whole * 1.25, 12, 142, False)],
        "Cuffs": [(mid, whole, 30, -38, False), (mid, whole * 0.6, 8, 0, False)],
        "Barrier": [(mid, whole, 15, -38, False), ((-3.3, 2.9, 0), 1.3, 12, -62, False), ((-3.3, 0.5, 0), 1.3, 10, -62, False), (mid, whole, -30, 140, False)],
        "SpikeStrip": [(mid, whole, 22, -38, False), ((-4.0, 0.2, 0), 1.1, 24, -30, False)],
    }
    return table[name]


def sheets():
    plan = {}
    for name, record in RECORDS.items():
        if record["Kind"] == "vehicle":
            plan[name] = (5, [(name, cell) for cell in road_cells(record)])
        elif record["Kind"] == "air":
            plan[name] = (5, [(name, cell) for cell in air_cells(record)])
    for index in (0, 4):
        names = HEADGEAR[index : index + 4]
        plan[f"Headgear{index // 4 + 1}"] = (4, [(name, cell) for name in names for cell in head_cells(RECORDS[name])])
    plan["Worn"] = (4, [(name, cell) for name in ("Vest", "Shield", "Baton", "LootBag") for cell in gear_cells(name, RECORDS[name])])
    plan["Props"] = (4, [(name, cell) for name in ("Cuffs", "Barrier", "SpikeStrip") for cell in gear_cells(name, RECORDS[name])])
    return plan


def setup(scene):
    camera_data = bpy.data.cameras.new("_Review")
    camera_data.type = "ORTHO"
    camera_data.clip_start = 0.1
    camera_data.clip_end = 400
    camera = bpy.data.objects.new("_Review", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    render = scene.render
    render.engine = "BLENDER_WORKBENCH"
    render.resolution_x = render.resolution_y = SIZE
    render.resolution_percentage = 100
    render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    shading = scene.display.shading
    shading.light = "STUDIO"
    shading.color_type = "VERTEX"
    shading.show_cavity = True
    shading.cavity_type = "BOTH"
    shading.show_backface_culling = True
    shading.show_shadows = False
    scene.display.render_aa = "8"
    if scene.world is None:
        scene.world = bpy.data.worlds.new("_Review")
    scene.world.color = (0.5, 0.66, 0.9)
    return camera


def stage(scene, name, extra):
    record = RECORDS[name]
    for collection in scene.collection.children:
        collection.hide_render = collection.name != name
    swapped = []
    if record["Paint"]:
        for item in record["Parts"]:
            if item["Role"] in lawkit.PAINTED:
                obj = bpy.data.objects[item["Name"]]
                swapped.append((obj, obj.data))
                obj.data = lawkit._tinted(obj.data, (196, 202, 212) if LIGHT else record["Paint"])
    fit = record["Fit"]
    for index, name in enumerate(fit["Figure"]):
        color = lawkit.SKIN if name in SKIN else lawkit.SHIRT
        mesh = lawkit.dummy(f"_Figure{index}", name, fit["Origin"], color, fit["Turn"])
        obj = bpy.data.objects.new(mesh.name, mesh)
        scene.collection.objects.link(obj)
        extra.append(obj)
    marks = record["Markers"]
    if "Seats" in marks:
        hold = None
        wheel = next((bpy.data.objects[item["Name"]] for item in record["Parts"] if item["Role"] == "Steering"), None)
        if wheel is not None:
            hub = wheel.matrix_world.translation
            hold = [(marks["Seats"][0][0] + side * wheel.dimensions.x * 0.40, hub.z, hub.y + 0.06) for side in (-1, 1)]
        for mesh in lawkit.rider_meshes(marks["Seats"], marks["Feet"], hold):
            obj = bpy.data.objects.new(mesh.name, mesh)
            scene.collection.objects.link(obj)
            extra.append(obj)
    for axle in marks.get("Wheels", [])[1:]:
        template = bpy.data.objects[f"{name}_Wheel"]
        obj = bpy.data.objects.new("_Wheel", template.data)
        flip = Matrix.Rotation(math.pi, 4, "Z") if axle[0] * marks["Wheels"][0][0] < 0 else Matrix.Identity(4)
        obj.matrix_world = Matrix.Translation(TO_BLENDER @ Vector(axle)) @ flip
        scene.collection.objects.link(obj)
        extra.append(obj)
    return swapped


def unstage(swapped, extra):
    for obj, mesh in swapped:
        tinted = obj.data
        obj.data = mesh
        bpy.data.meshes.remove(tinted)
    for obj in extra:
        mesh = obj.data
        bpy.data.objects.remove(obj)
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)
    extra.clear()


def chosen(item, name, pattern):
    short = item["Name"][len(name) + 1 :]
    return any(re.fullmatch(choice[1:], item["Role"]) if choice.startswith("@") else re.fullmatch(choice, short) for choice in pattern.split("|"))


def pixels(path):
    image = bpy.data.images.load(str(path))
    data = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
    image.pixels.foreach_get(data)
    size = image.size[0]
    bpy.data.images.remove(image)
    return data, size


def snap(scene, path):
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def shoot(scene, camera, name, cell, path):
    target, radius, elevation, azimuth, bare, *rest = cell
    options = rest[0] if rest else {}
    turn = Matrix.Rotation(math.radians(elevation), 4, "X") @ Matrix.Rotation(math.radians(azimuth), 4, "Z")
    at = Matrix.Translation(TO_BLENDER @ Vector(target))
    camera.matrix_world = at @ turn.inverted() @ Matrix.Translation((0, -150, 0)) @ Matrix.Rotation(math.pi / 2, 4, "X")
    camera.data.ortho_scale = 2 * radius
    parts = RECORDS[name]["Parts"]
    hidden = [bpy.data.objects[item["Name"]] for item in parts if ("hide" in options and chosen(item, name, options["hide"])) or ("only" in options and not chosen(item, name, options["only"]))]
    hidden += [obj for obj in scene.collection.objects if obj.name.startswith("_Rider") and not options.get("riders")]
    hidden += [obj for obj in scene.collection.objects if obj.name.startswith("_Wheel") and "only" in options]
    panes = [bpy.data.objects[item["Name"]] for item in parts if item["Role"] in ("Glass", "Window")]
    panes = [obj for obj in panes if obj not in hidden]
    for obj in hidden:
        obj.hide_render = True
    clear = options.get("glass") == "clear"
    for obj in panes:
        obj.hide_render = bare or clear
    snap(scene, path)
    if clear:
        for obj in panes:
            obj.hide_render = False
        tinted = path.with_name(f"{path.stem}_glass.png")
        snap(scene, tinted)
        under, size = pixels(path)
        over, _ = pixels(tinted)
        image = bpy.data.images.new("_Blend", size, size, alpha=False)
        image.pixels.foreach_set(under * 0.62 + over * 0.38)
        image.filepath_raw = str(path)
        image.file_format = "PNG"
        image.save()
        bpy.data.images.remove(image)
        tinted.unlink()
    for obj in panes + hidden:
        obj.hide_render = False


def tile(paths, columns, out):
    rows = math.ceil(len(paths) / columns)
    canvas = np.ones((rows * SIZE, columns * SIZE, 4), dtype=np.float32)
    canvas[..., :3] = (0.5, 0.66, 0.9)
    for index, path in enumerate(paths):
        image = bpy.data.images.load(str(path))
        pixels = np.empty(SIZE * SIZE * 4, dtype=np.float32)
        image.pixels.foreach_get(pixels)
        bpy.data.images.remove(image)
        row, column = rows - 1 - index // columns, index % columns
        canvas[row * SIZE : (row + 1) * SIZE, column * SIZE : (column + 1) * SIZE] = pixels.reshape(SIZE, SIZE, 4)
    canvas[::SIZE, :, :3] = 0.1
    canvas[:, ::SIZE, :3] = 0.1
    image = bpy.data.images.new("_Sheet", columns * SIZE, rows * SIZE, alpha=False)
    image.pixels.foreach_set(canvas.ravel())
    image.filepath_raw = str(out)
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)
    print(f"[sheet] {out.relative_to(lawkit.ROOT)}", flush=True)


def render(only):
    scene = bpy.context.scene
    camera = setup(scene)
    CELLS.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    extra = []
    for title, (columns, cells) in sheets().items():
        if only and title not in only:
            continue
        paths, staged, swapped = [], None, []
        for index, (name, cell) in enumerate(cells):
            if name != staged:
                unstage(swapped, extra)
                swapped, staged = stage(scene, name, extra), name
            paths.append(CELLS / f"{title}{index:02d}.png")
            shoot(scene, camera, name, cell, paths[-1])
        unstage(swapped, extra)
        tile(paths, columns, OUT / f"{title}Closeups.png")


def zoom(title, indexes):
    scene = bpy.context.scene
    camera = setup(scene)
    scene.render.resolution_x = scene.render.resolution_y = 1024
    CELLS.mkdir(parents=True, exist_ok=True)
    cells = sheets()[title][1]
    extra = []
    for index in indexes:
        name, cell = cells[index]
        swapped = stage(scene, name, extra)
        shoot(scene, camera, name, cell, CELLS / f"Zoom{title}{index:02d}.png")
        unstage(swapped, extra)
        print(f"[zoom] {CELLS / f'Zoom{title}{index:02d}.png'}", flush=True)


def triangles(obj):
    mesh = obj.data
    mesh.calc_loop_triangles()
    points = np.array([(obj.matrix_world @ vertex.co)[:] for vertex in mesh.vertices])
    faces = np.array([triangle.vertices[:] for triangle in mesh.loop_triangles])
    return points, faces


def spun(points, pivot, axis, degrees):
    turn = np.array(Matrix.Rotation(math.radians(degrees), 3, Vector(axis)))
    return (points - pivot) @ turn.T + pivot


def off_axis(points, pivot, axis):
    relative = points - pivot
    along = relative @ axis
    return np.linalg.norm(relative - np.outer(along, axis), axis=1)


def sweep(label, shape, others, pivot, axis, hub, step=3):
    pivot, axis = np.array(pivot), np.array(axis, dtype=float)
    points, faces = shape
    fixed = []
    for obj in others:
        other_points, other_faces = triangles(obj)
        reach = off_axis(other_points[other_faces].mean(axis=1), pivot, axis)
        keep = other_faces[reach >= hub]
        if len(keep):
            fixed.append((obj.name, BVHTree.FromPolygons(other_points.tolist(), keep.tolist(), all_triangles=True), other_points[keep].mean(axis=1)))
    hits, gap, close, where = [], math.inf, "", ""
    rim = points[off_axis(points, pivot, axis) >= hub]
    for degrees in range(0, 360, step):
        posed = spun(points, pivot, axis, degrees)
        tree = BVHTree.FromPolygons(posed.tolist(), faces.tolist(), all_triangles=True)
        for name, other, middles in fixed:
            pairs = tree.overlap(other)
            if pairs:
                if not hits:
                    at = middles[pairs[0][1]]
                    where = f" near ({-at[0]:.2f}, {at[2]:.2f}, {at[1]:.2f})"
                hits.append((name, degrees))
        for point in spun(rim, pivot, axis, degrees):
            for name, other, _ in fixed:
                found = other.find_nearest(Vector(point), gap)
                if found[0] is not None and found[3] < gap:
                    gap = found[3]
                    close = f"{name} at ({-found[0].x:.2f}, {found[0].z:.2f}, {found[0].y:.2f})"
    label = f"[sweep] {label}: 360 degrees in {step} degree steps outside the {hub:.2f} hub zone"
    if hits:
        print(f"{label}: DEFECT touches {sorted({name for name, _ in hits})}, first at {hits[0][1]} degrees{where}", flush=True)
    else:
        print(f"{label}: clear, closest {gap:.3f} studs to {close}", flush=True)
    return len(hits)


def revolved(obj, pivot, axis):
    points, _ = triangles(obj)
    pivot, axis = np.array(pivot), np.array(axis, dtype=float)
    along = np.round((points - pivot) @ axis, 3)
    reach = np.round(off_axis(points, pivot, axis), 3)
    rings = {}
    for key in zip(along, reach):
        rings[key] = rings.get(key, 0) + 1
    return all(count >= 8 for key, count in rings.items() if key[1] > 1e-3)


def balanced(obj, pivot, axis):
    points, faces = triangles(obj)
    pivot = np.array(pivot)
    shape = BVHTree.FromPolygons(points.tolist(), faces.tolist(), all_triangles=True)
    for fold in (4, 3, 2):
        turned = spun(points, pivot, axis, 360 / fold)
        if all(shape.find_nearest(Vector(point))[3] < 2e-3 for point in turned):
            return fold
    return 0


def seat(name, record):
    fit = record["Fit"]
    for target, _, high in fit["Near"]:
        if high is None:
            continue
        body, points = lawkit.dummy_tree(target, fit["Origin"], fit["Turn"])
        middle = Vector(points.mean(axis=0))
        for item in record["Parts"]:
            own, _ = lawkit.world_tree(bpy.data.objects[item["Name"]])
            gaps = []
            for point in points:
                normal = body.find_nearest(Vector(point))[1]
                if normal.dot(Vector(point) - middle) < 0:
                    normal = -normal
                hit = own.ray_cast(Vector(point) + normal * 1e-4, normal, 0.5)
                if hit[0] is not None:
                    gaps.append(hit[3])
                    if hit[3] >= max(gaps):
                        far = f"({-point[0]:.2f}, {point[2]:.2f}, {point[1]:.2f})"
            gaps = np.array(gaps)
            share = 100 * len(gaps) / len(points)
            print(f"[seat] {item['Name']} over the dummy {target}: covers {share:.0f}% of its surface samples, gap {gaps.min():.3f} least, {np.median(gaps):.3f} median, {np.percentile(gaps, 90):.3f} at 90%, {gaps.max():.3f} most at {far}", flush=True)


def motion():
    failures = 0
    x, z = (1.0, 0.0, 0.0), (0.0, 0.0, 1.0)
    for name, record in RECORDS.items():
        marks = record["Markers"]
        others = [bpy.data.objects[item["Name"]] for item in record["Parts"]]
        wheels = marks.get("Wheels", [])
        if wheels:
            wheel = bpy.data.objects[f"{name}_Wheel"]
            first = np.array((TO_BLENDER @ Vector(wheels[0]))[:])
            if not revolved(wheel, first, x):
                print(f"[sweep] {wheel.name}: DEFECT is not a solid of revolution about the Blender X axle {wheels[0]}", flush=True)
                failures += 1
            points, faces = triangles(wheel)
            rest = [obj for obj in others if obj != wheel]
            for index, axle in enumerate(wheels, start=1):
                pivot = np.array((TO_BLENDER @ Vector(axle))[:])
                side = -1.0 if axle[0] * wheels[0][0] < 0 else 1.0
                placed = (points - first) * np.array((side, side, 1.0)) + pivot
                failures += sweep(f"{wheel.name} at wheel {index}", (placed, faces), rest, pivot, x, marks["Radius"] * 0.45)
        for item in record["Parts"]:
            if item["Role"] == "Steering":
                wheel = bpy.data.objects[item["Name"]]
                column = (TO_BLENDER @ Vector((0, -0.45, -1))).normalized()
                failures += sweep(wheel.name, triangles(wheel), [obj for obj in others if obj != wheel], wheel.matrix_world.translation[:], column[:], 0.25)
        for role, mark, axis, hub in (("Rotor", "Mast", z, 1.0), ("TailRotor", "Tail", x, 0.6)):
            if mark in marks and any(item["Role"] == role for item in record["Parts"]):
                blade = bpy.data.objects[part(record, role)["Name"]]
                pivot = (TO_BLENDER @ Vector(marks[mark]))[:]
                fold = balanced(blade, pivot, axis)
                print(f"[sweep] {blade.name}: {fold}-fold symmetric about its {'vertical' if axis == z else 'cross'} axis at {marks[mark]}" if fold else f"[sweep] {blade.name}: DEFECT is not symmetric about its axis at {marks[mark]}", flush=True)
                failures += 0 if fold else 1
                failures += sweep(blade.name, triangles(blade), [obj for obj in others if obj != blade], pivot, axis, hub)
        seat(name, record)
    print(f"[review] motion defects: {failures}", flush=True)
    return failures


def main():
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    if "--zoom" in arguments:
        rest = arguments[arguments.index("--zoom") + 1 :]
        return zoom(rest[0], [int(value) for value in rest[1:] if value.isdigit()])
    failures = 0 if "--no-motion" in arguments else motion()
    if "--no-render" not in arguments:
        render({argument for argument in arguments if not argument.startswith("--")})
    if failures:
        raise SystemExit(1)


main()
