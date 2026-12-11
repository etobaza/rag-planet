import contextlib
import io
import json
import math
import re
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree

TOOLS = Path(__file__).resolve().parent
ASSET = TOOLS.parent
ROOT = TOOLS.parents[2]
sys.dont_write_bytecode = True
for folder in (ROOT / "tools" / "blender", ROOT / "blender" / "Vehicles" / "Tools"):
    if str(folder) not in sys.path:
        sys.path.append(str(folder))

import propkit  # noqa: E402
import vehiclekit  # noqa: E402
from propkit import TO_BLENDER  # noqa: E402

WHITE = (255, 255, 255)
ROLES = ("Body", "Trim", "Glass", "LightRed", "LightBlue", "Wheel", "Rotor", "TailRotor", "Spot", "Frame", "Window", "Mesh", "Panel", "Fitting", "Lamp", "Tail", "Steering")
PAINTED = ("Body", "Mesh", "Panel")
MOUNTS = ("Head", "UpperTorso", "LeftLowerArm", "RightHand", "None")
REFERENCE = ASSET / "References"
HEAD_AXIS = (0, 0, 0.006)
HEAD_PROFILE = [(0, 0.605), (0.255, 0.602), (0.346, 0.598), (0.438, 0.571), (0.515, 0.516), (0.567, 0.432), (0.594, 0.345), (0.608, 0.25)]
HEAD_PROFILE += [(r, -y) for r, y in reversed(HEAD_PROFILE)]
HEAD_COARSE = [(0, 0.605), (0.346, 0.598), (0.515, 0.516), (0.594, 0.345), (0.608, 0.25)]
HEAD_COARSE += [(r, -y) for r, y in reversed(HEAD_COARSE)]
SKIN = (232, 190, 150)
SHIRT = (120, 130, 150)
BUDGETS = {"vehicle": (2500, 11000), "wheel": (250, 450), "gear": (150, 900)}


class Entry:
    def __init__(self, spec, role, pivot, reach):
        self.spec = spec
        self.role = role
        self.pivot = pivot
        self.reach = reach


class Model:
    def __init__(self, name, kind, extent, scale=1.0):
        self.name = name
        self.kind = kind
        self.extent = extent
        self.scale = scale
        self.entries = []
        self.markers = {}
        self.paint = None
        self.wear = None
        self.clear = None
        self.origin = (0, 0, 0)
        self.turn = None
        self.near = []
        self.figure = []

    def mesh(self, part=None, pivot=None, reach=None, allow=None, sharp=None, loose=False, role=None):
        name = f"{self.name}_{part}" if part else self.name
        role = role or (re.sub(r"\d+$", "", part) if part else "Mesh")
        if role not in ROLES:
            raise ValueError(f"{name}: unknown role {role}")
        spec = vehiclekit.Mesh(name, allow, sharp, loose)
        self.entries.append(Entry(spec, role, pivot, reach))
        return spec

    def mark(self, name, value):
        self.markers[name] = value


def loft(rings, closed=False):
    bm = bmesh.new()
    made = [[bm.verts.new(point) for point in ring] for ring in rings]
    for a, b in zip(made, made[1:] + ([made[0]] if closed else [])):
        count = len(a)
        for i in range(count):
            j = (i + 1) % count
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if not closed:
        bm.faces.new(made[0])
        bm.faces.new(made[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def resample(stations, step):
    dense = [tuple(stations[0])]
    for a, b in zip(stations, stations[1:]):
        count = max(1, math.ceil(abs(b[0] - a[0]) / step - 1e-6))
        for k in range(1, count + 1):
            t = k / count
            dense.append(tuple(a[i] + (b[i] - a[i]) * t for i in range(len(a))))
    return dense


def hull(stations, profile, step=1.7):
    rings = []
    for z, *values in resample(stations, step):
        half = profile(*values)
        ring = [(x, y, z) for x, y in half]
        ring += [(-x, y, z) for x, y in reversed(half) if x > 1e-6]
        rings.append(ring)
    return loft(rings)


def rrect(hx, hz, r, n=2, dx=0.0, dz=0.0):
    r = min(r, hx - 1e-3, hz - 1e-3)
    points = []
    for cx, cz, start in ((hx - r, hz - r, 0), (r - hx, hz - r, 90), (r - hx, r - hz, 180), (hx - r, r - hz, 270)):
        for k in range(n + 1):
            angle = math.radians(start + 90 * k / n)
            points.append((dx + cx + r * math.cos(angle), dz + cz + r * math.sin(angle)))
    return points


def stack(levels, n=3):
    rings = []
    for y, hx, hz, r, *rest in levels:
        dx, dz, tz, tx = (list(rest) + [0.0, 0.0, 0.0, 0.0])[:4]
        rings.append([(x, y + tx * x + tz * z, z) for x, z in rrect(hx, hz, r, n, dx, dz)])
    return loft(rings)


def revolve(section, center, seg=20, start=None, end=None):
    cx, cy, cz = center
    full = start is None
    rings = []
    for i in range(seg if full else seg + 1):
        angle = 2 * math.pi * i / seg if full else math.radians(start + (end - start) * i / seg)
        c, s = math.cos(angle), math.sin(angle)
        rings.append([(cx + offset, cy + radius * s, cz + radius * c) for radius, offset in section])
    return loft(rings, closed=full)


def oriented(center, size, normal, up=(0, 1, 0), bevel=0.0):
    n = Vector(normal).normalized()
    u = Vector(up)
    u = (u - n * u.dot(n)).normalized()
    r = u.cross(n)
    return propkit.box(center, size, bevel=bevel, rot=Matrix((r, u, n)).transposed(), split=False)


def pane(point, normal, width, height, up=(0, 1, 0), recess=0.62, sink=0.14):
    n = Vector(normal).normalized()
    at = Vector(point)
    cutter = oriented(at, (width, height, 2 * recess), n, up)
    glass = oriented(at - n * (sink + 0.05), (width + 0.1, height + 0.1, 0.1), n, up)
    backing = oriented(at - n * (recess - 0.05), (width + 0.1, height + 0.1, 0.3), n, up)
    return cutter, glass, backing


def bend(bm, radius, step=0.3):
    low = min(v.co.x for v in bm.verts)
    high = max(v.co.x for v in bm.verts)
    k = math.floor(low / step) + 1
    while k * step < high - 1e-4:
        if k * step > low + 1e-4:
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=(k * step, 0, 0), plane_no=(1, 0, 0))
        k += 1
    for vert in bm.verts:
        angle = vert.co.x / radius
        reach = radius - vert.co.z
        vert.co.x = reach * math.sin(angle)
        vert.co.z = radius - reach * math.cos(angle)
    bm.normal_update()
    return bm


def clip(points, low, high):
    for bound, keep in ((low, lambda x: x >= low), (high, lambda x: x <= high)):
        out = []
        for a, b in zip(points, points[1:] + points[:1]):
            if keep(a[0]):
                out.append(a)
            if keep(a[0]) != keep(b[0]):
                t = (bound - a[0]) / (b[0] - a[0])
                out.append((bound, a[1] + (b[1] - a[1]) * t))
        points = out
    return points


def offset_profile(points, distance):
    out = []
    for index, (r, y) in enumerate(points):
        before = points[max(index - 1, 0)]
        after = points[min(index + 1, len(points) - 1)]
        along = Vector((after[0] - before[0], after[1] - before[1])).normalized()
        out.append((max(r + along.y * -distance, 0.0) if index not in (0, len(points) - 1) else 0.0, y + along.x * distance))
    return out


def head_radius(y):
    for (r1, y1), (r2, y2) in zip(HEAD_PROFILE, HEAD_PROFILE[1:]):
        if y1 >= y >= y2 and y1 > y2:
            return r1 + (r2 - r1) * (y1 - y) / (y1 - y2)
    raise ValueError(f"{y} is outside the head")


def head_curve(distance, low, high=None, coarse=False):
    full = offset_profile(HEAD_COARSE if coarse else HEAD_PROFILE, distance)
    out = [full[0]] if high is None else []
    for a, b in zip(full, full[1:]):
        for bound in (high, low):
            if bound is not None and a[1] > bound >= b[1]:
                t = (a[1] - bound) / (a[1] - b[1])
                out.append((a[0] + (b[0] - a[0]) * t, bound))
        if b[1] <= low:
            break
        if high is None or b[1] < high:
            out.append(b)
    return out


def spin(profile, seg=20, closed=False, center=HEAD_AXIS):
    return propkit.lathe(profile, center, "Y", seg, closed=closed)


def arc(section, start, end, seg, center=HEAD_AXIS):
    rings = []
    for index in range(seg + 1):
        angle = math.radians(start + (end - start) * index / seg)
        rings.append([(center[0] + r * math.sin(angle), center[1] + y, center[2] - r * math.cos(angle)) for r, y in section])
    return loft(rings)


def reshape(bm, function):
    for vert in bm.verts:
        vert.co = function(vert.co)
    bm.normal_update()
    return bm


def ease(value):
    t = max(0.0, min(1.0, value))
    return t * t * (3 - 2 * t)


def surface(tree, start, direction, reach=3.0):
    origin = TO_BLENDER @ (Vector(start) + Vector(direction) * reach)
    hit = tree.ray_cast(origin, TO_BLENDER @ -Vector(direction), reach)
    if hit[0] is None:
        raise ValueError(f"no dummy surface from {start} along {direction}")
    return reach - hit[3]


def shell(grid_in, grid_out, closed):
    bm = bmesh.new()
    inner = [[bm.verts.new(p) for p in row] for row in grid_in]
    outer = [[bm.verts.new(p) for p in row] for row in grid_out]
    rows, cols = len(inner), len(inner[0])
    for i in range(rows - 1):
        for j in range(cols if closed else cols - 1):
            k = (j + 1) % cols
            bm.faces.new((outer[i][j], outer[i][k], outer[i + 1][k], outer[i + 1][j]))
            bm.faces.new((inner[i][k], inner[i][j], inner[i + 1][j], inner[i + 1][k]))
    for i in (0, rows - 1):
        for j in range(cols if closed else cols - 1):
            k = (j + 1) % cols
            bm.faces.new((inner[i][j], inner[i][k], outer[i][k], outer[i][j]))
    if not closed:
        for j in (0, cols - 1):
            for i in range(rows - 1):
                bm.faces.new((inner[i][j], inner[i + 1][j], outer[i + 1][j], outer[i][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def settle(tree, grid, dirs, cells, floor):
    turn = TO_BLENDER.to_3x3()
    steps = (0, 0.25, 0.5, 0.75, 1)
    for _ in range(10):
        push = {}
        for corners in cells:
            a, b, c, d = [grid[i][j] for i, j in corners]
            out = turn @ sum((dirs[i][j] for i, j in corners), Vector()).normalized()
            samples = [(a.lerp(b, u)).lerp(d.lerp(c, u), v) for u in steps for v in steps]
            samples += [a.lerp(c, t) for t in steps[1:4]] + [b.lerp(d, t) for t in steps[1:4]]
            need = 0.0
            for point in samples:
                at = TO_BLENDER @ point
                hit = tree.find_nearest(at, 0.6)
                if hit[0] is not None:
                    need = max(need, floor - (hit[3] if (at - hit[0]).dot(out) > 0 else -hit[3]))
            if need > 1e-4:
                for key in corners:
                    push[key] = max(push.get(key, 0.0), need)
        if not push:
            return
        for (i, j), amount in push.items():
            grid[i][j] = grid[i][j] + dirs[i][j] * amount


def pick(value, *index):
    if callable(value):
        return value(*index)
    return value[index[0]] if isinstance(value, (list, tuple)) else value


def wrap(tree, levels, angles, inner, outer, axis=(0, 0), keep=None, floor=None):
    closed = abs(angles[-1] - angles[0] - 360 + (angles[1] - angles[0])) < 1e-6
    rows, cols = len(levels), len(angles)
    rays = [Vector((math.sin(math.radians(angle)), 0, -math.cos(math.radians(angle)))) for angle in angles]
    dirs = [rays for _ in levels]
    grid = []
    for i, y in enumerate(levels):
        start = Vector((axis[0], y, axis[1]))
        grid.append([start + ray * (surface(tree, start, ray) + pick(inner, i, j)) for j, ray in enumerate(rays)])
    cells = [(i, j) for i in range(rows - 1) for j in range(cols if closed else cols - 1) if keep is None or keep(i, j)]

    def corners(i, j):
        k = (j + 1) % cols
        return (i, j), (i, k), (i + 1, k), (i + 1, j)

    if floor:
        settle(tree, grid, dirs, [corners(i, j) for i, j in cells], floor)
    bm = bmesh.new()
    made = {}

    def vert(layer, i, j):
        if (layer, i, j) not in made:
            made[(layer, i, j)] = bm.verts.new(grid[i][j] + rays[j] * (layer * (pick(outer, i, j) - pick(inner, i, j))))
        return made[(layer, i, j)]

    kept = set(cells)
    for i, j in cells:
        a, b, c, d = corners(i, j)
        bm.faces.new([vert(1, *p) for p in (a, b, c, d)])
        bm.faces.new([vert(0, *p) for p in (d, c, b, a)])
        sides = (j + 1, j - 1) if not closed else ((j + 1) % cols, (j - 1) % cols)
        for (p, q), other in (((a, b), (i - 1, j)), ((b, c), (i, sides[0])), ((c, d), (i + 1, j)), ((d, a), (i, sides[1]))):
            if other not in kept:
                bm.faces.new([vert(0, *p), vert(0, *q), vert(1, *q), vert(1, *p)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def ribbon(tree, x, half, pivot, angles, inner, outer, floor=None, level=()):
    grid, dirs = [], []
    for index, angle in enumerate(angles):
        ray = Vector((0, math.sin(math.radians(angle)), -math.cos(math.radians(angle))))
        starts = [Vector((x + offset, pivot[0], pivot[1])) for offset in (-half, half)]
        reach = [surface(tree, start, ray) for start in starts]
        if index in level:
            reach = [max(reach + [surface(tree, (x, pivot[0], pivot[1]), ray)])] * 2
        grid.append([start + ray * (radius + pick(inner, index)) for start, radius in zip(starts, reach)])
        dirs.append([ray, ray])
    if floor:
        settle(tree, grid, dirs, [((i, 0), (i, 1), (i + 1, 1), (i + 1, 0)) for i in range(len(angles) - 1)], floor)
    lifted = [[point + dirs[i][0] * (pick(outer, i) - pick(inner, i)) for point in row] for i, row in enumerate(grid)]
    return shell(grid, lifted, False)


def moved(bm, offset):
    bm.transform(Matrix.Translation(offset))
    return bm


def mirrored(*pieces):
    flat = []
    for piece in pieces:
        flat.extend(piece if isinstance(piece, (list, tuple)) else [piece])
    return flat + propkit.mirror_x(flat)


def wheel(model, center, radius, width, rim, tyre=(34, 35, 38), seg=20):
    out = -1 if center[0] < 0 else 1
    spec = model.mesh("Wheel", pivot=center, reach=5.0)
    section = [(0.62 * radius, -0.40 * width), (0.88 * radius, -0.5 * width), (radius, -0.34 * width), (radius, 0.34 * width), (0.88 * radius, 0.5 * width), (0.62 * radius, 0.40 * width)]
    spec.add(tyre, revolve(section, center, seg))
    profile = [(0, 0.27 * width), (0.3 * radius, 0.10 * width), (0.56 * radius, 0.10 * width), (0.66 * radius, 0.36 * width), (0.66 * radius, -0.38 * width), (0, -0.38 * width)]
    spec.add(rim, propkit.lathe(profile, center, axis=(out, 0, 0), seg=seg))
    return spec


def realize(model, collection, scratch):
    scale = model.scale
    if scale != 1.0:
        carrier = vehiclekit.Vehicle(model.name)
        carrier.meshes = [entry.spec for entry in model.entries]
        carrier.resize(scale)
    objects = []
    for entry in model.entries:
        obj = vehiclekit.build_mesh(entry.spec, collection, scratch, (entry.reach or model.extent) * scale, model.kind == "vehicle")
        if scale != 1.0:
            obj.data.transform(Matrix.Scale(1 / scale, 4))
        if entry.pivot is not None:
            at = TO_BLENDER @ Vector(entry.pivot)
            obj.data.transform(Matrix.Translation(-at))
            obj.location = at
        obj.data.update()
        objects.append(obj)
    bpy.context.view_layer.update()
    return objects


def rounded(values, digits=3):
    return [round(float(v), digits) + 0.0 for v in values]


def record(model, objects):
    parts = []
    lows, highs = [], []
    for entry, obj in zip(model.entries, objects):
        low, high = vehiclekit.roblox_bounds(obj)
        lows.append(low)
        highs.append(high)
        parts.append({
            "Name": obj.name,
            "Role": entry.role,
            "Center": rounded((low + high) / 2),
            "Size": rounded(high - low),
            "Triangles": len(obj.data.polygons),
        })
    low = [min(p[i] for p in lows) for i in range(3)]
    high = [max(p[i] for p in highs) for i in range(3)]
    return {
        "Kind": model.kind,
        "Size": rounded([high[i] - low[i] for i in range(3)]),
        "Low": rounded(low),
        "Triangles": sum(part["Triangles"] for part in parts),
        "Parts": parts,
        "Markers": model.markers,
        "Paint": model.paint,
        "Fit": {"Origin": list(model.origin), "Turn": list(model.turn or (0, 0, 0)), "Figure": list(model.figure), "Near": [list(item) for item in model.near]},
    }


def world_tree(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.transform(obj.matrix_world)
    tree = BVHTree.FromBMesh(bm)
    points = np.array([v.co[:] for v in bm.verts])
    bm.free()
    return tree, points


_DUMMY = {}


def dummy_data():
    if not _DUMMY:
        verts, parts, current = [], {}, None
        for line in (REFERENCE / "Dummy.obj").read_text(encoding="utf-8").splitlines():
            tokens = line.split()
            if not tokens:
                continue
            if tokens[0] == "o":
                current = parts.setdefault(tokens[1], [])
            elif tokens[0] == "v":
                verts.append(Vector([float(t) for t in tokens[1:4]]))
            elif tokens[0] == "f":
                current.append([int(t.split("/")[0]) - 1 for t in tokens[1:]])
        data = json.loads((REFERENCE / "Dummy.json").read_text(encoding="utf-8"))
        origins = dict(data["Origins"])
        grip = data["RightGripAttachment"]
        origins["RightGrip"] = [a + b for a, b in zip(grip["PartOrigin"], grip["Position"])]
        for name in ("RightUpperArm", "RightLowerArm", "RightGrip"):
            x, y, z = origins[name]
            origins[name.replace("Right", "Left")] = [-x, y, z]
        _DUMMY.update(verts=verts, parts=parts, origins=origins)
    return _DUMMY


def dummy_origin(name):
    return tuple(dummy_data()["origins"][name])


def dummy_shape(names, origin=(0, 0, 0), turn=None):
    data = dummy_data()
    shift = Vector(origin)
    back = Euler([math.radians(a) for a in turn or (0, 0, 0)], "XYZ").to_matrix().transposed()
    place = TO_BLENDER.to_3x3() @ back
    points, faces, remap = [], [], {}
    for name in [names] if isinstance(names, str) else names:
        for face in data["parts"][name]:
            made = []
            for index in face:
                if index not in remap:
                    remap[index] = len(points)
                    points.append(place @ (data["verts"][index] - shift))
                if remap[index] not in made:
                    made.append(remap[index])
            if len(made) >= 3:
                faces.append(made)
    return points, faces


def dummy_tree(names, origin=(0, 0, 0), turn=None):
    points, faces = dummy_shape(names, origin, turn)
    return BVHTree.FromPolygons(points, faces), np.array([p[:] for p in points])


def dummy(name, part, origin, color, turn=None):
    points, faces = dummy_shape(part, origin, turn)
    bm = bmesh.new()
    made = [bm.verts.new(p) for p in points]
    for face in faces:
        try:
            bm.faces.new([made[i] for i in face])
        except ValueError:
            pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    attribute = mesh.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    attribute.data.foreach_set("color", np.tile(np.array([(c / 255) ** 2.2 for c in color] + [1.0], dtype=np.float32), len(mesh.loops)))
    mesh.color_attributes.active_color = attribute
    mesh.color_attributes.render_color_index = 0
    return mesh


def inside(tree, point):
    votes = 0
    for direction in (Vector((0.31, 0.45, 0.84)), Vector((-0.52, 0.71, -0.47)), Vector((0.67, -0.61, 0.42))):
        at, hits = Vector(point), 0
        while True:
            hit = tree.ray_cast(at, direction, 20.0)
            if hit[0] is None:
                break
            hits += 1
            at = hit[0] + direction * 1e-4
        votes += hits % 2
    return votes >= 2


def fit(obj, part, origin, low, high=None, turn=None):
    tree, points = world_tree(obj)
    centres = np.array([(obj.matrix_world @ polygon.center)[:] for polygon in obj.data.polygons])
    samples = np.vstack((points, centres))
    body, body_points = dummy_tree(part, origin, turn)
    closest = math.inf
    for point in samples:
        hit = body.find_nearest(Vector(point), 0.4)
        if hit[0] is not None:
            closest = min(closest, hit[3])
    for point in body_points:
        hit = tree.find_nearest(Vector(point), 0.4)
        if hit[0] is not None:
            closest = min(closest, hit[3])
    cuts = bool(tree.overlap(body)) or any(inside(body, point) for point in samples) or any(inside(tree, point) for point in body_points)
    print(f"[fit] {obj.name}: {'cuts into' if cuts else f'{closest:.3f} studs from'} the dummy {part}", flush=True)
    if cuts:
        return [f"{obj.name}: cuts into the dummy {part}"]
    if closest < low:
        return [f"{obj.name}: comes within {closest:.3f} studs of the dummy {part}; keep at least {low}"]
    if high is not None and closest > high:
        return [f"{obj.name}: floats {closest:.3f} studs off the dummy {part}; seat it within {high}"]
    return []


def face_cover(obj, xs, ys):
    tree, _ = world_tree(obj)
    blocked = 0
    for x in xs:
        for y in ys:
            if tree.ray_cast(Vector((-x, -0.2, y)), Vector((0, -1, 0)), 4.0)[0] is not None:
                blocked += 1
    return blocked


UPPER_ARM, LOWER_ARM, THIGH, SHIN = 1.1687, 1.0519, 1.2166, 1.1931
COAT = ((62, 160, 206), (156, 110, 184), (214, 150, 70), (96, 176, 110))


def _block(centre, size, forward=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bm.transform(Matrix.Diagonal((*size, 1.0)))
    if forward is not None:
        f = Vector(forward).normalized()
        side = Vector((0, 1, 0)).cross(f)
        side = Vector((1, 0, 0)) if side.length < 1e-4 else side.normalized()
        bm.transform(Matrix((side, f.cross(side), f)).transposed().to_4x4())
    bm.transform(TO_BLENDER.to_4x4() @ Matrix.Translation(Vector(centre)))
    return bm


def _limb(a, b, length):
    a, b = Vector(a), Vector(b)
    return _block((a + b) / 2, (1, 1, length), b - a)


def _joint(a, b, first, second, toward):
    a, b = Vector(a), Vector(b)
    path = b - a
    distance = path.length
    path.normalize()
    bend = Vector(toward) - path * Vector(toward).dot(path)
    along = max(0.1, min(first, (first * first - second * second + distance * distance) / (2 * distance)))
    return a + path * along + bend.normalized() * math.sqrt(max(0.0, first * first - along * along))


def rider(seat, feet, grips=None, shrink=0.0):
    x, y, z = seat
    cut = lambda *size: tuple(v - shrink for v in size)
    solid = [("Pelvis", _block((x, y + 0.58, z), cut(2, 0.40, 1))), ("Torso", _block((x, y + 1.55, z), cut(2, 1.60, 1))), ("Head", _block((x, y + 2.94, z - 0.03), cut(1.2, 1.2, 1.21)))]
    arms, reach = [], 0.0
    for index, side in enumerate((-1, 1)):
        label = "Left" if side < 0 else "Right"
        hip = (x + side * 0.51, y + 0.63, z - 0.08)
        foot = Vector((x + side * feet[0], y + feet[1], z + feet[2]))
        ankle = foot + Vector((0, 0.20, 0.26))
        knee = _joint(hip, ankle, THIGH, SHIN, (0, -0.42, -1))
        solid.append((f"{label}Thigh", _block((Vector(hip) + knee) / 2, cut(1, 1, THIGH), knee - Vector(hip))))
        solid.append((f"{label}Shin", _block((knee + ankle) / 2, cut(1, 1, SHIN), ankle - knee)))
        solid.append((f"{label}Foot", _block(foot, cut(1, 0.30, 1))))
        grip = Vector(grips[index]) if grips else Vector((x + side * 0.83, y + 0.79, z - 1.06))
        grip += Vector((0, 0.13, 0.21))
        wrist = grip + Vector((0, 0.07, 0.49 if grips else 0.20))
        shoulder = Vector((x + side * 1.43, y + 2.08, z))
        reach = max(reach, (wrist - shoulder).length)
        elbow = _joint(shoulder, wrist, UPPER_ARM, LOWER_ARM, (-side * 0.42, -1, 0))
        arms += [(f"{label}UpperArm", _limb(shoulder, elbow, UPPER_ARM)), (f"{label}LowerArm", _limb(elbow, wrist, LOWER_ARM)), (f"{label}Hand", _block(grip, (0.93, 0.97, 0.30)))]
    return solid, arms, reach


def grips(model, objects):
    for entry, obj in zip(model.entries, objects):
        if entry.role == "Steering" and entry.pivot is not None and model.markers.get("Seats"):
            spread = obj.dimensions.x * 0.40
            x = model.markers["Seats"][0][0]
            return [(x + side * spread, entry.pivot[1], entry.pivot[2] + 0.06) for side in (-1, 1)]
    return None


def rider_meshes(seats, feet, hold=None):
    made = []
    for index, seat in enumerate(seats):
        solid, arms, _ = rider(seat, feet, hold if index == 0 else None)
        for name, bm in solid + arms:
            color = SKIN if name == "Head" or name.endswith("Hand") else (34, 38, 46) if name.endswith("Foot") else COAT[index % 4]
            if name.endswith(("Thigh", "Shin")):
                color = tuple(int(c * 0.72) for c in color)
            mesh = bpy.data.meshes.new(f"_Rider{index}{name}")
            bm.to_mesh(mesh)
            bm.free()
            attribute = mesh.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
            attribute.data.foreach_set("color", np.tile(np.array([(c / 255) ** 2.2 for c in color] + [1.0], dtype=np.float32), len(mesh.loops)))
            mesh.color_attributes.active_color = attribute
            mesh.color_attributes.render_color_index = 0
            made.append(mesh)
    return made


def _ray(trees, start, direction, reach):
    origin, heading = TO_BLENDER @ Vector(start), TO_BLENDER @ Vector(direction)
    best = None
    for name, tree in trees:
        hit = tree.ray_cast(origin, heading, reach)
        if hit[0] is not None and (best is None or hit[3] < best[0]):
            best = (hit[3], name)
    return best


def seating(model, objects):
    seats, feet = model.markers.get("Seats"), model.markers.get("Feet")
    if not seats:
        return []
    problems = []
    trees = [(obj.name, world_tree(obj)[0]) for obj in objects]
    hold = grips(model, objects)
    for index, seat in enumerate(seats, start=1):
        who = f"{model.name} seat {index}"
        x, y, z = seat
        solid, arms, reach = rider(seat, feet, hold if index == 1 else None, shrink=0.03)
        for name, bm in solid:
            tree = BVHTree.FromBMesh(bm)
            middle = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
            for other, shape in trees:
                pairs = tree.overlap(shape)
                if pairs or inside(shape, middle):
                    faces = bpy.data.objects[other].data.polygons
                    at = sum((faces[j].center for _, j in pairs), Vector()) / max(len(pairs), 1)
                    problems.append(f"{who}: the rider's {name} cuts into {other} near ({-at.x:.2f}, {at.z:.2f}, {at.y:.2f})")
            bm.free()
        for _, bm in arms:
            bm.free()
        if reach > UPPER_ARM + LOWER_ARM + 0.01:
            problems.append(f"{who}: the grip is {reach:.2f} studs from the shoulder, out of reach")
        cushion = _ray(trees, (x, y + 0.37, z), (0, -1, 0), 1.0)
        if cushion is None or abs(cushion[0] - 0.37) > 0.06:
            problems.append(f"{who}: no cushion top at the seat mark (found {None if cushion is None else round(y + 0.37 - cushion[0], 3)})")
        back = _ray(trees, (x, y + 1.55, z + 0.49), (0, 0, 1), 0.6)
        if back is None:
            problems.append(f"{who}: no seat back within 0.6 studs behind the torso")
        head = _ray(trees, (x, y + 3.545, z - 0.03), (0, 1, 0), 30.0)
        if head is not None and head[0] < 0.2:
            problems.append(f"{who}: only {head[0]:.2f} studs of headroom under {head[1]}")
        floors = []
        for side in (-1, 1):
            floor = _ray(trees, (x + side * feet[0], y + feet[1], z + feet[2]), (0, -1, 0), 1.0)
            floors.append(None if floor is None else round(floor[0] - 0.15, 3))
            if floor is None or floor[0] > 0.32:
                problems.append(f"{who}: no floor under the {'left' if side < 0 else 'right'} foot")
        print(f"[seat] {who}: cushion {None if cushion is None else round(cushion[0] - 0.37, 3)}, back {None if back is None else round(back[0], 3)}, headroom {None if head is None else round(head[0], 2)}, feet above floor {floors}, grip reach {reach:.2f}", flush=True)
    return problems


def verify(model, objects, data):
    problems = []
    name = model.name
    parts = {part["Name"]: part for part in data["Parts"]}
    for obj in objects:
        if len(obj.data.materials) != 1:
            problems.append(f"{obj.name}: needs exactly one material")
        if obj.data.color_attributes.render_color_index < 0:
            problems.append(f"{obj.name}: no colour attribute is active for render")
    low = data["Low"]
    if model.kind in ("vehicle", "air"):
        low_budget, high_budget = BUDGETS["vehicle"]
        if not low_budget <= data["Triangles"] <= high_budget:
            problems.append(f"{name}: {data['Triangles']} triangles, outside the {low_budget}-{high_budget} vehicle budget")
        if abs(low[1]) > 0.02:
            problems.append(f"{name}: lowest point is {low[1]}, the origin must sit on the ground")
        wheels = model.markers.get("Wheels", [])
        radius = model.markers.get("Radius")
        if wheels:
            axle = wheels[0]
            part = parts.get(f"{name}_Wheel")
            if part is None:
                problems.append(f"{name}: the Wheel template is missing")
            else:
                if not BUDGETS["wheel"][0] <= part["Triangles"] <= BUDGETS["wheel"][1]:
                    problems.append(f"{part['Name']}: {part['Triangles']} triangles, outside the 250-450 wheel budget")
                if any(abs(a - b) > 0.005 for a, b in zip(part["Center"], axle)):
                    problems.append(f"{part['Name']}: bounding-box centre {part['Center']} is not the first axle {axle}")
                if abs(part["Size"][1] - 2 * radius) > 0.005 or abs(part["Size"][2] - 2 * radius) > 0.005:
                    problems.append(f"{part['Name']}: size {part['Size']} is not a wheel of radius {radius}")
                if abs(part["Size"][0] - model.markers.get("Width", part["Size"][0])) > 0.005:
                    problems.append(f"{part['Name']}: size {part['Size']} does not match the Width mark {model.markers.get('Width')}")
                obj = bpy.data.objects[part["Name"]]
                rings = {}
                for vert in obj.data.vertices:
                    key = (round(vert.co.x, 3), round(math.hypot(vert.co.y, vert.co.z), 3))
                    rings[key] = rings.get(key, 0) + 1
                if any(count < 8 for key, count in rings.items() if key[1] > 1e-3):
                    problems.append(f"{part['Name']}: is not a solid of revolution about its axle")
        if wheels:
            xs = [axle[0] for axle in wheels]
            zs = [axle[2] for axle in wheels]
            if abs(sum(xs)) > 0.005 or abs(sum(zs)) > 0.005 or not (xs[0] < 0 < xs[1] and xs[2] < 0 < xs[3] and zs[0] < 0 < zs[2]):
                problems.append(f"{name}: wheels must be front-left, front-right, rear-left, rear-right around the origin")
        for part, axes in (("Rotor", (0, 2)), ("TailRotor", (1, 2))):
            entry = parts.get(f"{name}_{part}")
            marker = model.markers.get("Mast" if part == "Rotor" else "Tail")
            if entry and any(abs(entry["Center"][axis] - marker[axis]) > 0.005 for axis in axes):
                problems.append(f"{entry['Name']}: bounding-box centre {entry['Center']} is off its spin axis {marker}")
        problems += seating(model, objects)
    else:
        low_budget, high_budget = BUDGETS["gear"]
        if not low_budget <= data["Triangles"] <= high_budget:
            problems.append(f"{name}: {data['Triangles']} triangles, outside the {low_budget}-{high_budget} gear budget")
        if model.markers.get("Mount") not in MOUNTS:
            problems.append(f"{name}: Mount must be one of {MOUNTS}")
        for part, low, high in model.near:
            for obj in objects:
                problems += fit(obj, part, model.origin, low, high, model.turn)
        if model.wear == "Head":
            for obj in objects:
                covered = face_cover(obj, np.linspace(-0.36, 0.36, 7), np.linspace(-0.42, 0.18, 6))
                if covered and not model.clear:
                    problems.append(f"{obj.name}: covers {covered} of 42 face samples; keep the face area open")
                if model.clear:
                    xs, ys = model.clear
                    hidden = face_cover(obj, np.linspace(xs[0], xs[1], 7), np.linspace(ys[0], ys[1], 4))
                    if hidden:
                        problems.append(f"{obj.name}: blocks {hidden} of 28 samples in the opening that must stay clear")
        if model.wear == "Ground" and (abs(low[1]) > 0.005 or abs(low[0] + data["Size"][0] / 2) > 0.02 or abs(low[2] + data["Size"][2] / 2) > 0.02):
            problems.append(f"{name}: must rest on the ground, centred on its origin (low {low}, size {data['Size']})")
    return problems


def qa(objects, label):
    buffer = io.StringIO()
    with contextlib.redirect_stdout(buffer):
        problems = propkit.qa(objects, label)
    for line in buffer.getvalue().splitlines():
        if not line.startswith("[defects]"):
            print(line, flush=True)
    return problems


def _tinted(mesh, tint):
    copy = mesh.copy()
    attribute = copy.color_attributes.get("Col")
    values = np.empty(len(copy.loops) * 4, dtype=np.float32)
    attribute.data.foreach_get("color", values)
    values = values.reshape(-1, 4)
    values[:, :3] *= np.array([(c / 255) ** 2.2 for c in tint], dtype=np.float32)
    attribute.data.foreach_set("color", values.ravel())
    return copy


VIEWS = {
    "front": (22, -38),
    "rear": (22, 142),
    "side": (4, -90),
    "nose": (8, 0),
    "top": (88, 0),
    "low": (-18, -50),
    "back": (8, 180),
}


def sheet(rows, path, views=("front", "rear", "side", "nose"), cell=640, tints=None, extras=None, zoom=1.0):
    scene = bpy.context.scene
    tints = tints or {}
    extras = extras or {}
    created, spare = [], []
    names = list(rows)
    for row, name in enumerate(names):
        members = [(obj.data, obj.matrix_world.copy(), tints.get(obj.name)) for obj in rows[name]]
        members += [(mesh, Matrix.Identity(4), None) for mesh in extras.get(name, [])]
        corners = [obj.matrix_world @ Vector(c) for obj in rows[name] for c in obj.bound_box]
        corners += [vert.co.copy() for mesh in extras.get(name, []) for vert in mesh.vertices]
        low = Vector([min(c[i] for c in corners) for i in range(3)])
        high = Vector([max(c[i] for c in corners) for i in range(3)])
        centre = (low + high) / 2
        radius = max((high - low).length / 2, 0.01)
        for column, view in enumerate(views):
            elevation, azimuth = VIEWS[view] if isinstance(view, str) else view
            rotation = Matrix.Rotation(math.radians(elevation), 4, "X") @ Matrix.Rotation(math.radians(azimuth), 4, "Z")
            place = Matrix.Translation(((column - (len(views) - 1) / 2) * 2.2, 0, ((len(names) - 1) / 2 - row) * 2.2))
            offset = place @ Matrix.Scale(zoom / radius, 4) @ rotation @ Matrix.Translation(-centre)
            for mesh, matrix, tint in members:
                if tint is not None:
                    mesh = _tinted(mesh, tint)
                    spare.append(mesh)
                copy = bpy.data.objects.new("_S", mesh)
                copy.matrix_world = offset @ matrix
                scene.collection.objects.link(copy)
                created.append(copy)
    hidden = [obj for obj in scene.objects if obj not in created and not obj.hide_render]
    for obj in hidden:
        obj.hide_render = True
    camera_data = bpy.data.cameras.new("_S_Camera")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 2.2 * max(len(views), len(names))
    camera = bpy.data.objects.new("_S_Camera", camera_data)
    camera.rotation_euler = (math.pi / 2, 0, 0)
    camera.location = (0, -30, 0)
    scene.collection.objects.link(camera)
    scene.camera = camera
    render = scene.render
    render.engine = "BLENDER_WORKBENCH"
    render.resolution_x = len(views) * cell
    render.resolution_y = len(names) * cell
    render.resolution_percentage = 100
    render.filepath = str(path)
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
        scene.world = bpy.data.worlds.new("_S_World")
    scene.world.color = (0.36, 0.4, 0.46)
    bpy.ops.render.render(write_still=True)
    for obj in created:
        bpy.data.objects.remove(obj)
    for mesh in spare:
        bpy.data.meshes.remove(mesh)
    bpy.data.objects.remove(camera)
    bpy.data.cameras.remove(camera_data)
    for obj in hidden:
        obj.hide_render = False
    print(f"[preview] {path}", flush=True)
