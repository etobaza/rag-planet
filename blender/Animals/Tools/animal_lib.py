import math
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

ASSET = Path(__file__).resolve().parents[1]
MATERIAL = "Animals_VertexColor"
COLOR = "Col"
SRGB = "srgb"
BIG = 1e6
SEAMS = []


def box(x=(-BIG, BIG), y=(-BIG, BIG), z=(-BIG, BIG)):
    return (np.array([x[0], y[0], z[0]], dtype=float), np.array([x[1], y[1], z[1]], dtype=float))


def in_box(point, region):
    p = np.asarray(point, dtype=float)
    return bool(np.all(p >= region[0]) and np.all(p <= region[1]))


def new_bm():
    bm = bmesh.new()
    bm.verts.layers.float_vector.new(SRGB)
    return bm


def srgb_layer(bm):
    return bm.verts.layers.float_vector.get(SRGB) or bm.verts.layers.float_vector.new(SRGB)


def points_of(bm):
    return np.array([v.co[:] for v in bm.verts], dtype=float).reshape(-1, 3)


def paint(bm, fn):
    bm.verts.ensure_lookup_table()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.normal_update()
    layer = srgb_layer(bm)
    normals = np.array([v.normal[:] for v in bm.verts], dtype=float).reshape(-1, 3)
    colors = np.clip(np.asarray(fn(points_of(bm), normals), dtype=float), 0, 1)
    for vert, color in zip(bm.verts, colors):
        vert[layer] = color


def merge(target, source):
    layer_in, layer_out = srgb_layer(source), srgb_layer(target)
    mapping = {}
    for vert in source.verts:
        new = target.verts.new(vert.co)
        new[layer_out] = vert[layer_in]
        mapping[vert] = new
    for face in source.faces:
        target.faces.new([mapping[v] for v in face.verts])
    source.free()
    return target


def frame(axis):
    axis = np.asarray(axis, dtype=float)
    axis = axis / np.linalg.norm(axis)
    helper = np.array([0.0, 0.0, 1.0]) if abs(axis[2]) < 0.9 else np.array([1.0, 0.0, 0.0])
    u = np.cross(axis, helper)
    u /= np.linalg.norm(u)
    return axis, u, np.cross(axis, u)


def lathe(bm, path, radii, sides=8, apex_start=None, apex_end=None):
    path = np.asarray(path, dtype=float)
    rings = []
    for i, (centre, radius) in enumerate(zip(path, radii)):
        ahead = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
        _, u, v = frame(ahead)
        angles = np.arange(sides) * 2 * math.pi / sides
        rings.append([centre + radius * (math.cos(a) * u + math.sin(a) * v) for a in angles])
    return loft(bm, rings, start=apex_start, end=apex_end)


def ring(y, radius_x, radius_z, count, cx=0.0, cz=0.0, phase=0.0, shape=None):
    angles = phase + np.arange(count) * 2 * math.pi / count
    sx, cz_ = np.sin(angles), np.cos(angles)
    if shape:
        scale = np.array([shape(a) for a in angles])
    else:
        scale = np.ones(count)
    return np.stack([cx + radius_x * sx * scale, np.full(count, y), cz + radius_z * cz_ * scale], axis=1)


def loft(bm, rings, start=None, end=None):
    verts = [[bm.verts.new(p) for p in r] for r in rings]
    count = len(rings[0])
    for a, b in zip(verts, verts[1:]):
        for i in range(count):
            j = (i + 1) % count
            bm.faces.new((a[i], a[j], b[j], b[i]))
    for loop, apex in ((verts[0], start), (verts[-1], end)):
        if apex is False:
            continue
        centre = np.mean([v.co[:] for v in loop], axis=0) if apex is None else apex
        hub = bm.verts.new(centre)
        for i in range(count):
            bm.faces.new((loop[(i + 1) % count], loop[i], hub))
    return verts


def tube(bm, path, half, sides=4, up=(0.0, 0.0, 1.0), closed=False, phase=math.pi / 4):
    path = np.asarray(path, dtype=float)
    count = len(path)
    upv = np.asarray(up, dtype=float)
    rings = []
    for i in range(count):
        if closed:
            ahead, behind = path[(i + 1) % count], path[i - 1]
        else:
            ahead, behind = path[min(i + 1, count - 1)], path[max(i - 1, 0)]
        tangent = ahead - behind
        tangent /= np.linalg.norm(tangent)
        normal = upv - tangent * np.dot(upv, tangent)
        if np.linalg.norm(normal) < 1e-6:
            normal = np.cross(tangent, [1.0, 0.0, 0.0])
        normal /= np.linalg.norm(normal)
        binormal = np.cross(tangent, normal)
        angles = phase + np.arange(sides) * 2 * math.pi / sides
        rings.append([path[i] + half * (math.cos(a) * normal + math.sin(a) * binormal) for a in angles])
    verts = [[bm.verts.new(p) for p in r] for r in rings]
    pairs = list(zip(verts, verts[1:]))
    if closed:
        pairs.append((verts[-1], verts[0]))
    for a, b in pairs:
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if not closed:
        bm.faces.new(verts[0])
        bm.faces.new(list(reversed(verts[-1])))
    return verts


def uv_sphere(bm, centre, radius, segments=8, rings_count=5):
    rings = []
    for k in range(1, rings_count):
        polar = math.pi * k / rings_count
        rings.append(ring(centre[1] + radius[1] * -math.cos(polar), radius[0] * math.sin(polar), radius[2] * math.sin(polar), segments, cx=centre[0], cz=centre[2]))
    start = np.array([centre[0], centre[1] - radius[1], centre[2]])
    end = np.array([centre[0], centre[1] + radius[1], centre[2]])
    return loft(bm, rings, start=start, end=end)


def material():
    mat = bpy.data.materials.get(MATERIAL)
    if mat:
        return mat
    mat = bpy.data.materials.new(MATERIAL)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    attribute = nodes.new("ShaderNodeVertexColor")
    attribute.layer_name = COLOR
    mat.node_tree.links.new(attribute.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.85
    return mat


def collection(name):
    found = bpy.data.collections.get(name)
    if found:
        return found
    created = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(created)
    return created


def setup_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "NONE"
    scene.unit_settings.scale_length = 1.0
    return scene


def finalize(bm, name, group, sharp_degrees=55.0):
    loose = [e for e in bm.edges if not e.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="EDGES")
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    orient_outward(bm)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    count = len(mesh.vertices)
    points = np.empty(count * 3)
    mesh.vertices.foreach_get("co", points)
    points = points.reshape(-1, 3)
    centre = (points.min(axis=0) + points.max(axis=0)) / 2
    mesh.transform(Matrix.Translation(-Vector(centre)))
    colors = np.ones((count, 3))
    if SRGB in mesh.attributes:
        raw = np.empty(count * 3)
        mesh.attributes[SRGB].data.foreach_get("vector", raw)
        colors = raw.reshape(-1, 3)
        mesh.attributes.remove(mesh.attributes[SRGB])
    corner_vertex = np.empty(len(mesh.loops), dtype=np.int64)
    mesh.loops.foreach_get("vertex_index", corner_vertex)
    rgba = np.concatenate([colors[corner_vertex], np.ones((len(corner_vertex), 1))], axis=1)
    attribute = mesh.color_attributes.new(COLOR, "BYTE_COLOR", "CORNER")
    attribute.data.foreach_set("color_srgb", rgba.astype(np.float32).ravel())
    mesh.color_attributes.active_color = attribute
    mesh.color_attributes.render_color_index = mesh.color_attributes.active_color_index
    mesh.materials.append(material())
    mesh.shade_smooth()
    mesh.set_sharp_from_angle(angle=math.radians(sharp_degrees))
    obj = bpy.data.objects.new(name, mesh)
    obj.location = centre
    group.objects.link(obj)
    return obj


def mirror_points(points, keep):
    mapped = np.array(points, dtype=float)
    mapped[:, 0] = np.abs(mapped[:, 0]) if keep == "X" else -np.abs(mapped[:, 0])
    return mapped


def vivid(colors, saturation=1.15, value=1.08):
    colors = np.clip(colors, 0, 1)
    grey = colors.mean(axis=1, keepdims=True)
    boosted = grey + (colors - grey) * saturation
    return np.clip(boosted * value, 0, 1)


def orient_outward(bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for island in face_islands(bm.faces[:]):
        volume = 0.0
        for face in island:
            corners = [v.co for v in face.verts]
            for i in range(1, len(corners) - 1):
                volume += corners[0].dot(corners[i].cross(corners[i + 1]))
        if volume < 0:
            bmesh.ops.reverse_faces(bm, faces=list(island))


class Skin:
    def __init__(self, obj, keep=None, blur=0):
        mesh = obj.data
        mesh.calc_loop_triangles()
        count = len(mesh.vertices)
        points = np.empty(count * 3)
        mesh.vertices.foreach_get("co", points)
        self.points = points.reshape(-1, 3)
        tris = len(mesh.loop_triangles)
        self.tri_verts = np.empty(tris * 3, dtype=np.int64)
        mesh.loop_triangles.foreach_get("vertices", self.tri_verts)
        self.tri_verts = self.tri_verts.reshape(-1, 3)
        tri_loops = np.empty(tris * 3, dtype=np.int64)
        mesh.loop_triangles.foreach_get("loops", tri_loops)
        uv = np.empty(len(mesh.loops) * 2)
        mesh.uv_layers.active.data.foreach_get("uv", uv)
        self.tri_uv = uv.reshape(-1, 2)[tri_loops.reshape(-1, 3)]
        self.tree = BVHTree.FromPolygons([Vector(p) for p in self.points], self.tri_verts.tolist())
        image = None
        for slot in obj.material_slots:
            for node in slot.material.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image:
                    image = node.image
        width, height = image.size
        pixels = np.empty(width * height * 4, dtype=np.float32)
        image.pixels.foreach_get(pixels)
        pixels = pixels.reshape(height, width, 4)[:, :, :3]
        for _ in range(blur):
            pixels = (pixels + np.roll(pixels, 1, 0) + np.roll(pixels, -1, 0) + np.roll(pixels, 1, 1) + np.roll(pixels, -1, 1)) / 5
        self.pixels = pixels
        self.keep = keep

    def sample(self, points):
        points = np.asarray(points, dtype=float).reshape(-1, 3)
        if self.keep:
            points = mirror_points(points, self.keep)
        hits = np.empty((len(points), 3))
        index = np.empty(len(points), dtype=np.int64)
        for i, p in enumerate(points):
            co, _, face, _ = self.tree.find_nearest(Vector(p))
            hits[i] = co
            index[i] = face
        a, b, c = (self.points[self.tri_verts[index, k]] for k in range(3))
        v0, v1, v2 = b - a, c - a, hits - a
        d00 = np.einsum("ij,ij->i", v0, v0)
        d01 = np.einsum("ij,ij->i", v0, v1)
        d11 = np.einsum("ij,ij->i", v1, v1)
        d20 = np.einsum("ij,ij->i", v2, v0)
        d21 = np.einsum("ij,ij->i", v2, v1)
        denom = np.where(np.abs(d00 * d11 - d01 * d01) < 1e-20, 1e-20, d00 * d11 - d01 * d01)
        w1 = (d11 * d20 - d01 * d21) / denom
        w2 = (d00 * d21 - d01 * d20) / denom
        w0 = 1 - w1 - w2
        uv = self.tri_uv[index]
        u = w0 * uv[:, 0, 0] + w1 * uv[:, 1, 0] + w2 * uv[:, 2, 0]
        v = w0 * uv[:, 0, 1] + w1 * uv[:, 1, 1] + w2 * uv[:, 2, 1]
        height, width, _ = self.pixels.shape
        x = np.clip(u % 1.0 * (width - 1), 0, width - 1)
        y = np.clip(v % 1.0 * (height - 1), 0, height - 1)
        x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
        x1, y1 = np.minimum(x0 + 1, width - 1), np.minimum(y0 + 1, height - 1)
        fx, fy = (x - x0)[:, None], (y - y0)[:, None]
        p = self.pixels
        return (p[y0, x0] * (1 - fx) + p[y0, x1] * fx) * (1 - fy) + (p[y1, x0] * (1 - fx) + p[y1, x1] * fx) * fy

    def paint(self, bm):
        bm.verts.ensure_lookup_table()
        samples, owners, weights = [], [], []
        for vert in bm.verts:
            samples.append(vert.co[:])
            owners.append(vert.index)
            weights.append(2.0)
            for edge in vert.link_edges:
                other = edge.other_vert(vert)
                samples.append((vert.co + (other.co - vert.co) / 3)[:])
                owners.append(vert.index)
                weights.append(1.0)
        colors = self.sample(samples)
        weights = np.asarray(weights)[:, None]
        total = np.zeros((len(bm.verts), 3))
        norm = np.zeros((len(bm.verts), 1))
        np.add.at(total, owners, colors * weights)
        np.add.at(norm, owners, weights)
        result = vivid(total / norm)
        layer = srgb_layer(bm)
        for vert, color in zip(bm.verts, np.clip(result, 0, 1)):
            vert[layer] = color


def import_glb(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    meshes = [obj for obj in bpy.data.objects if obj not in before and obj.type == "MESH"]
    if len(meshes) != 1:
        raise RuntimeError(f"{path}: expected one mesh, found {len(meshes)}")
    obj = meshes[0]
    obj.data.transform(obj.matrix_world)
    obj.parent = None
    obj.matrix_world = Matrix.Identity(4)
    for other in [o for o in bpy.data.objects if o not in before and o is not obj]:
        bpy.data.objects.remove(other)
    for name in ("custom_normal", "sharp_edge", "sharp_face"):
        if name in obj.data.attributes:
            obj.data.attributes.remove(obj.data.attributes[name])
    return obj


def asymmetry(points, tree, yaw, offset):
    rotation = np.array([[math.cos(yaw), -math.sin(yaw)], [math.sin(yaw), math.cos(yaw)]])
    xy = points[:, :2] @ rotation.T
    mirrored = np.stack([2 * offset - xy[:, 0], xy[:, 1]], axis=1) @ rotation
    total = 0.0
    for p, z in zip(mirrored, points[:, 2]):
        total += tree.find((p[0], p[1], z))[2]
    return total / len(points)


def symmetry_frame(points, yaw_guess):
    sample = points[:: max(1, len(points) // 900)]
    tree = KDTree(len(points))
    for i, p in enumerate(points):
        tree.insert(p, i)
    tree.balance()
    best = (math.inf, yaw_guess, 0.0)
    turned = sample[:, 0] * math.cos(yaw_guess) - sample[:, 1] * math.sin(yaw_guess)
    yaw, offset = yaw_guess, float((turned.min() + turned.max()) / 2)
    step_yaw, step_off = math.radians(4), 0.03 * float(np.ptp(points[:, 0]) + np.ptp(points[:, 1]))
    for _ in range(14):
        improved = False
        for dyaw, doff in ((0, 0), (step_yaw, 0), (-step_yaw, 0), (0, step_off), (0, -step_off)):
            score = asymmetry(sample, tree, yaw + dyaw, offset + doff)
            if score < best[0] - 1e-12:
                best = (score, yaw + dyaw, offset + doff)
                improved = True
        yaw, offset = best[1], best[2]
        if not improved:
            step_yaw /= 2
            step_off /= 2
    return best


def pca_yaw(points):
    xy = points[:, :2] - points[:, :2].mean(axis=0)
    values, vectors = np.linalg.eigh(xy.T @ xy)
    major = vectors[:, np.argmax(values)]
    return math.atan2(major[0], major[1])


def mesh_points(mesh):
    points = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", points)
    return points.reshape(-1, 3)


def align(obj, flip=False, yaw_offset=0.0, fit_symmetry=True):
    mesh = obj.data
    yaw = pca_yaw(mesh_points(mesh)) + math.radians(yaw_offset)
    mesh.transform(Matrix.Rotation(yaw, 4, "Z"))
    points = mesh_points(mesh)
    if fit_symmetry:
        _, fine, offset = symmetry_frame(points, 0.0)
        mesh.transform(Matrix.Translation((-offset, 0, 0)) @ Matrix.Rotation(fine, 4, "Z"))
    if flip:
        mesh.transform(Matrix.Rotation(math.pi, 4, "Z"))
    return mesh


def place(obj, axis, size, centre_y=True):
    mesh = obj.data
    points = mesh_points(mesh)
    lo, hi = points.min(axis=0), points.max(axis=0)
    index = "xyz".index(axis)
    scale = size / (hi[index] - lo[index])
    shift = Vector((0.0, -(lo[1] + hi[1]) / 2 if centre_y else 0.0, -lo[2]))
    mesh.transform(Matrix.Diagonal((scale, scale, scale, 1.0)) @ Matrix.Translation(shift))


def remove_duplicate_faces(bm):
    seen = set()
    duplicates = []
    for face in bm.faces:
        key = frozenset(v.index for v in face.verts)
        if key in seen:
            duplicates.append(face)
        else:
            seen.add(key)
    bm.verts.index_update()
    if duplicates:
        bmesh.ops.delete(bm, geom=duplicates, context="FACES_ONLY")


def welded_bm(obj, keep):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for layer in list(bm.loops.layers.uv):
        bm.loops.layers.uv.remove(layer)
    size = max(obj.dimensions)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=size * 2e-5)
    bmesh.ops.dissolve_degenerate(bm, dist=size * 1e-5, edges=bm.edges[:])
    remove_duplicate_faces(bm)
    holes = [e for e in bm.edges if len(e.link_faces) == 1]
    if holes:
        bmesh.ops.holes_fill(bm, edges=holes, sides=0)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    if keep:
        bmesh.ops.symmetrize(bm, input=bm.verts[:] + bm.edges[:] + bm.faces[:], direction=keep, dist=size * 1e-4)
        bm.verts.index_update()
        remove_duplicate_faces(bm)
    heal(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def decimate(bm, triangles):
    current = sum(len(f.verts) - 2 for f in bm.faces)
    if current <= triangles:
        return bm
    mesh = bpy.data.meshes.new("_decimate")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("_decimate", mesh)
    bpy.context.scene.collection.objects.link(obj)
    modifier = obj.modifiers.new("decimate", "DECIMATE")
    modifier.ratio = triangles / current
    modifier.use_symmetry = True
    modifier.symmetry_axis = "X"
    depsgraph = bpy.context.evaluated_depsgraph_get()
    result = bmesh.new()
    result.from_object(obj, depsgraph)
    bpy.data.objects.remove(obj)
    bpy.data.meshes.remove(mesh)
    return result


def remember_seams(bm):
    SEAMS.extend(v.co.copy() for e in bm.edges if len(e.link_faces) == 1 for v in e.verts)


class Locks:
    def __init__(self):
        self.tree = KDTree(max(1, len(SEAMS)))
        for i, co in enumerate(SEAMS):
            self.tree.insert(co, i)
        self.tree.balance()
        self.empty = not SEAMS

    def __call__(self, vert):
        return not self.empty and self.tree.find(vert.co)[2] < 1e-5


def edge_loops(edges):
    links = {}
    for edge in edges:
        a, b = edge.verts
        links.setdefault(a, []).append(b)
        links.setdefault(b, []).append(a)
    seen = set()
    loops = []
    for start in links:
        if start in seen:
            continue
        loop = [start]
        seen.add(start)
        current = start
        while True:
            following = [v for v in links[current] if v not in seen]
            if not following:
                break
            current = following[0]
            loop.append(current)
            seen.add(current)
        if len(loop) >= 3:
            loops.append(loop)
    return loops


def plane_basis(normal):
    normal = Vector(normal).normalized()
    helper = Vector((0, 0, 1)) if abs(normal.z) < 0.9 else Vector((1, 0, 0))
    u = normal.cross(helper).normalized()
    return u, normal.cross(u)


def polygon_centre(points, normal):
    u, v = plane_basis(normal)
    flat = np.array([[Vector(p).dot(u), Vector(p).dot(v)] for p in points])
    x, y = flat[:, 0], flat[:, 1]
    xn, yn = np.roll(x, -1), np.roll(y, -1)
    cross = x * yn - xn * y
    area = cross.sum() / 2
    if abs(area) < 1e-12:
        return np.mean(points, axis=0)
    cx = ((x + xn) * cross).sum() / (6 * area)
    cy = ((y + yn) * cross).sum() / (6 * area)
    depth = float(np.mean([Vector(p).dot(Vector(normal).normalized()) for p in points]))
    return np.array(u * cx + v * cy + Vector(normal).normalized() * depth)


def fill_loop(bm, loop, normal):
    if len(set(loop)) < 3 or bm.faces.get(loop):
        return
    face = bm.faces.new(loop)
    points = [v.co.copy() for v in loop]
    centre = Vector(polygon_centre(points, normal))
    u, v = plane_basis(normal)
    angles = [math.atan2((p - centre).dot(v), (p - centre).dot(u)) for p in points]
    steps = [(angles[(i + 1) % len(angles)] - angles[i] + math.pi) % (2 * math.pi) - math.pi for i in range(len(angles))]
    star = all(s > 0 for s in steps) or all(s < 0 for s in steps)
    reach = sum((p - centre).length for p in points) / len(points)
    shortest = min((points[i] - points[(i + 1) % len(points)]).length for i in range(len(points)))
    if star and abs(sum(steps)) > 6.0 and shortest > 0.15 * reach:
        result = bmesh.ops.poke(bm, faces=[face], center_mode="MEAN")
        result["verts"][0].co = centre
        faces = result["faces"]
    else:
        faces = bmesh.ops.triangulate(bm, faces=[face], quad_method="BEAUTY", ngon_method="BEAUTY")["faces"]
    bm.edges.index_update()
    inner = ordered({e for f in faces for e in f.edges if all(o in faces for o in e.link_faces) and len(e.link_faces) == 2})
    if inner:
        bmesh.ops.beautify_fill(bm, faces=faces, edges=inner)


def face_islands(faces):
    remaining = set(faces)
    islands = []
    while remaining:
        seed = remaining.pop()
        island = {seed}
        stack = [seed]
        while stack:
            face = stack.pop()
            for edge in face.edges:
                for other in edge.link_faces:
                    if other in remaining:
                        remaining.discard(other)
                        island.add(other)
                        stack.append(other)
        islands.append(island)
    return islands


def ordered(elements):
    return sorted(elements, key=lambda e: e.index)


def extract(bm, faces):
    bm.faces.index_update()
    piece = bmesh.new()
    mapping = {}
    for face in ordered(faces):
        for vert in face.verts:
            if vert not in mapping:
                mapping[vert] = piece.verts.new(vert.co)
        verts = [mapping[v] for v in face.verts]
        if len(set(verts)) >= 3 and not piece.faces.get(verts):
            piece.faces.new(verts)
    return piece


def detach_small(bm, fraction=0.02):
    islands = face_islands(bm.faces[:])
    if len(islands) < 2:
        return []
    areas = [sum(f.calc_area() for f in island) for island in islands]
    total = sum(areas)
    small = [island for island, area in zip(islands, areas) if area < total * fraction]
    detached = []
    bm.faces.index_update()
    small.sort(key=lambda island: min(f.index for f in island))
    for island in small:
        centre = Vector(np.mean([v.co[:] for f in island for v in f.verts], axis=0))
        detached.append((extract(bm, island), centre))
    if small:
        bmesh.ops.delete(bm, geom=[f for island in small for f in island], context="FACES")
    return detached


def attach(bm, piece):
    mapping = {v: bm.verts.new(v.co) for v in piece.verts}
    for face in piece.faces:
        bm.faces.new([mapping[v] for v in face.verts])
    piece.free()


def split(bm, co, no, picks, region=None, depth=0.06, shrink=0.8, label="cut"):
    co, no = Vector(co), Vector(no).normalized()
    loose = detach_small(bm)
    if region is None:
        faces = bm.faces[:]
    else:
        faces = [f for f in bm.faces if any(in_box(v.co, region) for v in f.verts)]
    edges = list({e for f in faces for e in f.edges})
    verts = list({v for f in faces for v in f.verts})
    bmesh.ops.bisect_plane(bm, geom=verts + edges + faces, plane_co=co, plane_no=no, dist=1e-6)
    tidy_cut(bm, co, no)
    candidates = [f for f in bm.faces if (f.calc_center_median() - co).dot(no) > 0 and (region is None or in_box(f.calc_center_median(), region))]
    islands = face_islands(candidates)
    chosen = []
    taken = set()
    for name, pick in picks:
        faces_for = set()
        for island in islands:
            centre = np.mean([f.calc_center_median()[:] for f in island], axis=0)
            if in_box(centre, pick) and not (island & taken):
                faces_for |= island
        if not faces_for:
            raise RuntimeError(f"{label}: no island found for {name}")
        taken |= faces_for
        chosen.append((name, faces_for))
    pieces = {}
    for name, faces_for in chosen:
        border = [e for f in faces_for for e in f.edges if any(o not in faces_for for o in e.link_faces)]
        off = [abs((v.co - co).dot(no)) for e in border for v in e.verts]
        if off and max(off) > 2e-2:
            raise RuntimeError(f"{label}: {name} leaves the region off the cut plane by {max(off):.3f}; widen its region")
        piece = extract(bm, faces_for)
        remember_seams(piece)
        extent = max((v.co - co).dot(no) for v in piece.verts)
        collar(piece, co, no, depth * extent, shrink)
        pieces[name] = piece
    bmesh.ops.delete(bm, geom=list(taken), context="FACES")
    cap(bm, no)
    for piece, centre in loose:
        home = bm
        if (centre - co).dot(no) > 0 and (region is None or in_box(centre, region)):
            for name, pick in picks:
                if name in pieces and in_box(centre, pick):
                    home = pieces[name]
                    break
        attach(home, piece)
    return pieces


def flat(points, normal):
    u, v = plane_basis(normal)
    return np.array([[Vector(p).dot(u), Vector(p).dot(v)] for p in points])


def contains(polygon, point):
    x, y = point
    inside = False
    count = len(polygon)
    for i in range(count):
        x1, y1 = polygon[i]
        x2, y2 = polygon[(i + 1) % count]
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            inside = not inside
    return inside


def nesting(loops, normal):
    shapes = [flat([v.co for v in loop], normal) for loop in loops]
    depth = []
    for i, shape in enumerate(shapes):
        probe = shape.mean(axis=0) if contains(shape, shape.mean(axis=0)) else shape[0]
        depth.append(sum(1 for j, other in enumerate(shapes) if j != i and contains(other, probe)))
    return depth


def fill_nested(bm, loops, normal):
    if len(loops) == 1:
        fill_loop(bm, loops[0], normal)
        return
    edges = []
    for loop in loops:
        for i in range(len(loop)):
            edge = bm.edges.get((loop[i], loop[(i + 1) % len(loop)]))
            if edge:
                edges.append(edge)
    bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=edges, normal=Vector(normal))


def cap(bm, normal):
    holes = [e for e in bm.edges if len(e.link_faces) == 1]
    loops = edge_loops(holes)
    if loops:
        fill_nested(bm, loops, normal)
    remaining = edge_loops([e for e in bm.edges if len(e.link_faces) == 1])
    for loop in remaining:
        fill_loop(bm, loop, normal)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


def collar(bm, co, no, depth, shrink):
    holes = [e for e in bm.edges if len(e.link_faces) == 1]
    loops = edge_loops(holes)
    if not loops:
        return
    depths = nesting(loops, no)
    outer = [loop for loop, d in zip(loops, depths) if d % 2 == 0]
    inner = [loop for loop, d in zip(loops, depths) if d % 2 == 1]
    for loop in inner:
        fill_loop(bm, loop, no)
    for loop in outer:
        if depth <= 0:
            fill_loop(bm, loop, no)
            continue
        points = [v.co.copy() for v in loop]
        centre = Vector(polygon_centre(points, no))
        ring = [bm.verts.new(centre + (p - centre) * shrink - no * depth) for p in points]
        count = len(loop)
        for i in range(count):
            j = (i + 1) % count
            bm.faces.new((loop[i], loop[j], ring[j], ring[i]))
        fill_loop(bm, ring, no)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


def drop_debris(bm, fraction=0.0045):
    islands = face_islands(bm.faces[:])
    if len(islands) < 2:
        return
    total = sum(f.calc_area() for f in bm.faces)
    debris = [f for island in islands if sum(f.calc_area() for f in island) < total * fraction for f in island]
    if debris:
        bmesh.ops.delete(bm, geom=debris, context="FACES")


def triangle_count(bm):
    return sum(len(f.verts) - 2 for f in bm.faces)


def straighten(obj, y0, y1, lean_fit=False, bins=28):
    mesh = obj.data
    points = mesh_points(mesh)
    y, z = points[:, 1], points[:, 2]
    lean = 0.0
    if lean_fit:
        inside = (y >= y0 + (y1 - y0) * 0.15) & (y <= y1)
        design = np.stack([np.ones(inside.sum()), z[inside]], axis=1)
        lean = float(np.linalg.lstsq(design, points[inside, 0], rcond=None)[0][1])
    edges = np.linspace(y0, y1, bins + 1)
    centres = (edges[:-1] + edges[1:]) / 2
    offset = np.zeros(bins)
    for i in range(bins):
        inside = (y >= edges[i]) & (y < edges[i + 1])
        if inside.sum() >= 6:
            x = points[inside, 0] - lean * z[inside]
            offset[i] = (x.min() + x.max()) / 2
    offset = np.convolve(np.pad(offset, 1, mode="edge"), np.array([0.25, 0.5, 0.25]), mode="valid")
    blend = np.clip((y - y0) / ((y1 - y0) * 0.15), 0, 1)
    blend = blend * blend * (3 - 2 * blend) * (y <= y1 + 1e-6 + 1e9)
    points[:, 0] -= blend * (np.interp(y, centres, offset) + lean * z)
    mesh.vertices.foreach_set("co", points.ravel())
    mesh.update()


def cap_planes(bm, planes, tolerance=1e-4):
    holes = [e for e in bm.edges if len(e.link_faces) == 1]
    for loop in edge_loops(holes):
        on = [[abs((v.co - Vector(co)).dot(Vector(no))) < tolerance for co, no in planes] for v in loop]
        single = [k for k in range(len(planes)) if all(flags[k] for flags in on)]
        if single:
            fill_loop(bm, loop, planes[single[0]][1])
            continue
        corners = [i for i, flags in enumerate(on) if all(flags)]
        if len(corners) != 2:
            edges = [bm.edges.get((loop[i], loop[(i + 1) % len(loop)])) for i in range(len(loop))]
            bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=[e for e in edges if e])
            continue
        first, second = corners
        count = len(loop)
        forward = [loop[(first + k) % count] for k in range((second - first) % count + 1)]
        backward = [loop[(second + k) % count] for k in range((first - second) % count + 1)]
        start, end = loop[first], loop[second]
        lengths = [e.calc_length() for e in holes]
        steps = max(1, round((end.co - start.co).length / (sum(lengths) / len(lengths))))
        middle = [bm.verts.new(start.co.lerp(end.co, k / steps)) for k in range(1, steps)]

        def plane_of(chain):
            inner = [i for i, v in enumerate(loop) if v in chain[1:-1]]
            for k in range(len(planes)):
                if inner and all(on[i][k] for i in inner):
                    return planes[k][1]
            return planes[0][1]

        fill_loop(bm, forward + list(reversed(middle)), plane_of(forward))
        fill_loop(bm, backward + middle, plane_of(backward))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


def split_wedge(bm, planes, pick, label="wedge"):
    planes = [(Vector(co), Vector(no).normalized()) for co, no in planes]
    loose = detach_small(bm)
    for index, (co, no) in enumerate(planes):
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no, dist=1e-6)
        if index == 0:
            tidy_cut(bm, co, no)
    candidates = [f for f in bm.faces if all((f.calc_center_median() - co).dot(no) > 0 for co, no in planes)]
    chosen = set()
    for island in face_islands(candidates):
        centre = np.mean([f.calc_center_median()[:] for f in island], axis=0)
        if in_box(centre, pick):
            chosen |= island
    if not chosen:
        raise RuntimeError(f"{label}: no island in the wedge")
    border = [e for f in chosen for e in f.edges if any(o not in chosen for o in e.link_faces)]
    off = [min(abs((v.co - co).dot(no)) for co, no in planes) for e in border for v in e.verts]
    if off and max(off) > 1e-3:
        raise RuntimeError(f"{label}: wedge piece leaves the planes by {max(off):.3f}")
    piece = extract(bm, chosen)
    bmesh.ops.delete(bm, geom=list(chosen), context="FACES")
    cap_planes(bm, planes)
    cap_planes(piece, planes)
    for part, centre in loose:
        inside = all((centre - co).dot(no) > 0 for co, no in planes) and in_box(centre, pick)
        attach(piece if inside else bm, part)
    return piece


def concave_edges(bm):
    bm.normal_update()
    sharp = set()
    for edge in bm.edges:
        if len(edge.link_faces) != 2:
            continue
        a, b = edge.link_faces
        if a.normal.angle(b.normal, 0.0) > 2.2 and (b.calc_center_median() - a.calc_center_median()).dot(a.normal) > 0:
            sharp.add(edge)
    return sharp


def relax_notches(bm, rounds=16):
    locked = Locks()
    for _ in range(rounds):
        sharp = concave_edges(bm)
        if not sharp:
            return
        verts = {v for e in sharp for v in e.verts}
        verts |= {o for v in list(verts) for e in v.link_edges for o in e.verts}
        moves = {}
        for vert in verts:
            if locked(vert):
                continue
            ring = [e.other_vert(vert).co for e in vert.link_edges]
            target = sum(ring, Vector()) / len(ring)
            if abs(vert.co.x) < 1e-4:
                target.x = 0.0
            moves[vert] = vert.co.lerp(target, 0.7)
        for vert, co in moves.items():
            vert.co = co


def seal(bm, region):
    inside = [f for f in bm.faces if in_box(f.calc_center_median(), region)]
    if not inside:
        return
    bmesh.ops.delete(bm, geom=inside, context="FACES")
    holes = [e for e in bm.edges if len(e.link_faces) == 1]
    result = bmesh.ops.holes_fill(bm, edges=holes, sides=0)
    bmesh.ops.triangulate(bm, faces=result["faces"], quad_method="BEAUTY", ngon_method="BEAUTY")
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    heal(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


def tidy_cut(bm, co, no, fraction=0.3):
    on = [e for e in bm.edges if all(abs((v.co - co).dot(no)) < 1e-5 for v in e.verts)]
    if not on:
        return
    lengths = sorted(e.calc_length() for e in bm.edges)
    limit = lengths[len(lengths) // 2] * fraction
    short = [e for e in on if e.calc_length() < limit]
    if short:
        bmesh.ops.collapse(bm, edges=short, uvs=False)
        bmesh.ops.dissolve_degenerate(bm, dist=limit * 0.05, edges=bm.edges[:])
        bm.verts.index_update()
        remove_duplicate_faces(bm)


def heal(bm, rounds=6):
    previous = None
    for _ in range(rounds):
        crowded = [e for e in bm.edges if len(e.link_faces) > 2]
        holes = [e for e in bm.edges if len(e.link_faces) == 1]
        if not crowded and not holes:
            break
        doomed = {f for e in crowded for v in e.verts for f in v.link_faces}
        if previous is not None and len(holes) >= previous:
            doomed |= {f for e in holes for v in e.verts for f in v.link_faces}
        previous = len(holes)
        if doomed:
            bmesh.ops.delete(bm, geom=list(doomed), context="FACES")
            loose = [v for v in bm.verts if not v.link_faces]
            if loose:
                bmesh.ops.delete(bm, geom=loose, context="VERTS")
        holes = [e for e in bm.edges if len(e.link_faces) == 1]
        if holes:
            result = bmesh.ops.holes_fill(bm, edges=holes, sides=0)
            bmesh.ops.triangulate(bm, faces=result["faces"], quad_method="BEAUTY", ngon_method="BEAUTY")
        bm.verts.index_update()
        remove_duplicate_faces(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])

def mesh_size(bm):
    points = points_of(bm)
    return float(np.linalg.norm(points.max(axis=0) - points.min(axis=0))) if len(points) else 1.0


def remove_self_overlaps(bm, gap=0.02, rounds=6):
    for _ in range(rounds):
        bm.faces.ensure_lookup_table()
        bm.faces.index_update()
        bm.normal_update()
        tree = BVHTree.FromBMesh(bm)
        doomed = set()
        for face in bm.faces:
            centre, normal = face.calc_center_median(), face.normal
            hit = tree.ray_cast(centre + normal * gap, -normal, 2 * gap)
            if hit[0] is not None and hit[2] != face.index and hit[1].dot(normal) > 0.97:
                doomed.add(face)
                doomed.add(bm.faces[hit[2]])
        if not doomed:
            return
        bm.edges.index_update()
        locked = Locks()
        edges = ordered({e for f in doomed for e in f.edges if not any(locked(v) for v in e.verts)})
        if not edges:
            return
        bmesh.ops.collapse(bm, edges=edges, uvs=False)
        bm.verts.index_update()
        remove_duplicate_faces(bm)
        heal(bm)


def fix_slivers(bm, rounds=4):
    for _ in range(rounds):
        size = mesh_size(bm)
        slivers = []
        for face in bm.faces:
            if len(face.verts) != 3:
                continue
            edges = sorted(face.edges, key=lambda e: e.calc_length())
            longest = edges[-1].calc_length()
            height = 2 * face.calc_area() / max(longest, 1e-12)
            if longest > 0.25 * size and height < 0.004 * size:
                slivers.append((face, edges))
        if not slivers:
            return
        bm.edges.index_update()
        locked = Locks()
        short = [edges[0] for _, edges in slivers if edges[0].calc_length() < 0.02 * size and not any(locked(v) for v in edges[0].verts)]
        flips = [edges[-1] for _, edges in slivers if edges[0].calc_length() >= 0.02 * size and len(edges[-1].link_faces) == 2]
        if short:
            bmesh.ops.collapse(bm, edges=ordered({e for e in short if e.is_valid}), uvs=False)
        bm.edges.index_update()
        flips = ordered({e for e in flips if e.is_valid})
        if flips:
            bmesh.ops.rotate_edges(bm, edges=flips, use_ccw=False)
        bm.verts.index_update()
        remove_duplicate_faces(bm)
        heal(bm)
