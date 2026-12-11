import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

TOOLS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(TOOLS, "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))

import propkit  # noqa: E402
from propkit import TO_BLENDER  # noqa: E402

PAINT = (236, 236, 236)
TRIM = (58, 61, 67)
DARK = (34, 35, 39)
CHROME = (196, 200, 206)
STEEL = (120, 125, 132)
FABRIC = (52, 56, 64)
TYRE = (38, 39, 42)
RIM = (205, 208, 212)
RED = (196, 38, 34)
LENS = (250, 244, 214)
WHITE = (255, 255, 255)
DENT_GRIDS = {
    "Hood": (0.85, (0, 2)),
    "Trunk": (0.85, (0, 2)),
    "Roof": (1.1, (0, 2)),
    "BumperF": (0.9, (0,)),
    "BumperR": (0.9, (0,)),
    "Door": (0.9, (1, 2)),
    "Gate": (0.9, (0, 1)),
    "Tailgate": (0.9, (0, 1)),
    "Body": (1.1, (0, 1, 2)),
    "Hull": (1.1, (0, 1, 2)),
}
RIGID_KINDS = {"Tank", "Bicycle", "Scooter", "Wheelchair"}


class Mesh:
    def __init__(self, name, allow=None, sharp=None, loose=False):
        self.name = name
        self.allow = allow
        self.sharp = sharp
        self.loose = loose
        self.groups = []
        self.cuts = {}

    def add(self, color, *pieces):
        flat = []
        for piece in pieces:
            if isinstance(piece, (list, tuple)):
                flat.extend(piece)
            else:
                flat.append(piece)
        for group in self.groups:
            if group[0] == color:
                group[1].extend(flat)
                return self
        self.groups.append((color, flat))
        return self

    def cut(self, *pieces, color=None):
        key = color or (self.groups[0][0] if self.groups else None)
        bucket = self.cuts.setdefault(key, [])
        for piece in pieces:
            if isinstance(piece, (list, tuple)):
                bucket.extend(piece)
            else:
                bucket.append(piece)
        return self


class Vehicle:
    def __init__(self, name):
        self.name = name
        self.meshes = []

    def mesh(self, part, allow=None, sharp=None, loose=False):
        made = Mesh(f"{self.name}_{part}", allow, sharp, loose)
        self.meshes.append(made)
        return made

    def resize(self, factor):
        transform = Matrix.Scale(factor, 4)
        for mesh in self.meshes:
            for pieces in [*(pieces for _, pieces in mesh.groups), *mesh.cuts.values()]:
                for piece in pieces:
                    piece.transform(transform)


def _linear(rgb):
    return [((c / 255) ** 2.2) for c in rgb]


def _material():
    existing = bpy.data.materials.get("Vertex")
    if existing:
        return existing
    made = bpy.data.materials.new("Vertex")
    made.diffuse_color = (1, 1, 1, 1)
    made.use_nodes = True
    nodes = made.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    attribute = nodes.new("ShaderNodeVertexColor")
    attribute.layer_name = "Col"
    if shader:
        made.node_tree.links.new(attribute.outputs["Color"], shader.inputs["Base Color"])
    return made


def _bake(obj, colors, size):
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    layer = bm.faces.layers.int.get("group")
    bm.verts.ensure_lookup_table()
    tree = BVHTree.FromBMesh(bm)
    reach = max(size * 0.12, 0.6)
    count = 20
    golden = math.pi * (3 - math.sqrt(5))
    samples = []
    for i in range(count):
        z = 1 - (i + 0.5) / count
        r = math.sqrt(max(0.0, 1 - z * z))
        samples.append(Vector((math.cos(golden * i) * r, math.sin(golden * i) * r, z)))
    occlusion = {}
    for vert in bm.verts:
        normal = vert.normal
        if normal.length < 1e-6:
            occlusion[vert.index] = 1.0
            continue
        tangent = normal.orthogonal().normalized()
        bitangent = normal.cross(tangent)
        origin = vert.co + normal * 0.01
        hits = 0
        for sample in samples:
            direction = tangent * sample.x + bitangent * sample.y + normal * sample.z
            location, _, _, _ = tree.ray_cast(origin, direction, reach)
            if location is not None:
                hits += 1
        occlusion[vert.index] = 1.0 - 0.42 * hits / count
    attribute = mesh.color_attributes.get("Col") or mesh.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    values = []
    for face in bm.faces:
        rgb = _linear(colors[face[layer]] if layer is not None else WHITE)
        for loop in face.loops:
            shade = occlusion[loop.vert.index]
            values.extend((rgb[0] * shade, rgb[1] * shade, rgb[2] * shade, 1.0))
    bm.free()
    attribute.data.foreach_set("color", values)
    mesh.color_attributes.active_color = attribute
    mesh.color_attributes.render_color_index = mesh.color_attributes.find("Col")
    if "group" in mesh.attributes:
        mesh.attributes.remove(mesh.attributes["group"])


def dent_grid(name):
    kind, _, part = name.partition("_")
    if not part or kind in RIGID_KINDS or kind.endswith("Lod") or part.endswith(("Frame", "Glass")):
        return None
    if part in DENT_GRIDS:
        return DENT_GRIDS[part]
    for prefix in ("Door", "Gate"):
        if part.startswith(prefix):
            return DENT_GRIDS[prefix]
    return None


def densify(bm, step, axes):
    for axis in axes:
        values = [vert.co[axis] for vert in bm.verts]
        low, high = min(values) + 0.6 * step, max(values) - 0.6 * step
        normal = Vector((0, 0, 0))
        normal[axis] = 1
        index = math.ceil(low / step - 0.5)
        while (index + 0.5) * step < high:
            point = Vector((0, 0, 0))
            point[axis] = (index + 0.5) * step
            geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
            bmesh.ops.bisect_plane(bm, geom=geom, dist=0.06, plane_co=point, plane_no=normal)
            index += 1
    bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")


def unsliver(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    points = [vert.co for vert in bm.verts]
    low = Vector([min(point[axis] for point in points) for axis in range(3)])
    high = Vector([max(point[axis] for point in points) for axis in range(3)])
    size = (high - low).length
    for _ in range(4):
        bm.normal_update()
        edges = set()
        for face in bm.faces:
            edge = max(face.edges, key=lambda item: item.calc_length())
            longest = edge.calc_length()
            if longest > size * 0.25 and 2 * face.calc_area() / longest < size * 0.004 and len(edge.link_faces) == 2:
                first, second = edge.link_faces
                if first.normal.dot(second.normal) > 0.999:
                    edges.add(edge)
        if not edges:
            break
        bmesh.ops.rotate_edges(bm, edges=list(edges), use_ccw=False)
    bm.to_mesh(obj.data)
    bm.free()


def build_mesh(spec, collection, scratch, size, dense=False):
    parts = []
    colors = []
    for index, (color, pieces) in enumerate(spec.groups):
        if not pieces:
            continue
        obj = (propkit._join if spec.loose else propkit._union)(f"{spec.name}_g{index}", pieces, scratch)
        if spec.cuts.get(color):
            propkit._subtract(obj, spec.cuts[color], scratch)
        parts.append(obj)
        colors.append(color)
    merged = bmesh.new()
    layer = merged.faces.layers.int.new("group")
    for group, obj in enumerate(parts):
        before = len(merged.faces)
        merged.from_mesh(obj.data)
        merged.faces.ensure_lookup_table()
        layer = merged.faces.layers.int.get("group")
        for face in merged.faces[before:]:
            face[layer] = group
        data = obj.data
        bpy.data.objects.remove(obj)
        bpy.data.meshes.remove(data)
    grid = dense and dent_grid(spec.name)
    if grid:
        densify(merged, *grid)
    mesh = bpy.data.meshes.new(spec.name)
    merged.to_mesh(mesh)
    merged.free()
    obj = bpy.data.objects.new(spec.name, mesh)
    collection.objects.link(obj)
    propkit._clean(obj, spec.sharp)
    if grid:
        unsliver(obj)
    _bake(obj, colors, size)
    obj.data.transform(TO_BLENDER)
    obj.data.update()
    obj.data.materials.clear()
    obj.data.materials.append(_material())
    if spec.allow:
        obj["qa_allow"] = spec.allow
    return obj


def build(vehicle, collection, scratch, size):
    return [build_mesh(spec, collection, scratch, size, True) for spec in vehicle.meshes]


def roblox_bounds(obj):
    points = [obj.matrix_world @ vertex.co for vertex in obj.data.vertices]
    points = [Vector((-point.x, point.z, point.y)) for point in points]
    low = Vector((min(p.x for p in points), min(p.y for p in points), min(p.z for p in points)))
    high = Vector((max(p.x for p in points), max(p.y for p in points), max(p.z for p in points)))
    return low, high


def loop_lathe(profile, center, seg, tread=0):
    bm = bmesh.new()
    rings = []
    ground_radius = max(radius for radius, _ in profile)
    for radius, offset in profile:
        ring = []
        for i in range(seg):
            angle = 2 * math.pi * i / seg
            depth = max(0, 1 - (ground_radius - radius) / max(tread, 1e-6))
            r = radius - (tread * depth if i % 4 in (0, 3) else 0)
            ring.append(bm.verts.new((center[0] + offset, center[1] + r * math.cos(angle), center[2] + r * math.sin(angle))))
        rings.append(ring)
    count = len(rings)
    for k in range(count):
        a, b = rings[k], rings[(k + 1) % count]
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def tyre(center, radius, width, lug=0.0, lugs=0, seg=28, inner=0.68):
    w = width / 2
    profile = [
        (radius * inner, -w * 0.82),
        (radius * 0.9, -w),
        (radius * 0.98, -w * 0.86),
        (radius, -w * 0.63),
        (radius, w * 0.63),
        (radius * 0.98, w * 0.86),
        (radius * 0.9, w),
        (radius * inner, w * 0.82),
    ]
    return loop_lathe(profile, center, lugs * 4 if lugs else seg, tread=lug)


def spokes(center, inner, outer, width, count, thickness, offset=0.0):
    pieces = []
    for i in range(count):
        angle = 2 * math.pi * i / count
        y, z = math.cos(angle), math.sin(angle)
        mid = (inner + outer) / 2
        at = (center[0] + offset, center[1] + y * mid, center[2] + z * mid)
        pieces.append(propkit.box(at, (width, outer - inner, thickness), rot=(math.degrees(angle), 0, 0), split=False))
    return pieces


def _extrude(points, low, high):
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
    return bm


def loft(sections, x=0.0, split=False):
    bm = bmesh.new()
    rings = []
    for z, width, bottom, top, bevel in sections:
        b = min(bevel, width * 0.49, (top - bottom) * 0.45)
        ring = [
            (-width + b, bottom), (width - b, bottom),
            (width, bottom + b), (width, top - b),
            (width - b, top), (-width + b, top),
            (-width, top - b), (-width, bottom + b),
        ]
        rings.append([bm.verts.new((x + lateral, height, z)) for lateral, height in ring])
    for a, b in zip(rings, rings[1:]):
        for i, j in zip(range(8), (1, 2, 3, 4, 5, 6, 7, 0)):
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(tuple(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if split:
        width = max(section[1] for section in sections)
        _slice(bm, 0, x - width, x + width, 1.4)
        _slice(bm, 2, sections[0][0], sections[-1][0], 1.9)
    return bm


def panel(points, thickness):
    bm = bmesh.new()
    vertices = [Vector(p) for p in points]
    normal = (vertices[1] - vertices[0]).cross(vertices[2] - vertices[0]).normalized()
    a = [bm.verts.new(p + normal * (thickness / 2)) for p in vertices]
    b = [bm.verts.new(p - normal * (thickness / 2)) for p in vertices]
    bm.faces.new(a)
    bm.faces.new(tuple(reversed(b)))
    for i, j in ((0, 1), (1, 2), (2, 3), (3, 0)):
        bm.faces.new((a[i], b[i], b[j], a[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def _slice(bm, axis, low, high, step):
    count = int((high - low) / step)
    for k in range(1, count):
        offset = low + (high - low) * k / count
        normal = [0.0, 0.0, 0.0]
        normal[axis] = 1.0
        co = [0.0, 0.0, 0.0]
        co[axis] = offset
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=co, plane_no=normal)


def side_prism(points, x0, x1, step=1.2):
    bm = _extrude([(p[0], p[1]) for p in points], x0, x1)
    bm.transform(Matrix(((0, 0, 1), (1, 0, 0), (0, 1, 0))).to_4x4())
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    zs = [p[1] for p in points]
    ys = [p[0] for p in points]
    _slice(bm, 0, x0, x1, step)
    _slice(bm, 2, min(zs), max(zs), step)
    _slice(bm, 1, min(ys), max(ys), step)
    return bm
