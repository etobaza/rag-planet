import json
import re
import subprocess
import sys
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent
ASSET = HERE.parent
ROOT = HERE.parents[2]
SCRATCH = ROOT / ".cache" / "blender" / "Boats"
MASTER = ASSET / "Source" / "Boats.blend"
MARKERS = ASSET / "Source" / "Boats.json"
QA = ASSET / "QA" / "Boats.png"
BATCH = "boats"
ORDER = ("Speedboat", "PatrolBoat", "DockLifebuoy", "DockCleat", "DockPile", "DockLamp", "DockPedestal", "DockFender", "DockLadder")


def build():
    SCRATCH.mkdir(parents=True, exist_ok=True)
    command = [
        bpy.app.binary_path,
        "-b",
        "--factory-startup",
        "--python-exit-code",
        "1",
        "-P",
        str(HERE / "build_boats.py"),
        "--",
        BATCH,
        str(SCRATCH / f"{BATCH}.blend"),
        str(QA),
    ]
    result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", errors="replace")
    for line in result.stdout.splitlines():
        if line.startswith(("[model]", "[defect", "[seat]", "[fit]")) or "Error" in line:
            print(line, flush=True)
    return result.returncode == 0


def merge():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    for collection in list(bpy.data.collections):
        bpy.data.collections.remove(collection)
    scene = bpy.context.scene
    scene.unit_settings.system = "NONE"
    scene.unit_settings.scale_length = 1.0
    scene["export_split"] = True
    with bpy.data.libraries.load(str(SCRATCH / f"{BATCH}.blend"), link=False) as (source, target):
        target.collections = [name for name in source.collections if not name.startswith("_")]
    keys = []
    for collection in target.collections:
        scene.collection.children.link(collection)
        keys.append(collection.name)
    for material in list(bpy.data.materials):
        base = re.sub(r"\.\d{3}$", "", material.name)
        if base != material.name and base in bpy.data.materials:
            material.user_remap(bpy.data.materials[base])
            bpy.data.materials.remove(material)
    for library in list(bpy.data.libraries):
        bpy.data.libraries.remove(library)
    MASTER.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(MASTER), compress=False, relative_remap=True)
    return keys


def main():
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    if "--skip-build" not in arguments and not build():
        print("[build_all] boats has defects or errors; master not written", flush=True)
        raise SystemExit(1)
    keys = merge()
    if sorted(keys) != sorted(ORDER):
        raise SystemExit(f"[build_all] models do not match the published list: {sorted(set(keys) ^ set(ORDER))}")
    records = json.loads((SCRATCH / f"{BATCH}.json").read_text(encoding="utf-8"))
    MARKERS.write_text(json.dumps(records, indent=1, sort_keys=True) + "\n", encoding="utf-8", newline="\n")
    total = sum(record["Triangles"] for record in records.values())
    print(f"[build_all] {len(keys)} models, {total} triangles -> {MASTER.relative_to(ROOT)}", flush=True)


main()
