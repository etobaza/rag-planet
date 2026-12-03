import math
import random

import bmesh
from mathutils import Matrix, Vector

GAP = 0.002


class Chunk:
    def __init__(self, section, kind, shape, test=None):
        self.section = section
        self.kind = kind
        self.shape = shrink(shape)
        points = [v.co for v in self.shape.verts]
        self.low = Vector([min(p[i] for p in points) for i in range(3)])
        self.high = Vector([max(p[i] for p in points) for i in range(3)])
        size = self.high - self.low
        self.volume = size.x * size.y * size.z
        self.test = test

    def contains(self, point):
        if not all(self.low[i] - 5e-4 <= point[i] <= self.high[i] + 5e-4 for i in range(3)):
            return False
        return self.test is None or self.test(point)


def shrink(bm, gap=GAP):
    points = [v.co for v in bm.verts]
    low = [min(p[i] for p in points) for i in range(3)]
    high = [max(p[i] for p in points) for i in range(3)]
    centre = Vector([(low[i] + high[i]) / 2 for i in range(3)])
    scale = [max(high[i] - low[i] - gap, 1e-4) / max(high[i] - low[i], 1e-4) for i in range(3)]
    bm.transform(Matrix.Translation(centre) @ Matrix.Diagonal((*scale, 1.0)) @ Matrix.Translation(-centre))
    return bm


def tint(base, spread, seed):
    rng = random.Random(seed)
    shift = (rng.random() - 0.5) * spread
    warm = (rng.random() - 0.5) * spread * 0.35
    return tuple(max(0, min(255, channel + shift + warm * (1 - index))) for index, channel in enumerate(base))


def painter(chunks, colours):
    def paint(point, centre, normal):
        best, volume = colours[0], math.inf
        for chunk, colour in zip(chunks, colours):
            if chunk.volume < volume and chunk.contains(centre):
                best, volume = colour, chunk.volume
        return best

    return paint


def assemble(m, chunks, sections):
    by_section = {}
    for chunk in chunks:
        by_section.setdefault(chunk.section, []).append(chunk)
    for name, members in by_section.items():
        spec = dict(sections[name])
        key = spec.pop("key")
        spread = spec.pop("spread", 0)
        if spread:
            base = spec.pop("color")
            colours = [tint(base, spread, f"{name}{index}") for index in range(len(members))]
            spec["paint"] = painter(members, colours)
        part = m.part(name, key, union=False, **spec)
        part.add([chunk.shape for chunk in members])
    m.meta["Breakable"] = True


def fragments(m, chunks, sections):
    counts = {}
    by_section = {}
    for chunk in chunks:
        by_section.setdefault(chunk.section, []).append(chunk)
    for name, members in by_section.items():
        spec = dict(sections[name])
        key = spec.pop("key")
        spread = spec.pop("spread", 0)
        base = spec.pop("color", None) if spread else None
        for index, chunk in enumerate(members):
            options = dict(spec)
            if spread:
                options["color"] = tuple(round(channel) for channel in tint(base, spread, f"{name}{index}"))
            counts[(name, chunk.kind)] = counts.get((name, chunk.kind), 0) + 1
            options.pop("collide", None)
            m.part(f"{name}_{chunk.kind}{counts[(name, chunk.kind)]}", key, collide="Mesh", **options).add(chunk.shape)


def slab(points, low, high, axis):
    bm = bmesh.new()
    bottom = [bm.verts.new((p[0], p[1], low)) for p in points]
    top = [bm.verts.new((p[0], p[1], high)) for p in points]
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(len(points)):
        j = (i + 1) % len(points)
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    frames = {
        "Y": Matrix(((1, 0, 0), (0, 0, 1), (0, 1, 0))),
        "Z": Matrix.Identity(3),
        "X": Matrix(((0, 0, 1), (0, 1, 0), (1, 0, 0))),
    }
    bm.transform(frames[axis].to_4x4())
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def frame_ring(centre, outer, inner, depth, axis="Z"):
    bm = bmesh.new()
    cx, cy, cz = 0.0, 0.0, 0.0
    loops = []
    for z in (cz - depth / 2, cz + depth / 2):
        for width, height in (outer, inner):
            loops.append([bm.verts.new((cx + sx * width / 2, cy + sy * height / 2, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    back_outer, back_inner, front_outer, front_inner = loops
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((front_outer[i], front_outer[j], front_inner[j], front_inner[i]))
        bm.faces.new((back_inner[i], back_inner[j], back_outer[j], back_outer[i]))
        bm.faces.new((back_outer[i], back_outer[j], front_outer[j], front_outer[i]))
        bm.faces.new((front_inner[i], front_inner[j], back_inner[j], back_inner[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    turn = Matrix.Rotation(math.pi / 2, 4, "Y") if axis == "X" else Matrix.Identity(4)
    bm.transform(Matrix.Translation(Vector(centre)) @ turn)
    return bm


def sector(radius_out, radius_in, start, sweep, bottom, top, segments=3):
    bm = bmesh.new()
    rings = []
    for y in (bottom, top):
        outer = []
        inner = []
        for k in range(segments + 1):
            angle = start + sweep * k / segments
            outer.append(bm.verts.new((math.sin(angle) * radius_out, y, math.cos(angle) * radius_out)))
            inner.append(bm.verts.new((math.sin(angle) * radius_in, y, math.cos(angle) * radius_in)))
        rings.append(outer + list(reversed(inner)))
    low, high = rings
    count = len(low)
    bm.faces.new(low)
    bm.faces.new(list(reversed(high)))
    for i in range(count):
        j = (i + 1) % count
        bm.faces.new((low[i], high[i], high[j], low[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def clip(polygon, point, normal):
    result = []
    for index, current in enumerate(polygon):
        following = polygon[(index + 1) % len(polygon)]
        a = (current[0] - point[0]) * normal[0] + (current[1] - point[1]) * normal[1]
        b = (following[0] - point[0]) * normal[0] + (following[1] - point[1]) * normal[1]
        if a <= 0:
            result.append(current)
        if (a < 0) != (b < 0) and abs(a - b) > 1e-9:
            t = a / (a - b)
            result.append((current[0] + (following[0] - current[0]) * t, current[1] + (following[1] - current[1]) * t))
    return result


def voronoi(x0, y0, x1, y1, columns, rows, seed, jitter=0.32):
    rng = random.Random(seed)
    width, height = (x1 - x0) / columns, (y1 - y0) / rows
    sites = []
    for row in range(rows):
        for column in range(columns):
            sites.append((x0 + (column + 0.5 + (rng.random() - 0.5) * 2 * jitter) * width, y0 + (row + 0.5 + (rng.random() - 0.5) * 2 * jitter) * height))
    cells = []
    for site in sites:
        polygon = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        for other in sites:
            if other is site:
                continue
            middle = ((site[0] + other[0]) / 2, (site[1] + other[1]) / 2)
            polygon = clip(polygon, middle, (other[0] - site[0], other[1] - site[1]))
        cleaned = []
        for vertex in polygon:
            if not cleaned or math.dist(cleaned[-1], vertex) > 1e-3:
                cleaned.append(vertex)
        if len(cleaned) > 2 and math.dist(cleaned[0], cleaned[-1]) <= 1e-3:
            cleaned.pop()
        cells.append(cleaned)
    return cells
