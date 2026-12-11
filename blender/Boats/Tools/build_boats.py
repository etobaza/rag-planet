import json
import sys
from importlib import import_module
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = next(folder for folder in HERE.parents if (folder / "default.project.json").exists())
sys.dont_write_bytecode = True
sys.path[:0] = [str(HERE), str(ROOT / "blender" / "Law" / "Tools")]

import bpy  # noqa: E402
import lawkit  # noqa: E402
import numpy as np  # noqa: E402
import propkit  # noqa: E402
import vehiclekit  # noqa: E402
from build_law import extras, tints  # noqa: E402

lawkit.BUDGETS["vehicle"] = (2500, 9500)
vehiclekit.RIGID_KINDS |= {"Speedboat", "PatrolBoat"}
BOTTOM = (46, 54, 70)


def antifoul(obj):
    mesh = obj.data
    attribute = mesh.color_attributes["Col"]
    values = np.empty(len(mesh.loops) * 4, dtype=np.float32)
    attribute.data.foreach_get("color", values)
    values = values.reshape(-1, 4)
    tint = np.array([(c / 255) ** 2.2 for c in BOTTOM], dtype=np.float32)
    for polygon in mesh.polygons:
        if polygon.normal.z < -0.3:
            values[list(polygon.loop_indices), :3] *= tint
    attribute.data.foreach_set("color", values.ravel())


def riders(model, objects):
    seats, feet = model.markers.get("Seats"), model.markers.get("Feet")
    return lawkit.rider_meshes(seats, feet, lawkit.grips(model, objects)) if seats else []


def build(batch, out_blend, preview=None, only=None):
    scene = propkit.reset_scene()
    spec = import_module(batch)
    scratch = bpy.data.collections.new("_scratch")
    scene.collection.children.link(scratch)
    groups, models, kit, problems = {}, {}, {}, []
    for name, function in spec.MODELS.items():
        if only and name not in only:
            continue
        model = function()
        collection = bpy.data.collections.new(name)
        scene.collection.children.link(collection)
        objects = lawkit.realize(model, collection, scratch)
        for obj in objects:
            if obj.name == f"{name}_Body":
                antifoul(obj)
        data = lawkit.record(model, objects)
        groups[name], models[name], kit[name] = objects, model, data
        problems += lawkit.verify(model, objects, data)
        size = data["Size"]
        print(f"[model] {name}: {len(objects)} meshes, {data['Triangles']} triangles, {size[0]:.2f} x {size[1]:.2f} x {size[2]:.2f} studs (Roblox x, y, z)", flush=True)
    bpy.data.collections.remove(scratch)
    for problem in problems:
        print(f"[defect] {batch} {problem}", flush=True)
    problems += lawkit.qa([obj for objects in groups.values() for obj in objects], batch)
    if preview:
        added = {name: extras(model) for name, model in models.items()}
        lawkit.sheet(groups, preview, tints=tints(models, groups))
        seated = {name: riders(model, groups[name]) for name, model in models.items()}
        lawkit.sheet(groups, str(Path(preview).with_name(Path(preview).stem + "Riders.png")), views=("front", "side", "top", "low"), tints=tints(models, groups), extras=seated)
        for meshes in list(added.values()) + list(seated.values()):
            for mesh in meshes:
                bpy.data.meshes.remove(mesh)
    out = Path(out_blend)
    out.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(out), compress=True)
    out.with_suffix(".json").write_text(json.dumps(kit, indent=1, sort_keys=True), encoding="utf-8")
    print(f"[defects] {batch}: {len(problems)}", flush=True)
    return problems


def main():
    arguments = sys.argv[sys.argv.index("--") + 1 :]
    batch, out_blend = arguments[0], str(Path(arguments[1]).resolve())
    preview, only = None, None
    for argument in arguments[2:]:
        if argument.endswith(".png"):
            preview = str(Path(argument).resolve())
        else:
            only = set(argument.split(","))
    if build(batch, out_blend, preview, only):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
