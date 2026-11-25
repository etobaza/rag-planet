import sys
from pathlib import Path

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

import animal_lib as lib
import procedural
import tripo_specs

PROCEDURAL = {
    "Bee": procedural.bee,
    "Cocoon": procedural.cocoon,
    "Web": procedural.web,
    "Snake": procedural.snake,
    "Spider": procedural.spider_body,
}


def build(group, out):
    lib.setup_scene()
    if group in PROCEDURAL:
        parts = PROCEDURAL[group]()
    else:
        parts = tripo_specs.build(group)
    target = lib.collection(group)
    total = 0
    for name in sorted(parts):
        bm = parts[name]
        triangles = lib.triangle_count(bm)
        total += triangles
        obj = lib.finalize(bm, name, target)
        size = obj.dimensions
        print(f"[part] {name}: {triangles} tris, size {size.x:.2f} x {size.y:.2f} x {size.z:.2f}, centre {tuple(round(c, 3) for c in obj.location)}", flush=True)
    print(f"[group] {group}: {total} tris", flush=True)
    bpy.ops.wm.save_as_mainfile(filepath=out)


def merge(out, sources):
    lib.setup_scene()
    scene = bpy.context.scene
    for source in sources:
        with bpy.data.libraries.load(source) as (data_from, data_to):
            data_to.collections = list(data_from.collections)
        for group in data_to.collections:
            scene.collection.children.link(group)
    keep = bpy.data.materials.get(lib.MATERIAL)
    for material in list(bpy.data.materials):
        if material is not keep and material.name.startswith(lib.MATERIAL):
            material.user_remap(keep)
            bpy.data.materials.remove(material)
    for library in list(bpy.data.libraries):
        bpy.data.libraries.remove(library)
    bpy.data.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=out, relative_remap=True)
    print(f"[merged] {out}", flush=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1 :]
    if args[0] == "--merge":
        merge(args[1], args[2:])
    else:
        build(args[0], args[1])


main()
