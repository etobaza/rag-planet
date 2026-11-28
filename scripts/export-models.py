import json
import os
import struct
import sys

import bpy
from io_scene_fbx.parse_fbx import parse
from mathutils import Vector

TRIANGLE_LIMIT = 20000
COLLISION_COLLECTION = "Collision"
SPLIT_PROPERTY = "export_split"
EXPORT_SETTINGS = {
    "global_scale": 1.0,
    "apply_unit_scale": True,
    "apply_scale_options": "FBX_SCALE_UNITS",
    "axis_forward": "-Z",
    "axis_up": "Y",
    "object_types": {"MESH", "EMPTY", "ARMATURE"},
    "use_mesh_modifiers": True,
    "mesh_smooth_type": "FACE",
    "use_triangles": True,
    "use_tspace": False,
    "use_custom_props": False,
    "bake_anim": False,
    "add_leaf_bones": False,
    "path_mode": "COPY",
    "embed_textures": True,
}


class ModelError(Exception):
    def __init__(self, problems):
        super().__init__("; ".join(problems))
        self.problems = problems


def asset_name(blend_path):
    return os.path.splitext(os.path.basename(blend_path))[0]


def scale_is_applied(obj):
    return all(abs(component - 1.0) < 1e-5 for component in obj.matrix_world.to_scale())


def layer_collection_of(view_layer, collection):
    stack = [view_layer.layer_collection]
    while stack:
        layer_collection = stack.pop()
        if layer_collection.collection == collection:
            return layer_collection
        stack.extend(layer_collection.children)
    return None


def unhide_collection(view_layer, collection):
    layer_collection = layer_collection_of(view_layer, collection)
    if layer_collection:
        layer_collection.exclude = False
        layer_collection.hide_viewport = False
    collection.hide_viewport = False
    for obj in collection.objects:
        obj.hide_viewport = False
    for child in collection.children:
        unhide_collection(view_layer, child)
    for obj in collection.all_objects:
        if obj.name in view_layer.objects:
            obj.hide_set(False, view_layer=view_layer)


def image_is_missing(image):
    if image.packed_file:
        return False
    return not os.path.exists(bpy.path.abspath(image.filepath, library=image.library))


def mesh_problems(obj, depsgraph):
    problems = []
    evaluated = obj.evaluated_get(depsgraph)
    mesh = evaluated.to_mesh()
    try:
        mesh.calc_loop_triangles()
        triangles = len(mesh.loop_triangles)
        if triangles > TRIANGLE_LIMIT:
            problems.append(f"{obj.name}: {triangles} triangles, over the Roblox limit of {TRIANGLE_LIMIT}; simplify or split it")
        materials = {
            mesh.materials[polygon.material_index]
            for polygon in mesh.polygons
            if polygon.material_index < len(mesh.materials) and mesh.materials[polygon.material_index]
        }
        if len(materials) > 1:
            problems.append(f"{obj.name}: uses {len(materials)} materials; split it into one mesh per material")
        degenerate = sum(1 for polygon in mesh.polygons if polygon.area < 1e-8)
        if degenerate:
            problems.append(f"{obj.name}: {degenerate} zero-area faces")
        used_vertices = set()
        for polygon in mesh.polygons:
            used_vertices.update(polygon.vertices)
        loose_vertices = len(mesh.vertices) - len(used_vertices)
        if loose_vertices:
            problems.append(f"{obj.name}: {loose_vertices} loose vertices")
        loose_edges = sum(1 for edge in mesh.edges if edge.is_loose)
        if loose_edges:
            problems.append(f"{obj.name}: {loose_edges} loose edges")
        for material in materials:
            if not material.node_tree:
                continue
            for node in material.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image and image_is_missing(node.image):
                    problems.append(f"{obj.name}: texture {node.image.name} is missing from disk; pack it or fix its path")
        return problems, triangles
    finally:
        evaluated.to_mesh_clear()


def size_in_studs(objects, depsgraph):
    corners = []
    for obj in objects:
        evaluated = obj.evaluated_get(depsgraph)
        corners.extend(evaluated.matrix_world @ Vector(corner) for corner in evaluated.bound_box)
    extent = [round(max(corner[axis] for corner in corners) - min(corner[axis] for corner in corners), 3) for axis in range(3)]
    return [extent[0], extent[2], extent[1]]


def first_node_end(data):
    if not data.startswith(b"Kaydara FBX Binary") or len(data) < 35:
        return None
    version = struct.unpack_from("<I", data, 23)[0]
    return struct.unpack_from("<Q" if version >= 7500 else "<I", data, 27)[0]


def same_geometry(path_a, path_b):
    with open(path_a, "rb") as file_a, open(path_b, "rb") as file_b:
        data_a, data_b = file_a.read(), file_b.read()
    end_a, end_b = first_node_end(data_a), first_node_end(data_b)
    if end_a is None or end_b is None:
        return False
    if data_a[end_a:] == data_b[end_b:]:
        return True
    first, first_version = parse(path_a)
    second, second_version = parse(path_b)
    return first_version == second_version and first.elems[1:] == second.elems[1:]


def export(objects, view_layer, path):
    for obj in view_layer.objects:
        obj.select_set(False)
    for obj in objects:
        obj.select_set(True)
    view_layer.objects.active = next(obj for obj in objects if obj.type == "MESH")
    temporary = path + ".tmp"
    try:
        bpy.ops.export_scene.fbx(filepath=temporary, use_selection=True, check_existing=False, **EXPORT_SETTINGS)
        if os.path.exists(path) and same_geometry(temporary, path):
            return False
        os.replace(temporary, path)
        return True
    finally:
        if os.path.exists(temporary):
            os.remove(temporary)


def split_exports(scene, view_layer, render, triangles, name, output_dir, collections):
    grouped = set()
    exports = []
    for collection in sorted(scene.collection.children, key=lambda item: item.name):
        members = [obj for obj in render if obj.name in collection.all_objects]
        meshes = [obj for obj in members if obj.type == "MESH"]
        grouped.update(members)
        if not meshes or (collections is not None and collection.name not in collections):
            continue
        os.makedirs(os.path.join(output_dir, name), exist_ok=True)
        exports.append({
            "file": f"{name}/{collection.name}.fbx",
            "meshes": len(meshes),
            "triangles": sum(triangles[obj.name] for obj in meshes),
            "changed": export(members, view_layer, os.path.join(output_dir, name, collection.name + ".fbx")),
        })
    loose = [obj.name for obj in render if obj not in grouped]
    if loose:
        raise ModelError([f"{', '.join(loose)}: {SPLIT_PROPERTY} masters export one file per top-level collection; move these into one"])
    return exports


def process(blend_path, output_dir, collections=None):
    bpy.ops.wm.open_mainfile(filepath=blend_path, load_ui=False)
    scene = bpy.context.scene
    view_layer = bpy.context.view_layer
    units = scene.unit_settings
    if units.system != "NONE" or abs(units.scale_length - 1.0) > 1e-9:
        raise ModelError([f"scene {scene.name}: Unit System is {units.system} at scale {units.scale_length}; set Unit System to None and Unit Scale to 1.0 so one unit is one stud"])
    if bpy.context.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    collision_collection = scene.collection.children.get(COLLISION_COLLECTION)
    collision_objects = set(collision_collection.all_objects) if collision_collection else set()
    collision = [obj for obj in collision_objects if obj.type == "MESH"]
    render = [
        obj for obj in scene.objects
        if obj.type in EXPORT_SETTINGS["object_types"] and obj not in collision_objects and obj.visible_get(view_layer=view_layer)
    ]
    meshes = [obj for obj in render if obj.type == "MESH"]
    if not meshes:
        raise ModelError([f"scene {scene.name}: no visible mesh to export; unhide the model or save the file with the right scene active"])
    if collision_collection:
        unhide_collection(view_layer, collision_collection)
    view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    problems = []
    for obj in render + collision:
        if not scale_is_applied(obj):
            scale = tuple(round(component, 4) for component in obj.matrix_world.to_scale())
            problems.append(f"{obj.name}: world scale {scale} is not applied; apply scale on it and its parents")
    triangles = {}
    for obj in meshes + collision:
        obj_problems, triangles[obj.name] = mesh_problems(obj, depsgraph)
        problems.extend(obj_problems)
    if problems:
        raise ModelError(problems)
    os.makedirs(output_dir, exist_ok=True)
    name = asset_name(blend_path)
    if collections is not None:
        available = {collection.name for collection in scene.collection.children if any(obj in meshes for obj in collection.all_objects)}
        if not scene.get(SPLIT_PROPERTY) or collections - available:
            raise ModelError([f"{name}: requested collections must contain visible meshes in a split asset: {', '.join(sorted(collections - available))}"])
    if scene.get(SPLIT_PROPERTY):
        if collision:
            raise ModelError([f"scene {scene.name}: {SPLIT_PROPERTY} masters cannot carry a {COLLISION_COLLECTION} collection"])
        exports = split_exports(scene, view_layer, render, triangles, name, output_dir, collections)
        return {"asset": name, "scene": scene.name, "size_studs": size_in_studs(meshes, depsgraph), "exports": exports}
    exports = [{
        "file": name + ".fbx",
        "meshes": len(meshes),
        "triangles": sum(triangles[obj.name] for obj in meshes),
        "changed": export(render, view_layer, os.path.join(output_dir, name + ".fbx")),
    }]
    if collision:
        exports.append({
            "file": name + "_Collision.fbx",
            "meshes": len(collision),
            "triangles": sum(triangles[obj.name] for obj in collision),
            "changed": export(collision, view_layer, os.path.join(output_dir, name + "_Collision.fbx")),
        })
    return {"asset": name, "scene": scene.name, "size_studs": size_in_studs(meshes, depsgraph), "exports": exports}


def main():
    arguments = sys.argv[sys.argv.index("--") + 1:]
    target = None
    collections = None
    if arguments[:1] == ["--collections"]:
        _, target, selected, *arguments = arguments
        collections = set(selected.split(","))
    failed = False
    for blend_path, output_dir in zip(arguments[0::2], arguments[1::2]):
        try:
            selected = collections if asset_name(blend_path) == target else None
            print("RESULT " + json.dumps(process(blend_path, output_dir, selected)), flush=True)
        except ModelError as error:
            failed = True
            print("ERROR " + json.dumps({"asset": asset_name(blend_path), "problems": error.problems}), flush=True)
    if failed:
        raise SystemExit(1)


main()
