import math

import bmesh
from lawkit import WHITE, Model, hull, resample
from propkit import box, cyl, lathe, prism, rod, sweep

DARK = (34, 35, 39)
STEEL = (128, 133, 140)
GUNMETAL = (92, 96, 104)
CABIN = (46, 47, 52)
SEAT = (70, 66, 64)
GLASS = (225, 235, 245)
CLOTH = (100, 89, 82)
FEET = (0.54, -0.68, -1.84)
CANOPY = ((-9.6, 3.2), (-2.7, 3.7))
BULKHEAD = -2.7
FLOOR = 2.47
LAMP = (255, 244, 214)
RED = (235, 45, 40)
BLUE = (45, 95, 235)
TIP = (232, 190, 52)
BLADE = (44, 46, 52)
POWER = 2.6
FUSELAGE = [
    (-8.8, 3.9, 0.8, 1.2),
    (-8.2, 4.0, 1.8, 3.0),
    (-6.8, 4.3, 2.7, 4.05),
    (-4.6, 4.6, 3.1, 4.3),
    (-2.6, 4.7, 3.2, 4.3),
    (2.8, 4.7, 3.2, 4.3),
    (4.6, 5.0, 2.5, 3.0),
    (6.4, 5.7, 1.5, 1.6),
    (8.0, 6.05, 0.95, 0.9),
    (17.8, 6.5, 0.5, 0.45),
    (18.5, 6.5, 0.2, 0.13),
]


def oval(cy, ry, rx, count=10):
    points = []
    for index in range(count + 1):
        angle = math.radians(-90 + 180 * index / count)
        c, s = math.cos(angle), math.sin(angle)
        points.append((rx * abs(c) ** (2 / POWER), cy + ry * math.copysign(abs(s) ** (2 / POWER), s)))
    points[0] = (0, cy - ry)
    points[-1] = (0, cy + ry)
    return points


def bubble(inset):
    front = [(z, cy, ry - inset, rx - inset) for z, cy, ry, rx in FUSELAGE if z < BULKHEAD]
    front[0] = (front[0][0] + inset, *front[0][1:])
    z, cy, ry, rx = FUSELAGE[4]
    return hull(front + [(BULKHEAD + 0.3, cy, ry - inset, rx - inset)], oval, step=1.4)


def ribs():
    rings = [ring for ring in resample(FUSELAGE[:5], 1.4) if ring[0] < BULKHEAD + 0.2]
    z, cy, ry, _ = rings[0]
    spine = [(0, cy - ry, z + 0.1)] + [(0, cy + ry - 0.1, z + (0.1 if index == 0 else 0)) for index, (z, cy, ry, _) in enumerate(rings)]
    spine.append((0, spine[-1][1], BULKHEAD + 0.5))
    z, cy, ry, rx = rings[2]
    half = oval(cy, ry - 0.1, rx - 0.1)
    hoop = [(x, y, z) for x, y in half] + [(-x, y, z) for x, y in reversed(half[:-1])]
    (z0, y0), (z1, y1) = CANOPY
    low = y0 + (y1 - y0) * (z - z0) / (z1 - z0) - 0.3
    return [clip(sweep(spine, 0.3, sides=6), (0, y0 - 0.25, 0), (0, -1, 0)), clip(sweep(hoop, 0.3, sides=6, closed=True), (0, low, 0), (0, -1, 0))]


def clip(piece, point, normal):
    cut = bmesh.ops.bisect_plane(piece, geom=piece.verts[:] + piece.edges[:] + piece.faces[:], dist=1e-5, plane_co=point, plane_no=normal, clear_outer=True)
    bmesh.ops.holes_fill(piece, edges=[item for item in cut["geom_cut"] if isinstance(item, bmesh.types.BMEdge)], sides=0)
    bmesh.ops.recalc_face_normals(piece, faces=piece.faces[:])
    return piece


def seat(trim, x, top, z):
    trim.add(DARK, box((x, top - 0.48, z + 0.1), (2.64, 0.69, 1.5), split=False))
    trim.add(CLOTH, box((x, top - 0.19, z + 0.2), (3.2, 0.38, 1.9), bevel=0.14, split=False), box((x, top + 1.02, z + 0.91), (3.1, 2.31, 0.49), bevel=0.17, rot=(9, 0, 0), split=False), box((x, top + 2.34, z + 1.13), (1.73, 0.71, 0.55), split=False))


def hump(w, yb, yt):
    return [(0, yb), (w, yb), (w, yt - 0.45), (w - 0.5, yt), (0, yt + 0.05)]


def Helicopter():
    m = Model("Helicopter", "air", 30)
    m.paint = (238, 240, 242)
    mast, tail = (0, 9.75, 0), (-0.95, 8.9, 18.5)
    body = m.mesh("Body")
    body.add(WHITE, hull(FUSELAGE, oval, step=1.4))
    body.add(WHITE, hull([(-2.3, 1.0, 7.0, 7.9), (-1.2, 1.5, 7.0, 8.6), (3.6, 1.5, 7.0, 8.6), (5.8, 0.9, 6.3, 7.4)], hump, step=2.5))
    fin = [(15.4, 6.5), (18.4, 10.4), (19.5, 10.4), (18.7, 6.6), (18.3, 4.7), (17.5, 4.7), (16.9, 6.1)]
    body.add(WHITE, prism(fin, -0.16, 0.16, axis="X", split=False), box((0, 6.55, 14.2), (6.2, 0.24, 1.3), bevel=0.06))
    body.add(WHITE, [box((side * 3.1, 6.55, 14.2), (0.24, 1.7, 1.5), bevel=0.06) for side in (-1, 1)])
    (z0, y0), (z1, y1) = CANOPY
    frame = ribs()
    body.cut(prism([(z0, y0), (z1, y1), (z1, 9.0), (z0, 9.0)], -5.5, 5.5, axis="X", split=False))
    body.cut(clip(clip(bubble(0.3), (0, FLOOR - 0.3, 0), (0, -1, 0)), (0, 0, BULKHEAD), (0, 0, 1)))
    body.cut(box((0, 4.25, 0.2), (11.0, 4.1, 4.2), split=False))
    body.add((252, 252, 252), frame)

    glass = m.mesh("Glass")
    glass.add(GLASS, bubble(0.0))
    glass.cut(bubble(0.12), prism([(z0, y0), (z1, y1), (z1, -1.0), (z0, -1.0)], -5.5, 5.5, axis="X", split=False), box((0, 5.0, BULKHEAD + 1.5), (12.0, 12.0, 3.0), split=False))

    trim = m.mesh("Trim", allow="islands")
    seats = [(-1.8, FLOOR + 0.83, -3.7), (1.8, FLOOR + 0.83, -3.7)]
    for side in (-1, 1):
        x = side * 3.5
        trim.add(GUNMETAL, sweep([(x, 0.95, -6.4), (x, 0.36, -5.7), (x, 0.22, -4.8), (x, 0.22, 0), (x, 0.22, 4.8)], 0.22, sides=8))
    for x, y, z in seats:
        seat(trim, x, y, z)
    for z in (-3.0, 2.6):
        trim.add(GUNMETAL, sweep([(-3.5, 0.22, z), (-2.8, 1.25, z), (-1.2, 1.75, z), (1.2, 1.75, z), (2.8, 1.25, z), (3.5, 0.22, z)], 0.18, sides=8))
    trim.add(CABIN, clip(clip(clip(bubble(0.3), (0, FLOOR, 0), (0, 1, 0)), (0, FLOOR - 0.4, 0), (0, -1, 0)), (0, 0, BULKHEAD), (0, 0, 1)))
    trim.add(DARK, box((0, 2.95, -5.575), (0.76, 0.96, 2.25), split=False), box((0, 3.3, -6.8), (3.0, 1.5, 0.5), bevel=0.1, split=False))
    trim.add(GUNMETAL, rod((-0.2, 3.4, -5.0), (-0.2, 4.3, -5.15), 0.07, seg=6))
    trim.add(CABIN, box((-0.2, 4.42, -5.17), (0.2, 0.34, 0.2), split=False))
    trim.add(GUNMETAL, cyl((0, 8.925, 0), 0.28, 1.35, seg=10), lathe([(0.75, 0), (0.75, 0.4), (0.45, 0.52), (0, 0.52)], (0, 8.55, 0), seg=12))
    trim.add(DARK, cyl((1.0, 8.0, 5.3), 0.42, 1.8, axis="Z", seg=10), cyl((-1.0, 8.0, 5.3), 0.42, 1.8, axis="Z", seg=10))
    trim.add(GUNMETAL, cyl((-0.2, 8.9, 18.5), 0.42, 1.3, axis="X", seg=10))
    trim.add(CABIN, box((0, 2.24, 0.2), (6.2, 0.32, 4.0), split=False))
    trim.add(SEAT, box((0, 2.9, 1.85), (6.6, 1.1, 0.8), split=False), box((0, 4.1, 2.2), (6.6, 1.5, 0.4), split=False))
    trim.add(DARK, box((0, 1.35, -4.3), (0.5, 0.7, 0.5), split=False), cyl((0, 0.95, -4.4), 0.55, 0.9, axis="Z", seg=12))
    trim.add(DARK, box((-2.9, 2.9, 0.2), (0.3, 1.2, 0.3), split=False), box((-3.0, 3.5, 0.2), (0.6, 0.26, 0.6), split=False))

    rotor = m.mesh("Rotor", pivot=mast, reach=8.0)
    rotor.add(GUNMETAL, lathe([(0, -0.35), (0.55, -0.35), (0.72, -0.1), (0.72, 0.15), (0.42, 0.4), (0, 0.45)], mast, seg=12))
    for sx, sz in ((0, 1), (1, 0), (0, -1), (-1, 0)):
        wide, deep = (0.9, 12.3) if sx == 0 else (12.3, 0.9)
        tip_wide, tip_deep = (0.98, 1.1) if sx == 0 else (1.1, 0.98)
        rotor.add(BLADE, box((sx * 6.35, 9.75, sz * 6.35), (wide, 0.12, deep)))
        rotor.add(TIP, box((sx * 12.45, 9.75, sz * 12.45), (tip_wide, 0.2, tip_deep), split=False))

    spinner = m.mesh("TailRotor", pivot=tail, reach=4.0)
    spinner.add(GUNMETAL, cyl(tail, 0.32, 0.5, axis="X", seg=10))
    spinner.add(BLADE, box(tail, (0.1, 4.6, 0.5)))

    m.mesh("Spot").add(LAMP, cyl((0, 0.95, -4.9), 0.46, 0.2, axis="Z", seg=12))
    for name, side, color in (("LightRed", -1, RED), ("LightBlue", 1, BLUE)):
        m.mesh(name).add(color, box((side * 3.3, 6.9, 14.2), (0.3, 0.5, 0.7), bevel=0.05), box((side * 1.62, 8.0, 1.2), (0.36, 0.5, 0.9), bevel=0.05))

    m.mark("Doors", [[-5.5, 0, 0.2], [5.5, 0, 0.2]])
    m.mark("Seats", [list(point) for point in seats])
    m.mark("Feet", list(FEET))
    m.mark("Lamp", [0, 8.0, 1.2])
    m.mark("Exhaust", [0, 8.0, 6.3])
    m.mark("Mast", list(mast))
    m.mark("Tail", list(tail))
    m.mark("Spot", [0, 0.95, -5.0])
    m.mark("Gun", [-3.0, 3.7, 0.2])
    return m


MODELS = {"Helicopter": Helicopter}
