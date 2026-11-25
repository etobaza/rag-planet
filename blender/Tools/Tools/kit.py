import math
import random

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

SMOOTH_ANGLE = math.radians(34)
CHAMFER_ANGLE = math.radians(40)


def look(material, rgb, transparency=0.0):
    return (material, tuple(int(c) for c in rgb), float(transparency))


GUNMETAL = look("Metal", (84, 89, 99))
DARKMETAL = look("Metal", (60, 64, 72))
STEEL = look("Metal", (168, 174, 184))
CHROME = look("Metal", (196, 201, 208))
BRASS = look("Metal", (196, 156, 72))
COPPER = look("Metal", (184, 108, 64))
POLYMER = look("SmoothPlastic", (40, 43, 50))
GRAPHITE = look("SmoothPlastic", (70, 74, 82))
RUBBER = look("Rubber", (30, 32, 37))
WHITE = look("SmoothPlastic", (226, 229, 233))
LIGHTGREY = look("SmoothPlastic", (178, 183, 190))
WOOD = look("Wood", (164, 112, 64))
DARKWOOD = look("Wood", (104, 66, 40))
PALEWOOD = look("Wood", (214, 170, 112))
LEATHER = look("Leather", (92, 58, 38))
FABRIC = look("Fabric", (232, 222, 200))
RED = look("SmoothPlastic", (198, 46, 42))
ORANGE = look("SmoothPlastic", (236, 112, 30))
YELLOW = look("SmoothPlastic", (240, 186, 34))
OLIVE = look("SmoothPlastic", (96, 104, 62))
GREEN = look("SmoothPlastic", (60, 164, 84))
TEAL = look("SmoothPlastic", (34, 150, 160))
BLUE = look("SmoothPlastic", (44, 104, 204))
NAVY = look("SmoothPlastic", (40, 56, 104))
PURPLE = look("SmoothPlastic", (124, 66, 186))
PINK = look("SmoothPlastic", (226, 96, 168))


def neon(rgb):
    return look("Neon", rgb)


def glass(rgb, transparency=0.35):
    return look("Glass", rgb, transparency)


def _vec(value):
    return Vector(tuple(float(c) for c in value))


def _rotation(rot):
    return Euler(tuple(math.radians(a) for a in rot), "XYZ").to_matrix().to_4x4()


def _align(direction):
    return Vector((0, 0, 1)).rotation_difference(_vec(direction).normalized()).to_matrix().to_4x4()


def place(bm, at=(0, 0, 0), rot=(0, 0, 0), scale=None):
    if scale is not None:
        bm.transform(Matrix.Diagonal((*scale, 1.0)))
        if scale[0] * scale[1] * scale[2] < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.transform(Matrix.Translation(_vec(at)) @ _rotation(rot))
    return bm


def copy(bm, at=(0, 0, 0), rot=(0, 0, 0), scale=None):
    return place(bm.copy(), at, rot, scale)


def mirror(bm, axis=0):
    scale = [1.0, 1.0, 1.0]
    scale[axis] = -1.0
    return copy(bm, scale=scale)


def chamfer(bm, width, segments=1, angle=CHAMFER_ANGLE):
    bm.normal_update()
    edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > angle]
    if edges and width > 0:
        bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=width,
            offset_type="OFFSET",
            segments=segments,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
    return bm


def _closed(bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def box(size, at=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, segments=1, div=0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    if div:
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=div, use_grid_fill=True)
    bm.transform(Matrix.Diagonal((size[0], size[1], size[2], 1.0)))
    if bevel:
        chamfer(bm, bevel, segments)
    return place(bm, at, rot)


def rod(p0, p1, r0, r1=None, seg=12, bevel=0.0, twist=0.0):
    start, end = _vec(p0), _vec(p1)
    length = (end - start).length
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=seg, radius1=r0, radius2=r0 if r1 is None else r1, depth=length
    )
    if twist:
        bm.transform(Matrix.Rotation(math.radians(twist), 4, "Z"))
    if bevel:
        chamfer(bm, bevel)
    bm.transform(Matrix.Translation((start + end) / 2) @ _align(end - start))
    return bm


def lathe(profile, at=(0, 0, 0), axis=(0, 0, 1), seg=16, twist=0.0, scale=None):
    bm = bmesh.new()
    offset = math.radians(twist)
    rings = []
    for radius, height in profile:
        if radius <= 1e-6:
            rings.append([bm.verts.new((0.0, 0.0, height))])
        else:
            rings.append(
                [
                    bm.verts.new(
                        (
                            radius * math.cos(offset + 2 * math.pi * i / seg),
                            radius * math.sin(offset + 2 * math.pi * i / seg),
                            height,
                        )
                    )
                    for i in range(seg)
                ]
            )
    for lower, upper in zip(rings, rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            if len(lower) == 1:
                bm.faces.new((lower[0], upper[i], upper[j]))
            elif len(upper) == 1:
                bm.faces.new((lower[i], lower[j], upper[0]))
            else:
                bm.faces.new((lower[i], lower[j], upper[j], upper[i]))
    if len(rings[0]) > 1:
        bm.faces.new(list(reversed(rings[0])))
    if len(rings[-1]) > 1:
        bm.faces.new(rings[-1])
    if scale is not None:
        bm.transform(Matrix.Diagonal((*scale, 1.0)))
    _closed(bm)
    bm.transform(Matrix.Translation(_vec(at)) @ _align(axis))
    return bm


def _plane(u, v, w, plane):
    if plane == "YZ":
        return (w, u, v)
    if plane == "XY":
        return (u, v, w)
    return (u, w, v)


def _area(points):
    return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1])) / 2


def prism(outline, depth, plane="YZ", at=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, segments=1, offset=0.0):
    points = [tuple(p) for p in outline]
    if _area(points) < 0:
        points.reverse()
    bm = bmesh.new()
    low = [bm.verts.new(_plane(u, v, offset - depth / 2, plane)) for u, v in points]
    high = [bm.verts.new(_plane(u, v, offset + depth / 2, plane)) for u, v in points]
    bm.faces.new(low)
    bm.faces.new(high)
    count = len(points)
    for i in range(count):
        j = (i + 1) % count
        bm.faces.new((low[i], low[j], high[j], high[i]))
    _closed(bm)
    if bevel:
        chamfer(bm, bevel, segments)
    return place(bm, at, rot)


def inset(points, distance, factors=None):
    pts = [Vector((p[0], p[1])) for p in points]
    if _area(points) < 0:
        distance = -distance
    count = len(pts)
    result = []
    for i in range(count):
        a, b, c = pts[i - 1], pts[i], pts[(i + 1) % count]
        n1 = Vector((-(b - a).y, (b - a).x)).normalized()
        n2 = Vector((-(c - b).y, (c - b).x)).normalized()
        bisector = n1 + n2
        if bisector.length < 1e-6:
            bisector = n1
        bisector.normalize()
        scale = 1 / max(0.5, bisector.dot(n1))
        amount = distance * (factors[i] if factors else 1.0)
        result.append((b + bisector * amount * scale).to_tuple())
    return result


def blade(outline, thickness, edge, plane="YZ", at=(0, 0, 0), rot=(0, 0, 0), factors=None):
    points = [tuple(p) for p in outline]
    if _area(points) < 0:
        points.reverse()
        if factors:
            factors = list(reversed(factors))
    inner = inset(points, edge, factors)
    bm = bmesh.new()
    rim = [bm.verts.new(_plane(u, v, 0.0, plane)) for u, v in points]
    left = [bm.verts.new(_plane(u, v, -thickness / 2, plane)) for u, v in inner]
    right = [bm.verts.new(_plane(u, v, thickness / 2, plane)) for u, v in inner]
    bm.faces.new(left)
    bm.faces.new(right)
    count = len(points)
    for i in range(count):
        j = (i + 1) % count
        bm.faces.new((left[i], left[j], rim[j], rim[i]))
        bm.faces.new((rim[i], rim[j], right[j], right[i]))
    _closed(bm)
    return place(bm, at, rot)


def wrap(bottom, top, radius, bands, seg=10, at=(0, 0, 0), axis=(0, 0, 1)):
    profile = [(radius * 0.86, bottom), (radius, bottom + 0.02)]
    step = (top - bottom - 0.04) / bands
    for i in range(bands):
        z = bottom + 0.02 + step * i
        profile += [
            (radius, z + step * 0.12),
            (radius * 1.08, z + step * 0.3),
            (radius * 1.08, z + step * 0.7),
            (radius, z + step * 0.88),
        ]
    profile += [(radius, top - 0.02), (radius * 0.86, top)]
    return lathe(profile, at=at, axis=axis, seg=seg)


def _frames(points, closed):
    count = len(points)
    tangents = []
    for i in range(count):
        if closed:
            a, b = points[i - 1], points[(i + 1) % count]
        else:
            a, b = points[max(0, i - 1)], points[min(count - 1, i + 1)]
        tangents.append((b - a).normalized())
    seed = Vector((0, 0, 1)) if abs(tangents[0].z) < 0.9 else Vector((1, 0, 0))
    normal = (seed - tangents[0] * seed.dot(tangents[0])).normalized()
    frames = []
    for i, tangent in enumerate(tangents):
        if i:
            normal = (normal - tangent * normal.dot(tangent)).normalized()
        frames.append((tangent, normal, tangent.cross(normal)))
    return frames


def tube(points, radius, seg=8, closed=False, radii=None, twist=0.0):
    path = [_vec(p) for p in points]
    frames = _frames(path, closed)
    bm = bmesh.new()
    rings = []
    count = len(path)
    for index, (point, (tangent, normal, binormal)) in enumerate(zip(path, frames)):
        r = radii[index] if radii else radius
        scale = 1.0
        if 0 < index < count - 1 or closed:
            before = (point - path[index - 1]).normalized()
            after = (path[(index + 1) % count] - point).normalized()
            scale = 1 / max(0.6, math.cos(before.angle(after, 0.0) / 2))
        ring = []
        for i in range(seg):
            angle = math.radians(twist) + 2 * math.pi * i / seg
            ring.append(bm.verts.new(point + (normal * math.cos(angle) + binormal * math.sin(angle)) * r * scale))
        rings.append(ring)
    pairs = list(zip(rings, rings[1:]))
    if closed:
        pairs.append((rings[-1], rings[0]))
    for lower, upper in pairs:
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((lower[i], lower[j], upper[j], upper[i]))
    if not closed:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    return _closed(bm)


def arc(center, radius, start, end, steps, plane="YZ", offset=0.0):
    points = []
    for i in range(steps + 1):
        angle = math.radians(start + (end - start) * i / steps)
        points.append(_plane(center[0] + radius * math.cos(angle), center[1] + radius * math.sin(angle), offset, plane))
    return points


def bezier(p0, p1, p2, p3, steps):
    a, b, c, d = _vec(p0), _vec(p1), _vec(p2), _vec(p3)
    points = []
    for i in range(steps + 1):
        t = i / steps
        u = 1 - t
        points.append((a * u * u * u + b * 3 * u * u * t + c * 3 * u * t * t + d * t * t * t).to_tuple())
    return points


def torus(major, minor, at=(0, 0, 0), axis=(0, 0, 1), seg=16, ring=8, scale=None):
    points = [(major * math.cos(2 * math.pi * i / seg), major * math.sin(2 * math.pi * i / seg), 0.0) for i in range(seg)]
    bm = tube(points, minor, ring, closed=True)
    if scale is not None:
        bm.transform(Matrix.Diagonal((*scale, 1.0)))
    bm.transform(Matrix.Translation(_vec(at)) @ _align(axis))
    return bm


def sphere(radius, at=(0, 0, 0), seg=12, rings=8, scale=None, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=radius)
    if scale is not None:
        bm.transform(Matrix.Diagonal((*scale, 1.0)))
    return place(bm, at, rot)


def rock(radius, at=(0, 0, 0), subdivisions=1, jitter=0.18, seed=1, scale=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=radius)
    generator = random.Random(seed)
    for vert in bm.verts:
        vert.co *= 1 + generator.uniform(-jitter, jitter)
    bm.transform(Matrix.Diagonal((*scale, 1.0)))
    return place(bm, at)


class Tool:
    def __init__(self, key):
        self.key = key
        self.parts = {}
        self.order = []
        self.markers = {}
        self.grip = ((0, 0, 1), (0, -1, 0))

    def add(self, role, appearance, *prims, spin=None, slide=None, keep=False):
        if role not in self.parts:
            self.parts[role] = {"look": appearance, "prims": [], "cuts": [], "spin": spin, "slide": slide, "keep": keep}
            self.order.append(role)
        entry = self.parts[role]
        if entry["look"] != appearance:
            raise ValueError(f"{self.key}_{role}: one look per part")
        for prim in prims:
            if isinstance(prim, (list, tuple)):
                entry["prims"].extend(prim)
            else:
                entry["prims"].append(prim)
        return self

    def cut(self, role, *prims):
        for prim in prims:
            if isinstance(prim, (list, tuple)):
                self.parts[role]["cuts"].extend(prim)
            else:
                self.parts[role]["cuts"].append(prim)
        return self

    def mark(self, name, at, forward=(0, -1, 0), up=(0, 0, 1)):
        self.markers[name] = (tuple(at), tuple(forward), tuple(up))
        return self

    def hold(self, thumb=(0, 0, 1), fingers=(0, -1, 0)):
        self.grip = (tuple(thumb), tuple(fingers))
        return self


def _material(appearance):
    material_name, rgb, _ = appearance
    name = f"{material_name}_{rgb[0]:02X}{rgb[1]:02X}{rgb[2]:02X}"
    material = bpy.data.materials.get(name)
    if material is None:
        material = bpy.data.materials.new(name)
        linear = [((c / 255) ** 2.2) for c in rgb]
        material.diffuse_color = (*linear, 1.0)
        material.roughness = 0.4 if material_name in ("Metal", "Glass") else 0.7
        material.metallic = 0.25 if material_name == "Metal" else 0.0
    return material


def _to_object(bm, name, collection):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    return obj


def _manifold(mesh):
    bm = bmesh.new()
    bm.from_mesh(mesh)
    ok = len(bm.faces) > 0 and all(len(e.link_faces) == 2 for e in bm.edges)
    bm.free()
    return ok


def boolean(base, prims, operation, workspace):
    name = base.name
    operands = [_to_object(prim, f"_{name}_{i}", workspace) for i, prim in enumerate(prims)]
    result = None
    for solver in ("MANIFOLD", "EXACT"):
        modifier = base.modifiers.new(operation.title(), "BOOLEAN")
        modifier.operation = operation
        modifier.operand_type = "COLLECTION"
        modifier.collection = workspace
        modifier.solver = solver
        depsgraph = bpy.context.evaluated_depsgraph_get()
        candidate = bpy.data.meshes.new_from_object(base.evaluated_get(depsgraph), depsgraph=depsgraph)
        base.modifiers.remove(modifier)
        if _manifold(candidate):
            result = candidate
            break
        bpy.data.meshes.remove(candidate)
    for operand in operands:
        mesh = operand.data
        bpy.data.objects.remove(operand)
        bpy.data.meshes.remove(mesh)
    if result is None:
        raise RuntimeError(f"{name}: {operation.lower()} failed with both solvers")
    old = base.data
    base.data = result
    bpy.data.meshes.remove(old)
    result.name = name
    return base


def union(prims, name, collection, workspace, cuts=()):
    base = _to_object(prims[0], name, collection)
    if len(prims) > 1:
        boolean(base, prims[1:], "UNION", workspace)
    if cuts:
        boolean(base, list(cuts), "DIFFERENCE", workspace)
    return base


def _slivers(bm, size):
    count = 0
    for face in bm.faces:
        corners = [v.co for v in face.verts]
        longest = max((corners[i] - corners[i - 1]).length for i in range(3))
        height = 2 * face.calc_area() / max(longest, 1e-12)
        if longest > size * 0.25 and height < size * 0.004:
            count += 1
    return count


def _split_long(bm, size):
    limit = 0.18 * size
    by_cuts = {}
    for edge in bm.edges:
        cuts = math.ceil(edge.calc_length() / limit) - 1
        if cuts > 0:
            by_cuts.setdefault(cuts, []).append(edge)
    for cuts, edges in by_cuts.items():
        bmesh.ops.subdivide_edges(bm, edges=edges, cuts=cuts, use_grid_fill=False)


def _tidy(obj):
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=1e-5)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(0.3), verts=bm.verts[:], edges=bm.edges[:])
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    low = Vector((min(v.co[i] for v in bm.verts) for i in range(3)))
    high = Vector((max(v.co[i] for v in bm.verts) for i in range(3)))
    size = (high - low).length
    trial = bm.copy()
    bmesh.ops.triangulate(trial, faces=trial.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
    if _slivers(trial, size):
        trial.free()
        _split_long(bm, size)
        bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
    else:
        bm.free()
        bm = trial
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.verts.index_update()
    coords = [tuple(round(c, 6) for c in v.co) for v in bm.verts]
    triangles = [[v.index for v in face.verts] for face in bm.faces]
    bm.free()
    order = sorted(range(len(coords)), key=lambda i: coords[i])
    remap = {old: new for new, old in enumerate(order)}
    faces = []
    for triangle in triangles:
        mapped = [remap[i] for i in triangle]
        start = mapped.index(min(mapped))
        faces.append(tuple(mapped[start:] + mapped[:start]))
    faces.sort()
    mesh.clear_geometry()
    mesh.from_pydata([coords[i] for i in order], [], faces)
    mesh.update()
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    mesh.set_sharp_from_angle(angle=SMOOTH_ANGLE)


def realize(tool, scene, workspace):
    collection = bpy.data.collections.new(tool.key)
    scene.collection.children.link(collection)
    groups = {}
    order = []
    for role in tool.order:
        entry = tool.parts[role]
        separate = entry["keep"] or entry["spin"] is not None or entry["slide"] is not None
        key = role if separate else ("look", entry["look"])
        if key not in groups:
            groups[key] = {"role": role, "look": entry["look"], "prims": [], "cuts": [], "spin": entry["spin"], "slide": entry["slide"]}
            order.append(key)
        groups[key]["prims"].extend(entry["prims"])
        groups[key]["cuts"].extend(entry["cuts"])
        if role == "Handle":
            groups[key]["role"] = "Handle"
    objects = []
    for key in order:
        group = groups[key]
        name = f"{tool.key}_{group['role']}"
        obj = union(group["prims"], name, collection, workspace, group["cuts"])
        _tidy(obj)
        obj.data.materials.clear()
        obj.data.materials.append(_material(group["look"]))
        obj["role"] = group["role"]
        objects.append((obj, group))
    return collection, objects
