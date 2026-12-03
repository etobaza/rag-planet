import os
import sys

import bpy

TOOLS = os.path.dirname(os.path.abspath(__file__))
ASSET = os.path.dirname(TOOLS)
ROOT = os.path.abspath(os.path.join(ASSET, "..", ".."))
SCRATCH = os.path.join(ROOT, ".cache", "vehicles-build")
MASTER = os.path.join(ASSET, "Source", "Vehicles.blend")
sys.dont_write_bytecode = True
sys.path.insert(0, TOOLS)

from review_vehicles import FIT, add_review_scenes


def load(name, scene):
    with bpy.data.libraries.load(os.path.join(SCRATCH, name + ".blend"), link=False) as (source, target):
        target.collections = [c for c in source.collections if c == name]
    for collection in target.collections:
        scene.collection.children.link(collection)
    return sum(len(collection.all_objects) for collection in target.collections)


def update(names):
    bpy.ops.wm.open_mainfile(filepath=MASTER)
    scene = bpy.data.scenes["Export"]
    shared = bpy.data.materials["Vertex"]
    count = 0
    for name in names:
        old = scene.collection.children.get(name)
        if old:
            for obj in list(old.all_objects):
                mesh = obj.data
                bpy.data.objects.remove(obj)
                if not mesh.users:
                    bpy.data.meshes.remove(mesh)
            bpy.data.collections.remove(old)
        count += load(name, scene)
        for obj in scene.collection.children[name].all_objects:
            for slot in obj.material_slots:
                if slot.material is not shared:
                    spare = slot.material
                    slot.material = shared
                    if not spare.users:
                        bpy.data.materials.remove(spare)
    for library in list(bpy.data.libraries):
        bpy.data.libraries.remove(library)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=MASTER, compress=True)
    print(f"[merge] updated {', '.join(names)}, {count} meshes", flush=True)


def main():
    names = sys.argv[sys.argv.index("--") + 1 :]
    if names[0] == "--update":
        return update(names[1:])
    destination = MASTER
    if "--output" in names:
        index = names.index("--output")
        destination = names[index + 1]
        names = names[:index]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "NONE"
    scene.unit_settings.scale_length = 1.0
    scene["export_split"] = True
    count = 0
    for name in names:
        count += load(name, scene)
    for library in list(bpy.data.libraries):
        bpy.data.libraries.remove(library)
    add_review_scenes(scene, [name for name in names if name in FIT])
    os.makedirs(os.path.dirname(destination), exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=destination, compress=True)
    print(f"[merge] {len(names)} vehicles, {count} meshes", flush=True)


main()
