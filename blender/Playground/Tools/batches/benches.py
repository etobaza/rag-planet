import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

from propkit import box, mirror_x, model

SOURCE = Path(__file__).resolve().parents[2] / "Source" / "Tripo"
VOXEL = .03
GRID = .8
LONG = 1.2
SHORT = .025

BENCH_SCALE = (7.0, 5.46, 7.0)
FRAME_INNER = 2.76
SEAT_TOP = 2.0
SEAT_BED = 1.58
SLAT_END = 3.05
BACK_END = 3.0
SEAT_SLATS = (.36, -.18, -.72)
BACK_SLATS = ((2.49, .48), (3.08, .615), (3.67, .75))
BACK_LEAN = 12.3

LOG_SCALE = (8.2, 9.17, 9.17)
LOG_BOTTOM = .27
LOG_SEAT = 1.6
LOG_LIP = .15
LOG_END = 4.0
END_GRAIN = .14
CRADLE_SCALE = (8.0, 9.8, 8.1)
CRADLE_DROP = .06
CRADLE_DEPTH = 1.2
CRADLE_GRAIN = .16


def islands(bm):
    seen = set()
    for face in bm.faces:
        if face in seen:
            continue
        island, stack = [], [face]
        seen.add(face)
        while stack:
            current = stack.pop()
            island.append(current)
            for edge in current.edges:
                for other in edge.link_faces:
                    if other not in seen:
                        seen.add(other)
                        stack.append(other)
        points = [v.co for f in island for v in f.verts]
        yield island, Vector([min(p[i] for p in points) for i in range(3)]), Vector([max(p[i] for p in points) for i in range(3)])


def tripo(name, keep, scale, offset=(0, 0, 0)):
    before = {kind: set(getattr(bpy.data, kind)) for kind in ("objects", "meshes", "materials", "images")}
    bpy.ops.import_scene.gltf(filepath=str(SOURCE / f"{name}.glb"))
    source = bmesh.new()
    for obj in set(bpy.data.objects) - before["objects"]:
        if obj.type == "MESH":
            data = obj.data.copy()
            data.transform(obj.matrix_world)
            source.from_mesh(data)
            bpy.data.meshes.remove(data)
    for kind, existing in before.items():
        collection = getattr(bpy.data, kind)
        for block in set(collection) - existing:
            collection.remove(block)
    bmesh.ops.remove_doubles(source, verts=source.verts[:], dist=1e-5)
    picked = set()
    for island, low, high in list(islands(source)):
        if keep(low, high, len(island)):
            picked.update(island)
    bmesh.ops.delete(source, geom=[f for f in source.faces if f not in picked], context="FACES")
    sx, sy, sz = scale
    source.transform(Matrix.Translation(offset) @ Matrix(((sx, 0, 0), (0, 0, sz), (0, -sy, 0))).to_4x4())
    return source


def _temporary(bm):
    mesh = bpy.data.meshes.new("_tripo")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("_tripo", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _apply(obj, kind, **settings):
    modifier = obj.modifiers.new(kind, kind)
    for key, value in settings.items():
        setattr(modifier, key, value)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph))
    old = obj.data
    obj.modifiers.remove(modifier)
    obj.data = mesh
    bpy.data.meshes.remove(old)


def _finish(obj):
    result = bmesh.new()
    result.from_mesh(obj.data)
    data = obj.data
    bpy.data.objects.remove(obj)
    bpy.data.meshes.remove(data)
    return result


def solid(bm, triangles):
    obj = _temporary(bm)
    _apply(obj, "REMESH", mode="VOXEL", voxel_size=VOXEL, adaptivity=0)
    shell = _finish(obj)
    found = list(islands(shell))
    inner = set()
    for island, low, high in found:
        if any(other is not island and all(outer_low[i] <= low[i] and high[i] <= outer_high[i] for i in range(3))
               for other, outer_low, outer_high in found):
            inner.update(island)
    bmesh.ops.delete(shell, geom=list(inner), context="FACES")
    obj = _temporary(shell)
    _apply(obj, "DECIMATE", ratio=min(1.0, triangles / sum(len(p.vertices) - 2 for p in obj.data.polygons)))
    return _finish(obj)


def piece(source, *cutters):
    obj = _temporary(source.copy())
    operands = bpy.data.collections.new("_carve")
    for cutter in cutters:
        mesh = bpy.data.meshes.new("_cutter")
        cutter.to_mesh(mesh)
        cutter.free()
        operands.objects.link(bpy.data.objects.new("_cutter", mesh))
    _apply(obj, "BOOLEAN", operation="DIFFERENCE", operand_type="COLLECTION", collection=operands, solver="MANIFOLD")
    for cutter in list(operands.objects):
        data = cutter.data
        bpy.data.objects.remove(cutter)
        bpy.data.meshes.remove(data)
    bpy.data.collections.remove(operands)
    result = _finish(obj)
    bmesh.ops.triangulate(result, faces=result.faces[:])
    long = [e for e in result.edges if e.calc_length() > LONG]
    while long:
        bmesh.ops.subdivide_edges(result, edges=long, cuts=1)
        bmesh.ops.triangulate(result, faces=result.faces[:])
        long = [e for e in result.edges if e.calc_length() > LONG]
    tidy(result)
    return result


def tidy(bm):
    collapsed = True
    while collapsed:
        collapsed = False
        for edge in sorted((e for e in bm.edges if e.calc_length() < SHORT), key=lambda e: e.calc_length()):
            if not edge.is_valid:
                continue
            a, b = edge.verts
            ring = {e.other_vert(a) for e in a.link_edges} & {e.other_vert(b) for e in b.link_edges}
            if len(ring) == 2 and all(len(f.verts) == 3 for f in edge.link_faces):
                bmesh.ops.pointmerge(bm, verts=[a, b], merge_co=(a.co + b.co) / 2)
                collapsed = True


def span(low, high, step=GRID):
    cutter = bmesh.new()
    bmesh.ops.create_cube(cutter, size=1.0)
    cutter.transform(Matrix.Translation([(a + b) / 2 for a, b in zip(low, high)]) @ Matrix.Diagonal([b - a for a, b in zip(low, high)] + [1]))
    for axis in range(3):
        normal = [0, 0, 0]
        normal[axis] = 1
        position = math.ceil(low[axis] / step) * step
        while position < high[axis]:
            point = [0, 0, 0]
            point[axis] = position
            bmesh.ops.bisect_plane(cutter, geom=cutter.verts[:] + cutter.edges[:] + cutter.faces[:], dist=1e-5, plane_co=point, plane_no=normal)
            position += step
    return cutter


@model
def Bench(m):
    frame = solid(tripo("Bench", lambda low, high, faces: faces > 1000, BENCH_SCALE), 3200)
    bed = (SEAT_SLATS[-1] - .25, SEAT_SLATS[0] + .25)
    end = piece(frame, span((-4, 1.0, -2), (FRAME_INNER, 2.45, 2)), span((-4, -1, -2), (0, 5, 2)),
                span((2.6, SEAT_BED, bed[0]), (SLAT_END, SEAT_TOP, bed[1])))
    frame.free()
    slats = m.part("Slats", "Wood", material="WoodPlanks", color=(160, 112, 70), sharp=50)
    for z in SEAT_SLATS:
        slats.add(box((0, (SEAT_TOP + SEAT_BED) / 2, z), (2 * SLAT_END, SEAT_TOP - SEAT_BED, .5), bevel=.06, split=False))
    for y, z in BACK_SLATS:
        slats.add(box((0, y, z), (2 * BACK_END, .42, .34), bevel=.06, rot=(BACK_LEAN, 0, 0), split=False))
    frames = m.part("Frame", "SteelDark", material="Metal", color=(38, 64, 46), sharp=60)
    frames.add(end, mirror_x([end]))
    frames.add(box((0, SEAT_BED - .13, -.89), (5.7, .26, .18), bevel=.05), box((0, 1.75, .8), (5.7, .34, .36), bevel=.06))
    m.collide("Slats", (0, SEAT_TOP - .15, -.18), (7.0, .3, 1.9))
    m.collide("Slats", (0, 3.1, .7), (7.0, 1.9, .5), rot=(BACK_LEAN, 0, 0))
    m.collide("Frame", (0, .85, -.1), (6.9, 1.7, 2.6))
    for x in (-3.05, 3.05):
        m.collide("Frame", (x, 2.3, -.45), (.6, 1.2, 2.1))
    m.marker("Seat1", (-1.6, SEAT_TOP, -.1))
    m.marker("Seat2", (1.6, SEAT_TOP, -.1))


def slab(source, axis, value, depth, stretch=()):
    source.normal_update()
    sign = 1 if depth > 0 else -1
    cap = {f for f in source.faces if f.normal[axis] * sign > .95 and all(abs(v.co[axis] - value) < .02 for v in f.verts)}
    result = bmesh.new()
    layers = ({}, {})
    for face in cap:
        for layer, offset, order in ((0, 0, reversed), (1, depth, list)):
            corners = []
            for vert in order(face.verts):
                if vert not in layers[layer]:
                    co = vert.co.copy()
                    co[axis] = value + offset
                    for along, edge, target in stretch:
                        if abs(co[along] - edge) < .005:
                            co[along] = target
                    layers[layer][vert] = result.verts.new(co)
                corners.append(layers[layer][vert])
            result.faces.new(corners)
        for edge in face.edges:
            if sum(other in cap for other in edge.link_faces) == 1:
                a, b = edge.verts
                result.faces.new((layers[0][a], layers[0][b], layers[1][b], layers[1][a]))
    bmesh.ops.recalc_face_normals(result, faces=result.faces[:])
    return result


@model
def LogBench(m):
    lift = (0, LOG_BOTTOM - .05 * LOG_SCALE[2], 0)
    trunk = solid(tripo("LogBench", lambda low, high, faces: high.z > .1, LOG_SCALE, lift), 1600)
    cradles = solid(tripo("LogBench", lambda low, high, faces: high.z < .1 and faces > 1000, CRADLE_SCALE,
                          (0, -CRADLE_DROP, 0)), 700)
    body, end, grain = LOG_SEAT - LOG_LIP, LOG_END - END_GRAIN, CRADLE_DEPTH - CRADLE_GRAIN
    log = piece(trunk, span((-5, body, -2), (5, 3, 2)), span((-5, -1, -2), (-end, 3, 2)), span((end, -1, -2), (5, 3, 2)))
    feet = piece(cradles, span((-4, -1, -2), (4, 2, -grain)), span((-4, -1, grain), (4, 2, 2)), span((-4, -1, -2), (4, 0, 2)))
    trunk.free()
    cradles.free()
    m.part("Seat", "Wood", color=(196, 160, 112), collide="None", union=False, sharp=60).add(
        slab(log, 1, body, LOG_LIP, ((0, end, LOG_END), (0, -end, -LOG_END))))
    m.part("Ends", "Wood", color=(196, 160, 112), collide="None", shadow=False, union=False, sharp=60).add(
        slab(log, 0, end, END_GRAIN), slab(log, 0, -end, -END_GRAIN),
        slab(feet, 2, grain, CRADLE_GRAIN), slab(feet, 2, -grain, -CRADLE_GRAIN))
    m.part("Log", "Bark", color=(110, 82, 56), union=False, sharp=60).add(log)
    m.part("Cradles", "Bark", color=(96, 70, 48), collide="None", union=False, sharp=60).add(feet)
    m.collide("Log", (0, LOG_SEAT / 2, 0), (2 * LOG_END, LOG_SEAT, 2.2))
    m.marker("Seat1", (-1.8, LOG_SEAT, 0))
    m.marker("Seat2", (1.8, LOG_SEAT, 0))
