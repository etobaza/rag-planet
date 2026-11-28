import math

import bmesh
from mathutils import Euler, Vector

from propkit import beam, box, cyl, lathe, model, prism, rod


FACE = (0, 4.0, -3.9)
WALL_FRONT, WALL_BACK, WALL_HALF = .5, 3.0, 13.25
CAP_LOW = 9.15
PLINTH_TOP = .5
SEAMS = (-7.95, -2.65, 2.65, 7.95)
LIFTS = (3.4, 6.3)

BARRELS = (-10.0, -5.0, 0.0, 5.0, 10.0)
BARREL_Z = -1.85
BARREL = [
    (1.62, .42), (1.98, .95), (1.98, 1.30), (2.05, 1.45), (1.98, 1.60),
    (1.98, 3.05), (2.05, 3.20), (1.98, 3.35), (1.98, 4.15), (1.78, 4.40),
    (1.84, 4.44), (1.84, 4.62), (1.55, 4.76), (0, 4.82),
]
LID_FROM, FOOT_TO = 4.405, .97
FILL_CAP = (.42, 4.85, .18)

COLUMNS = (-12.45, -7.5, -2.5, 2.5, 7.5, 12.45)
WALER = (5.75, 6.75, -1.4)

CHEVRON_LOW, CHEVRON_HIGH, CHEVRON_HALF = 5.88, 6.62, 12.4
STRIPE, STRIPE_PHASE = .74, 5.69
TARGET_Y, TARGET_RADIUS = 8.0, .95

YELLOW = (236, 178, 30)
INK = (34, 35, 38)
LID = (40, 42, 46)


def concrete(_point, center, normal):
    x, y, z = center
    if y < PLINTH_TOP + .02:
        return (146, 143, 136)
    if y > CAP_LOW - .01:
        return (184, 180, 171)
    near_seam = min(abs(x - s) for s in SEAMS) < .11
    near_lift = min(abs(y - h) for h in LIFTS) < .11
    back_groove = WALL_BACK - .11 < z < WALL_BACK - 1e-3 and (near_seam or near_lift)
    front_groove = WALL_FRONT + 1e-3 < z < WALL_FRONT + .11 and near_seam
    end_groove = abs(x) > WALL_HALF - .11 and abs(x) < WALL_HALF - 1e-3 and near_lift
    if back_groove or front_groove or end_groove:
        return (118, 115, 108)
    column = sum(x > s for s in SEAMS)
    row = sum(y > h for h in LIFTS) if z > WALL_FRONT + .5 else 0
    tone = (0, 5, -4, 3, -2, 4, -5, 2, -3, 1, 6, -1, -6, 3, -2)[(column * 3 + row) % 15]
    return (170 + tone, 166 + tone, 157 + tone)


def wall(m):
    block = m.part("Block", "Concrete", paint=concrete)
    block.add(box((0, PLINTH_TOP / 2, 0), (28, PLINTH_TOP, 7), bevel=.1))
    block.add(box((0, 4.85, (WALL_FRONT + WALL_BACK) / 2), (WALL_HALF * 2, 8.8, WALL_BACK - WALL_FRONT), bevel=.12))
    block.add(prism([(.25, CAP_LOW), (3.25, CAP_LOW), (3.25, 9.72), (2.97, 10.0), (.53, 10.0), (.25, 9.72)],
                    -13.4, 13.4, axis="X"))
    for x in SEAMS:
        block.cut(box((x, 4.85, WALL_BACK), (.2, 8.4, .2)))
        block.cut(box((x, 7.95, WALL_FRONT), (.2, 2.2, .2)))
    for y in LIFTS:
        block.cut(box((0, y, WALL_BACK), (26.9, .2, .2)))
        for side in (-1, 1):
            block.cut(box((side * WALL_HALF, y, 1.75), (.2, .2, 2.9)))
    m.collide("Block", (0, PLINTH_TOP / 2, 0), (28, PLINTH_TOP, 7))
    m.collide("Block", (0, 5.25, 1.75), (WALL_HALF * 2, 9.5, 3.0))

    anchors = m.part("Anchors", "Steel", union=False, collide="None", shadow=False)
    for x in (-12, -8, -4, 0, 4, 8, 12):
        anchors.add(cyl((x, .56, 3.25), .15, .16, seg=6))
    for side in (-1, 1):
        for z in (-2.6, -.6):
            anchors.add(cyl((side * 13.62, .56, z), .15, .16, seg=6))


def nearest_barrel(x):
    return min(BARRELS, key=lambda b: abs(x - b))


def plastic(_point, center, _normal):
    x, y, z = center
    radius = math.hypot(x - nearest_barrel(x), z - BARREL_Z)
    if y > FILL_CAP[1] - .04 and radius < FILL_CAP[0] + .02:
        return YELLOW
    if y > LID_FROM:
        return LID
    if y < FOOT_TO:
        return (204, 152, 28)
    return YELLOW


def attenuators(m):
    pad = m.part("Pad", "Yellow", material="Plastic", paint=plastic)
    radius, height, depth = FILL_CAP
    for x in BARRELS:
        pad.add(lathe(BARREL, center=(x, 0, BARREL_Z), seg=16))
        pad.add(cyl((x, height, BARREL_Z), radius, depth, seg=10))
    top = FILL_CAP[1] + depth / 2
    m.collide("Pad", (0, (PLINTH_TOP + top) / 2, (FACE[2] + .15) / 2),
              (BARRELS[-1] * 2 + 4.1, top - PLINTH_TOP, .15 - FACE[2]))


def i_column(x, low, high, front=-1.2, back=.25, half=.25, web=.07, flange=.12):
    outline = [
        (x - half, front), (x + half, front), (x + half, front + flange), (x + web, front + flange),
        (x + web, back - flange), (x + half, back - flange), (x + half, back), (x - half, back),
        (x - half, back - flange), (x - web, back - flange), (x - web, front + flange), (x - half, front + flange),
    ]
    return prism(outline, low, high, axis="Y", split=False)


def load_frame(m):
    frame = m.part("Frame", "SteelDark")
    low, high, front = WALER
    frame.add(box((0, (.46 + 5.85) / 2, .385), (25.9, 5.85 - .46, .47)))
    frame.add(box((0, (low + high) / 2, (front + .6) / 2), (26.1, high - low, .6 - front), bevel=.06))
    for x in COLUMNS:
        frame.add(i_column(x, .5, 5.8))
        frame.add(box((x, .54, -.5), (1.0, .24, 1.7)))
        for side in (-1, 1):
            frame.add(cyl((x + side * .34, .7, -.5), .11, .16, seg=6))
    m.collide("Frame", (0, (low + high) / 2, (front + .6) / 2), (26.1, high - low, .6 - front))


def split_chevrons(panel):
    bmesh.ops.bisect_plane(panel, geom=panel.verts[:] + panel.edges[:] + panel.faces[:],
                           dist=1e-5, plane_co=(0, 0, 0), plane_no=(1, 0, 0))
    first = math.floor((0 - (CHEVRON_HIGH - STRIPE_PHASE)) / STRIPE)
    last = math.ceil((CHEVRON_HALF - (CHEVRON_LOW - STRIPE_PHASE)) / STRIPE)
    for side in (-1, 1):
        for k in range(first, last + 1):
            faces = [f for f in panel.faces if f.calc_center_median().x * side > 0]
            edges = list({e for f in faces for e in f.edges})
            verts = list({v for f in faces for v in f.verts})
            bmesh.ops.bisect_plane(panel, geom=verts + edges + faces, dist=1e-5,
                                   plane_co=(side * k * STRIPE, STRIPE_PHASE, 0), plane_no=(side, -1, 0))
    return panel


def markings_paint(_point, center, _normal):
    x, y, _ = center
    if y > CHEVRON_HIGH + .2:
        return INK if (x > 0) != (y > TARGET_Y) else YELLOW
    stripe = math.floor((abs(x) - (y - STRIPE_PHASE)) / STRIPE)
    return INK if stripe % 2 else YELLOW


def markings(m):
    marks = m.part("Markings", "Yellow", union=False, collide="None", shadow=False, paint=markings_paint)
    front = WALER[2]
    panel = box((0, (CHEVRON_LOW + CHEVRON_HIGH) / 2, front - .03),
                (CHEVRON_HALF * 2, CHEVRON_HIGH - CHEVRON_LOW, .18), split=False)
    marks.add(split_chevrons(panel))
    disc = cyl((0, TARGET_Y, WALL_FRONT - .04), TARGET_RADIUS, .16, axis="Z", seg=24)
    for normal, point in (((1, 0, 0), (0, 0, 0)), ((0, 1, 0), (0, TARGET_Y, 0))):
        bmesh.ops.bisect_plane(disc, geom=disc.verts[:] + disc.edges[:] + disc.faces[:],
                               dist=1e-5, plane_co=point, plane_no=normal)
    marks.add(disc)


def fixtures(m):
    body = m.part("Fixtures", "SteelDark", color=(46, 49, 54))
    lenses = m.part("Lamps", "Neon", material="Neon", color=(255, 238, 200), collide="None", shadow=False)
    tilt = -40
    facing = Euler((math.radians(tilt), 0, 0), "XYZ").to_matrix() @ Vector((0, 0, -1))
    for x in (-8.6, 8.6):
        head = Vector((x, 11.0, 1.0))
        body.add(box((x, 10.04, 1.0), (.7, .24, .7), bevel=.03))
        body.add(cyl((x, 10.5, 1.0), .14, 1.1, seg=10))
        body.add(box(head, (1.4, .85, .75), bevel=.1, rot=(tilt, 0, 0)))
        body.cut(box(head + facing * .375, (1.15, .62, .6), rot=(tilt, 0, 0)))
        lenses.add(box(head + facing * .14, (1.05, .52, .18), rot=(tilt, 0, 0)))

    mast = (12.75, 1.4)
    tip_z, arm_y = -1.6, 11.7
    body.add(box((mast[0], 10.04, mast[1]), (.6, .24, .6), bevel=.03))
    body.add(cyl((mast[0], 10.9, mast[1]), .15, 1.9, seg=10))
    body.add(box((mast[0], arm_y, mast[1]), (.4, .4, .4), bevel=.05))
    body.add(rod((mast[0], arm_y, mast[1]), (mast[0], arm_y, tip_z - .12), .12, seg=10))
    body.add(cyl((mast[0], 11.43, tip_z), .1, .65, seg=8))
    camera = Vector((mast[0], 11.05, tip_z))
    aim = (Vector((0, 3.0, -4.6)) - camera).normalized()
    body.add(beam(camera - aim * .6, camera + aim * .55, .62, .55, bevel=.06))
    body.add(rod(camera + aim * .45, camera + aim * .95, .22, seg=10))


@model
def CrashWall(m):
    wall(m)
    attenuators(m)
    load_frame(m)
    markings(m)
    fixtures(m)
    m.marker("Face", FACE)
