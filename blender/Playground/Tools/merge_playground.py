import json
import os
import sys

import bpy

TOOLS = os.path.dirname(os.path.abspath(__file__))
ASSET = os.path.dirname(TOOLS)
ROOT = os.path.abspath(os.path.join(ASSET, "..", ".."))
SCRATCH = os.path.join(ROOT, ".cache", "playground-build")
MASTER = os.path.join(ASSET, "Source", "Playground.blend")
DATA = os.path.join(ASSET, "Source", "Playground.json")


def main():
    arguments = sys.argv[sys.argv.index("--") + 1 :]
    update = "--update" in arguments
    batches = [argument for argument in arguments if argument != "--update"]
    if update:
        bpy.ops.wm.open_mainfile(filepath=MASTER)
        with open(DATA, encoding="utf-8") as handle:
            kit = json.load(handle)
    else:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        kit = {}
    scene = bpy.context.scene
    scene.unit_settings.system = "NONE"
    scene.unit_settings.scale_length = 1.0
    scene["export_split"] = True
    collections = []
    merged = set()
    for batch in sorted(batches):
        path = os.path.join(SCRATCH, batch + ".blend")
        with open(os.path.join(SCRATCH, batch + ".json"), encoding="utf-8") as handle:
            data = json.load(handle)
        duplicate = set(data) & merged
        if duplicate:
            raise SystemExit(f"[merge] duplicate models {sorted(duplicate)} in {batch}")
        if update:
            for collection in list(scene.collection.children):
                if collection.name in data:
                    for obj in list(collection.all_objects):
                        bpy.data.objects.remove(obj, do_unlink=True)
                    bpy.data.collections.remove(collection)
        merged.update(data)
        kit.update(data)
        with bpy.data.libraries.load(path, link=False) as (source, target):
            target.collections = [name for name in source.collections if name in data]
        collections.extend(target.collections)
    for collection in sorted(collections, key=lambda c: c.name):
        scene.collection.children.link(collection)
    for library in list(bpy.data.libraries):
        bpy.data.libraries.remove(library)
    os.makedirs(os.path.dirname(MASTER), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=MASTER, compress=True)
    for leftover in (MASTER + "1",):
        if os.path.exists(leftover):
            os.remove(leftover)
    with open(DATA, "w", encoding="utf-8", newline="\n") as handle:
        json.dump(kit, handle, indent=1, sort_keys=True)
        handle.write("\n")
    print(f"[merge] {len(kit)} models, {sum(m['Triangles'] for m in kit.values())} triangles, {sum(len(m['Parts']) for m in kit.values())} meshes", flush=True)


main()
