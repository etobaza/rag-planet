import importlib.util
import json
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TO_BLENDER = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0))).to_4x4()
SHARP_ANGLE = math.radians(38)

PALETTE = {
    "Concrete": ("Concrete", (178, 174, 165)),
    "ConcreteDark": ("Concrete", (122, 120, 114)),
    "Paving": ("Pavement", (186, 182, 172)),
    "Asphalt": ("Asphalt", (58, 60, 63)),
    "Steel": ("Metal", (160, 165, 170)),
    "SteelDark": ("Metal", (72, 76, 82)),
    "Chrome": ("Metal", (210, 214, 218)),
    "Plate": ("DiamondPlate", (138, 142, 146)),
    "Rust": ("CorrodedMetal", (124, 84, 58)),
    "Yellow": ("SmoothPlastic", (236, 178, 30)),
    "Orange": ("SmoothPlastic", (232, 112, 32)),
    "Red": ("SmoothPlastic", (190, 38, 34)),
    "Blue": ("SmoothPlastic", (34, 90, 168)),
    "Teal": ("SmoothPlastic", (30, 140, 140)),
    "Green": ("SmoothPlastic", (52, 120, 70)),
    "White": ("SmoothPlastic", (232, 232, 228)),
    "Black": ("SmoothPlastic", (34, 35, 38)),
    "Rubber": ("Rubber", (38, 38, 40)),
    "Wood": ("Wood", (156, 112, 70)),
    "WoodDark": ("WoodPlanks", (112, 80, 52)),
    "Brick": ("Brick", (148, 70, 54)),
    "Stone": ("Slate", (132, 128, 120)),
    "Granite": ("Granite", (150, 146, 140)),
    "Rock": ("Rock", (124, 116, 104)),
    "Dirt": ("Ground", (96, 74, 52)),
    "Mud": ("Mud", (82, 70, 50)),
    "Sand": ("Sand", (200, 176, 128)),
    "Leaves": ("LeafyGrass", (72, 118, 50)),
    "Pine": ("LeafyGrass", (46, 92, 56)),
    "Bark": ("Wood", (92, 68, 48)),
    "Glass": ("Glass", (172, 208, 222)),
    "Ice": ("Ice", (190, 226, 240)),
    "Fabric": ("Fabric", (196, 40, 40)),
    "Plastic": ("Plastic", (220, 220, 214)),
    "Copper": ("Metal", (186, 110, 64)),
    "Water": ("SmoothPlastic", (110, 180, 200)),
    "Screen": ("SmoothPlastic", (20, 24, 30)),
}


def palette(key, color=None, material=None):
    base = PALETTE.get(key, (key, (200, 200, 200)))
    return (material or base[0], tuple(color or base[1]))


def _vec(v):
    return Vector((float(v[0]), float(v[1]), float(v[2])))


def _rotation(rot):
    if rot is None:
        return Matrix.Identity(3)
    if isinstance(rot, Matrix):
        return rot.to_3x3()
    return Euler(tuple(math.radians(a) for a in rot), "XYZ").to_matrix()


def _place(bm, center, rot=None):
    matrix = Matrix.Translation(_vec(center)) @ _rotation(rot).to_4x4()
    bm.transform(matrix)
    return bm


def _axis_matrix(axis):
    if isinstance(axis, str):
        axis = {"X": (1, 0, 0), "Y": (0, 1, 0), "Z": (0, 0, 1)}[axis.upper()]
    direction = _vec(axis).normalized()
    if direction.z < -0.9999:
        return Matrix.Rotation(math.pi, 3, "X")
    return Vector((0, 0, 1)).rotation_difference(direction).to_matrix()


def _split_long(bm, size, offset=(0.0, 0.0, 0.0), ratio=3.0, minimum=2.0, maximum=4.0):
    thin = min(size)
    for axis in range(3):
        length = size[axis]
        target = min(max(thin * ratio, minimum), maximum)
        if length <= target * 1.5:
            continue
        step = 2.0 ** math.ceil(math.log2(max(target, length / 11.0)))
        margin = min(0.4, step * 0.2)
        low, high = offset[axis] - length / 2, offset[axis] + length / 2
        k = math.floor(low / step) + 1
        while k * step < high:
            world = k * step
            if low + margin < world < high - margin:
                normal = [0, 0, 0]
                normal[axis] = 1
                point = [0.0, 0.0, 0.0]
                point[axis] = world - offset[axis]
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=point, plane_no=normal)
            k += 1


def box(center, size, bevel=0.0, rot=None, split=True):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bm.transform(Matrix.Diagonal((*[float(s) for s in size], 1.0)))
    if bevel > 0:
        limit = min(size) * 0.45
        bmesh.ops.bevel(bm, geom=list(bm.edges) + list(bm.verts), offset=min(bevel, limit), segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
    if split:
        _split_long(bm, [float(s) for s in size], tuple(float(c) for c in center) if rot is None else (0.0, 0.0, 0.0))
    return _place(bm, center, rot)


def span(low, high, bevel=0.0):
    low, high = _vec(low), _vec(high)
    return box((low + high) / 2, high - low, bevel)


def cyl(center, radius, height, axis="Y", seg=16, radius2=None, bevel=0.0, rot=None, split=False):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=radius, radius2=radius if radius2 is None else radius2, depth=height)
    if bevel > 0:
        rims = [e for e in bm.edges if all(abs(abs(v.co.z) - height / 2) < 1e-5 for v in e.verts) and len(e.link_faces) == 2 and any(len(f.verts) > 4 for f in e.link_faces)]
        bmesh.ops.bevel(bm, geom=rims, offset=min(bevel, radius * 0.4, height * 0.4), segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
    bm.transform(_axis_matrix(axis).to_4x4())
    _place(bm, center, rot)
    return grid(bm) if split else bm


def _end_loops(bm, length, inset):
    if length <= inset * 3:
        return
    for z in (-length / 2 + inset, length / 2 - inset):
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-5, plane_co=(0, 0, z), plane_no=(0, 0, 1))


def beam(a, b, width, height=None, up=(0, 1, 0), bevel=0.0):
    a, b = _vec(a), _vec(b)
    direction = b - a
    length = direction.length
    forward = direction.normalized()
    upv = _vec(up)
    if abs(forward.dot(upv.normalized())) > 0.98:
        upv = Vector((1, 0, 0)) if abs(forward.x) < 0.9 else Vector((0, 0, 1))
    side = forward.cross(upv).normalized()
    top = side.cross(forward).normalized()
    matrix = Matrix((side, top, -forward)).transposed()
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bm.transform(Matrix.Diagonal((width, height or width, length, 1.0)))
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges) + list(bm.verts), offset=min(bevel, min(width, height or width) * 0.4), segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
    _split_long(bm, [width, height or width, length])
    bm.transform(matrix.to_4x4())
    bm.transform(Matrix.Translation((a + b) / 2))
    return bm


def rod(a, b, radius, seg=8, step=3.5):
    a, b = _vec(a), _vec(b)
    direction = b - a
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=radius, radius2=radius, depth=direction.length)
    _end_loops(bm, direction.length, radius * 3)
    length = direction.length - radius * 6
    count = int(length / step)
    for k in range(1, count + 1):
        z = -length / 2 + length * k / (count + 1)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=(0, 0, z), plane_no=(0, 0, 1))
    bm.transform(_axis_matrix(direction).to_4x4())
    bm.transform(Matrix.Translation((a + b) / 2))
    return bm


def sphere(center, radius, subdiv=3, scale=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    bm.transform(Matrix.Diagonal((*scale, 1.0)))
    return _place(bm, center)


def lathe(profile, center=(0, 0, 0), axis="Y", seg=24, rot=None, closed=False):
    bm = bmesh.new()
    rings = []
    for radius, height in profile:
        if radius <= 1e-6:
            rings.append([bm.verts.new((0.0, 0.0, height))])
            continue
        ring = []
        for i in range(seg):
            angle = 2 * math.pi * i / seg
            ring.append(bm.verts.new((radius * math.cos(angle), radius * math.sin(angle), height)))
        rings.append(ring)
    loops = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for lower, upper in loops:
        if len(lower) == 1 and len(upper) == 1:
            continue
        for i in range(seg):
            j = (i + 1) % seg
            if len(lower) == 1:
                bm.faces.new((lower[0], upper[i], upper[j]))
            elif len(upper) == 1:
                bm.faces.new((lower[i], upper[0], lower[j]))
            else:
                bm.faces.new((lower[i], lower[j], upper[j], upper[i]))
    if len(rings[0]) > 1 and not closed:
        bm.faces.new(list(reversed(rings[0])))
    if len(rings[-1]) > 1 and not closed:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.transform(_axis_matrix(axis).to_4x4())
    return _place(bm, center, rot)


def torus(center, radius, thickness, axis="Y", seg=32, sides=8, rot=None, arc=None):
    bm = bmesh.new()
    count = seg if arc is None else seg + 1
    sweep = 2 * math.pi if arc is None else math.radians(arc)
    rings = []
    for i in range(count):
        angle = sweep * i / seg
        centre = Vector((radius * math.cos(angle), radius * math.sin(angle), 0))
        out = Vector((math.cos(angle), math.sin(angle), 0))
        ring = []
        for k in range(sides):
            phi = 2 * math.pi * k / sides
            ring.append(bm.verts.new(centre + out * thickness * math.cos(phi) + Vector((0, 0, thickness * math.sin(phi)))))
        rings.append(ring)
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if arc is None else [])
    for a, b in pairs:
        for k in range(sides):
            n = (k + 1) % sides
            bm.faces.new((a[k], b[k], b[n], a[n]))
    if arc is not None:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.transform(_axis_matrix(axis).to_4x4())
    return _place(bm, center, rot)


def ring(center, outer, inner, height, axis="Y", seg=32, rot=None):
    bm = bmesh.new()
    outer_ring, inner_ring = [], []
    for level in (-height / 2, height / 2):
        outer_ring.append([bm.verts.new((outer * math.cos(2 * math.pi * i / seg), outer * math.sin(2 * math.pi * i / seg), level)) for i in range(seg)])
        inner_ring.append([bm.verts.new((inner * math.cos(2 * math.pi * i / seg), inner * math.sin(2 * math.pi * i / seg), level)) for i in range(seg)])
    for i in range(seg):
        j = (i + 1) % seg
        bm.faces.new((outer_ring[0][i], outer_ring[0][j], outer_ring[1][j], outer_ring[1][i]))
        bm.faces.new((inner_ring[0][j], inner_ring[0][i], inner_ring[1][i], inner_ring[1][j]))
        bm.faces.new((outer_ring[1][i], outer_ring[1][j], inner_ring[1][j], inner_ring[1][i]))
        bm.faces.new((outer_ring[0][j], outer_ring[0][i], inner_ring[0][i], inner_ring[0][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.transform(_axis_matrix(axis).to_4x4())
    return _place(bm, center, rot)


def grid(bm):
    points = [v.co for v in bm.verts]
    low = [min(p[i] for p in points) for i in range(3)]
    high = [max(p[i] for p in points) for i in range(3)]
    size = [high[i] - low[i] for i in range(3)]
    centre = tuple((high[i] + low[i]) / 2 for i in range(3))
    bm.transform(Matrix.Translation(tuple(-c for c in centre)))
    _split_long(bm, size, centre)
    bm.transform(Matrix.Translation(centre))
    return bm


def prism(points, low, high, axis="Y", rot=None, center=(0, 0, 0), split=True):
    bm = bmesh.new()
    bottom = [bm.verts.new((p[0], p[1], low)) for p in points]
    top = [bm.verts.new((p[0], p[1], high)) for p in points]
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    count = len(points)
    for i in range(count):
        j = (i + 1) % count
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    frames = {
        "Y": Matrix(((1, 0, 0), (0, 0, 1), (0, 1, 0))),
        "Z": Matrix.Identity(3),
        "X": Matrix(((0, 0, 1), (0, 1, 0), (1, 0, 0))),
    }
    bm.transform(frames[axis].to_4x4())
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    _place(bm, center, rot)
    return grid(bm) if split and rot is None else bm


def sweep(points, radius, sides=8, closed=False, square=False):
    path = [_vec(p) for p in points]
    bm = bmesh.new()
    rings = []
    count = len(path)
    normal = None
    for i, point in enumerate(path):
        if closed:
            tangent = (path[(i + 1) % count] - path[i - 1]).normalized()
        elif i == 0:
            tangent = (path[1] - path[0]).normalized()
        elif i == count - 1:
            tangent = (path[-1] - path[-2]).normalized()
        else:
            tangent = ((path[i + 1] - path[i]).normalized() + (path[i] - path[i - 1]).normalized()).normalized()
        if normal is None:
            normal = tangent.cross(Vector((0, 1, 0)) if abs(tangent.y) < 0.9 else Vector((1, 0, 0))).normalized()
        else:
            normal = (normal - tangent * normal.dot(tangent)).normalized()
        binormal = tangent.cross(normal).normalized()
        scale = 1.0
        if 0 < i < count - 1 or closed:
            before = (path[i] - path[i - 1]).normalized()
            cosine = max(0.3, before.dot(tangent))
            scale = 1.0 / cosine
        ring = []
        for k in range(sides):
            phi = 2 * math.pi * k / sides + (math.pi / 4 if square else 0)
            ring.append(bm.verts.new(point + (normal * math.cos(phi) + binormal * math.sin(phi)) * radius * scale))
        rings.append(ring)
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for a, b in pairs:
        for k in range(sides):
            n = (k + 1) % sides
            bm.faces.new((a[k], a[n], b[n], b[k]))
    if not closed:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def extrude_path(points, profile, world_up=(0, 1, 0)):
    path = [_vec(p) for p in points]
    up_hint = _vec(world_up)
    bm = bmesh.new()
    rings = []
    count = len(path)
    for i, point in enumerate(path):
        if i == 0:
            tangent = (path[1] - path[0]).normalized()
        elif i == count - 1:
            tangent = (path[-1] - path[-2]).normalized()
        else:
            tangent = ((path[i + 1] - path[i]).normalized() + (path[i] - path[i - 1]).normalized()).normalized()
        side = tangent.cross(up_hint).normalized()
        up = side.cross(tangent).normalized()
        rings.append([bm.verts.new(point + side * s + up * u) for s, u in profile])
    sides = len(profile)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            n = (k + 1) % sides
            bm.faces.new((a[k], a[n], b[n], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def rock(center, size, seed=1, rough=0.18, subdiv=3, flat=0.12, facets=7):
    rng = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    waves = [(Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))).normalized(), rng.uniform(1.2, 3.4), rng.uniform(0, 6.28), rng.uniform(0.4, 1.0)) for _ in range(9)]
    planes = [(Vector((rng.uniform(-1, 1), rng.uniform(-0.2, 1), rng.uniform(-1, 1))).normalized(), rng.uniform(0.74, 0.9)) for _ in range(facets)]
    for vert in bm.verts:
        direction = vert.co.normalized()
        r = 1.0 + rough * sum(w * math.sin(direction.dot(d) * f * 3.0 + p) for d, f, p, w in waves) / 9.0
        for normal, cut in planes:
            along = direction.dot(normal) * r
            if along > cut:
                r *= cut / along
        vert.co = direction * r
    bm.transform(Matrix.Diagonal((size[0] / 2, size[1] / 2, size[2] / 2, 1.0)))
    floor = min(v.co.y for v in bm.verts) + size[1] * flat
    for vert in bm.verts:
        if vert.co.y < floor:
            vert.co.y = floor
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=size[1] * 0.004)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=size[1] * 0.002)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.transform(Matrix.Translation((0, -floor, 0)))
    return _place(bm, center)


def mirror_x(pieces):
    out = []
    for piece in pieces:
        copy = piece.copy()
        copy.transform(Matrix.Diagonal((-1, 1, 1, 1)))
        bmesh.ops.reverse_faces(copy, faces=copy.faces[:])
        out.append(copy)
    return out


def railing(points, height=3.4, radius=0.14, spacing=4.0, mid=True, post_radius=None, closed=False):
    pts = [_vec(p) for p in points]
    if closed:
        pts.append(pts[0])
    up = Vector((0, 1, 0))
    post_radius = post_radius or radius * 1.3
    pieces = []
    posts = []
    for a, b in zip(pts, pts[1:]):
        pieces.append(rod(a + up * height, b + up * height, radius, seg=6, step=6.0))
        if mid:
            pieces.append(rod(a + up * height * 0.5, b + up * height * 0.5, radius * 0.8, seg=6, step=6.0))
        count = max(1, round((b - a).length / spacing))
        for i in range(count + 1):
            point = a.lerp(b, i / count)
            if all((point - q).length > 0.5 for q in posts):
                posts.append(point)
    for point in posts:
        pieces.append(rod(point - up * 0.1, point + up * (height + radius * 0.6), post_radius, seg=6))
    return pieces


def ladder(bottom, height, width=2.0, rung=1.0, facing=(0, 0, -1), stile=0.22):
    base = _vec(bottom)
    side = Vector((0, 1, 0)).cross(_vec(facing)).normalized()
    pieces = []
    for sign in (-1, 1):
        foot = base + side * sign * width / 2
        pieces.append(beam(foot, foot + Vector((0, height, 0)), stile, stile * 0.6, up=_vec(facing)))
    count = int(height / rung)
    for i in range(1, count + 1):
        y = i * rung - rung / 2
        a = base + side * (-width / 2) + Vector((0, y, 0))
        b = base + side * (width / 2) + Vector((0, y, 0))
        pieces.append(beam(a, b, stile * 0.6, stile * 0.55, up=(0, 1, 0)))
    return pieces


def stairs(bottom, top, width, steps=None, tread=0.35, stringer=0.3):
    a, b = _vec(bottom), _vec(top)
    rise = b.y - a.y
    flat = Vector((b.x - a.x, 0, b.z - a.z))
    count = steps or max(2, int(round(rise / 0.9)))
    forward = flat.normalized()
    side = forward.cross(Vector((0, 1, 0))).normalized()
    run = flat.length / count
    pieces = []
    for i in range(count):
        centre = a + forward * (run * (i + 0.5)) + Vector((0, rise * (i + 1) / count - tread / 2, 0))
        size_matrix = Matrix((side, Vector((0, 1, 0)), -forward)).transposed()
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bm.transform(Matrix.Diagonal((width, tread, run + 0.12, 1.0)))
        bm.transform(size_matrix.to_4x4())
        bm.transform(Matrix.Translation(centre))
        pieces.append(bm)
    for sign in (-1, 1):
        offset = side * sign * (width / 2 + stringer / 2 - 0.05)
        pieces.append(beam(a + offset + Vector((0, 0.1, 0)), b + offset + Vector((0, -0.2, 0)), stringer, 0.9, up=(0, 1, 0)))
    return pieces


def wheel(center, radius, width, axis="X", seg=20):
    tire = lathe([(radius * 0.58, -width / 2), (radius * 0.92, -width / 2), (radius, -width * 0.32), (radius, width * 0.32), (radius * 0.92, width / 2), (radius * 0.58, width / 2)], center=center, axis=axis, seg=seg, closed=True)
    rim = [cyl(center, radius * 0.62, width * 0.62, axis=axis, seg=seg), cyl(center, radius * 0.22, width * 0.8, axis=axis, seg=10)]
    return tire, rim


class Part:
    def __init__(self, model, name, key, color=None, material=None, collide="Boxes", motion=None, axis=None, pivot=None, travel=0, union=True, transparency=0.0, shadow=None, qa_allow=None, sharp=None, paint=None, texture=None):
        self.model = model
        self.name = name
        self.material, self.color = palette(key, color, material)
        self.key = key
        self.collide = collide
        self.motion = motion
        self.axis = axis
        self.pivot = pivot
        self.travel = travel
        self.union = union
        self.transparency = transparency
        self.shadow = shadow
        self.qa_allow = qa_allow
        self.sharp = sharp
        self.paint = paint
        self.texture = texture
        self.pieces = []
        self.cutters = []

    def add(self, *pieces):
        for piece in pieces:
            if isinstance(piece, (list, tuple)):
                self.add(*piece)
            else:
                self.pieces.append(piece)
        return self

    def cut(self, *pieces):
        for piece in pieces:
            if isinstance(piece, (list, tuple)):
                self.cut(*piece)
            else:
                self.cutters.append(piece)
        return self


class Model:
    def __init__(self, name):
        self.name = name
        self.parts = []
        self.markers = {}
        self.boxes = []
        self.meta = {}

    def part(self, name, key, **options):
        part = Part(self, name, key, **options)
        self.parts.append(part)
        return part

    def marker(self, name, position, look=(0, 0, -1), up=(0, 1, 0)):
        self.markers[name] = (tuple(float(v) for v in position), tuple(float(v) for v in look), tuple(float(v) for v in up))

    def collide(self, owner, center, size, rot=None):
        matrix = _rotation(rot)
        self.boxes.append((owner, tuple(float(v) for v in center), tuple(float(v) for v in size), [round(matrix[r][c], 6) for r in range(3) for c in range(3)]))

    def collide_span(self, owner, low, high):
        low, high = _vec(low), _vec(high)
        self.collide(owner, (low + high) / 2, high - low)

    def collide_beam(self, owner, a, b, width, height=None):
        a, b = _vec(a), _vec(b)
        forward = (b - a).normalized()
        upv = Vector((0, 1, 0)) if abs(forward.y) < 0.98 else Vector((1, 0, 0))
        side = forward.cross(upv).normalized()
        top = side.cross(forward).normalized()
        matrix = Matrix((side, top, -forward)).transposed()
        self.boxes.append((owner, tuple((a + b) / 2), (width, height or width, (b - a).length), [round(matrix[r][c], 6) for r in range(3) for c in range(3)]))


REGISTRY = {}


def model(function):
    REGISTRY[function.__name__] = function
    return function


def _material(key, material, color):
    name = f"{key}" if palette(key) == (material, color) else f"{key}_{material}_{'%02X%02X%02X' % color}"
    existing = bpy.data.materials.get(name)
    if existing:
        return existing
    made = bpy.data.materials.new(name)
    linear = [((c / 255) ** 2.2) for c in color]
    made.diffuse_color = (*linear, 1.0)
    return made


def _paint_material(mesh, paint):
    mesh.update()
    layer = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    values = np.empty((len(mesh.loops), 4), dtype=np.float32)
    for face in mesh.polygons:
        for index in face.loop_indices:
            point = mesh.vertices[mesh.loops[index].vertex_index].co
            rgb = paint(point, face.center, face.normal)
            values[index] = (*(min(255, max(0, channel)) / 255 for channel in rgb), 1.0)
    layer.data.foreach_set("color_srgb", values.ravel())
    mesh.color_attributes.active_color = layer
    mesh.color_attributes.render_color_index = mesh.color_attributes.find(layer.name)
    material = bpy.data.materials.get("PaintedVertices")
    if not material:
        material = bpy.data.materials.new("PaintedVertices")
        material.use_nodes = True
        nodes = material.node_tree.nodes
        attribute = nodes.new("ShaderNodeVertexColor")
        attribute.layer_name = layer.name
        shader = nodes.get("Principled BSDF")
        shader.inputs["Roughness"].default_value = .48
        material.node_tree.links.new(attribute.outputs["Color"], shader.inputs["Base Color"])
    return material


def _texture_material(image):
    material = bpy.data.materials.get(image.name)
    if material:
        return material
    material = bpy.data.materials.new(image.name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image
    texture.interpolation = "Linear"
    nodes.active = texture
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .72
    shader.inputs["Specular IOR Level"].default_value = .22
    material.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    return material


def _object(name, bm, collection):
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    return obj


def _union(name, pieces, scratch):
    if len(pieces) == 1:
        return _object(name, pieces[0], scratch)
    base = _object(name, pieces[0], scratch)
    operands = bpy.data.collections.new(name + "_ops")
    for index, piece in enumerate(pieces[1:]):
        _object(f"{name}_op{index}", piece, operands)
    modifier = base.modifiers.new("Union", "BOOLEAN")
    modifier.operation = "UNION"
    modifier.operand_type = "COLLECTION"
    modifier.collection = operands
    modifier.solver = "MANIFOLD"
    depsgraph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(base.evaluated_get(depsgraph))
    if len(mesh.polygons) == 0:
        bpy.data.meshes.remove(mesh)
        modifier.solver = "EXACT"
        depsgraph = bpy.context.evaluated_depsgraph_get()
        mesh = bpy.data.meshes.new_from_object(base.evaluated_get(depsgraph))
    old = base.data
    base.modifiers.clear()
    base.data = mesh
    bpy.data.meshes.remove(old)
    for obj in list(operands.objects):
        data = obj.data
        bpy.data.objects.remove(obj)
        bpy.data.meshes.remove(data)
    bpy.data.collections.remove(operands)
    return base


def _subtract(base, cutters, scratch):
    operands = bpy.data.collections.new(base.name + "_cut")
    for index, piece in enumerate(cutters):
        _object(f"{base.name}_cut{index}", piece, operands)
    modifier = base.modifiers.new("Cut", "BOOLEAN")
    modifier.operation = "DIFFERENCE"
    modifier.operand_type = "COLLECTION"
    modifier.collection = operands
    modifier.solver = "MANIFOLD"
    depsgraph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(base.evaluated_get(depsgraph))
    old = base.data
    base.modifiers.clear()
    base.data = mesh
    bpy.data.meshes.remove(old)
    for obj in list(operands.objects):
        data = obj.data
        bpy.data.objects.remove(obj)
        bpy.data.meshes.remove(data)
    bpy.data.collections.remove(operands)


def _join(name, pieces, scratch):
    merged = bmesh.new()
    for piece in pieces:
        mesh = bpy.data.meshes.new("_tmp")
        piece.to_mesh(mesh)
        piece.free()
        merged.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
    return _object(name, merged, scratch)


def _clean(obj, sharp=None):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=0.02)
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    straight = []
    for vert in bm.verts:
        if len(vert.link_edges) == 2 and len(set(vert.link_faces)) == 2 and all(len(edge.link_faces) == 2 for edge in vert.link_edges):
            a, b = (edge.other_vert(vert).co - vert.co for edge in vert.link_edges)
            if a.length > 1e-6 and b.length > 1e-6 and a.normalized().dot(b.normalized()) < -0.9999:
                straight.append(vert)
    if straight:
        bmesh.ops.dissolve_verts(bm, verts=straight)
    bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.shade_smooth()
    obj.data.set_sharp_from_angle(angle=math.radians(sharp) if sharp is not None else SHARP_ANGLE)


def build(spec_name, collection, scratch):
    function = REGISTRY[spec_name]
    m = Model(spec_name)
    function(m)
    data = {"Parts": {}, "Markers": {}, "Boxes": [], "Meta": dict(m.meta)}
    objects = []
    for part in m.parts:
        if not part.pieces:
            raise ValueError(f"{spec_name}.{part.name} has no geometry")
        name = f"{spec_name}_{part.name}"
        obj = (_union if part.union else _join)(name, part.pieces, scratch)
        if part.cutters:
            _subtract(obj, part.cutters, scratch)
        if len(obj.data.polygons) == 0:
            raise ValueError(f"{spec_name}.{part.name} is empty after booleans")
        _clean(obj, part.sharp)
        if part.texture:
            material = _texture_material(part.texture)
        elif part.paint:
            material = _paint_material(obj.data, part.paint)
        else:
            material = _material(part.key, part.material, part.color)
        obj.data.transform(TO_BLENDER)
        obj.data.update()
        scratch.objects.unlink(obj)
        collection.objects.link(obj)
        obj.data.materials.clear()
        obj.data.materials.append(material)
        if part.qa_allow:
            obj["qa_allow"] = part.qa_allow
        points = np.empty(len(obj.data.vertices) * 3)
        obj.data.vertices.foreach_get("co", points)
        points = points.reshape(-1, 3)
        roblox = np.stack((-points[:, 0], points[:, 2], points[:, 1]), axis=1)
        low, high = roblox.min(axis=0), roblox.max(axis=0)
        triangles = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        entry = {
            "Material": part.material,
            "Color": [255, 255, 255] if part.paint or part.texture else list(part.color),
            "Collide": part.collide,
            "Center": [round(float(v), 4) for v in (low + high) / 2],
            "Size": [round(float(v), 4) for v in high - low],
            "Triangles": triangles,
        }
        if part.motion:
            entry["Motion"] = part.motion
            entry["Axis"] = [float(v) for v in _vec(part.axis).normalized()]
            entry["Pivot"] = [float(v) for v in part.pivot]
            entry["Range"] = float(part.travel)
        if part.transparency:
            entry["Transparency"] = part.transparency
        if part.texture:
            entry["Texture"] = part.texture.name
        shadow = part.shadow if part.shadow is not None else max(high - low) >= 3.5
        entry["Shadow"] = bool(shadow)
        data["Parts"][part.name] = entry
        objects.append(obj)
    for name, (position, look, up) in m.markers.items():
        data["Markers"][name] = {"Position": list(position), "Look": list(look), "Up": list(up)}
    for owner, center, size, rot in m.boxes:
        if owner not in data["Parts"]:
            raise ValueError(f"{spec_name}: collision owner {owner} is not a part")
        data["Boxes"].append({"Owner": owner, "Center": list(center), "Size": list(size), "Rotation": list(rot)})
    points = np.concatenate([np.array([[*d["Center"]]]) - np.array(d["Size"]) / 2 for d in data["Parts"].values()] + [np.array([[*d["Center"]]]) + np.array(d["Size"]) / 2 for d in data["Parts"].values()])
    data["Size"] = [round(float(v), 3) for v in points.max(axis=0) - points.min(axis=0)]
    data["Triangles"] = sum(d["Triangles"] for d in data["Parts"].values())
    return objects, data


def load_module(path):
    name = os.path.splitext(os.path.basename(path))[0]
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "NONE"
    scene.unit_settings.scale_length = 1.0
    return scene


def qa(objects, label):
    module = load_module(os.path.join(ROOT, "scripts", "qa-models.py"))
    return module.check(objects, label)


def preview(groups, path, columns=None, cell_px=420, elevation=25, azimuth=-35):
    scene = bpy.context.scene
    names = sorted(groups)
    if not names:
        return
    columns = columns or min(6, len(names))
    rows = math.ceil(len(names) / columns)
    rotation = Matrix.Rotation(math.radians(elevation), 4, "X") @ Matrix.Rotation(math.radians(azimuth), 4, "Z")
    created = []
    for index, name in enumerate(names):
        objects = groups[name]
        corners = [obj.matrix_world @ Vector(c) for obj in objects for c in obj.bound_box]
        low = Vector([min(c[i] for c in corners) for i in range(3)])
        high = Vector([max(c[i] for c in corners) for i in range(3)])
        centre = (low + high) / 2
        radius = max((high - low).length / 2, 0.01)
        column, row = index % columns, index // columns
        place = Matrix.Translation(((column - (columns - 1) / 2) * 2.3, 0, ((rows - 1) / 2 - row) * 2.3))
        offset = place @ Matrix.Scale(1 / radius, 4) @ rotation @ Matrix.Translation(-centre)
        for obj in objects:
            copy = bpy.data.objects.new(f"_P_{obj.name}", obj.data)
            copy.matrix_world = offset @ obj.matrix_world
            scene.collection.objects.link(copy)
            created.append(copy)
    hidden = [obj for obj in scene.objects if obj not in created and not obj.hide_render]
    for obj in hidden:
        obj.hide_render = True
    camera_data = bpy.data.cameras.new("_P_Camera")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 2.3 * max(columns, rows)
    camera = bpy.data.objects.new("_P_Camera", camera_data)
    camera.rotation_euler = (math.pi / 2, 0, 0)
    camera.location = (0, -20, 0)
    scene.collection.objects.link(camera)
    scene.camera = camera
    render = scene.render
    render.engine = "BLENDER_WORKBENCH"
    render.resolution_x = columns * cell_px
    render.resolution_y = rows * cell_px
    render.resolution_percentage = 100
    render.filepath = str(path)
    scene.view_settings.view_transform = "Standard"
    shading = scene.display.shading
    shading.light = "STUDIO"
    shading.color_type = "VERTEX" if all(len(o.data.color_attributes) for group in groups.values() for o in group) else "MATERIAL"
    shading.show_cavity = True
    shading.cavity_type = "BOTH"
    shading.show_backface_culling = True
    shading.show_shadows = True
    scene.display.render_aa = "8"
    if scene.world is None:
        scene.world = bpy.data.worlds.new("_P_World")
    scene.world.color = (0.32, 0.34, 0.4)
    bpy.ops.render.render(write_still=True)
    for obj in created:
        bpy.data.objects.remove(obj)
    bpy.data.objects.remove(camera)
    bpy.data.cameras.remove(camera_data)
    for obj in hidden:
        obj.hide_render = False
    print(f"[preview] {path}", flush=True)


def build_batch(batch_path, out_blend, names=None, preview_path=None, finish=None):
    scene = reset_scene()
    REGISTRY.clear()
    load_module(batch_path)
    wanted = [n for n in REGISTRY if not names or n in names]
    scratch = bpy.data.collections.new("_scratch")
    scene.collection.children.link(scratch)
    groups = {}
    kit = {}
    for name in wanted:
        collection = bpy.data.collections.new(name)
        scene.collection.children.link(collection)
        objects, data = build(name, collection, scratch)
        if finish is not None:
            objects = finish(name, objects, data)
        groups[name] = objects
        kit[name] = data
        print(f"[model] {name}: {len(objects)} meshes, {data['Triangles']} triangles, {data['Size'][0]:.1f} x {data['Size'][1]:.1f} x {data['Size'][2]:.1f}", flush=True)
    bpy.data.collections.remove(scratch)
    label = os.path.splitext(os.path.basename(batch_path))[0]
    problems = qa([o for objects in groups.values() for o in objects], label)
    if preview_path:
        preview(groups, preview_path)
    bpy.ops.wm.save_as_mainfile(filepath=out_blend, compress=True)
    with open(os.path.splitext(out_blend)[0] + ".json", "w", encoding="utf-8") as handle:
        json.dump(kit, handle, indent=1, sort_keys=True)
    return problems
