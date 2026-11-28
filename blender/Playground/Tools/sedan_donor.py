import math
import os
import struct
import zlib
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

from propkit import TO_BLENDER

ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / "blender" / "Vehicles" / "Source" / "Vehicles.blend"
IMAGES = ROOT / "assets" / "images" / "Playground"
MESHES = (
    "Body", "BumperF", "BumperR", "DoorL", "DoorLFrame", "DoorLGlass", "DoorR", "DoorRFrame", "DoorRGlass",
    "DoorRearL", "DoorRearLFrame", "DoorRearLGlass", "DoorRearR", "DoorRearRFrame", "DoorRearRGlass",
    "Glass", "Glow", "Hood", "Roof", "Steering", "Trim", "Wheel",
)
TRACK, AXLE, BASE, TYRE = 3.9, 1.53, 5.8, 1.53
SIZE, COLUMN = 1024, 16
SWATCH = (.004, .052)
REGIONS = {
    "Left": ((0, 1, .78, 1), (2, -10.24, 10.24), (1, .2, 6.8)),
    "Right": ((0, 1, .56, .78), (2, -10.24, 10.24), (1, .2, 6.8)),
    "Top": ((0, 1, .2, .56), (2, -10.24, 10.24), (0, -5.12, 5.12)),
    "Front": ((0, .5, .06, .2), (0, -5.12, 5.12), (1, .2, 6.8)),
    "Rear": ((.5, 1, .06, .2), (0, -5.12, 5.12), (1, .2, 6.8)),
}
SEAT = Vector((-2.08, 1.75, -.6))

_cache = {}


def _load():
    names = [f"Car_{name}" for name in MESHES]
    with bpy.data.libraries.load(str(SOURCE), link=False) as (source, target):
        missing = sorted(set(names) - set(source.objects))
        if missing:
            raise ValueError(f"{SOURCE.name} lacks {missing}")
        target.objects = names
    for obj in target.objects:
        mesh = obj.data
        bm = bmesh.new()
        bm.from_mesh(mesh)
        for layer in list(bm.loops.layers.color.values()):
            bm.loops.layers.color.remove(layer)
        values = np.empty(len(mesh.loops) * 4, dtype=np.float32)
        mesh.color_attributes["Col"].data.foreach_get("color_srgb", values)
        values = values.reshape(-1, 4)
        layer = bm.loops.layers.float_color.new("Source")
        for face, polygon in zip(bm.faces, mesh.polygons):
            for loop, index in zip(face.loops, polygon.loop_indices):
                loop[layer] = values[index]
        bm.transform(TO_BLENDER @ obj.matrix_basis)
        _cache[obj.name.removeprefix("Car_")] = bm
        materials = [material for material in mesh.materials if material]
        bpy.data.objects.remove(obj)
        bpy.data.meshes.remove(mesh)
        for material in materials:
            if not material.users:
                bpy.data.materials.remove(material)


def donor():
    if not _cache:
        _load()
    return {name: bm.copy() for name, bm in _cache.items()}


def islands(bm):
    bm.faces.index_update()
    bm.faces.ensure_lookup_table()
    seen, groups = set(), []
    for face in bm.faces:
        if face.index in seen:
            continue
        group, stack = [], [face]
        seen.add(face.index)
        while stack:
            current = stack.pop()
            group.append(current.index)
            for edge in current.edges:
                for other in edge.link_faces:
                    if other.index not in seen:
                        seen.add(other.index)
                        stack.append(other)
        groups.append(group)
    return groups


def subset(bm, indices):
    keep = set(indices)
    copy = bm.copy()
    copy.faces.index_update()
    bmesh.ops.delete(copy, geom=[face for face in copy.faces if face.index not in keep], context="FACES")
    return copy


def describe(bm, indices):
    layer = bm.loops.layers.float_color["Source"]
    bm.faces.ensure_lookup_table()
    faces = [bm.faces[index] for index in indices]
    points = np.array([vert.co[:] for face in faces for vert in face.verts])
    colors = np.array([loop[layer][:3] for face in faces for loop in face.loops]) * 255
    return points.min(0), points.max(0), colors.mean(0)


def plain(bm):
    for layer in list(bm.loops.layers.float_color.values()):
        bm.loops.layers.float_color.remove(layer)
    return bm


def pose(bm, matrix):
    bm.transform(matrix)
    return bm


def about(pivot, rotation):
    pivot = Vector(pivot)
    return Matrix.Translation(pivot) @ rotation.to_4x4() @ Matrix.Translation(-pivot)


def wheels(template):
    placed = {}
    for name, sx, sz in (("WheelFL", -1, -1), ("WheelFR", 1, -1), ("WheelRL", -1, 1), ("WheelRR", 1, 1)):
        bm = template.copy()
        if sx > 0:
            bm.transform(Matrix.Diagonal((-1, 1, 1, 1)))
            bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
        if sz > 0:
            bm.transform(Matrix.Translation((0, 0, 2 * BASE)))
        placed[name] = (bm, (sx * TRACK, AXLE, sz * BASE))
    return placed


def dent(bm, center, radius, depth, direction, cuts=2):
    center, direction = Vector(center), Vector(direction).normalized()
    near = [edge for edge in bm.edges if any((vert.co - center).length < radius * 1.2 for vert in edge.verts)]
    bmesh.ops.subdivide_edges(bm, edges=near, cuts=cuts, use_grid_fill=True)
    for vert in bm.verts:
        distance = (vert.co - center).length
        if distance < radius:
            vert.co += direction * depth * (1 - (distance / radius) ** 2) ** 2
    return bm


def deflate(bm, center, drop, bulge=.16, bead=1.0):
    bottom = TYRE - drop
    for vert in bm.verts:
        depth = center[1] - vert.co.y
        if depth <= bead:
            continue
        share = min(1.0, (depth - bead) / (TYRE - bead))
        vert.co.y = center[1] - (bead + (depth - bead) * (bottom - bead) / (TYRE - bead))
        side = vert.co.x - center[0]
        if abs(side) > 1e-4:
            vert.co.x += math.copysign(bulge * share ** 1.5, side)
    return bm


def neutral(color):
    return max(color) - min(color) <= 3 and min(color) >= 150


def _chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


class Atlas:
    def __init__(self, name, paint, tint):
        self.name = name
        self.paint = paint
        self.tint = tint
        self.columns = []

    def _column(self, key):
        for index, existing in enumerate(self.columns):
            if existing == key or (key != "Paint" and existing != "Paint" and max(abs(a - b) for a, b in zip(existing, key)) < .03):
                return index
        if len(self.columns) >= SIZE // COLUMN:
            raise ValueError(f"{self.name} has too many swatches")
        self.columns.append(key)
        return len(self.columns) - 1

    @staticmethod
    def _region(face, color):
        if not neutral(color):
            return None
        n, c = face.normal, face.calc_center_median()
        if abs(n.x) >= max(abs(n.y), abs(n.z)):
            if n.x * c.x > 0 and abs(c.x) > 2.5:
                return "Left" if c.x < 0 else "Right"
        elif n.y >= max(abs(n.x), abs(n.z)):
            if c.y > 2.5:
                return "Top"
        elif n.z * c.z > 0 and abs(c.z) > 6:
            return "Front" if c.z < 0 else "Rear"
        return None

    def map(self, bm, project=True):
        bm.normal_update()
        source = bm.loops.layers.float_color["Source"]
        uv = bm.loops.layers.uv.new("UVMap")
        for face in bm.faces:
            colors = [Vector(loop[source][:3]) * 255 for loop in face.loops]
            mean = sum(colors, Vector()) / len(colors)
            region = self._region(face, mean) if project else None
            if region:
                (u0, u1, v0, v1), (a, a0, a1), (b, b0, b1) = REGIONS[region]
                for loop in face.loops:
                    co = loop.vert.co
                    loop[uv].uv = (u0 + (u1 - u0) * (co[a] - a0) / (a1 - a0), v0 + (v1 - v0) * (co[b] - b0) / (b1 - b0))
                continue
            key = "Paint" if neutral(mean) else tuple(round(channel / max(max(mean), 1.0), 3) for channel in mean)
            u = (self._column(key) + .5) * COLUMN / SIZE
            for loop, color in zip(face.loops, colors):
                loop[uv].uv = (u, SWATCH[0] + (SWATCH[1] - SWATCH[0]) * max(color) / 255)
        bm.loops.layers.float_color.remove(source)
        return bm

    def image(self):
        existing = bpy.data.images.get(self.name)
        if existing:
            return existing
        steps = (np.arange(SIZE) + .5) / SIZE
        rgb = np.empty((SIZE, SIZE, 3))
        rgb[:] = self.tint("Paint", np.array([.93]))[0]
        for name, ((u0, u1, v0, v1), (_, a0, a1), (_, b0, b1)) in REGIONS.items():
            cols = (steps >= u0) & (steps < u1)
            rows = (steps >= v0) & (steps < v1)
            a = a0 + (a1 - a0) * (steps[cols] - u0) / (u1 - u0)
            b = b0 + (b1 - b0) * (steps[rows] - v0) / (v1 - v0)
            grid_a, grid_b = np.meshgrid(a, b)
            rgb[np.ix_(rows, cols)] = self.paint(name, grid_a, grid_b)
        rows = steps < .056
        brightness = np.clip((steps[rows] - SWATCH[0]) / (SWATCH[1] - SWATCH[0]), 0, 1)
        for index, key in enumerate(self.columns):
            rgb[rows, index * COLUMN:(index + 1) * COLUMN] = self.tint(key, brightness)[:, None, :]
        pixels = np.clip(np.round(rgb), 0, 255).astype(np.uint8)[::-1]
        raw = b"".join(b"\x00" + row.tobytes() for row in pixels)
        header = struct.pack(">2I5B", SIZE, SIZE, 8, 2, 0, 0, 0)
        png = b"\x89PNG\r\n\x1a\n" + _chunk(b"IHDR", header) + _chunk(b"IDAT", zlib.compress(raw, 6)) + _chunk(b"IEND", b"")
        path = IMAGES / f"{self.name}.png"
        if not path.exists() or path.read_bytes() != png:
            path.parent.mkdir(parents=True, exist_ok=True)
            temporary = path.with_name(f".{self.name}.{os.getpid()}.tmp")
            temporary.write_bytes(png)
            temporary.replace(path)
        image = bpy.data.images.load(str(path))
        image.name = self.name
        image.pack()
        return image


def value_noise(a, b, cell, seed):
    table = np.random.default_rng(seed).random((256, 256))
    x, y = a / cell + 64.0, b / cell + 64.0
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - i, y - j
    sx, sy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    i0, j0, i1, j1 = i % 256, j % 256, (i + 1) % 256, (j + 1) % 256
    top = table[i0, j0] * (1 - sx) + table[i1, j0] * sx
    bottom = table[i0, j1] * (1 - sx) + table[i1, j1] * sx
    return top * (1 - sy) + bottom * sy


def fbm(a, b, cell, seed, octaves=4):
    total, weight, norm = 0.0, 1.0, 0.0
    for octave in range(octaves):
        total = total + value_noise(a, b, cell / 2 ** octave, seed + octave) * weight
        norm += weight
        weight *= .5
    return total / norm


def target_mask(a, b, targets, sharp=30.0):
    ink = np.zeros(a.shape)
    for ca, cb, radius in targets:
        da, db = a - ca, b - cb
        distance = np.hypot(da, db)
        inside = np.clip(.5 + (radius - distance) * sharp, 0, 1)
        ring = np.clip(.5 + (radius * .11 - np.abs(distance - radius * .93)) * sharp, 0, 1)
        quarter = (1 + np.tanh(da * sharp) * np.tanh(db * sharp)) / 2
        ink = np.maximum(ink, np.maximum(ring, inside * quarter))
    return ink


DOORS = ("DoorL", "DoorLFrame", "DoorR", "DoorRFrame", "DoorRearL", "DoorRearLFrame", "DoorRearR", "DoorRearRFrame")
SIDE_GLASS = ("DoorLGlass", "DoorRGlass", "DoorRearLGlass", "DoorRearRGlass")
CRASH_YELLOW = (240, 186, 34)
INK = (28, 28, 30)
DOOR_TARGETS = ((-1.5, 2.95, .8), (2.3, 2.95, .8))
TOP_TARGETS = ((-6.5, 0.0, 1.35), (.95, 0.0, 1.5))
FADED = (106, 142, 148)
DROP = .36


def shut_lines(mesh):
    for name in ("DoorRearL", "DoorRearR"):
        for vert in mesh[name].verts:
            if vert.co.z > 3.99:
                vert.co.z = 3.94
    return mesh


def split_trim(trim):
    tail, seats, mirrors, under, seals, rest = [], [], [], [], [], []
    for group in islands(trim):
        low, high, color = describe(trim, group)
        centre = (low + high) / 2
        if color[0] > 140 and color[1] < 90:
            tail += group
        elif color[0] > 70 and color[0] - color[2] > 12 and high[1] > 4 and -1.6 < centre[2] < 1:
            seats += group
        elif low[1] > 3.7 and abs(centre[0]) > 4.1:
            mirrors.append((centre[0], group))
        elif high[1] < 1.45 and centre[2] < -9.3:
            under += group
        elif 3.7 < low[2] and high[2] < 4.3 and 3.7 < abs(centre[0]) < 4.2:
            seals += group
        else:
            rest += group
    return tail, seats, mirrors, under, seals, rest


def refine(pieces, long=.24, thin=.0042):
    points = np.array([vert.co[:] for bm in pieces for vert in bm.verts])
    size = float(np.linalg.norm(points.max(0) - points.min(0)))
    for bm in pieces:
        bm.faces.ensure_lookup_table()
        edges = set()
        for face in bm.faces:
            corners = [vert.co for vert in face.verts]
            if len(corners) != 3:
                continue
            edge = max(face.edges, key=lambda item: item.calc_length())
            length = edge.calc_length()
            area = face.calc_area()
            if length > size * long and 2 * area / length < size * thin:
                edges.add(edge)
        if edges:
            made = bmesh.ops.subdivide_edges(bm, edges=list(edges), cuts=1, use_single_edge=True)
            touched = {face for element in made["geom_inner"] if isinstance(element, bmesh.types.BMVert) for face in element.link_faces}
            bmesh.ops.triangulate(bm, faces=list(touched))
    return pieces


def bounds(bm):
    points = np.array([vert.co[:] for vert in bm.verts])
    return Vector(points.min(0)), Vector(points.max(0))


def split_glass(glass):
    front, back = sorted(islands(glass), key=lambda group: describe(glass, group)[0][2])
    return plain(subset(glass, front)), plain(subset(glass, back))


def crash_paint(region, a, b):
    if region in ("Left", "Right"):
        shade, targets = np.clip(.86 + .045 * b, .86, 1.03), DOOR_TARGETS
    elif region == "Top":
        shade, targets = np.full(a.shape, 1.02), TOP_TARGETS
    else:
        shade, targets = np.clip(.9 + .03 * b, .9, 1.0), ()
    ink = target_mask(a, b, targets)[..., None]
    return shade[..., None] * np.array(CRASH_YELLOW) * (1 - ink) + np.array(INK) * ink


def crash_tint(key, brightness):
    if key == "Paint":
        return np.outer(brightness / .93, CRASH_YELLOW) * .96
    return np.outer(brightness, key) * 255


def build_crash_car(m):
    mesh = shut_lines(donor())
    atlas = Atlas("CrashCarAlbedo", crash_paint, crash_tint)
    trim = mesh["Trim"]
    tail, seats, mirrors, under, seals, rest = split_trim(trim)
    body = [atlas.map(mesh["Body"]), atlas.map(subset(trim, seals))]
    roof = atlas.map(mesh["Roof"])
    hood = atlas.map(mesh["Hood"])
    doors = [atlas.map(mesh[name]) for name in DOORS]
    fixtures = [atlas.map(mesh["BumperF"]), atlas.map(mesh["BumperR"])]
    fixtures.append(atlas.map(subset(trim, rest + under + [face for _, group in mirrors for face in group])))
    cushions = atlas.map(subset(trim, seats))
    steering = atlas.map(mesh["Steering"])
    placed = wheels(atlas.map(mesh["Wheel"]))
    windscreen, rear = split_glass(mesh["Glass"])
    image = atlas.image()

    m.part("Body", "Yellow", texture=image, union=False).add(body)
    m.part("Roof", "Yellow", texture=image, collide="None", union=False).add(roof)
    m.part("Hood", "Yellow", texture=image, collide="None", union=False, qa_allow="gap").add(hood)
    m.part("Sills", "Yellow", texture=image, collide="None", union=False, qa_allow="gap,islands").add(doors)
    m.part("Trim", "SteelDark", material="SmoothPlastic", texture=image, collide="None", shadow=False, union=False,
           qa_allow="islands").add(fixtures)
    m.part("Seats", "Fabric", texture=image, collide="None", shadow=False, union=False).add(cushions)
    m.part("Fittings", "SteelDark", material="SmoothPlastic", texture=image, collide="None", shadow=False,
           union=False).add(steering)
    glazing = dict(color=(205, 222, 230), collide="None", transparency=.49, shadow=False, union=False)
    m.part("Glass", "Glass", **glazing).add(rear, [plain(mesh[name]) for name in SIDE_GLASS])
    m.part("FrontGlass", "Glass", **glazing).add(windscreen)
    m.part("Lamps", "Neon", material="Neon", color=(255, 246, 220), collide="None", shadow=False,
           union=False).add(plain(mesh["Glow"]))
    m.part("Tail", "Neon", material="Neon", color=(220, 30, 30), collide="None", shadow=False,
           union=False).add(plain(subset(trim, tail)))
    for name, (bm, centre) in placed.items():
        m.part(name, "Rubber", material="SmoothPlastic", texture=image, collide="None", motion="Spin",
               axis=(1, 0, 0), pivot=centre, shadow=False, union=False,
               qa_allow="gap" if centre[2] > 0 else None).add(bm)

    m.collide("Body", (0, 1.15, 0), (8.4, .5, 19.0))
    m.collide("Body", (0, 2.5, -6.6), (8.6, 3.2, 6.4))
    m.collide("Body", (0, 2.55, 6.95), (8.6, 3.2, 5.7))
    for sx in (-1, 1):
        m.collide("Body", (sx * 4.15, 2.5, .35), (.5, 3.0, 7.5))
    m.collide("Body", (0, 6.27, .95), (7.4, .32, 5.1))
    m.marker("Seat", (SEAT.x, SEAT.y + .06, SEAT.z))
    m.marker("Board", (-7.45, 1.35, SEAT.z), look=(1, 0, 0))
    m.marker("Windscreen", (SEAT.x, 5.1, -2.32), look=(0, .28, -.96))
    m.marker("Front", (0, 1.9, -9.9))


def old_paint(region, a, b):
    seed = {"Left": 11, "Right": 23, "Top": 37, "Front": 53, "Rear": 61}[region]
    if region in ("Left", "Right"):
        arch = np.clip((2.7 - np.minimum(np.hypot(a + BASE, b - AXLE), np.hypot(a - BASE, b - AXLE))) / 1.1, 0, 1)
        amount, fade = .2 + .42 * np.clip((2.3 - b) / 1.3, 0, 1) + .5 * arch, .12
    elif region == "Top":
        amount, fade = .24 + .25 * np.clip((np.abs(b) - 3.2) / 1.2, 0, 1), .42
    else:
        amount, fade = .36 + .3 * np.clip((2.2 - b) / 1.3, 0, 1), .16
    sun = fbm(a, b, 3.0, seed + 9)
    paint = np.array(FADED) + (np.array((188, 188, 174)) - FADED) * (fade * (.45 + sun))[..., None]
    if region in ("Left", "Right"):
        streak = np.clip((value_noise(a * 3.0, b * .3, 1.0, seed + 13) - .52) * 3, 0, 1) * np.clip((3.9 - b) / 2.0, 0, 1)
        paint = paint * (1 - .38 * streak[..., None]) + np.array((74, 62, 48)) * .38 * streak[..., None]
        spot = (-7.3, 2.5, .85) if region == "Left" else (6.9, 2.6, .9)
        reach = spot[2] * (.8 + .4 * fbm(a, b, .5, seed + 17))
        primer = np.clip(.5 + (reach - np.hypot(a - spot[0], b - spot[1])) * 25, 0, 1)[..., None]
        paint = paint * (1 - primer) + np.array((134, 130, 121)) * primer
    rust = np.clip((fbm(a, b, 1.6, seed) - (.92 - amount)) * 6, 0, 1)[..., None]
    tone = fbm(a, b, .7, seed + 5)[..., None]
    pits = .8 + .35 * fbm(a, b, .18, seed + 3)[..., None]
    rusty = (np.array((92, 52, 34)) + (np.array((156, 90, 48)) - (92, 52, 34)) * tone) * pits
    return paint * (1 - rust) + rusty * rust


def old_tint(key, brightness):
    if key == "Paint":
        return np.outer(brightness / .93, (98, 108, 98))
    rgb = np.outer(brightness, key) * 255
    rgb = rgb * .55 + rgb.mean(1, keepdims=True) * .45
    rgb = rgb * .8 + np.outer(.55 + .45 * brightness, (104, 90, 74)) * .2
    worn = (np.clip((brightness - .45) / .2, 0, 1) * .4)[:, None]
    return rgb * (1 - worn) + np.array((128, 84, 54)) * worn


def star(centre, across, along, normal, radius, depth):
    jitter = ((0, 1.0), (.38, .76), (.7, 1.12), (1.08, .7), (1.45, .92), (1.9, .78), (2.3, 1.06), (2.75, .72),
              (3.15, .9), (3.6, .7), (4.0, 1.0), (4.45, .76), (4.85, .96), (5.3, .72), (5.75, .88))
    bm = bmesh.new()
    rings = []
    for offset in (-depth, depth):
        ring = []
        for angle, scale in jitter:
            r = radius * scale
            ring.append(bm.verts.new(centre + across * (r * math.cos(angle)) + along * (r * math.sin(angle)) + normal * offset))
        rings.append(ring)
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[1])))
    count = len(jitter)
    for i in range(count):
        j = (i + 1) % count
        bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def build_old_car(m):
    mesh = shut_lines(donor())
    atlas = Atlas("OldCarAlbedo", old_paint, old_tint)
    trim = mesh["Trim"]
    tail, seats, mirrors, _, seals, rest = split_trim(trim)
    kept = [face for x, group in mirrors if x > 0 for face in group]
    body = [atlas.map(mesh["Body"]), atlas.map(subset(trim, seals))]
    lamps = [atlas.map(mesh["Glow"])]
    chassis = [atlas.map(mesh["Roof"]), atlas.map(mesh["Steering"])]
    chassis.append(atlas.map(subset(trim, rest + tail + seats + kept)))
    pieces = {
        "Hood": [atlas.map(mesh["Hood"])],
        "DoorL": refine([atlas.map(mesh["DoorL"]), atlas.map(mesh["DoorLFrame"])]),
        "DoorR": refine([atlas.map(mesh["DoorR"]), atlas.map(mesh["DoorRFrame"])]),
        "DoorRearR": refine([atlas.map(mesh["DoorRearR"]), atlas.map(mesh["DoorRearRFrame"])]),
        "BumperF": [atlas.map(mesh["BumperF"])],
        "BumperR": [atlas.map(mesh["BumperR"])],
    }
    placed = wheels(atlas.map(mesh["Wheel"]))
    windscreen, rear = split_glass(mesh["Glass"])
    low, high = bounds(windscreen)
    along = Vector((0, high.y - low.y, high.z - low.z)).normalized()
    normal = along.cross(Vector((1, 0, 0)))
    cutter = star((low + high) / 2 + Vector((1.45, 0, 0)) + along * .1, Vector((1, 0, 0)), along, normal, .95, .45)

    dent(body[0], (-4.45, 2.9, -8.7), .7, .18, (1, 0, 0))
    dent(chassis[0], (.9, 6.45, 1.1), 1.5, .17, (0, -1, 0))
    dent(pieces["Hood"][0], (-1.1, 4.15, -6.9), 1.3, .18, (0, -1, 0))
    dent(pieces["DoorR"][0], (4.55, 3.0, -1.0), .8, .18, (-1, 0, 0))
    for name in ("WheelFL", "WheelRL"):
        deflate(*placed[name], DROP)
    extra = {
        "Hood": about((0, 3.77, -3.51), Matrix.Rotation(math.radians(6), 3, "X")),
        "BumperF": about((4.4, 1.87, -9.57), Matrix.Rotation(math.radians(3.4), 3, "Z")
                         @ Matrix.Rotation(math.radians(-2.5), 3, "Y")),
    }
    for name, matrix in extra.items():
        for bm in pieces[name]:
            pose(bm, matrix)
    roll = about((TRACK, 0, 0), Matrix.Rotation(math.atan2(DROP, 2 * TRACK), 3, "Z"))
    opaque = body + chassis + lamps + [bm for group in pieces.values() for bm in group] + [bm for bm, _ in placed.values()]
    for bm in opaque + [windscreen, rear, cutter]:
        pose(bm, roll)
    lift = Matrix.Translation((0, -min(vert.co.y for bm in opaque for vert in bm.verts), 0))
    for bm in opaque + [windscreen, rear, cutter]:
        pose(bm, lift)
    final = lift @ roll
    image = atlas.image()

    rust = dict(material="CorrodedMetal", texture=image, union=False)
    m.part("Body", "Rust", **rust).add(body)
    m.part("Chassis", "Rust", qa_allow="islands", **rust).add(chassis)
    m.part("Lamps", "White", texture=image, union=False).add(lamps)
    for name, group in pieces.items():
        m.part(name, "Rust", qa_allow="gap" if name.startswith(("Door", "Hood")) else None, **rust).add(group)
    for name, (bm, centre) in placed.items():
        m.part(name, "Rubber", texture=image, union=False, qa_allow="gap" if centre[2] > 0 else None).add(bm)
    m.part("Glass", "Glass", color=(132, 150, 142), transparency=.4, union=False).add(windscreen, rear).cut(cutter)

    def collide(owner, centre, size, rotation=None, local=None):
        world = final @ (local or Matrix.Identity(4))
        m.collide(owner, tuple(world @ Vector(centre)), size, rot=world.to_3x3() @ (rotation or Matrix.Identity(3)))

    collide("Body", (0, 2.4, 0), (8.6, 3.0, 19.4))
    collide("Body", (0, 5.1, .8), (7.6, 2.6, 8.4))
    collide("Chassis", (0, 1.15, 0), (8.0, .5, 18.6))
    collide("Lamps", (0, 2.7, -9.66), (7.3, .67, .44))
    collide("Hood", (0, 3.9, -6.5), (6.6, .5, 6.0), local=extra["Hood"])
    for name, x, z, length in (("DoorL", -4.2, -1.45, 4.2), ("DoorR", 4.2, -1.45, 4.2), ("DoorRearR", 4.2, 2.36, 3.3)):
        collide(name, (x, 3.4, z), (.6, 4.8, length))
    collide("BumperF", (0, 1.87, -9.57), (8.8, .62, .6), local=extra["BumperF"])
    collide("BumperR", (0, 1.87, 9.57), (8.8, .62, .6))
    for name, (_, centre) in placed.items():
        collide(name, centre, (1.0, 3.0, 3.0))
    collide("Glass", (0, 5.12, -2.31), (7.0, 2.3, .25), Matrix.Rotation(math.radians(38.5), 3, "X"))
    collide("Glass", (0, 5.11, 4.12), (7.0, 2.2, .25), Matrix.Rotation(math.radians(-34.8), 3, "X"))
    m.meta["Breakable"] = True
