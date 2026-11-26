import importlib.util
import json
import math
import shutil
import subprocess
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ASSET = HERE.parent
ROOT = ASSET.parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "blender" / "Tools" / "Tools"))

import kit  # noqa: E402

MASTER = ASSET / "Source" / "Anatomy.blend"
RIG = ROOT / "src" / "shared" / "Sandbox" / "AnatomyRig.luau"
BONE = kit.look("SmoothPlastic", (220, 214, 200))
SEEDS = {"ForearmBroken": 5}
SOFT = kit.look("SmoothPlastic", (126, 139, 134))


def qa_module():
    spec = importlib.util.spec_from_file_location("qa_models", ROOT / "scripts" / "qa-models.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def rb(point):
    return (-point[0], point[2], point[1])


def roblox(vector):
    return [round(-vector[0], 4), round(vector[2], 4), round(vector[1], 4)]


SPINS = [0]


def ell(center, radii, seg=14, rings=10):
    SPINS[0] += 1
    turn = SPINS[0] * 0.7391
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    bm.transform(Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(0.23 + turn * 0.31, 4, "X"))
    bm.transform(Matrix.Diagonal((radii[0], radii[2], radii[1], 1.0)))
    bm.transform(Matrix.Translation(Vector(rb(center))))
    return bm


def pipe(points, radius, seg=8, radii=None):
    return kit.tube([rb(p) for p in points], radius, seg=seg, radii=radii)


def slab(size, center, bevel=0.0):
    return kit.box((size[0], size[2], size[1]), at=rb(center), bevel=bevel, segments=2)


def bone(top, bottom, shaft, head, foot, state=0, seg=8, shift=(0.07, 0.0, 0.04)):
    top, bottom = Vector(top), Vector(bottom)
    side = Vector(shift)
    thick, thin, tip = shaft * 1.12, shaft * 0.9, shaft * 0.3

    def part(points, radii):
        return pipe([tuple(point) for point in points], shaft, seg=seg, radii=radii)

    if state == 0:
        return [part([top, top.lerp(bottom, 0.5), bottom], [thick, thin, thick]), ell(tuple(top), head), ell(tuple(bottom), foot)]
    if state == 1:
        upper = top.lerp(bottom, 0.43)
        lower = top.lerp(bottom, 0.5) + side
        return [
            part([top, top.lerp(upper, 0.6), upper], [thick, thin, tip]),
            ell(tuple(top), head),
            part([lower, lower.lerp(bottom, 0.4), bottom], [tip, thin, thick]),
            ell(tuple(bottom), foot),
        ]
    first = top.lerp(bottom, 0.3)
    middle = top.lerp(bottom, 0.38) + side
    middle_end = top.lerp(bottom, 0.6) + side * 0.6
    last = top.lerp(bottom, 0.68) - side * 0.5
    chip = top.lerp(bottom, 0.33) - side * 1.3
    flake = top.lerp(bottom, 0.64) + side * 1.6
    along = (bottom - top).normalized()
    return [
        part([top, top.lerp(first, 0.6), first], [thick, thin, tip]),
        ell(tuple(top), head),
        part([middle, middle.lerp(middle_end, 0.5), middle_end], [tip, thin * 0.95, tip]),
        part([last, last.lerp(bottom, 0.4), bottom], [tip, thin, thick]),
        ell(tuple(bottom), foot),
        part([chip, chip + along * shaft * 1.6, chip + along * shaft * 3.2], [tip * 0.7, shaft * 0.5, tip * 0.7]),
        part([flake, flake + along * shaft * 1.3, flake + along * shaft * 2.6], [tip * 0.7, shaft * 0.45, tip * 0.7]),
    ]


def skull():
    prims = [
        ell((0, 0.12, 0.06), (0.46, 0.42, 0.49), seg=18, rings=12),
        ell((0.002, -0.16, -0.22), (0.3, 0.24, 0.27), seg=16, rings=10),
        ell((-0.24, -0.1, -0.2), (0.17, 0.11, 0.2)),
        ell((0.243, -0.1, -0.2), (0.17, 0.11, 0.2)),
        ell((0.001, -0.33, -0.25), (0.23, 0.11, 0.21)),
    ]
    cuts = [
        ell((-0.185, 0.03, -0.52), (0.13, 0.12, 0.2)),
        ell((0.188, 0.03, -0.52), (0.13, 0.12, 0.2)),
        ell((0.003, -0.15, -0.52), (0.065, 0.1, 0.13), seg=10, rings=8),
    ]
    return prims, cuts


def jaw():
    left = [(-0.34, -0.2, 0.16), (-0.35, -0.44, 0.1), (-0.26, -0.5, -0.18), (-0.1, -0.52, -0.42)]
    right = [(-x, y, z) for x, y, z in reversed(left)]
    path = left + [(0, -0.53, -0.47)] + right
    radii = [0.085, 0.09, 0.075, 0.075, 0.08, 0.075, 0.075, 0.09, 0.085]
    return [
        pipe(path, 0.08, seg=8, radii=radii),
        ell((0, -0.52, -0.44), (0.15, 0.085, 0.085)),
        ell((-0.34, -0.19, 0.16), (0.1, 0.1, 0.1), seg=10, rings=8),
        ell((0.34, -0.19, 0.16), (0.1, 0.1, 0.1), seg=10, rings=8),
    ], []


def brain():
    return [
        ell((-0.1, 0.18, 0.06), (0.27, 0.27, 0.37), seg=16, rings=12),
        ell((0.1, 0.18, 0.06), (0.27, 0.27, 0.37), seg=16, rings=12),
        ell((0.002, -0.04, 0.25), (0.23, 0.14, 0.17)),
        pipe([(0.001, 0.02, 0.12), (0.001, -0.2, 0.16), (0.001, -0.36, 0.13)], 0.1, seg=8, radii=[0.12, 0.1, 0.08]),
    ], []


def rib_points(height, wide, deep, drop, side, start, finish, steps=6):
    points = []
    for index in range(steps + 1):
        turn = start + (finish - start) * index / steps
        fall = drop * (turn / math.pi) ** 1.3
        depth = deep * math.cos(turn) * (0.84 if turn < math.pi / 2 else 1.0)
        points.append((side * wide * math.sin(turn), height - fall, depth))
    return points


def rib(height, wide, deep, drop, side, reach, broken=False):
    start, finish = 0.2, 0.2 + (math.pi - 0.37) * reach
    if not broken:
        return [pipe(rib_points(height, wide, deep, drop, side, start, finish, 10), 0.045, seg=6)]
    cut = start + (finish - start) * 0.55
    back = rib_points(height, wide, deep, drop, side, start, cut - 0.13)
    front = rib_points(height + 0.05, wide * 0.9, deep * 0.94, drop, side, cut + 0.13, finish)
    taper = [0.045] * (len(back) - 1) + [0.018]
    return [pipe(back, 0.045, seg=6, radii=taper), pipe(front, 0.045, seg=6, radii=list(reversed(taper)))]


RIBS = [
    (0.7, 0.5, 0.33, 0.1, 1.0),
    (0.55, 0.62, 0.38, 0.13, 1.0),
    (0.39, 0.7, 0.42, 0.15, 1.0),
    (0.22, 0.74, 0.44, 0.17, 1.0),
    (0.05, 0.74, 0.44, 0.19, 1.0),
    (-0.12, 0.7, 0.42, 0.2, 0.93),
    (-0.29, 0.64, 0.4, 0.2, 0.78),
    (-0.45, 0.57, 0.38, 0.16, 0.56),
]
SNAPPED = {0: set(), 1: {(-1, 2), (-1, 3)}, 2: {(-1, 1), (-1, 2), (-1, 3), (-1, 4), (1, 2), (1, 3), (1, 5)}}


def ribcage(state=0):
    prims = []
    if state < 2:
        prims.append(slab((0.19, 0.78, 0.07), (0.001, 0.24, -0.41), bevel=0.025))
    else:
        prims.append(slab((0.19, 0.4, 0.07), (0.001, 0.45, -0.41), bevel=0.025))
        prims.append(slab((0.19, 0.3, 0.07), (0.001, 0.0, -0.41), bevel=0.025))
    prims.append(pipe([(0.0015, -0.5, 0.3), (0.0015, 0.2, 0.33), (0.0015, 0.8, 0.28)], 0.06, seg=8))
    for index, (height, wide, deep, drop, reach) in enumerate(RIBS):
        for side in (-1, 1):
            prims.extend(rib(height, wide, deep, drop, side, reach, (side, index) in SNAPPED[state]))
    return prims, []


def spine(low, high, depth):
    points = []
    radii = []
    steps = max(4, int(round((high - low) / 0.1)))
    for step in range(steps + 1):
        t = step / steps
        points.append((0.0015, low + (high - low) * t, depth + 0.05 * math.sin(t * math.pi)))
        radii.append(0.115 if step % 2 == 0 else 0.085)
    return [pipe(points, 0.09, seg=8, radii=radii)], []


def collarbone(side):
    return [
        pipe([(side * 0.05, 0.68, -0.4), (side * 0.42, 0.76, -0.3), (side * 0.8, 0.74, -0.02)], 0.05, seg=8),
        ell((side * 0.82, 0.72, 0.02), (0.1, 0.1, 0.1), seg=10, rings=8),
        ell((side * 0.06, 0.68, -0.4), (0.08, 0.07, 0.07), seg=10, rings=8),
    ], []


def blade(side):
    return [
        ell((side * 0.54, 0.42, 0.45), (0.2, 0.27, 0.045)),
        pipe([(side * 0.48, 0.58, 0.46), (side * 0.8, 0.72, 0.12)], 0.045, seg=6),
    ], []


def heart():
    return [
        ell((-0.2, 0.17, -0.1), (0.17, 0.17, 0.14)),
        ell((-0.23, 0.05, -0.11), (0.13, 0.15, 0.12)),
        ell((-0.13, 0.25, -0.08), (0.13, 0.12, 0.12)),
        pipe([(-0.15, 0.24, -0.07), (-0.1, 0.44, 0.0), (-0.02, 0.5, 0.1), (0.0, 0.36, 0.18)], 0.055, seg=8),
        pipe([(-0.26, 0.24, -0.1), (-0.3, 0.44, -0.06)], 0.05, seg=8),
    ], []


def lung(side):
    center = (side * 0.43, 0.24, 0.02)
    return [
        ell(center, (0.2, 0.4, 0.25), seg=16, rings=12),
        ell((side * 0.4, 0.0, 0.03), (0.21, 0.22, 0.26)),
        ell((side * 0.4, 0.5, 0.02), (0.14, 0.18, 0.17), seg=10, rings=8),
    ], []


def liver():
    return [
        ell((0.32, -0.58, -0.1), (0.36, 0.16, 0.25), seg=16, rings=10),
        ell((0.02, -0.55, -0.14), (0.2, 0.11, 0.17)),
        ell((0.5, -0.5, -0.02), (0.17, 0.18, 0.2)),
    ], []


def stomach():
    return [
        ell((-0.36, -0.52, -0.16), (0.2, 0.16, 0.15)),
        ell((-0.24, -0.63, -0.17), (0.17, 0.1, 0.12)),
        pipe([(-0.3, -0.38, -0.1), (-0.2, -0.22, -0.02), (-0.1, -0.05, 0.08)], 0.05, seg=8),
        pipe([(-0.14, -0.66, -0.17), (0.0, -0.72, -0.16)], 0.06, seg=8),
    ], []


def pelvis(state=0):
    spread = {0: (0.0, 0.0), 1: (0.0, 0.2), 2: (0.22, 0.2)}[state]
    prims = [ell((0.001, 0.02, 0.3), (0.26, 0.2, 0.13))]
    if state < 2:
        prims.append(
            pipe(
                [(-0.52, -0.17, 0.03), (-0.32, -0.22, -0.2), (0.003, -0.25, -0.3), (0.32, -0.22, -0.2), (0.52, -0.17, 0.03)],
                0.075,
                seg=8,
            )
        )
    else:
        prims.append(pipe([(-0.62, -0.2, 0.0), (-0.42, -0.26, -0.2), (-0.12, -0.3, -0.3)], 0.075, seg=8, radii=[0.075, 0.075, 0.03]))
        prims.append(pipe([(0.62, -0.2, 0.0), (0.42, -0.26, -0.2), (0.1, -0.2, -0.33)], 0.075, seg=8, radii=[0.075, 0.075, 0.03]))
    for index, side in enumerate((-1, 1)):
        out = spread[index]
        drop = out * 0.5
        prims.append(ell((side * (0.4 + out), 0.07 - drop, 0.2), (0.3 - out * 0.4, 0.24, 0.13), seg=16, rings=10))
        prims.append(ell((side * (0.5 + out), -0.12 - drop, 0.07), (0.21, 0.2, 0.22), seg=16, rings=10))
    return prims, []


def gut():
    prims = []
    for index, height in enumerate([0.27, 0.16, 0.05, -0.06, -0.17]):
        points = []
        for step in range(9):
            x = -0.4 + 0.1 * step
            points.append((x + 0.002 * index, height + 0.028 * math.sin(x * 11), -0.19))
        prims.append(pipe(points, 0.082, seg=8))
    frame = [
        (0.47, -0.16, -0.14),
        (0.5, 0.12, -0.14),
        (0.44, 0.34, -0.14),
        (0.2, 0.42, -0.15),
        (-0.2, 0.42, -0.15),
        (-0.44, 0.34, -0.14),
        (-0.5, 0.12, -0.14),
        (-0.46, -0.14, -0.14),
        (-0.24, -0.27, -0.15),
    ]
    prims.append(pipe(frame, 0.11, seg=8))
    return prims, []


def kidney(side):
    return [
        ell((side * 0.37, 0.09, 0.22), (0.1, 0.15, 0.085)),
        ell((side * 0.34, 0.01, 0.22), (0.085, 0.09, 0.08), seg=10, rings=8),
        pipe([(side * 0.36, 0.05, 0.22), (side * 0.14, -0.1, 0.22)], 0.035, seg=6),
    ], []


def humerus(state=0):
    return bone((-0.12, 0.44, -0.02), (0.2, -0.37, -0.02), 0.07, (0.13, 0.13, 0.13), (0.15, 0.085, 0.11), state), []


def forearm(state=0):
    prims = bone((0.0, 0.4, 0.0), (0.0, -0.4, 0.0), 0.045, (0.075, 0.07, 0.085), (0.07, 0.06, 0.08), state, shift=(-0.05, 0.0, 0.035))
    prims += bone((0.13, 0.4, 0.0), (0.13, -0.4, 0.0), 0.04, (0.07, 0.07, 0.08), (0.08, 0.06, 0.085), state, shift=(0.05, 0.0, -0.03))
    prims.append(ell((0.065, 0.41, 0.0), (0.15, 0.085, 0.11)))
    prims.append(ell((0.065, -0.41, 0.0), (0.16, 0.075, 0.105)))
    return prims, []


def hand():
    prims = [ell((0.015, 0.06, 0.0), (0.19, 0.085, 0.1))]
    fingers = [(-0.16, -0.36, 0.085), (-0.055, -0.42, 0.03), (0.055, -0.41, 0.03), (0.16, -0.35, 0.03)]
    for x, tip, curl in fingers:
        prims.append(
            pipe(
                [(x * 0.7, 0.02, 0.0), (x, -0.16, -0.01), (x * 1.05, tip + 0.1, -0.04), (x * 1.05, tip, -0.09 - curl * 0.3)],
                0.036,
                seg=6,
                radii=[0.045, 0.04, 0.036, 0.03],
            )
        )
        prims.append(ell((x, -0.16, -0.01), (0.05, 0.045, 0.05), seg=8, rings=6))
    prims.append(pipe([(-0.07, 0.05, -0.02), (-0.26, -0.05, -0.1), (-0.3, -0.2, -0.16)], 0.045, seg=6, radii=[0.055, 0.045, 0.036]))
    return prims, []


def femur(state=0):
    prims = bone((0.07, 0.42, 0.03), (0.064, -0.41, 0.03), 0.085, (0.12, 0.12, 0.12), (0.17, 0.11, 0.135), state)
    prims.append(pipe([(0.07, 0.42, 0.03), (-0.03, 0.5, 0.03), (-0.1, 0.55, 0.03)], 0.075, seg=8))
    prims.append(ell((-0.12, 0.56, 0.03), (0.125, 0.125, 0.125)))
    prims.append(ell((0.17, 0.46, 0.04), (0.1, 0.12, 0.1)))
    prims.append(ell((-0.035, -0.44, 0.03), (0.115, 0.11, 0.135)))
    prims.append(ell((0.165, -0.44, 0.03), (0.115, 0.11, 0.135)))
    return prims, []


def shin(state=0):
    prims = bone((0.05, 0.44, 0.0), (0.05, -0.5, 0.0), 0.075, (0.18, 0.09, 0.14), (0.12, 0.09, 0.12), state)
    prims += bone((0.2, 0.4, 0.03), (0.19, -0.5, 0.02), 0.04, (0.075, 0.07, 0.075), (0.075, 0.08, 0.075), 1 if state else 0, seg=6, shift=(0.05, 0.0, -0.03))
    return prims, []


def foot():
    prims = [
        ell((0.06, -0.07, 0.3), (0.13, 0.12, 0.2)),
        ell((0.06, -0.03, 0.04), (0.19, 0.11, 0.2)),
        ell((0.055, -0.085, -0.15), (0.25, 0.075, 0.17), seg=16, rings=10),
    ]
    toes = [(-0.13, -0.56, 0.05), (-0.04, -0.6, 0.044), (0.05, -0.59, 0.04), (0.14, -0.56, 0.038), (0.23, -0.5, 0.036)]
    for x, tip, radius in toes:
        prims.append(
            pipe(
                [(0.06 + (x - 0.06) * 0.6, -0.05, -0.04), (x, -0.12, -0.3), (x * 1.05, -0.17, tip)],
                radius,
                seg=6,
                radii=[radius * 1.2, radius, radius * 0.9],
            )
        )
        prims.append(ell((x, -0.12, -0.3), (radius * 1.9, radius * 1.8, radius * 2.0), seg=8, rings=6))
    return prims, []


def chunk(index):
    planes = [
        ((0.04, 0.0, 0.02), (1.0, 0.22, 0.12)),
        ((0.0, 0.03, 0.06), (0.14, -0.3, 1.0)),
        ((0.0, -0.05, 0.0), (-0.2, 1.0, 0.25)),
    ]
    keep = [
        (1, 1, 0),
        (1, -1, 0),
        (-1, 0, 1),
        (-1, 1, -1),
        (-1, -1, -1),
        (1, 0, 0),
    ][index]
    bm = kit.box((1.0, 1.0, 1.0), bevel=0.2, segments=3)
    if index == 5:
        return None
    for (point, normal), side in zip(planes, keep):
        if side == 0:
            continue
        result = bmesh.ops.bisect_plane(
            bm,
            geom=bm.verts[:] + bm.edges[:] + bm.faces[:],
            plane_co=Vector(point),
            plane_no=Vector(normal).normalized(),
            clear_inner=side > 0,
            clear_outer=side < 0,
        )
        edges = [item for item in result["geom_cut"] if isinstance(item, bmesh.types.BMEdge)]
        bmesh.ops.triangle_fill(bm, use_beauty=True, edges=edges)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def shard(index):
    return [chunk(index)], []


def mirrored(shape):
    prims, cuts = shape()
    return [kit.mirror(prim, 0) for prim in prims], [kit.mirror(cut, 0) for cut in cuts]


def staged(shape, state):
    return lambda: shape(state)


PIECES = [
    ("Skull", "Head", "Bone", False, False, ["Skull", "Face", "LeftEye", "RightEye"], skull),
    ("Jaw", "Head", "Bone", False, True, ["Jaw"], jaw),
    ("Brain", "Head", "Organ", False, False, ["Brain"], brain),
    ("Ribcage", "UpperTorso", "Bone", False, True, ["FrontRibs", "BackRibs"], staged(ribcage, 0)),
    ("RibcageBroken", "UpperTorso", "Variant", False, False, [], staged(ribcage, 1)),
    ("RibcageShatter", "UpperTorso", "Variant", False, False, [], staged(ribcage, 2)),
    ("SpineUpper", "UpperTorso", "Bone", False, False, ["UpperSpine"], lambda: spine(-0.86, 0.96, 0.3)),
    ("LeftCollarbone", "UpperTorso", "Bone", False, False, ["Collarbones"], lambda: collarbone(-1)),
    ("RightCollarbone", "UpperTorso", "Bone", False, False, ["Collarbones"], lambda: collarbone(1)),
    ("LeftBlade", "UpperTorso", "Bone", False, False, ["LeftShoulder"], lambda: blade(-1)),
    ("RightBlade", "UpperTorso", "Bone", False, False, ["RightShoulder"], lambda: blade(1)),
    ("Heart", "UpperTorso", "Organ", False, False, ["Heart"], heart),
    ("LeftLung", "UpperTorso", "Organ", False, False, ["LeftLung"], lambda: lung(-1)),
    ("RightLung", "UpperTorso", "Organ", False, False, ["RightLung"], lambda: lung(1)),
    ("Liver", "UpperTorso", "Organ", False, False, ["Liver"], liver),
    ("Stomach", "UpperTorso", "Organ", False, False, ["Stomach"], stomach),
    ("Pelvis", "LowerTorso", "Bone", False, True, ["Pelvis"], staged(pelvis, 0)),
    ("PelvisBroken", "LowerTorso", "Variant", False, False, [], staged(pelvis, 1)),
    ("PelvisShatter", "LowerTorso", "Variant", False, False, [], staged(pelvis, 2)),
    ("SpineLower", "LowerTorso", "Bone", False, False, ["LowerSpine"], lambda: spine(-0.16, 0.36, 0.3)),
    ("Gut", "LowerTorso", "Organ", False, False, ["Gut"], gut),
    ("LeftKidney", "LowerTorso", "Organ", False, False, ["LeftKidney"], lambda: kidney(-1)),
    ("RightKidney", "LowerTorso", "Organ", False, False, ["RightKidney"], lambda: kidney(1)),
    ("Humerus", "UpperArm", "Bone", True, True, ["Humerus", "Elbow"], staged(humerus, 0)),
    ("HumerusBroken", "UpperArm", "Variant", True, False, [], staged(humerus, 1)),
    ("HumerusShatter", "UpperArm", "Variant", True, False, [], staged(humerus, 2)),
    ("Forearm", "LowerArm", "Bone", True, True, ["Forearm"], staged(forearm, 0)),
    ("ForearmBroken", "LowerArm", "Variant", True, False, [], staged(forearm, 1)),
    ("ForearmShatter", "LowerArm", "Variant", True, False, [], staged(forearm, 2)),
    ("RightHandBones", "RightHand", "Bone", False, True, ["HandBones"], hand),
    ("LeftHandBones", "LeftHand", "Bone", False, True, ["HandBones"], lambda: mirrored(hand)),
    ("Femur", "UpperLeg", "Bone", True, True, ["Femur", "Knee"], staged(femur, 0)),
    ("FemurBroken", "UpperLeg", "Variant", True, False, [], staged(femur, 1)),
    ("FemurShatter", "UpperLeg", "Variant", True, False, [], staged(femur, 2)),
    ("Shin", "LowerLeg", "Bone", True, True, ["Shin"], staged(shin, 0)),
    ("ShinBroken", "LowerLeg", "Variant", True, False, [], staged(shin, 1)),
    ("ShinShatter", "LowerLeg", "Variant", True, False, [], staged(shin, 2)),
    ("RightFootBones", "RightFoot", "Bone", False, True, ["FootBones"], foot),
    ("LeftFootBones", "LeftFoot", "Bone", False, True, ["FootBones"], lambda: mirrored(foot)),
    ("Shard1", "Any", "Shard", False, False, [], lambda: shard(0)),
    ("Shard2", "Any", "Shard", False, False, [], lambda: shard(1)),
    ("Shard3", "Any", "Shard", False, False, [], lambda: shard(2)),
    ("Shard4", "Any", "Shard", False, False, [], lambda: shard(3)),
    ("Shard5", "Any", "Shard", False, False, [], lambda: shard(4)),
]


def chains(edges):
    seen = set()
    for edge in edges:
        if edge in seen:
            continue
        chain = [edge]
        seen.add(edge)
        stack = [edge]
        while stack:
            current = stack.pop()
            for vert in current.verts:
                for other in vert.link_edges:
                    if other in edges and other not in seen:
                        seen.add(other)
                        chain.append(other)
                        stack.append(other)
        yield chain


def sound(bm):
    return all(len(edge.link_faces) == 2 for edge in bm.edges)


def collapsed(bm, edges):
    indices = [edge.index for edge in edges]
    trial = bm.copy()
    trial.edges.ensure_lookup_table()
    bmesh.ops.collapse(trial, edges=[trial.edges[index] for index in indices], uvs=False)
    bmesh.ops.remove_doubles(trial, verts=trial.verts[:], dist=1e-6)
    bmesh.ops.dissolve_degenerate(trial, edges=trial.edges[:], dist=1e-6)
    if sound(trial):
        bm.free()
        return trial, True
    trial.free()
    return bm, False


def needles(bm):
    found = set()
    for face in bm.faces:
        longest = max(edge.calc_length() for edge in face.edges)
        area = face.calc_area()
        if area < 1e-7 or 2 * area / max(longest, 1e-12) < 1e-4:
            found.add(min(face.edges, key=lambda edge: edge.calc_length()))
    return found


def pockets(bm, size):
    bm.normal_update()
    sharp = set()
    for edge in bm.edges:
        if len(edge.link_faces) != 2:
            continue
        first, second = edge.link_faces
        concave = (second.calc_center_median() - first.calc_center_median()).dot(first.normal) > 0
        if concave and first.normal.angle(second.normal, 0.0) > 2.2:
            sharp.add(edge)
    return [chain for chain in chains(sharp) if len(chain) <= 5 and sum(edge.calc_length() for edge in chain) < size * 0.06]


def weld(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
    low = Vector((min(v.co[i] for v in bm.verts) for i in range(3)))
    high = Vector((max(v.co[i] for v in bm.verts) for i in range(3)))
    size = (high - low).length
    for _ in range(8):
        bm.edges.index_update()
        thin = needles(bm)
        if thin:
            bm, _done = collapsed(bm, list(thin))
        bm.edges.index_update()
        found = pockets(bm, size)
        if not found and not thin:
            break
        for chain in found[:1]:
            verts = {vert.index for edge in chain for vert in edge.verts}
            bm, done = collapsed(bm, chain)
            if not done:
                bm.verts.ensure_lookup_table()
                for _pass in range(4):
                    bmesh.ops.smooth_vert(bm, verts=[bm.verts[index] for index in verts], factor=0.9, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(obj.data)
    bm.free()


def reset():
    for group in (bpy.data.objects, bpy.data.collections, bpy.data.meshes, bpy.data.materials):
        for item in list(group):
            group.remove(item)
    scene = bpy.context.scene
    scene.unit_settings.system = "NONE"
    scene.unit_settings.scale_length = 1.0
    return scene


def number(value):
    text = f"{value:.4f}".rstrip("0").rstrip(".")
    return "0" if text in ("-0", "") else text


def write_rig(records):
    lines = [
        "--!strict",
        "",
        "export type Piece = {",
        "\tHost: string,",
        "\tKind: string,",
        "\tSided: boolean,",
        "\tWear: boolean,",
        "\tTissues: { string },",
        "\tCenter: Vector3,",
        "\tSize: Vector3,",
        "}",
        "",
        "local pieces: { [string]: Piece } = {",
    ]
    for name in sorted(records):
        record = records[name]
        tissues = ", ".join(f'"{tissue}"' for tissue in record["tissues"])
        center = ", ".join(number(c) for c in record["center"])
        size = ", ".join(number(c) for c in record["size"])
        lines.append(f"\t{name} = {{")
        lines.append(f'\t\tHost = "{record["host"]}",')
        lines.append(f'\t\tKind = "{record["kind"]}",')
        lines.append(f"\t\tSided = {'true' if record['sided'] else 'false'},")
        lines.append(f"\t\tWear = {'true' if record['wear'] else 'false'},")
        lines.append(f"\t\tTissues = {{ {tissues} }},")
        lines.append(f"\t\tCenter = Vector3.new({center}),")
        lines.append(f"\t\tSize = Vector3.new({size}),")
        lines.append("\t},")
    lines += ["}", "", "return table.freeze(pieces)", ""]
    RIG.write_text("\n".join(lines), encoding="utf-8")
    stylua = shutil.which("stylua")
    if stylua:
        subprocess.run([stylua, str(RIG)], cwd=ROOT, check=True)


def build(out_path, preview, only, final):
    scene = reset()
    workspace = bpy.data.collections.new("_Workspace")
    scene.collection.children.link(workspace)
    records = {}
    built = []
    for name, host, kind, sided, wear, tissues, shape in PIECES:
        if only and name not in only:
            continue
        SPINS[0] = SEEDS.get(name, sum(ord(letter) for letter in name) % 89)
        prims, cuts = shape()
        collection = bpy.data.collections.new(name)
        scene.collection.children.link(collection)
        obj = kit.union(prims, name, collection, workspace, cuts)
        weld(obj)
        kit._tidy(obj)
        if kind == "Variant":
            obj["qa_allow"] = "islands"
        obj.data.materials.clear()
        obj.data.materials.append(kit._material(SOFT if kind == "Organ" else BONE))
        corners = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
        low = Vector((min(c[i] for c in corners) for i in range(3)))
        high = Vector((max(c[i] for c in corners) for i in range(3)))
        records[name] = {
            "host": host,
            "kind": kind,
            "sided": sided,
            "wear": wear,
            "tissues": tissues,
            "center": roblox((low + high) / 2),
            "size": [abs(c) for c in roblox(high - low)],
            "triangles": len(obj.data.polygons),
        }
        built.append(obj)
        print(f"[piece] {name}: {len(obj.data.polygons)} triangles, size {records[name]['size']}", flush=True)
    scene.collection.children.unlink(workspace)
    bpy.data.collections.remove(workspace)
    qa = qa_module()
    problems = qa.check(built, "Anatomy")
    if preview:
        qa.sheet(built, preview)
    scene["export_split"] = True
    out = Path(out_path)
    out.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(out), compress=False)
    out.with_suffix(".json").write_text(json.dumps(records, indent=1, sort_keys=True))
    if final and not problems and not only:
        write_rig(records)
    total = sum(record["triangles"] for record in records.values())
    print(f"[anatomy] {len(records)} pieces, {total} triangles, defects {problems}", flush=True)
    return problems


def main():
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    out_path = str(MASTER)
    preview = None
    only = None
    final = True
    for argument in arguments:
        if argument.endswith(".png"):
            preview = str(Path(argument).resolve())
        elif argument.endswith(".blend"):
            out_path = str(Path(argument).resolve())
            final = False
        else:
            only = set(argument.split(","))
    if build(out_path, preview, only, final):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
