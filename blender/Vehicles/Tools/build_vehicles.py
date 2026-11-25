import json
import os
import sys

import bpy

TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
sys.path.insert(0, os.path.abspath(os.path.join(TOOLS, "..", "..", "..", "tools", "blender")))

import propkit  # noqa: E402
import vehiclekit  # noqa: E402
import vehicles  # noqa: E402


def main():
    arguments = sys.argv[sys.argv.index("--") + 1 :]
    name, out_blend = arguments[0], os.path.abspath(arguments[1])
    preview = os.path.abspath(arguments[2]) if len(arguments) > 2 else None
    scene = propkit.reset_scene()
    scratch = bpy.data.collections.new("_scratch")
    scene.collection.children.link(scratch)
    collection = bpy.data.collections.new(name)
    scene.collection.children.link(collection)
    spec = vehicles.VEHICLES[name]()
    objects = vehiclekit.build(spec, collection, scratch, vehicles.SIZES[name])
    bpy.data.collections.remove(scratch)
    report = {}
    for obj in objects:
        low, high = vehiclekit.roblox_bounds(obj)
        triangles = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        report[obj.name] = {
            "Triangles": triangles,
            "Center": [round(v, 3) for v in (low + high) / 2],
            "Size": [round(v, 3) for v in high - low],
        }
        print(f"[mesh] {obj.name}: {triangles} tris, centre {report[obj.name]['Center']}, size {report[obj.name]['Size']}", flush=True)
    problems = propkit.qa(objects, name)
    if preview:
        propkit.preview({name: objects}, preview, cell_px=900, elevation=22, azimuth=-38)
    os.makedirs(os.path.dirname(out_blend), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=out_blend, compress=True)
    with open(os.path.splitext(out_blend)[0] + ".json", "w", encoding="utf-8") as handle:
        json.dump(report, handle, indent=1, sort_keys=True)
    if problems:
        raise SystemExit(1)


main()
