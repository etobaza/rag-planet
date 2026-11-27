import argparse
import math
import sys
import time
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

FLUSH_GAP = 0.12
SELF_GAP = 0.02
FACE_SAMPLES = 3000
PAIR_SAMPLES = 1000
VERTEX_LIMIT = 20000
COLLISION_COLLECTION = "Collision"
RAYS = tuple(Vector(d).normalized() for d in ((0.5731, 0.6012, 0.5568), (-0.6211, 0.2433, 0.7449), (0.1873, -0.8812, 0.4342)))
NOTES = ("buried",)
CHECKS = ("open", "nonmanifold", "normals", "degenerate", "sliver", "islands", "notch", "zfight", "gap", "poke", "buried", "color")


class Shape:
    def __init__(self, obj, depsgraph, group):
        self.name = obj.name
        self.group = group
        self.allow = {key.strip() for key in str(obj.get("qa_allow", "")).split(",") if key.strip()}
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        try:
            self.inactive_color = len(mesh.color_attributes) > 0 and mesh.color_attributes.render_color_index < 0
            self.bm = bmesh.new()
            self.bm.from_mesh(mesh)
        finally:
            evaluated.to_mesh_clear()
        bm = self.bm
        bm.transform(obj.matrix_world)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.normal_update()
        bm.verts.ensure_lookup_table()
        bm.faces.ensure_lookup_table()
        bm.verts.index_update()
        bm.faces.index_update()
        self.points = np.array([v.co[:] for v in bm.verts], dtype=np.float64)
        self.triangles = np.array([[v.index for v in f.verts] for f in bm.faces], dtype=np.int64).reshape(-1, 3)
        corners = self.points[self.triangles]
        cross = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
        doubled = np.linalg.norm(cross, axis=1)
        self.areas = doubled / 2
        self.normals = cross / np.maximum(doubled, 1e-12)[:, None]
        self.centers = corners.mean(axis=1)
        self.center_vectors = [Vector(c) for c in self.centers]
        self.normal_vectors = [Vector(n) for n in self.normals]
        self.lo = self.points.min(axis=0)
        self.hi = self.points.max(axis=0)
        self.size = max(float(np.linalg.norm(self.hi - self.lo)), 1e-6)
        self.area = float(self.areas.sum())
        self.closed = all(len(e.link_faces) == 2 for e in bm.edges)
        self.tree = BVHTree.FromBMesh(bm)
        self.islands = face_islands(bm)
        self.island = np.zeros(len(self.points), dtype=np.int64)
        self.island_sizes = np.zeros(len(self.islands))
        for number, faces in enumerate(self.islands):
            members = self.triangles[faces].ravel()
            self.island[members] = number
            self.island_sizes[number] = np.linalg.norm(self.points[members].max(axis=0) - self.points[members].min(axis=0))
        self.piece = float(self.island_sizes.max()) if len(self.islands) else self.size

    def allows(self, key):
        return key in self.allow


def face_islands(bm):
    seen = np.zeros(len(bm.faces), dtype=bool)
    groups = []
    for face in bm.faces:
        if seen[face.index]:
            continue
        seen[face.index] = True
        stack = [face]
        group = []
        while stack:
            current = stack.pop()
            group.append(current.index)
            for edge in current.edges:
                for other in edge.link_faces:
                    if not seen[other.index]:
                        seen[other.index] = True
                        stack.append(other)
        groups.append(np.array(group, dtype=np.int64))
    return groups


def where(points):
    points = np.asarray(points, dtype=np.float64).reshape(-1, 3)[:64]
    if not len(points):
        return "?"
    x, y, z = points.mean(axis=0)
    return f"({x:.2f}, {y:.2f}, {z:.2f})"


def within(points, shape, pad=0.0):
    return np.all((points >= shape.lo - pad) & (points <= shape.hi + pad), axis=1)


def boxes_meet(a, b, pad):
    return bool(np.all(a.lo - pad <= b.hi) and np.all(b.lo - pad <= a.hi))


def strided(indices, limit):
    return indices[:: max(1, len(indices) // limit)]


def inside(tree, point):
    votes = 0
    for direction in RAYS:
        crossings = 0
        origin = Vector(point)
        for _ in range(32):
            hit = tree.ray_cast(origin, direction)
            if hit[0] is None:
                break
            crossings += 1
            origin = hit[0] + direction * 1e-4
        votes += crossings % 2
    return votes >= 2


def inspect(shape):
    found = []
    bm, size = shape.bm, shape.size
    open_edges = [e for e in bm.edges if len(e.link_faces) == 1]
    if open_edges:
        found.append(("open", f"{len(open_edges)} open edges (holes) near {where([e.verts[0].co[:] for e in open_edges])}; close the surface, or set qa_allow=open on an intended single-sided mesh"))
    crowded = [e for e in bm.edges if len(e.link_faces) > 2]
    if crowded:
        found.append(("nonmanifold", f"{len(crowded)} edges shared by 3+ faces near {where([e.verts[0].co[:] for e in crowded])}; merge or separate the overlapping pieces"))
    flipped = [e for e in bm.edges if len(e.link_loops) == 2 and e.link_loops[0].vert == e.link_loops[1].vert]
    if flipped:
        found.append(("normals", f"{len(flipped)} edges between faces with opposite winding near {where([e.verts[0].co[:] for e in flipped])}; recalculate normals outside"))
    corners = shape.points[shape.triangles]
    lengths = np.linalg.norm(corners - np.roll(corners, -1, axis=1), axis=2)
    longest = lengths.max(axis=1)
    height = 2 * shape.areas / np.maximum(longest, 1e-12)
    degenerate = (shape.areas < 1e-8) | (height < 1e-5)
    if degenerate.any():
        found.append(("degenerate", f"{int(degenerate.sum())} collapsed triangles near {where(shape.centers[degenerate])}; usually coincident boolean operands, offset them slightly"))
    slivers = ~degenerate & (longest > size * 0.25) & (height < size * 0.004)
    if slivers.any():
        found.append(("sliver", f"{int(slivers.sum())} long sliver triangles near {where(shape.centers[slivers])} (shading streaks); subdivide the flat face before cutting it, or move the cut"))
    boxes = []
    for faces in shape.islands:
        island_points = shape.points[shape.triangles[faces]].reshape(-1, 3)
        boxes.append((island_points.min(axis=0), island_points.max(axis=0)))
    crumbs = []
    inverted = []
    for number, faces in enumerate(shape.islands):
        if shape.areas[faces].sum() < shape.area * 0.004 and len(shape.islands) > 1:
            crumbs.append(shape.centers[faces[0]])
        if not all(len(e.link_faces) == 2 for i in faces for e in bm.faces[i].edges):
            continue
        tri = shape.points[shape.triangles[faces]]
        volume = np.einsum("ij,ij->i", tri[:, 0], np.cross(tri[:, 1], tri[:, 2])).sum()
        lo, hi = boxes[number]
        cavity = any(other != number and np.all(boxes[other][0] <= lo) and np.all(hi <= boxes[other][1]) for other in range(len(boxes)))
        if volume < 0 and not cavity:
            inverted.append(shape.centers[faces[0]])
    if crumbs:
        found.append(("islands", f"{len(crumbs)} tiny loose pieces near {where(crumbs)} (boolean leftovers or stray parts); delete them or join them to the body"))
    if inverted:
        found.append(("normals", f"{len(inverted)} closed pieces are inside out near {where(inverted)}; recalculate normals outside"))
    sharp = set()
    for edge in bm.edges:
        if len(edge.link_faces) != 2:
            continue
        a, b = edge.link_faces
        if a.normal.angle(b.normal, 0.0) > 2.3 and (b.calc_center_median() - a.calc_center_median()).dot(a.normal) > 0:
            sharp.add(edge)
    notches = []
    seen = set()
    for edge in sharp:
        if edge in seen:
            continue
        chain = [edge]
        seen.add(edge)
        stack = [edge]
        while stack:
            current = stack.pop()
            for vert in current.verts:
                for other in vert.link_edges:
                    if other in sharp and other not in seen:
                        seen.add(other)
                        chain.append(other)
                        stack.append(other)
        if len(chain) <= 4 and sum(e.calc_length() for e in chain) < size * 0.05:
            notches.append(chain[0].verts[0].co[:])
    if notches:
        found.append(("notch", f"{len(notches)} small V-shaped notches near {where(notches)} (dark chips where parts meet); align, overlap or cap the meeting parts"))
    flush = []
    for i in strided(np.arange(len(shape.triangles)), FACE_SAMPLES):
        centre, normal = shape.center_vectors[i], shape.normal_vectors[i]
        hit = shape.tree.ray_cast(centre + normal * SELF_GAP, -normal, 2 * SELF_GAP)
        if hit[0] is not None and hit[2] != i and hit[1].dot(normal) > 0.97:
            flush.append(shape.centers[i])
    if flush:
        found.append(("zfight", f"{len(flush)} sampled faces overlap another face of the same mesh within {SELF_GAP} studs near {where(flush)} (flicker); delete the duplicate or separate it"))
    if shape.inactive_color:
        found.append(("color", "has color attributes but none is set for render, so previews and exports show it white; make one the active render color"))
    return found


def hidden(point, hiders):
    return any(within(np.asarray(point)[None], shape)[0] and inside(shape.tree, point) for shape in hiders)


def separation(a, b):
    return min(FLUSH_GAP, max(0.02, 0.02 * min(a.size, b.size)))


def flush_between(a, b, hiders):
    gap = separation(a, b)
    step = max(1, len(a.triangles) // PAIR_SAMPLES)
    picked = np.arange(0, len(a.triangles), step)
    picked = picked[within(a.centers[picked], b, gap)]
    flush = 0.0
    points = []
    for i in picked:
        centre, normal = a.center_vectors[i], a.normal_vectors[i]
        hit = b.tree.ray_cast(centre + normal * gap, -normal, 2 * gap)
        if hit[0] is not None and hit[1].dot(normal) > 0.97 and not hidden(centre, hiders + ([b] if b.closed else [])):
            flush += a.areas[i] * step
            points.append(a.centers[i])
    if flush > 0.25 or flush / a.area > 0.01:
        return f"{flush:.2f} sq studs ({flush / a.area:.0%}) lie within {gap:.2f} studs of {b.name}, parallel and facing the same way, near {where(points)} (z-fighting flicker); separate them by more than {gap:.2f} studs or merge them"
    return None


def gap_between(a, b):
    limit = separation(a, b)
    low = max(0.002 * min(a.size, b.size), 0.003)
    best = (math.inf, None)
    for source, target in ((a, b), (b, a)):
        candidates = strided(np.flatnonzero(within(source.points, target, limit)), VERTEX_LIMIT)
        for i in candidates:
            hit = target.tree.find_nearest(Vector(source.points[i]), limit)
            if hit[0] is not None and hit[3] < best[0]:
                best = (hit[3], source.points[i])
    if low < best[0] < limit:
        return f"comes within {best[0]:.3f} studs of {b.name} at {where(best[1])} without touching (a visible hairline gap: it looks floating); sink it into {b.name} or keep more than {limit:.2f} studs apart"
    return None


def poke_and_bury(a, b, hiders):
    found = []
    reach_limit = 0.06 * a.size
    near = np.flatnonzero(within(a.points, b, reach_limit))
    if not len(near):
        return found
    inside_flags = np.zeros(len(a.points), dtype=bool)
    for i in near[within(a.points[near], b)]:
        inside_flags[i] = inside(b.tree, a.points[i])
    buried = np.all(inside_flags[a.triangles], axis=1)
    if buried.sum() >= max(100, 0.25 * len(a.triangles)):
        found.append(("buried", f"{int(buried.sum())} triangles are hidden inside {b.name} near {where(a.centers[buried])} (wasted budget); trim them if the budget is tight"))
    near_flags = np.zeros(len(a.points), dtype=bool)
    near_flags[near] = True
    far_islands = set(np.unique(a.island[~near_flags]).tolist())
    outside = {}
    for i in near:
        if not inside_flags[i]:
            hit = b.tree.find_nearest(Vector(a.points[i]), reach_limit)
            outside[int(i)] = hit[3] if hit[0] is not None else math.inf
    by_island = {}
    seen = set()
    verts = a.bm.verts
    for start in outside:
        if start in seen:
            continue
        seen.add(start)
        stack = [start]
        group = []
        far = False
        while stack:
            current = stack.pop()
            group.append(current)
            vert = verts[current]
            for edge in vert.link_edges:
                other = edge.other_vert(vert)
                if other.index in seen or inside_flags[other.index]:
                    continue
                offset = other.co - vert.co
                if b.tree.ray_cast(vert.co, offset.normalized(), offset.length)[0] is not None:
                    continue
                if not near_flags[other.index]:
                    far = True
                    continue
                seen.add(other.index)
                stack.append(other.index)
        reach = math.inf if far else max(outside[i] for i in group)
        by_island.setdefault(int(a.island[start]), []).append((reach, group))
    for island, entries in by_island.items():
        entries.sort(key=lambda entry: entry[0])
        if island in far_islands:
            deepest = math.inf
        elif len(entries) > 1:
            deepest = entries[-1][0]
            entries = entries[:-1]
        else:
            continue
        piece = a.island_sizes[island]
        for reach, group in entries:
            if 0.002 * piece < reach < min(0.06 * piece, 0.25 * deepest) and not hidden(a.points[group].mean(axis=0), hiders):
                found.append(("poke", f"pokes through {b.name}: a short stub sticks out its far side at {where(a.points[group])}; shorten it to end inside {b.name}, or cap it"))
                return found
    return found


def group_of(obj, scene):
    for collection in scene.collection.children:
        if obj.name in collection.all_objects:
            return collection.name
    return None


def check(objects, label="model", part=0, parts=1):
    started = time.perf_counter()
    scene = bpy.context.scene
    depsgraph = bpy.context.evaluated_depsgraph_get()
    groups = sorted({group_of(obj, scene) or "" for obj in objects})
    shapes = []
    for obj in objects:
        group = group_of(obj, scene)
        if obj.type == "MESH" and len(obj.data.polygons) and groups.index(group or "") % parts == part:
            shapes.append(Shape(obj, depsgraph, group))
    problems = []

    notes = []

    def report(shape, key, message, other=None):
        if not shape.allows(key) and not (other and other.allows(key)):
            (notes if key in NOTES else problems).append(f"{shape.name}: {message}")

    for shape in shapes:
        unknown = sorted(shape.allow - set(CHECKS))
        if unknown:
            problems.append(f"{shape.name}: qa_allow has unknown keys {', '.join(unknown)}; valid keys are {', '.join(CHECKS)}")
        for key, message in inspect(shape):
            report(shape, key, message)
    closed_by_group = {}
    for shape in shapes:
        closed_by_group.setdefault(shape.group, [])
        if shape.closed:
            closed_by_group[shape.group].append(shape)
    for i, a in enumerate(shapes):
        for b in shapes[i + 1 :]:
            if a.group != b.group or not boxes_meet(a, b, FLUSH_GAP):
                continue
            pairs = ((a, b), (b, a)) if a.size <= b.size else ((b, a), (a, b))
            hiders = [s for s in closed_by_group[a.group] if s is not a and s is not b and boxes_meet(s, a, 0) and boxes_meet(s, b, 0)]
            flickers = False
            for first, second in pairs:
                message = flush_between(first, second, hiders)
                if message:
                    report(first, "zfight", message, second)
                    flickers = True
                    break
            if a.tree.overlap(b.tree):
                for first, second in pairs:
                    if second.closed and first.piece <= 2 * second.piece:
                        for key, message in poke_and_bury(first, second, hiders):
                            report(first, key, message, second)
            elif not flickers:
                message = gap_between(*pairs[0])
                if message:
                    report(pairs[0][0], "gap", message, pairs[0][1])
    for note in notes:
        print(f"[note] {label} {note}", flush=True)
    for problem in problems:
        print(f"[defect] {label} {problem}", flush=True)
    if shapes:
        extent = np.max([s.hi for s in shapes], axis=0) - np.min([s.lo for s in shapes], axis=0)
        triangles = sum(len(s.triangles) for s in shapes)
        print(f"[qa] {label}: {len(shapes)} meshes, {triangles} triangles, {extent[0]:.2f} x {extent[2]:.2f} x {extent[1]:.2f} studs (X, height, Z), checked in {time.perf_counter() - started:.2f}s", flush=True)
    for shape in shapes:
        shape.bm.free()
    print(f"[defects] {label}: {len(problems)}", flush=True)
    return problems


def view_matrix(elevation, azimuth):
    return Matrix.Rotation(math.radians(elevation), 4, "X") @ Matrix.Rotation(math.radians(azimuth), 4, "Z")


def review_lighting(scene):
    world = bpy.data.worlds.new("_QA_LitWorld")
    if not world.use_nodes:
        world.use_nodes = True
    background = world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (0.18, 0.21, 0.26, 1)
    background.inputs["Strength"].default_value = 0.7
    scene.world = world
    lights = []
    for direction, energy in (((-3, -4, 6), 2.1), ((4, -5, 2), 1.0), ((2, 3, 4), 1.1), ((-2, -3, -4), 0.65)):
        data = bpy.data.lights.new("_QA_Sun", "SUN")
        data.energy = energy
        data.use_shadow = False
        light = bpy.data.objects.new("_QA_Sun", data)
        light.rotation_euler = (-Vector(direction)).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(light)
        lights.append(light)
    return world, lights


def sheet(objects, path, width=2400, materials=False):
    scene = bpy.context.scene
    depsgraph = bpy.context.evaluated_depsgraph_get()
    meshes = [obj for obj in objects if obj.type == "MESH" and len(obj.data.polygons)]
    if not meshes:
        return
    frozen = [(obj, bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph), preserve_all_data_layers=True, depsgraph=depsgraph)) for obj in meshes]
    vertex_colors = not materials and any(mesh.color_attributes.active_color for _, mesh in frozen)
    if vertex_colors:
        for _, mesh in frozen:
            if mesh.color_attributes.active_color:
                continue
            colors = mesh.color_attributes.new(name="_QA_Tint", type="FLOAT_COLOR", domain="CORNER")
            material = mesh.materials[0] if mesh.materials else None
            tint = material.diffuse_color if material else (1, 1, 1, 1)
            colors.data.foreach_set("color", np.tile(np.asarray(tint, dtype=np.float32), len(mesh.loops)))
            mesh.color_attributes.active_color = colors
    groups = {}
    for obj, mesh in frozen:
        local = np.empty(len(mesh.vertices) * 3)
        mesh.vertices.foreach_get("co", local)
        matrix = np.array(obj.matrix_world)
        groups.setdefault(group_of(obj, scene) or "", []).append((obj, mesh, local.reshape(-1, 3) @ matrix[:3, :3].T + matrix[:3, 3]))
    frames = []
    for name in sorted(groups):
        points = np.concatenate([entry[2] for entry in groups[name]])
        centre = (points.min(axis=0) + points.max(axis=0)) / 2
        frames.append((groups[name], centre, float(np.linalg.norm(points - centre, axis=1).max()) or 1.0))
    radius = 1.0 if materials else max(frame[2] for frame in frames)
    cell = radius * 2.2
    if len(frames) <= 6:
        last = view_matrix(-25, 145) if materials else view_matrix(90, 0)
        views = (view_matrix(25, -35), view_matrix(25, 145), view_matrix(0, 0), last)
        columns, rows = len(views), len(frames)
        slots = [(row, column, view) for row in range(rows) for column, view in enumerate(views)]
    else:
        columns = min(10, math.ceil(math.sqrt(len(frames) * 2)))
        rows = math.ceil(len(frames) / columns)
        slots = [(index // columns, index % columns, view_matrix(25, -35)) for index in range(len(frames))]
    created = []
    for row, column, rotation in slots:
        members, centre, _ = frames[row] if len(frames) <= 6 else frames[row * columns + column]
        place = Matrix.Translation(((column - (columns - 1) / 2) * cell, 0, ((rows - 1) / 2 - row) * cell))
        if materials:
            points = np.concatenate([entry[2] for entry in members]) @ np.asarray(rotation.to_3x3()).T
            low, high = points.min(axis=0), points.max(axis=0)
            extent = max(high[0] - low[0], high[2] - low[2], 0.01)
            offset = place @ Matrix.Scale(1.8 / extent, 4) @ Matrix.Translation(-Vector((low + high) / 2)) @ rotation
        else:
            offset = place @ rotation @ Matrix.Translation(-Vector(centre))
        for obj, mesh, _ in members:
            copy = bpy.data.objects.new(f"_QA_{obj.name}", mesh)
            copy.matrix_world = offset @ obj.matrix_world
            scene.collection.objects.link(copy)
            created.append(copy)
    hidden = [obj for obj in scene.objects if obj not in created and not obj.hide_render]
    for obj in hidden:
        obj.hide_render = True
    camera_data = bpy.data.cameras.new("_QA_Camera")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = cell * max(columns, rows)
    camera_data.clip_start = 0.01
    camera_data.clip_end = radius * 8 + 100
    camera = bpy.data.objects.new("_QA_Camera", camera_data)
    camera.rotation_euler = (math.pi / 2, 0, 0)
    camera.location = (0, -(radius * 4 + 10), 0)
    scene.collection.objects.link(camera)
    render = scene.render
    shading = scene.display.shading
    saved = (scene.camera, render.engine, render.resolution_x, render.resolution_y, render.resolution_percentage, render.filepath, scene.view_settings.view_transform)
    saved_shading = (shading.light, shading.color_type, shading.show_cavity, shading.cavity_type, shading.show_backface_culling)
    saved_world = scene.world
    new_world, lights = None, []
    if materials:
        new_world, lights = review_lighting(scene)
    if scene.world is None:
        new_world = bpy.data.worlds.new("_QA_World")
        scene.world = new_world
    world_color = tuple(scene.world.color)
    scene.camera = camera
    render.engine = "BLENDER_EEVEE" if materials else "BLENDER_WORKBENCH"
    render.resolution_x, render.resolution_y, render.resolution_percentage = width, max(1, round(width * rows / columns)), 100
    render.filepath = str(path)
    scene.view_settings.view_transform = "AgX" if materials else "Standard"
    shading.light = "STUDIO"
    shading.color_type = "VERTEX" if vertex_colors else "MATERIAL"
    shading.show_cavity = True
    shading.cavity_type = "BOTH"
    shading.show_backface_culling = True
    scene.display.render_aa = "8"
    scene.world.color = (0.32, 0.34, 0.4)
    try:
        bpy.ops.render.render(write_still=True)
    finally:
        scene.world.color = world_color
        scene.world = saved_world
        if new_world:
            bpy.data.worlds.remove(new_world)
        for light in lights:
            data = light.data
            bpy.data.objects.remove(light, do_unlink=True)
            bpy.data.lights.remove(data)
        scene.camera, render.engine, render.resolution_x, render.resolution_y, render.resolution_percentage, render.filepath, scene.view_settings.view_transform = saved
        shading.light, shading.color_type, shading.show_cavity, shading.cavity_type, shading.show_backface_culling = saved_shading
        for obj in hidden:
            obj.hide_render = False
        for obj in created:
            bpy.data.objects.remove(obj)
        bpy.data.objects.remove(camera)
        bpy.data.cameras.remove(camera_data)
        for _, mesh in frozen:
            bpy.data.meshes.remove(mesh)
    print(f"[sheet] {path}", flush=True)


def exported_meshes(scene, view_layer):
    collision = scene.collection.children.get(COLLISION_COLLECTION)
    excluded = set(collision.all_objects) if collision else set()
    return [obj for obj in scene.objects if obj.type == "MESH" and obj not in excluded and obj.visible_get(view_layer=view_layer)]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--label", default=None)
    parser.add_argument("--sheet", default=None)
    parser.add_argument("--material-sheet", type=Path)
    parser.add_argument("--collection", action="append", default=[])
    parser.add_argument("--glb")
    parser.add_argument("--width", type=int, default=2400)
    parser.add_argument("--part", default="0/1")
    options = parser.parse_args(sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else [])
    if options.glb:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=options.glb)
    scene = bpy.context.scene
    objects = exported_meshes(scene, bpy.context.view_layer)
    groups = {}
    for obj in objects:
        groups.setdefault(group_of(obj, scene), []).append(obj)
    if options.collection:
        missing = set(options.collection) - groups.keys()
        if missing:
            print(f"[error] No visible meshes in collections: {', '.join(sorted(missing))}", flush=True)
            raise SystemExit(2)
        groups = {name: members for name, members in groups.items() if name in options.collection}
        objects = [obj for members in groups.values() for obj in members]
    if options.glb:
        if not objects:
            print("[error] GLB has no visible meshes", flush=True)
            raise SystemExit(2)
        uv_count = sum(bool(obj.data.uv_layers) for obj in objects)
        images = sorted({node.image.name for obj in objects for mat in obj.data.materials
                         if mat and mat.node_tree for node in mat.node_tree.nodes if node.type == "TEX_IMAGE" and node.image})
        print(f"[input] {uv_count}/{len(objects)} meshes with UVs, texture images: {', '.join(images) or 'none'}", flush=True)
    label = options.label or bpy.path.display_name_from_filepath(bpy.data.filepath) or scene.name
    part, parts = (int(value) for value in options.part.split("/"))
    problems = check(objects, label, part, parts)
    if options.sheet and part == 0:
        sheet(objects, options.sheet, options.width)
    if options.material_sheet and part == 0:
        names = sorted(groups, key=lambda name: name or "")
        for page, start in enumerate(range(0, len(names), 6), start=1):
            path = options.material_sheet
            if len(names) > 6:
                path = path.with_stem(f"{path.stem}_{page:02}")
            members = [obj for name in names[start:start + 6] for obj in groups[name]]
            sheet(members, path, width=2800, materials=True)
    if problems:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
