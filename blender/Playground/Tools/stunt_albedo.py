import os
import struct
import zlib
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from propkit import _texture_material


ATLAS = "StuntMachineAlbedo"
GROUPS = {
    "Fan": (("Housing", "Support"),),
    "SpinArm": (("Hub", "HubHardware"), ("Rotor", "RotorHardware")),
    "ArmArena": (),
    "ButtonPost": (("Post", "Base"), ("Panel", "PanelBolts"), ("Bezel", "BezelBolts", "BezelShoulder", "Collar")),
    "LeverPost": (("Box", "Base", "Bearing", "AxleCaps"), ("Panel", "PanelBolts")),
    "Cannon": (("Carriage", "Underframe", "Fenders"), ("Barrel", "Bands", "MuzzleRing")),
    "Catapult": (("Base", "Supports", "Iron", "Plates"), ("Bucket", "BucketLip")),
    "Slingshot": (("Posts", "Feet", "Guides", "Tips"), ("Pouch", "PouchTrim")),
    "GyroCage": (("Stand", "Base", "StandTrim"), ("Harness", "HarnessPad", "HarnessTrim")),
    "SpikeWall": (("Frame", "Housing", "FrameTrim", "Footing"), ("Plate", "Spikes")),
    "Shredder": (),
    "CementMixer": (),
    "AcidVat": (),
    "LavaBed": (),
    "DeepPool": (),
    "SharkTank": (),
    "CrocPit": (),
    "BearDen": (),
    "BullShelter": (),
    "GorillaHabitat": (),
    "SpiderPit": (),
    "SnakeTrench": (),
    "HoneyBed": (),
    "CarWash": (),
    "TargetBoard": (),
    "TeslaCoil": (),
    "QuicksandBed": (),
    "WreckingBall": (("Frame", "Brackets"),),
    "FightRing": (),
    "Bleachers": (),
    "Trampoline": (),
    "Seesaw": (),
    "BounceCastle": (),
    "FoamPit": (("BlueFoam", "PaleFoam", "AmberFoam"),),
    "SlideTower": (("Tower", "Bracing", "ChuteRibs"),),
    "DiveTower": (("Frame", "Footing", "Bracing"),),
    "ElevatorBase": (),
    "ElevatorMast": (),
    "ElevatorHead": (),
    "ElevatorCar": (),
    "PyramidStage": (),
    "Pavilion": (),
    "RevolvingDoor": (),
    "Conveyor": (("Frame", "Bearings", "Gearbox", "Braces"),),
    "ConveyorAccess": (),
    "StampStation": (("Gantry", "Header"),),
    "XrayArch": (("Arch", "Covers"),),
    "Tipper": (),
    "PipeRack": (("Rack", "Sockets", "Runners"),),
    "Pipe": (),
    "SwingCrate": (("Frame", "HingeHardware"), ("Crate", "CrateTrim")),
    "TowerCrane": (("Jib", "SlewHub", "Apex", "Ties", "Counterweight"), ("Hook", "HookSteel")),
    "Train": (("Cab", "Roof"),),
    "ExplosiveBarrelFragments": (),
}
SWATCHES = (
    (37, 39, 46), (47, 51, 57), (61, 66, 74), (77, 83, 92), (93, 98, 106),
    (125, 133, 145), (149, 156, 165), (174, 181, 190), (189, 198, 207), (219, 222, 225),
    (105, 32, 31), (130, 34, 32), (154, 38, 37), (178, 39, 37), (204, 54, 43),
    (213, 68, 42), (230, 116, 37), (238, 160, 35), (237, 180, 35), (246, 201, 58),
    (130, 82, 37), (161, 110, 40), (190, 140, 53), (215, 165, 72),
    (39, 89, 159), (48, 115, 191), (76, 147, 215), (73, 115, 82),
    (114, 89, 65), (153, 118, 84), (184, 160, 132), (222, 209, 185),
)
STRIDE, HEIGHT = 8, 128
LOW, HIGH = .62, 1.22


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


def material():
    existing = bpy.data.images.get(ATLAS)
    if existing:
        return _texture_material(existing)
    width = len(SWATCHES) * STRIDE
    scanlines = bytearray()
    for row in range(HEIGHT):
        shade = HIGH - (HIGH - LOW) * row / (HEIGHT - 1)
        scanlines.append(0)
        for color in SWATCHES:
            scanlines.extend(bytes(min(255, round(channel * shade)) for channel in color) * STRIDE)
    header = struct.pack(">2I5B", width, HEIGHT, 8, 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(scanlines)) + chunk(b"IEND", b"")
    path = Path(__file__).resolve().parents[3] / "assets" / "images" / "Playground" / f"{ATLAS}.png"
    if not path.exists() or path.read_bytes() != png:
        temporary = path.with_name(f".{ATLAS}.{os.getpid()}.tmp")
        temporary.write_bytes(png)
        temporary.replace(path)
    image = bpy.data.images.load(str(path))
    image.name = ATLAS
    image.pack()
    return _texture_material(image)


def surface(objects):
    points, faces = [], []
    for obj in objects:
        offset = len(points)
        points.extend(vertex.co.copy() for vertex in obj.data.vertices)
        faces.extend(tuple(offset + index for index in face.vertices) for face in obj.data.polygons)
    return BVHTree.FromPolygons(points, faces, all_triangles=True)


def bake(obj, entry, shader, tree, min_height, height, reach):
    mesh = obj.data
    layer = mesh.uv_layers.new(name="Albedo")
    mesh.uv_layers.active = layer
    layer.active_render = True
    colors = mesh.color_attributes.active_color
    levels = [0.0] * len(mesh.vertices)
    for vertex in mesh.vertices:
        normal, at = vertex.normal, vertex.co
        axis = Vector((0, 0, 1)) if abs(normal.z) < .86 else Vector((1, 0, 0))
        across = normal.cross(axis).normalized() * .76
        along = normal.cross(across).normalized() * .76
        origin = at + normal * .036
        blocked = 0.0
        for direction in (normal, normal + across, normal - across, normal + along, normal - along):
            _, _, _, distance = tree.ray_cast(origin, direction.normalized(), reach)
            if distance is not None:
                blocked += max(0.0, 1.0 - distance / reach)
        fade = .92 + .18 * (at.z - min_height) / height + .04 * normal.z
        level = min(HIGH, max(LOW, fade - .30 * (blocked / 5)))
        levels[vertex.index] = (level - LOW) / (HIGH - LOW)
    closest = {}
    for face in mesh.polygons:
        color = tuple(round(c * 255) for c in colors.data[face.loop_start].color_srgb[:3]) if colors else tuple(entry["Color"])
        if color not in closest:
            closest[color] = min(range(len(SWATCHES)), key=lambda i: sum((a - b) ** 2 for a, b in zip(color, SWATCHES[i])))
        x = (closest[color] + .5) / len(SWATCHES)
        for index in face.loop_indices:
            y = (.5 + levels[mesh.loops[index].vertex_index] * (HEIGHT - 1)) / HEIGHT
            layer.uv[index].vector = (x, y)
    if colors:
        mesh.color_attributes.remove(colors)
    mesh.materials.clear()
    mesh.materials.append(shader)
    entry["Color"] = [255, 255, 255]
    entry["Texture"] = ATLAS


def combine(part_names, by_name, data):
    lead, *rest = part_names
    if lead not in by_name:
        return
    members = [key for key in rest if key in by_name]
    if not members:
        return
    entries = data["Parts"]
    first = entries[lead]
    assert all(entries[key]["Collide"] != "Mesh" and entries[key].get("Texture") == ATLAS for key in members)
    names = [lead, *members]
    for field in ("Motion", "Axis", "Pivot", "Range"):
        assert all(entries[key].get(field) == first.get(field) for key in members), f"{lead} has mismatched {field}"
    low = [min(entries[key]["Center"][axis] - entries[key]["Size"][axis] / 2 for key in names) for axis in range(3)]
    high = [max(entries[key]["Center"][axis] + entries[key]["Size"][axis] / 2 for key in names) for axis in range(3)]
    for obj in bpy.context.selected_objects:
        obj.select_set(False)
    bpy.context.view_layer.objects.active = by_name[lead]
    for key in names:
        by_name[key].select_set(True)
    bpy.ops.object.join()
    first["Center"] = [round((a + b) / 2, 4) for a, b in zip(low, high)]
    first["Size"] = [round(b - a, 4) for a, b in zip(low, high)]
    first["Triangles"] = sum(entries[key]["Triangles"] for key in names)
    first["Shadow"] = any(entries[key]["Shadow"] for key in names)
    if any(entries[key]["Collide"] == "Boxes" for key in names):
        first["Collide"] = "Boxes"
    for box in data["Boxes"]:
        if box["Owner"] in members:
            box["Owner"] = lead
    for key in members:
        del entries[key]
        del by_name[key]


def finish(name, objects, data):
    if name not in GROUPS:
        return objects
    by_name = {obj.name.removeprefix(name + "_"): obj for obj in objects}
    shader = material()
    classes = {}
    for key, obj in by_name.items():
        entry = data["Parts"][key]
        if entry.get("Texture") or entry["Material"] in ("Neon", "Glass"):
            continue
        motion = entry.get("Motion")
        independent = entry["Collide"] == "Mesh" or (name == "GyroCage" and motion)
        group = key if independent else motion or "Fixed"
        classes.setdefault(group, []).append((obj, entry))
    for members in classes.values():
        tree = surface([obj for obj, _ in members])
        bottom = min(entry["Center"][1] - entry["Size"][1] / 2 for _, entry in members)
        top = max(entry["Center"][1] + entry["Size"][1] / 2 for _, entry in members)
        height = max(.1, top - bottom)
        reach = min(2.6, max(.45, height * .14))
        for obj, entry in members:
            bake(obj, entry, shader, tree, bottom, height, reach)
    for group in GROUPS[name]:
        combine(group, by_name, data)
    return list(by_name.values())
