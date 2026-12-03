import json
import os
import re
import sys
from importlib import import_module
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, TOOLS)
sys.path.insert(0, os.path.abspath(os.path.join(TOOLS, "..", "..", "..", "tools", "blender")))

import propkit  # noqa: E402
import vehiclekit  # noqa: E402
from propkit import TO_BLENDER  # noqa: E402

FIT = json.loads((Path(TOOLS).parent / "References/Fit.json").read_text(encoding="utf-8"))
MODULES = {
    "Car": "road_rework",
    "Truck": "road_rework",
    "Tank": "special_rework",
    "Bicycle": "cycles_rework",
    "Scooter": "cycles_rework",
    "Wheelchair": "special_rework",
    "CarLod": "lod_rework",
    "BicycleLod": "lod_rework",
    "ScooterLod": "lod_rework",
}
SIZES = {"Car": 20, "Truck": 22, "Tank": 20, "Bicycle": 7, "Scooter": 6, "Wheelchair": 4, "CarLod": 5, "BicycleLod": 7, "ScooterLod": 6}


def set_origins(name, objects):
    fit = FIT[name]
    pivots = {"Wheel": fit["axles"][0]}
    for part in ("Fork", "Crank", "Turret", "Barrel"):
        if part.lower() in fit:
            pivots[part] = fit[part.lower()]
    if "rollers" in fit:
        x, y, z = fit["rollers"][:3]
        pivots["Roller"] = (-x, y, z)
    if "casters" in fit:
        pivots["Caster"] = fit["casters"][0]
        pivots["CasterFork"] = fit["swivel"]
    for obj in objects:
        part = obj.name.removeprefix(name + "_")
        pivot = pivots.get(part)
        if pivot is None and part in ("PedalL", "PedalR", "Steering"):
            low, high = vehiclekit.roblox_bounds(obj)
            pivot = (low + high) / 2
        if pivot is not None:
            at = TO_BLENDER @ Vector(pivot)
            obj.data.transform(Matrix.Translation(-at))
            obj.location = at
    bpy.context.view_layer.update()


def check_mounts(name, objects):
    config = (Path(TOOLS).parents[2] / "src/shared/Config/Vehicles.luau").read_text(encoding="utf-8")
    row = re.search(rf"\b{name}\s*=\s*row\(\{{(.*?)\n\t\t\}}\)", config, re.S)[1]
    expected = FIT[name]["axles"][0]
    radius = expected[1]
    parts = {obj.name.removeprefix(name + "_"): obj for obj in objects}
    low, high = vehiclekit.roblox_bounds(parts["Wheel"])
    center = (low + high) / 2
    width, height, depth = high - low
    if any(abs(a - b) > 0.015 for a, b in zip(center, expected)):
        raise ValueError(f"{name} wheel must be centered at the first physical axle {expected}, got {tuple(center)}")
    if abs(height - depth) > 0.025 or width >= min(height, depth):
        raise ValueError(f"{name} wheel must roll around X, got bounds {(width, height, depth)}")
    if name != "Tank" and abs(height - 2 * radius) > 0.03:
        raise ValueError(f"{name} tire radius {height / 2:.3f} differs from its physical radius {radius}")
    if name not in ("Tank", "Wheelchair") and abs(width - FIT[name]["width"]) > 0.025:
        raise ValueError(f"{name} tire width {width:.3f} differs from the fit reference")
    moving = {
        "Car": {"Steering"},
        "Truck": {"Steering"},
        "Tank": {"Turret", "Barrel", "TrackL", "TrackR", "Roller"},
        "Bicycle": {"Fork", "ForkTrim", "Crank", "PedalL", "PedalR"},
        "Scooter": {"Fork", "ForkTrim"},
        "Wheelchair": {"Caster", "CasterFork"},
    }
    if missing := moving[name] - parts.keys():
        raise ValueError(f"{name} missing articulation meshes {sorted(missing)}")
    panels = re.search(r"\bPanels\s*=\s*\{([^}]+)\}", row)
    if panels:
        expected_panels = set(re.findall(r'"(\w+)"', panels[1]))
        if missing := expected_panels - parts.keys():
            raise ValueError(f"{name} missing breakaway panels {sorted(missing)}")


def check_anchor(name, report):
    axles = FIT[name.removesuffix("Lod")]["axles"]
    middle = (axles[0][2] + axles[-1][2]) / 2
    trim = report[name + "_Trim"]
    center, size = trim["Center"], trim["Size"]
    if abs(center[0]) > 0.01 or abs(center[1] - size[1] / 2) > 0.01 or abs(center[2] - middle) > 0.01:
        raise ValueError(f"{name}_Trim must be bounded by the tyres: centred on X, resting on the ground and centred between the axles at Z {middle}, got centre {center} and size {size}")


def main():
    arguments = sys.argv[sys.argv.index("--") + 1 :]
    name, out_blend = arguments[0], os.path.abspath(arguments[1])
    preview = os.path.abspath(arguments[2]) if len(arguments) > 2 else None
    scene = propkit.reset_scene()
    scratch = bpy.data.collections.new("_scratch")
    scene.collection.children.link(scratch)
    collection = bpy.data.collections.new(name)
    scene.collection.children.link(collection)
    model = import_module(MODULES[name])
    objects = vehiclekit.build(getattr(model, name)(), collection, scratch, SIZES[name])
    if name in FIT:
        check_mounts(name, objects)
        set_origins(name, objects)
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
    if name.endswith("Lod"):
        check_anchor(name, report)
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
