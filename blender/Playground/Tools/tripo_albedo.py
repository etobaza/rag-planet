import math
from pathlib import Path

import bmesh
import bpy
import numpy as np

TOOLS = Path(__file__).resolve().parent
SOURCE = TOOLS.parent / "Source" / "Tripo"
IMAGES = TOOLS.parents[2] / "assets" / "images" / "Playground"
KINDS = ("objects", "meshes", "materials", "images", "textures")
SHORTEST = .025
VOXEL = .08


class Source:
    def __init__(self, name, transform):
        self.before = {kind: set(getattr(bpy.data, kind)) for kind in KINDS}
        bpy.ops.import_scene.gltf(filepath=str(SOURCE / f"{name}.glb"))
        meshes = [obj for obj in set(bpy.data.objects) - self.before["objects"] if obj.type == "MESH"]
        if len(meshes) != 1:
            raise ValueError(f"{name}.glb: expected one mesh, found {len(meshes)}")
        self.object = meshes[0]
        mesh = self.object.data
        mesh.transform(self.object.matrix_world)
        self.object.parent = None
        self.object.matrix_world.identity()
        points = np.empty(len(mesh.vertices) * 3)
        mesh.vertices.foreach_get("co", points)
        mesh.vertices.foreach_set("co", np.asarray(transform(points.reshape(-1, 3)), dtype=np.float64).ravel())
        mesh.update()
        for collection in list(self.object.users_collection):
            collection.objects.unlink(self.object)
        bpy.context.scene.collection.objects.link(self.object)
        textures = [node.image for material in mesh.materials if material and material.node_tree
                    for node in material.node_tree.nodes if node.type == "TEX_IMAGE" and node.image]
        if len(textures) != 1:
            raise ValueError(f"{name}.glb: expected one base colour image, found {len(textures)}")
        self.image = textures[0]

    def reduce(self, triangles, voxel=VOXEL):
        welded = bmesh.new()
        welded.from_mesh(self.object.data)
        bmesh.ops.remove_doubles(welded, verts=welded.verts[:], dist=1e-5)
        obj = _temporary(welded)
        _apply(obj, "REMESH", mode="VOXEL", voxel_size=voxel, adaptivity=0)
        shell = _finish(obj)
        found = list(_islands(shell))
        inner = {face for island, low, high in found for other, outer_low, outer_high in found
                 if other is not island and all(outer_low[i] <= low[i] and high[i] <= outer_high[i] for i in range(3))
                 for face in island}
        bmesh.ops.delete(shell, geom=list(inner), context="FACES")
        bmesh.ops.triangulate(shell, faces=shell.faces[:])
        count = len(shell.faces)
        obj = _temporary(shell)
        _apply(obj, "DECIMATE", ratio=min(1.0, triangles / count))
        return _finish(obj)

    def bake(self, low, name, size=1024, fill=(40, 48, 60), reach=0.4):
        scene = bpy.context.scene
        target = _temporary(tidy(low))
        image = bpy.data.images.new(name, size, size, alpha=False)
        image.colorspace_settings.name = "sRGB"
        image.pixels.foreach_set(np.tile(np.array([*(c / 255 for c in fill), 1.0], dtype=np.float32), size * size))
        for obj in scene.objects:
            obj.select_set(False)
        bpy.context.view_layer.objects.active = target
        target.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=6 / size, area_weight=0.0)
        bpy.ops.object.mode_set(mode="OBJECT")
        receiver = bpy.data.materials.new("_bake_target")
        receiver.use_nodes = True
        node = receiver.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = image
        receiver.node_tree.nodes.active = node
        target.data.materials.append(receiver)
        emitter = bpy.data.materials.new("_bake_source")
        emitter.use_nodes = True
        nodes, links = emitter.node_tree.nodes, emitter.node_tree.links
        nodes.clear()
        colour = nodes.new("ShaderNodeTexImage")
        colour.image = self.image
        emission = nodes.new("ShaderNodeEmission")
        output = nodes.new("ShaderNodeOutputMaterial")
        links.new(colour.outputs["Color"], emission.inputs["Color"])
        links.new(emission.outputs["Emission"], output.inputs["Surface"])
        self.object.data.materials.clear()
        self.object.data.materials.append(emitter)
        engine = scene.render.engine
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 4
        scene.cycles.seed = 0
        settings = scene.render.bake
        settings.use_selected_to_active = True
        settings.cage_extrusion = reach / 4
        settings.max_ray_distance = reach
        settings.margin = 6
        settings.target = "IMAGE_TEXTURES"
        self.object.select_set(True)
        bpy.ops.object.bake(type="EMIT")
        scene.render.engine = engine
        IMAGES.mkdir(parents=True, exist_ok=True)
        image.filepath_raw = str(IMAGES / f"{name}.png")
        image.file_format = "PNG"
        image.save()
        image.pack()
        target.data.materials.clear()
        result = _finish(target)
        self.discard(keep={image})
        return result, image

    def discard(self, keep=()):
        for kind in KINDS:
            collection = getattr(bpy.data, kind)
            for block in set(collection) - self.before[kind] - set(keep):
                collection.remove(block)


def union(base, *others):
    return _boolean(base, "UNION", others)


def cut(base, *others):
    return _boolean(base, "DIFFERENCE", others)


def tidy(bm, shortest=SHORTEST):
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    collapsed = True
    while collapsed:
        collapsed = False
        for edge in sorted((e for e in bm.edges if e.calc_length() < shortest), key=lambda e: e.calc_length()):
            if not edge.is_valid:
                continue
            a, b = edge.verts
            ring = {e.other_vert(a) for e in a.link_edges} & {e.other_vert(b) for e in b.link_edges}
            if len(ring) == 2 and all(len(f.verts) == 3 for f in edge.link_faces):
                bmesh.ops.pointmerge(bm, verts=[a, b], merge_co=(a.co + b.co) / 2)
                collapsed = True
    for edge in [e for e in bm.edges if 1e-6 < e.calc_length() < shortest]:
        a, b = edge.verts
        middle, offset = (a.co + b.co) / 2, (b.co - a.co).normalized() * shortest / 2
        a.co, b.co = middle - offset, middle + offset
    return bm


def _boolean(base, operation, others):
    obj = _temporary(base)
    operands = bpy.data.collections.new("_tripo_operands")
    for other in others:
        mesh = bpy.data.meshes.new("_tripo_operand")
        other.to_mesh(mesh)
        other.free()
        operands.objects.link(bpy.data.objects.new("_tripo_operand", mesh))
    _apply(obj, "BOOLEAN", operation=operation, operand_type="COLLECTION", collection=operands, solver="MANIFOLD")
    for operand in list(operands.objects):
        data = operand.data
        bpy.data.objects.remove(operand)
        bpy.data.meshes.remove(data)
    bpy.data.collections.remove(operands)
    result = _finish(obj)
    bmesh.ops.triangulate(result, faces=result.faces[:])
    return result


def _islands(bm):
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
        yield island, [min(p[i] for p in points) for i in range(3)], [max(p[i] for p in points) for i in range(3)]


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
