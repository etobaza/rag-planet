import importlib
import importlib.util
import json
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE))

import kit  # noqa: E402


def qa_module():
    spec = importlib.util.spec_from_file_location("qa_models", ROOT / "scripts" / "qa-models.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def roblox(vector):
    return [round(-vector[0], 4), round(vector[2], 4), round(vector[1], 4)]


def frame(forward, up):
    look = Vector(roblox(forward)).normalized()
    upward = Vector(roblox(up))
    upward = (upward - look * upward.dot(look)).normalized()
    back = -look
    right = upward.cross(back)
    return [[round(c, 4) for c in right], [round(c, 4) for c in upward], [round(c, 4) for c in back]]


def reset():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    for collection in list(bpy.data.collections):
        bpy.data.collections.remove(collection)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh)
    for material in list(bpy.data.materials):
        bpy.data.materials.remove(material)
    scene = bpy.context.scene
    scene.unit_settings.system = "NONE"
    scene.unit_settings.scale_length = 1.0
    return scene


def bounds(objects):
    points = [obj.matrix_world @ Vector(corner) for obj in objects for corner in obj.bound_box]
    low = Vector((min(p[i] for p in points) for i in range(3)))
    high = Vector((max(p[i] for p in points) for i in range(3)))
    return low, high


def record(tool, objects):
    parts = {}
    total = 0
    for obj, group in objects:
        low, high = bounds([obj])
        triangles = len(obj.data.polygons)
        total += triangles
        material, rgb, transparency = group["look"]
        size = high - low
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        volume = abs(bm.calc_volume())
        bm.free()
        part = {
            "volume": round(volume, 5),
            "material": material,
            "color": list(rgb),
            "center": roblox((low + high) / 2),
            "size": [round(abs(c), 4) for c in roblox(size)],
            "triangles": triangles,
        }
        if transparency:
            part["transparency"] = transparency
        if group["spin"] is not None:
            part["spin"] = roblox(Vector(group["spin"]).normalized())
        if group["slide"] is not None:
            part["slide"] = roblox(group["slide"])
        parts[obj["role"]] = part
    low, high = bounds([obj for obj, _ in objects])
    thumb, fingers = tool.grip
    markers = {}
    for name, (at, forward, up) in sorted(tool.markers.items()):
        markers[name] = {"position": roblox(at), "rotation": frame(forward, up)}
    return {
        "grip": frame(fingers, thumb),
        "markers": markers,
        "parts": parts,
        "triangles": total,
        "size": [round(abs(c), 4) for c in roblox(high - low)],
    }


def build(spec_name, out_path, preview=None, only=None):
    scene = reset()
    spec = importlib.import_module(spec_name)
    workspace = bpy.data.collections.new("_Workspace")
    scene.collection.children.link(workspace)
    records = {}
    built = []
    for key, function in spec.MODELS.items():
        if only and key not in only:
            continue
        tool = kit.Tool(key)
        function(tool)
        if "Handle" not in tool.parts:
            raise ValueError(f"{key}: needs a Handle part")
        _, objects = kit.realize(tool, scene, workspace)
        records[key] = record(tool, objects)
        built.extend(obj for obj, _ in objects)
    scene.collection.children.unlink(workspace)
    bpy.data.collections.remove(workspace)
    qa = qa_module()
    problems = qa.check(built, spec_name)
    if preview:
        qa.sheet(built, preview)
    out = Path(out_path)
    out.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(out), compress=False)
    out.with_suffix(".json").write_text(json.dumps(records, indent=1, sort_keys=True))
    for key, data in records.items():
        print(f"[tool] {key}: {len(data['parts'])} meshes, {data['triangles']} triangles, size {data['size']}", flush=True)
    return problems


def main():
    arguments = sys.argv[sys.argv.index("--") + 1 :]
    spec_name, out_path = arguments[0], str(Path(arguments[1]).resolve())
    preview = None
    only = None
    for argument in arguments[2:]:
        if argument.endswith(".png"):
            preview = str(Path(argument).resolve())
        else:
            only = set(argument.split(","))
    problems = build(spec_name, out_path, preview, only)
    if problems:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
