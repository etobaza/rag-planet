import os
import sys

import bpy

TOOLS = os.path.dirname(os.path.abspath(__file__))
ASSET = os.path.dirname(TOOLS)
ROOT = os.path.abspath(os.path.join(ASSET, "..", ".."))
SCRATCH = os.path.join(ROOT, ".cache", "vehicles-build")
MASTER = os.path.join(ASSET, "Source", "Vehicles.blend")


def main():
    names = sys.argv[sys.argv.index("--") + 1 :]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "NONE"
    scene.unit_settings.scale_length = 1.0
    scene["export_split"] = True
    count = 0
    for name in names:
        with bpy.data.libraries.load(os.path.join(SCRATCH, name + ".blend"), link=False) as (source, target):
            target.collections = [c for c in source.collections if c == name]
        for collection in target.collections:
            scene.collection.children.link(collection)
            count += len(collection.all_objects)
    for library in list(bpy.data.libraries):
        bpy.data.libraries.remove(library)
    os.makedirs(os.path.dirname(MASTER), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=MASTER, compress=True)
    leftover = MASTER + "1"
    if os.path.exists(leftover):
        os.remove(leftover)
    print(f"[merge] {len(names)} vehicles, {count} meshes", flush=True)


main()
