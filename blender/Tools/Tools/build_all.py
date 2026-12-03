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
SCRATCH = ROOT / ".cache" / "tools-build"
MASTER = ASSET / "Source" / "Tools.blend"
MARKERS = ASSET / "Source" / "Tools.json"
RIGS = ROOT / "src" / "shared" / "Sandbox" / "ToolRigs.luau"
BATCHES = ("melee", "guns", "launchers", "throwables", "explosives", "beams", "gadgets", "medic", "projectiles")
MARKER_NAMES = ("Muzzle", "Tip", "Base", "Support", "Sight", "Eject", "Spark", "Back")
UNLIT = ("Neon", "Glass")
GOLD = (255, 196, 72)


def run(batch):
    command = [
        bpy.app.binary_path,
        "-b",
        "--factory-startup",
        "-P",
        str(HERE / "build_tools.py"),
        "--",
        batch,
        str(SCRATCH / f"{batch}.blend"),
        str(SCRATCH / f"{batch}.png"),
    ]
    result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", errors="replace")
    lines = [line for line in result.stdout.splitlines() if line.startswith("[") or "Error" in line]
    return batch, result.returncode, lines


def build_batches(batches):
    SCRATCH.mkdir(parents=True, exist_ok=True)
    failed = []
    with ThreadPoolExecutor(max_workers=len(batches)) as pool:
        for batch, code, lines in pool.map(run, batches):
            for line in lines:
                if not line.startswith("[tool]"):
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


def cframe(position, rotation):
    right, up, back = rotation
    identity = all(abs(a - b) < 1e-4 for a, b in zip(right + up + back, (1, 0, 0, 0, 1, 0, 0, 0, 1)))
    if identity:
        return f"CFrame.new({', '.join(number(v) for v in position)})"
    rows = [right[i] for i in range(3)], [up[i] for i in range(3)], [back[i] for i in range(3)]
    matrix = [rows[0][0], rows[1][0], rows[2][0], rows[0][1], rows[1][1], rows[2][1], rows[0][2], rows[1][2], rows[2][2]]
    return f"CFrame.new({', '.join(number(v) for v in list(position) + matrix)})"


def gold(rgb):
    light = (0.299 * rgb[0] + 0.587 * rgb[1] + 0.114 * rgb[2]) / 255
    shade = 0.62 + 0.45 * light
    return [min(255, round(GOLD[i] * shade * 0.88 + rgb[i] * 0.12)) for i in range(3)]


def color(rgb):
    return f"Color3.fromRGB({', '.join(str(int(c)) for c in rgb)})"


def rig_lines(key, data):
    lines = [f"\t{key} = {{"]
    lines.append(f"\t\tGrip = {cframe((0, 0, 0), data['grip'])},")
    for name in MARKER_NAMES:
        marker = data["markers"].get(name)
        if marker:
            lines.append(f"\t\t{name} = {cframe(marker['position'], marker['rotation'])},")
    unknown = sorted(set(data["markers"]) - set(MARKER_NAMES))
    if unknown:
        raise SystemExit(f"{key}: unknown markers {unknown}")
    lines.append(f"\t\tSize = {vector(data['size'])},")
    lines.append("\t\tParts = {")
    parts = data["parts"]
    lit = [role for role, part in parts.items() if part["material"] not in UNLIT]
    shadow = None
    if lit and max(data["size"]) >= 2.5:
        shadow = max(lit, key=lambda role: parts[role]["volume"])
    for role in sorted(parts):
        part = parts[role]
        material = "SmoothPlastic" if part["material"] == "Glass" else part["material"]
        fields = [f"Material = Enum.Material.{material}", f"Color = {color(part['color'])}"]
        if part["material"] not in UNLIT:
            fields.append(f"Gold = {color(gold(part['color']))}")
        if part.get("transparency"):
            fields.append(f"Transparency = {number(part['transparency'])}")
        fields.append(f"Shadow = {'true' if role == shadow else 'false'}")
        fields.append(f"Center = {vector(part['center'])}")
        if "spin" in part:
            fields.append(f"Spin = {vector(part['spin'])}")
        if "slide" in part:
            fields.append(f"Slide = {vector(part['slide'])}")
        lines.append(f"\t\t\t{role} = {{ {', '.join(fields)} }},")
    lines.append("\t\t},")
    lines.append("\t},")
    return lines


HEADER = """--!strict

export type Part = {
	Material: Enum.Material,
	Color: Color3,
	Gold: Color3?,
	Transparency: number?,
	Shadow: boolean,
	Center: Vector3,
	Spin: Vector3?,
	Slide: Vector3?,
}

export type Rig = {
	Grip: CFrame,
	Muzzle: CFrame?,
	Tip: CFrame?,
	Base: CFrame?,
	Support: CFrame?,
	Sight: CFrame?,
	Eject: CFrame?,
	Spark: CFrame?,
	Back: CFrame?,
	Size: Vector3,
	Parts: { [string]: Part },
}

local rigs: { [string]: Rig } = {"""


def write_rigs(records):
    lines = [HEADER]
    for key in sorted(records):
        lines.extend(rig_lines(key, records[key]))
    lines.append("}")
    lines.append("")
    lines.append("return table.freeze(rigs)")
    RIGS.write_text("\n".join(lines) + "\n", encoding="utf-8")
    stylua = shutil.which("stylua")
    if stylua:
        subprocess.run([stylua, str(RIGS)], cwd=ROOT, check=True)


def main():
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    batches = [batch for batch in BATCHES if (HERE / f"{batch}.py").exists()]
    if "--skip-build" not in arguments:
        failed = build_batches(batches)
        if failed:
            print(f"[build_all] batches with defects or errors: {', '.join(failed)}; master not written", flush=True)
            raise SystemExit(1)
    keys = merge(batches)
    records = {}
    for batch in batches:
        records.update(json.loads((SCRATCH / f"{batch}.json").read_text()))
    MARKERS.write_text(json.dumps(records, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    write_rigs(records)
    total = sum(record["triangles"] for record in records.values())
    print(f"[build_all] {len(keys)} tools, {total} triangles -> {MASTER.relative_to(ROOT)}, {RIGS.relative_to(ROOT)}", flush=True)


main()
