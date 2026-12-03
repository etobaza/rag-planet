import json
import math
import os
import subprocess

TOOLS = os.path.dirname(os.path.abspath(__file__))
ASSET = os.path.dirname(TOOLS)
ROOT = os.path.abspath(os.path.join(ASSET, "..", ".."))
DATA = os.path.join(ASSET, "Source", "Playground.json")
OUT = os.path.join(ROOT, "src", "shared", "Sandbox", "PlaygroundKit.luau")


def number(value):
    value = round(float(value), 3)
    if value == 0:
        return "0"
    if value == int(value):
        return str(int(value))
    return f"{value:.3f}".rstrip("0")


def vector(values):
    return f"Vector3.new({', '.join(number(v) for v in values)})"


def normalize(v):
    length = math.sqrt(sum(c * c for c in v)) or 1.0
    return [c / length for c in v]


def cross(a, b):
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def cframe(position, matrix):
    identity = all(abs(matrix[i] - (1.0 if i in (0, 4, 8) else 0.0)) < 1e-6 for i in range(9))
    if identity:
        return f"CFrame.new({', '.join(number(v) for v in position)})"
    return f"CFrame.new({', '.join(number(v) for v in position)}, {', '.join(number(v) for v in matrix)})"


def marker(entry):
    look = normalize(entry["Look"])
    up = normalize(entry["Up"])
    if abs(sum(a * b for a, b in zip(look, up))) > 0.999:
        up = [0.0, 0.0, 1.0] if abs(look[1]) > 0.9 else [0.0, 1.0, 0.0]
    right = normalize(cross(look, up))
    true_up = cross(right, look)
    back = [-c for c in look]
    matrix = [right[0], true_up[0], back[0], right[1], true_up[1], back[1], right[2], true_up[2], back[2]]
    return cframe(entry["Position"], matrix)


def part(name, entry):
    r, g, b = entry["Color"]
    material = "SmoothPlastic" if entry["Material"] == "Glass" else entry["Material"]
    fields = [
        f"Material = Enum.Material.{material}",
        f"Color = Color3.fromRGB({r}, {g}, {b})",
        f'Collide = "{entry["Collide"]}"',
        f"Center = {vector(entry['Center'])}",
        f"Size = {vector(entry['Size'])}",
        f"Shadow = {'true' if entry['Shadow'] else 'false'}",
    ]
    if entry.get("Transparency"):
        fields.append(f"Transparency = {number(entry['Transparency'])}")
    if entry.get("Texture"):
        fields.append(f'Texture = "{entry["Texture"]}"')
    if entry.get("Motion"):
        fields.append(f'Motion = "{entry["Motion"]}"')
        fields.append(f"Axis = {vector(entry['Axis'])}")
        fields.append(f"Pivot = {vector(entry['Pivot'])}")
        fields.append(f"Range = {number(entry['Range'])}")
    return f"\t\t\t{name} = {{ {', '.join(fields)} }},"


def model(name, entry):
    owners = {box["Owner"] for box in entry["Boxes"]}
    for key, part_entry in entry["Parts"].items():
        if part_entry["Collide"] == "Boxes" and key not in owners:
            part_entry["Collide"] = "None"
    lines = [f"\t{name} = {{", f"\t\tSize = {vector(entry['Size'])},", f"\t\tTriangles = {entry['Triangles']},"]
    meta = entry.get("Meta", {})
    if "Hole" in meta:
        lines.append(f"\t\tHole = Vector2.new({number(meta['Hole'][0])}, {number(meta['Hole'][1])}),")
    if "Depth" in meta:
        lines.append(f"\t\tDepth = {number(meta['Depth'])},")
    if "Fade" in meta:
        lines.append(f"\t\tFade = {number(meta['Fade'])},")
    if meta.get("Breakable"):
        lines.append("\t\tBreakable = true,")
    lines.append("\t\tParts = {")
    lines.extend(part(key, entry["Parts"][key]) for key in sorted(entry["Parts"]))
    lines.append("\t\t},")
    lines.append("\t\tMarkers = {")
    lines.extend(f"\t\t\t{key} = {marker(entry['Markers'][key])}," for key in sorted(entry["Markers"]))
    lines.append("\t\t},")
    lines.append("\t\tBoxes = {")
    for box in entry["Boxes"]:
        lines.append(f'\t\t\t{{ Owner = "{box["Owner"]}", CFrame = {cframe(box["Center"], box["Rotation"])}, Size = {vector(box["Size"])} }},')
    lines.append("\t\t},")
    lines.append("\t},")
    return lines


HEADER = """--!strict

export type Part = {
\tMaterial: Enum.Material,
\tColor: Color3,
\tCollide: string,
\tCenter: Vector3,
\tSize: Vector3,
\tShadow: boolean,
\tTransparency: number?,
\tTexture: string?,
\tMotion: string?,
\tAxis: Vector3?,
\tPivot: Vector3?,
\tRange: number?,
}

export type Box = {
\tOwner: string,
\tCFrame: CFrame,
\tSize: Vector3,
}

export type Entry = {
\tSize: Vector3,
\tTriangles: number,
\tHole: Vector2?,
\tDepth: number?,
\tFade: number?,
\tBreakable: boolean?,
\tParts: { [string]: Part },
\tMarkers: { [string]: CFrame },
\tBoxes: { Box },
}

local kit: { [string]: Entry } = {
"""


def main():
    with open(DATA, encoding="utf-8") as handle:
        data = json.load(handle)
    lines = [HEADER.rstrip("\n")]
    for name in sorted(data):
        lines.extend(model(name, data[name]))
    lines.append("}")
    lines.append("")
    lines.append("return table.freeze(kit)")
    with open(OUT, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(lines) + "\n")
    subprocess.run(["stylua", OUT], check=False, cwd=ROOT)
    print(f"[kit] wrote {os.path.relpath(OUT, ROOT)} ({len(data)} models)")


main()
