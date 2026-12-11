import json
import math
import sys
import types
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path[:0] = [str(HERE), str(HERE.parents[1] / "Law" / "Tools")]

import lawkit  # noqa: E402
from lawkit import TO_BLENDER  # noqa: E402


def law_review():
    path = HERE.parents[1] / "Law" / "Tools" / "review_law.py"
    body, tail = path.read_text(encoding="utf-8").rstrip().rsplit("\n", 1)
    if tail != "main()":
        raise SystemExit("review_law.py no longer ends with a bare main() call; update review_rescue.py")
    module = types.ModuleType("review_law")
    module.__file__ = str(path)
    exec(compile(body, str(path), "exec"), module.__dict__)
    return module


review = law_review()
ASSET = HERE.parent
review.RECORDS = json.loads((ASSET / "Source" / "Rescue.json").read_text(encoding="utf-8"))
review.CELLS = lawkit.ROOT / ".cache" / "run" / "H1" / "kit" / "cells"
review.OUT = review.CELLS.parent / "light" if review.LIGHT else ASSET / "QA"
base_stage = review.stage


def box_cells(record):
    marks = record["Markers"]
    stretcher, bench = marks["Stretcher"], marks["Bench"]
    return [
        ((0, 6.2, stretcher[2]), 5.6, 8, 180, True, {"hide": "DoorBack.*|BumperR", "riders": True}),
        ((2.4, 6.0, 1.6), 4.8, 6, 90, True, {"hide": "DoorSide.*", "riders": True}),
        ((bench[0] - 2.0, 5.6, bench[2]), 5.2, 26, 150, True, {"hide": "DoorBack.*|BumperR", "riders": True}),
        ((0, 9.6, 5.5), 6.4, 28, -30, False),
    ]


def cells(name, record):
    mid = review.centre(record)
    whole = max(0.55 * math.sqrt(sum(v * v for v in record["Size"])), 0.6)
    turns = ((12, -38), (12, 142), (4, -90), (62, 0))
    table = {
        "MedicVest": [((0, 0.1, 0), 1.7, e, a, False) for e, a in turns],
        "Stethoscope": [((0, 0.5, 0), 1.3, e, a, False) for e, a in ((12, -38), (12, 142), (4, -90), (4, 0))],
        "MedicBag": [(mid, whole * 1.25, 12, -38, False), (mid, whole * 1.25, 12, 142, False), (mid, whole, 4, -90, False), (mid, whole, 70, 0, False)],
        "Stretcher": [(mid, whole, 18, -38, False), (mid, whole, 18, 142, False), (mid, whole, 4, -90, False), ((0.8, 0.5, 2.3), 1.3, 14, -60, False)],
        "Defibrillator": [(mid, whole, 12, -38, False, {"glass": "clear"}), (mid, whole, 4, 0, False, {"glass": "clear"}), (mid, whole, 4, -90, False), (mid, whole, 30, 150, False)],
        "DripStand": [(mid, whole, 12, -38, False), ((0.25, 4.6, 0), 0.9, 10, -50, False), ((0, 0.3, 0), 0.9, 24, -30, False)],
        "OxygenCart": [(mid, whole, 12, -38, False), (mid, whole, 12, 142, False), ((0, 2.95, -0.1), 0.5, 12, -38, False)],
        "SceneCone": [(mid, whole, 15, -38, False)],
        "SceneSign": [(mid, whole, 15, -38, False), (mid, whole, 4, -90, False)],
    }
    return table[name]


def sheets():
    records = review.RECORDS
    ambulance = records["Ambulance"]
    plan = {"Ambulance": (5, [("Ambulance", cell) for cell in review.road_cells(ambulance) + box_cells(ambulance)])}
    plan["Headwear"] = (4, [(name, cell) for name in ("MedicCap", "ScrubCap") for cell in review.head_cells(records[name])])
    plan["Worn"] = (4, [(name, cell) for name in ("MedicVest", "Stethoscope", "MedicBag") for cell in cells(name, records[name])])
    plan["Stretcher"] = (4, [("Stretcher", cell) for cell in cells("Stretcher", records["Stretcher"])])
    plan["Props"] = (4, [(name, cell) for name in ("Defibrillator", "DripStand", "OxygenCart", "SceneCone", "SceneSign") for cell in cells(name, records[name])])
    return plan


def loaded(scene, extra):
    at = Matrix.Translation(TO_BLENDER @ Vector(review.RECORDS["Ambulance"]["Markers"]["Stretcher"]))
    for item in review.RECORDS["Stretcher"]["Parts"]:
        source = bpy.data.objects[item["Name"]]
        obj = bpy.data.objects.new("_Stretcher", source.data)
        obj.matrix_world = at @ source.matrix_world
        scene.collection.objects.link(obj)
        extra.append(obj)


def stage(scene, name, extra):
    swapped = base_stage(scene, name, extra)
    if name == "Ambulance":
        loaded(scene, extra)
    return swapped


def stowed():
    scene, extra = bpy.context.scene, []
    loaded(scene, extra)
    body = [bpy.data.objects[item["Name"]] for item in review.RECORDS["Ambulance"]["Parts"]]
    trees = [(obj.name, lawkit.world_tree(obj)[0]) for obj in body]
    failures = 0
    for obj in extra:
        own, points = lawkit.world_tree(obj)
        for name, tree in trees:
            if own.overlap(tree):
                print(f"[stow] DEFECT {obj.data.name} at the Stretcher mark cuts into {name}", flush=True)
                failures += 1
        best = (math.inf, "")
        for point in points:
            for name, tree in trees:
                hit = tree.find_nearest(Vector(point), 5.0)
                if hit[0] is not None and hit[3] < best[0]:
                    best = (hit[3], name)
        print(f"[stow] {obj.data.name} at the Stretcher mark: closest {best[0]:.3f} studs to {best[1]}", flush=True)
    for obj in extra:
        bpy.data.objects.remove(obj)
    return failures


review.sheets = sheets
review.stage = stage

if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    failures = 0 if "--no-motion" in arguments else stowed()
    try:
        review.main()
    except SystemExit as error:
        failures += 1 if error.code else 0
    if failures:
        raise SystemExit(1)
