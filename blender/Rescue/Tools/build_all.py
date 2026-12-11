import json
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent
ASSET = HERE.parent
ROOT = HERE.parents[2]
SCRATCH = ROOT / ".cache" / "run" / "H1" / "kit"
MASTER = ASSET / "Source" / "Rescue.blend"
MARKERS = ASSET / "Source" / "Rescue.json"
KIT = ROOT / "src" / "shared" / "Rescue" / "Kit.luau"
BATCHES = ("ambulance", "medic", "scene")
ORDER = (
    "Ambulance",
    "Stretcher",
    "MedicCap",
    "ScrubCap",
    "MedicVest",
    "Stethoscope",
    "MedicBag",
    "Defibrillator",
    "DripStand",
    "OxygenCart",
    "SceneCone",
    "SceneSign",
)
POINTS = ("Feet", "Engine", "Lamp", "Exhaust", "Stretcher", "Bench", "Head", "Hips", "GripHead", "GripFoot", "Grip")
LISTS = ("Wheels", "Seats", "Doors")
NUMBERS = ("Radius", "Width")
KNOWN = set(POINTS) | set(LISTS) | set(NUMBERS) | {"Mount", "Offset"}

HEADER = """--!strict

export type Part = { Name: string, Role: string, Center: Vector3, Size: Vector3 }
export type Entry = {
	Kind: string,
	Size: Vector3,
	Center: Vector3,
	Paint: Color3?,
	Parts: { Part },
	Wheels: { Vector3 }?,
	Radius: number?,
	Width: number?,
	Seats: { Vector3 }?,
	Feet: Vector3?,
	Engine: Vector3?,
	Doors: { Vector3 }?,
	Lamp: Vector3?,
	Exhaust: Vector3?,
	Stretcher: Vector3?,
	Bench: Vector3?,
	Head: Vector3?,
	Hips: Vector3?,
	GripHead: Vector3?,
	GripFoot: Vector3?,
	Grip: Vector3?,
	Mount: string?,
	Offset: CFrame?,
}

local kit: { [string]: Entry } = {"""


def run(batch):
    command = [
        bpy.app.binary_path,
        "-b",
        "--factory-startup",
        "--python-exit-code",
        "1",
        "-P",
        str(HERE / "build_rescue.py"),
        "--",
        batch,
        str(SCRATCH / f"{batch}.blend"),
        str(SCRATCH / f"{batch}.png"),
    ]
    result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", errors="replace")
    lines = [line for line in result.stdout.splitlines() if line.startswith(("[model]", "[defect", "[seat]", "[fit]")) or "Error" in line]
    return batch, result.returncode, lines


def build_batches(batches):
    SCRATCH.mkdir(parents=True, exist_ok=True)
    failed = []
    with ThreadPoolExecutor(max_workers=len(batches)) as pool:
        for batch, code, lines in pool.map(run, batches):
            for line in lines:
                print(line, flush=True)
            if code != 0:
                failed.append(batch)
    return failed


def merge(batches):
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    for collection in list(bpy.data.collections):
        bpy.data.collections.remove(collection)
    scene = bpy.context.scene
    scene.unit_settings.system = "NONE"
    scene.unit_settings.scale_length = 1.0
    scene["export_split"] = True
    keys = []
    for batch in batches:
        with bpy.data.libraries.load(str(SCRATCH / f"{batch}.blend"), link=False) as (source, target):
            target.collections = [name for name in source.collections if not name.startswith("_")]
        for collection in target.collections:
            if collection.name in keys:
                raise SystemExit(f"{collection.name} is built by two batches")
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


def number(value):
    text = f"{value:.3f}".rstrip("0").rstrip(".")
    return "0" if text in ("-0", "") else text


def vector(values):
    return f"Vector3.new({', '.join(number(v) for v in values)})"


def cframe(values):
    position = f"CFrame.new({', '.join(number(v) for v in values[:3])})"
    if len(values) == 3 or not any(values[3:]):
        return position
    return f"{position} * CFrame.Angles({', '.join(f'math.rad({number(v)})' for v in values[3:])})"


def entry_lines(key, data):
    markers = data["Markers"]
    unknown = sorted(set(markers) - KNOWN)
    if unknown:
        raise SystemExit(f"{key}: unknown markers {unknown}")
    size, low = data["Size"], data["Low"]
    lines = [f"\t{key} = {{", f'\t\tKind = "{data["Kind"]}",', f"\t\tSize = {vector(size)},"]
    lines.append(f"\t\tCenter = {vector([low[i] + size[i] / 2 for i in range(3)])},")
    if data["Paint"]:
        lines.append(f"\t\tPaint = Color3.fromRGB({', '.join(str(int(c)) for c in data['Paint'])}),")
    lines.append("\t\tParts = {")
    for part in data["Parts"]:
        fields = f'Name = "{part["Name"]}", Role = "{part["Role"]}", Center = {vector(part["Center"])}, Size = {vector(part["Size"])}'
        lines.append(f"\t\t\t{{ {fields} }},")
    lines.append("\t\t},")
    for name in LISTS:
        if name in markers:
            lines.append(f"\t\t{name} = {{ {', '.join(vector(point) for point in markers[name])} }},")
    for name in NUMBERS:
        if name in markers:
            lines.append(f"\t\t{name} = {number(markers[name])},")
    for name in POINTS:
        if name in markers:
            lines.append(f"\t\t{name} = {vector(markers[name])},")
    if "Mount" in markers:
        lines.append(f'\t\tMount = "{markers["Mount"]}",')
        lines.append(f"\t\tOffset = {cframe(markers.get('Offset', [0, 0, 0]))},")
    lines.append("\t},")
    return lines


def write_kit(records, order):
    lines = [HEADER]
    for key in order:
        lines.extend(entry_lines(key, records[key]))
    lines += ["}", "", "return table.freeze(kit)"]
    KIT.parent.mkdir(parents=True, exist_ok=True)
    KIT.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    stylua = shutil.which("stylua") or str(Path.home() / ".rokit" / "bin" / "stylua.exe")
    subprocess.run([stylua, str(KIT)], cwd=ROOT, check=True)


def main():
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    batches = list(BATCHES)
    if "--skip-build" not in arguments:
        failed = build_batches(batches)
        if failed:
            print(f"[build_all] batches with defects or errors: {', '.join(failed)}; master not written", flush=True)
            raise SystemExit(1)
    keys = merge(batches)
    if sorted(keys) != sorted(ORDER):
        raise SystemExit(f"[build_all] models do not match the published list: {sorted(set(keys) ^ set(ORDER))}")
    records = {}
    for batch in batches:
        records.update(json.loads((SCRATCH / f"{batch}.json").read_text(encoding="utf-8")))
    MARKERS.write_text(json.dumps(records, indent=1, sort_keys=True) + "\n", encoding="utf-8", newline="\n")
    write_kit(records, ORDER)
    total = sum(record["Triangles"] for record in records.values())
    print(f"[build_all] {len(keys)} models, {total} triangles -> {MASTER.relative_to(ROOT)}, {KIT.relative_to(ROOT)}", flush=True)


main()
