import bmesh
import numpy as np

import animal_lib as lib
from animal_lib import box

SPECS = {}


def build(group):
    spec = SPECS[group]
    obj = lib.import_glb(lib.ASSET / "Source" / "Tripo" / f"{group}.glb")
    lib.align(obj, flip=spec.get("flip", False), yaw_offset=spec.get("yaw", 0.0))
    lib.place(obj, spec["axis"], spec["size"])
    for y0, y1, lean in spec.get("straighten", []):
        lib.straighten(obj, y0, y1, lean)
    skin = lib.Skin(obj, keep=spec["keep"])
    bm = lib.welded_bm(obj, spec["keep"])
    for region in spec.get("seal", []):
        lib.seal(bm, region)
    if spec.get("decimate"):
        bm = lib.decimate(bm, spec["decimate"])
    segments = {spec["root"]: bm}
    for cut in spec["cuts"]:
        if "planes" in cut:
            segments[cut["name"]] = lib.split_wedge(segments[cut["parent"]], cut["planes"], cut["pick"], label=f"{group} {cut['name']}")
            continue
        pieces = lib.split(
            segments[cut["parent"]],
            cut["co"],
            cut["no"],
            cut["picks"],
            region=cut.get("region"),
            depth=cut.get("depth", 0.06),
            shrink=cut.get("shrink", 0.8),
            label=f"{group} {cut['parent']}",
        )
        segments.update(pieces)
    for name in [n for n in segments if n.startswith("_")]:
        segments.pop(name).free()
    for bm in segments.values():
        bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
        lib.drop_debris(bm)
        lib.heal(bm)
        lib.relax_notches(bm)
        lib.fix_slivers(bm)
        lib.relax_notches(bm)
        lib.remove_self_overlaps(bm)
        lib.drop_debris(bm)
        lib.orient_outward(bm)
        lib.relax_notches(bm)
    for bm in segments.values():
        skin.paint(bm)
    return segments



def gape(hinge, front, down=True):
    hinge, front = np.array(hinge, dtype=float), np.array(front, dtype=float)
    along = front - hinge
    normal = np.array([0.0, -along[2], along[1]])
    normal /= np.linalg.norm(normal)
    if (normal[2] > 0) == down:
        normal = -normal
    return tuple(hinge), tuple(normal)


SPECS["Shark"] = {
    "axis": "y",
    "size": 24.0,
    "flip": True,
    "keep": None,
    "straighten": [(2.0, 7.8, False), (7.8, 12.0, True)],
    "seal": [box(x=(-1.0, 1.0), y=(-10.05, -8.3), z=(2.97, 3.75))],
    "decimate": 2950,
    "root": "Shark_Body",
    "cuts": [
        {"parent": "Shark_Body", "co": (0, -8.0, 0), "no": (0, -1, 0), "region": box(y=(-13, -7.0)), "picks": [("Shark_Head", box(x=(-5, 5), y=(-13, -8.0)))]},
        {"parent": "Shark_Head", "name": "Shark_Jaw", "planes": [gape((0, -8.25, 2.86), (0, -10.2, 2.8)), ((0, -8.32, 0), (0, -1, 0))], "pick": box(x=(-5, 5))},
        {"parent": "Shark_Body", "co": (0, 4.4, 0), "no": (0, 1, 0), "region": box(y=(3.5, 13)), "picks": [("Shark_Tail", box(x=(-5, 5), y=(4.4, 13)))], "depth": 0.015, "shrink": 0.6},
        {"parent": "Shark_Tail", "co": (0, 8.4, 0), "no": (0, 1, 0), "region": box(y=(7.5, 13)), "picks": [("Shark_Fin", box(x=(-5, 5), y=(8.4, 13)))], "depth": 0.04, "shrink": 0.6},
    ],
}


def tilted(upper, lower):
    upper, lower = np.array(upper, dtype=float), np.array(lower, dtype=float)
    along = lower - upper
    normal = np.array([0.0, along[2], -along[1]])
    normal /= np.linalg.norm(normal)
    if normal[1] > 0:
        normal = -normal
    return tuple(upper), tuple(normal)


def legs(prefix, parent, height, front, back, region_top, depth=0.06, gap=0.05):
    picks = [
        (f"{prefix}_LegFL", box(x=(gap, 9), y=front)),
        (f"{prefix}_LegFR", box(x=(-9, -gap), y=front)),
        (f"{prefix}_LegBL", box(x=(gap, 9), y=back)),
        (f"{prefix}_LegBR", box(x=(-9, -gap), y=back)),
    ]
    return {"parent": parent, "co": (0, 0, height), "no": (0, 0, -1), "region": box(z=(-1, region_top)), "picks": picks, "depth": depth}


def neck(parent, name, upper, lower, region, pick):
    co, no = tilted(upper, lower)
    return {"parent": parent, "co": co, "no": no, "region": region, "picks": [(name, pick)]}


SPECS["Bull"] = {
    "axis": "z",
    "size": 8.0,
    "keep": None,
    "straighten": [(4.6, 7.6, False)],
    "decimate": 3900,
    "root": "Bull_Body",
    "cuts": [
        {"parent": "Bull_Body", "co": (0, 0, 2.5), "no": (0, 0, -1), "region": box(x=(-0.8, 0.8), y=(-1.6, 0.6), z=(1.5, 3.2)), "picks": [("_groin", box(x=(-0.8, 0.8), y=(-1.6, 0.6)))], "depth": 0.0},
        legs("Bull", "Bull_Body", 2.2, (-9, -1), (1, 9), 2.9, gap=0.5),
        neck("Bull_Body", "Bull_Head", (0, -5.8, 6.0), (0, -6.8, 3.8), box(y=(-9, -4.5), z=(3.0, 9)), box(x=(-5, 5), y=(-9, -5.6))),
        {"parent": "Bull_Body", "co": (0, 5.3, 0), "no": (0, 1, 0), "region": box(x=(-1, 1), y=(4.8, 9), z=(4.8, 7.5)), "picks": [("Bull_Tail", box(x=(-1, 1), y=(5.3, 9)))], "depth": 0.05},
    ],
}

SPECS["Bear"] = {
    "axis": "y",
    "size": 15.0,
    "flip": True,
    "keep": "X",
    "seal": [box(x=(-0.5, 0.5), y=(-7.15, -5.7), z=(4.83, 5.4))],
    "decimate": 3800,
    "root": "Bear_Body",
    "cuts": [
        legs("Bear", "Bear_Body", 2.3, (-3.4, 0.4), (2.4, 7.0), 3.0, gap=0.35),
        neck("Bear_Body", "Bear_Head", (0, -4.8, 7.0), (0, -5.9, 4.0), box(y=(-9, -3.5), z=(3.2, 9)), box(x=(-5, 5), y=(-9, -5.0))),
        {"parent": "Bear_Head", "name": "Bear_Jaw", "planes": [gape((0, -5.85, 5.05), (0, -7.1, 5.0)), ((0, -5.85, 0), (0, -1, 0))], "pick": box(x=(-5, 5))},
    ],
}

SPECS["Gorilla"] = {
    "axis": "z",
    "size": 7.0,
    "flip": True,
    "keep": "X",
    "decimate": 4000,
    "root": "Gorilla_Body",
    "cuts": [
        {"parent": "Gorilla_Body", "co": (0, 0, 3.7), "no": (0, 0, -1), "region": box(y=(-3.9, -0.9), z=(-1, 4.2)), "picks": [("Gorilla_ArmL", box(x=(0.3, 3), y=(-3.9, -0.9))), ("Gorilla_ArmR", box(x=(-3, -0.3), y=(-3.9, -0.9)))]},
        {"parent": "Gorilla_Body", "co": (0, 0, 3.3), "no": (0, 0, -1), "region": box(y=(0.9, 4.5), z=(-1, 3.8)), "picks": [("Gorilla_LegL", box(x=(0.3, 3), y=(0.9, 4.5))), ("Gorilla_LegR", box(x=(-3, -0.3), y=(0.9, 4.5)))]},
        dict(neck("Gorilla_Body", "Gorilla_Head", (0, -2.0, 7.0), (0, -2.45, 4.3), box(x=(-1.3, 1.3), y=(-4.2, -1.5), z=(3.8, 7.5)), box(x=(-1.3, 1.3), y=(-4.2, -2.3))), depth=0.025, shrink=0.55),
    ],
}


def side_leg(parent, name, x, y_range, depth=0.06, shrink=0.8):
    sign = 1 if x > 0 else -1
    outer = sign * 4.5
    region = box(x=tuple(sorted((x - 0.25 * sign, outer))), y=y_range, z=(-1, 1.8))
    pick = box(x=tuple(sorted((x, outer))), y=y_range)
    return {"parent": parent, "co": (x, 0, 0), "no": (sign, 0, 0), "region": region, "picks": [(name, pick)], "depth": depth, "shrink": shrink}


SPECS["Croc"] = {
    "axis": "y",
    "size": 20.0,
    "flip": True,
    "keep": None,
    "straighten": [(0.5, 10.0, False)],
    "decimate": 4050,
    "root": "Croc_Body",
    "cuts": [
        side_leg("Croc_Body", "Croc_LegFL", 1.7, (-7.0, -3.6), shrink=0.65),
        side_leg("Croc_Body", "Croc_LegFR", -1.7, (-7.0, -3.6), shrink=0.65),
        side_leg("Croc_Body", "Croc_LegBL", 1.8, (-1.8, 1.8), shrink=0.65),
        side_leg("Croc_Body", "Croc_LegBR", -1.8, (-1.8, 1.8), shrink=0.65),
        {"parent": "Croc_Body", "co": (0, -6.4, 0), "no": (0, -1, 0), "region": box(x=(-1.4, 1.4), y=(-11, -5.6)), "picks": [("Croc_Head", box(x=(-2, 2), y=(-11, -6.4)))]},
        {"parent": "Croc_Head", "name": "Croc_Jaw", "planes": [gape((0, -7.3, 1.42), (0, -10.0, 1.25)), ((0, -6.9, 0), (0, -1, 0))], "pick": box(x=(-3, 3))},
        {"parent": "Croc_Body", "co": (0, 1.8, 0), "no": (0, 1, 0), "region": box(x=(-1.4, 1.4), y=(1.2, 11)), "picks": [("Croc_Tail1", box(x=(-2, 2), y=(1.8, 11)))], "depth": 0.05},
        {"parent": "Croc_Tail1", "co": (0, 5.8, 0), "no": (0, 1, 0), "region": box(x=(-1.4, 1.4), y=(5.0, 11)), "picks": [("Croc_Tail2", box(x=(-2, 2), y=(5.8, 11)))], "depth": 0.05},
    ],
}

SPECS["Rex"] = {
    "axis": "y",
    "size": 37.0,
    "keep": "X",
    "straighten": [(0.0, 18.5, False)],
    "decimate": 7800,
    "root": "Rex_Body",
    "cuts": [
        {"parent": "Rex_Body", "co": (0, 0, 3.8), "no": (0, 0, -1), "region": box(y=(-8, -1), z=(-1, 4.8)), "picks": [("Rex_ShinL", box(x=(0.3, 6), y=(-8, -1))), ("Rex_ShinR", box(x=(-6, -0.3), y=(-8, -1)))], "depth": 0.05},
        {"parent": "Rex_Body", "co": (0, 0, 5.3), "no": (0, 0, -1), "region": box(y=(-7.5, -0.5), z=(3.0, 6.2)), "picks": [("Rex_ThighL", box(x=(0.3, 6), y=(-7.5, -0.5))), ("Rex_ThighR", box(x=(-6, -0.3), y=(-7.5, -0.5)))], "depth": 0.08},
        {"parent": "Rex_Body", "co": (0, -13.0, 0), "no": (0, -1, 0), "region": box(y=(-19, -12), z=(6.5, 13)), "picks": [("Rex_Head", box(x=(-4, 4), y=(-19, -13.0)))]},
        {"parent": "Rex_Head", "name": "Rex_Jaw", "planes": [gape((0, -13.8, 9.95), (0, -18.2, 9.7)), ((0, -13.5, 0), (0, -1, 0))], "pick": box(x=(-4, 4))},
        {"parent": "Rex_Body", "co": (0, 2.0, 0), "no": (0, 1, 0), "region": box(y=(1.0, 19), z=(4.0, 12)), "picks": [("Rex_Tail1", box(x=(-3, 3), y=(2.0, 19)))], "depth": 0.04},
        {"parent": "Rex_Tail1", "co": (0, 9.5, 0), "no": (0, 1, 0), "region": box(y=(8.5, 19)), "picks": [("Rex_Tail2", box(x=(-3, 3), y=(9.5, 19)))], "depth": 0.05},
    ],
}

SPECS["Dog"] = {
    "axis": "y",
    "size": 5.0,
    "flip": True,
    "keep": "X",
    "straighten": [(1.2, 2.5, False)],
    "seal": [box(x=(-0.13, 0.13), y=(-2.4, -1.93), z=(1.71, 1.93))],
    "decimate": 2650,
    "root": "Dog_Body",
    "cuts": [
        legs("Dog", "Dog_Body", 0.8, (-9, -0.3), (0.3, 9), 1.1),
        neck("Dog_Body", "Dog_Head", (0, -1.45, 2.3), (0, -2.0, 1.45), box(y=(-3, -1.1), z=(1.2, 3)), box(x=(-2, 2), y=(-3, -1.6))),
        {"parent": "Dog_Head", "name": "Dog_Jaw", "planes": [gape((0, -1.95, 1.76), (0, -2.38, 1.76)), ((0, -1.95, 0), (0, -1, 0))], "pick": box(x=(-2, 2))},
        {"parent": "Dog_Body", "co": (0, 1.45, 0), "no": (0, 1, 0), "region": box(x=(-0.6, 0.6), y=(1.2, 3), z=(1.0, 2.2)), "picks": [("Dog_Tail", box(x=(-1, 1), y=(1.45, 3)))], "depth": 0.05},
    ],
}

SPECS["Cat"] = {
    "axis": "y",
    "size": 3.2,
    "flip": True,
    "keep": "X",
    "straighten": [(0.4, 1.6, False)],
    "decimate": 2350,
    "root": "Cat_Body",
    "cuts": [
        legs("Cat", "Cat_Body", 0.56, (-9, -0.3), (0.0, 9), 0.8),
        neck("Cat_Body", "Cat_Head", (0, -1.1, 1.5), (0, -1.35, 0.95), box(y=(-2, -0.9), z=(0.75, 2)), box(x=(-1, 1), y=(-2, -1.2))),
        {"parent": "Cat_Body", "co": (0, 0.62, 0), "no": (0, 1, 0), "region": box(x=(-0.35, 0.35), y=(0.4, 2), z=(0.8, 1.4)), "picks": [("Cat_Tail", box(x=(-1, 1), y=(0.62, 2)))], "depth": 0.05},
    ],
}
