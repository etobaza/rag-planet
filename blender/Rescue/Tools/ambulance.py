import math

import road_rework as car
from emblem import GREEN, cross
from lawkit import WHITE, loft, wheel
from propkit import box, cyl
from vehiclekit import DENT_GRIDS
from vehicles import CARPET, CHASSIS, CHROME, CLOTH, GLASS, Rig, seat

PAINT = (244, 245, 247)
FLOOR = (112, 122, 132)
CABINET = (206, 211, 216)
HANDLE = (60, 64, 70)
RUBBER = (30, 31, 34)
LENS_RED = (235, 45, 40)
LENS_BLUE = (45, 95, 235)
TAIL = (196, 38, 34)
TREAD = (70, 72, 76)

HALF, WALL, ROOF, CEIL, SKIRT = 5.25, 0.2, 10.6, 10.35, 2.2
INSIDE = HALF - WALL + 0.05
FRONT, BACK = -1.3, 12.2
REAR = BACK - 0.44
DECK = 3.2
AXLE, RADIUS, ARCH = 8.3, 2.05, 2.5
DENT, SNAP, LOW_TOP = DENT_GRIDS["Body"][0], 0.06, 4.95
EDGE = 0.35
STRIPE = (4.75, 5.55)
SIDE_DOOR = (-0.05, 3.25)
CAB_DOOR = (-5.35, -1.1)


def lattice(a, b):
    first = math.ceil(a / DENT - 0.5)
    values = [(k + 0.5) * DENT for k in range(first, first + int((b - a) / DENT) + 2)]
    return [v for v in values if a + SNAP < v < b - SNAP]


def skirt(z):
    d = abs(z - AXLE)
    return max(SKIRT, RADIUS + math.sqrt(ARCH * ARCH - d * d)) if d < ARCH else SKIRT


def outline(bottom):
    low = [v for v in lattice(SKIRT, ROOF - EDGE) if v < LOW_TOP]
    high = [v for v in lattice(SKIRT, ROOF - EDGE) if v >= LOW_TOP]
    lows = [bottom + (LOW_TOP - bottom) * (v - SKIRT) / (LOW_TOP - SKIRT) for v in low]
    left = [(-HALF, y) for y in [bottom] + lows + high + [ROOF - EDGE]]
    corner = [(-HALF + EDGE - EDGE * math.cos(math.radians(a)), ROOF - EDGE + EDGE * math.sin(math.radians(a))) for a in (30, 60)]
    top = [(x, ROOF) for x in [-HALF + EDGE] + lattice(-HALF + EDGE, HALF - EDGE) + [HALF - EDGE]]
    return left + corner + top + [(-x, y) for x, y in reversed(left + corner)]


def stations():
    edge = math.degrees(math.asin((SKIRT - RADIUS) / ARCH))
    arch = [AXLE - ARCH * math.cos(math.radians(edge + (180 - 2 * edge) * k / 5)) for k in range(6)]
    fixed = [FRONT + 0.15, SIDE_DOOR[0] + 0.1, SIDE_DOOR[1] - 0.1, BACK - 0.17]
    plain = [z for z in lattice(FRONT + 0.15, BACK - 0.17) if all(abs(z - f) > SNAP for f in fixed + arch)]
    return sorted(plain + fixed + arch)


def box_shell():
    inner = HALF - WALL
    rows = []
    for z in stations():
        bottom = skirt(z)
        ring = outline(bottom) + [(inner, bottom), (inner, CEIL), (-inner, CEIL), (-inner, bottom)]
        rows.append([(x, y, z) for x, y in ring])
    return car.shell(rows)


def slab(z0, z1):
    path = outline(SKIRT)
    return loft([[(x, y, z) for x, y in path] for z in (z0, z1)])


def stripe(s, z0, z1):
    z0, z1 = max(z0, FRONT + 0.03), min(z1, BACK - 0.03)
    x0, x1 = s * (HALF - 0.05), s * (HALF + 0.06)
    (y0, y1), zs = STRIPE, [z0] + [z for z in stations() if z0 + SNAP < z < z1 - SNAP] + [z1]
    return loft([[(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)] for z in zs])


def framed(spec, frame, glass, center, normal, width, height, face):
    x, y, z = center
    plane = x if normal == "X" else z
    lip, depth = (plane + face + 0.13) / 2, face + 0.13 - plane
    if normal == "X":
        spec.cut(box(center, (1.0, height, width), split=False))
        glass.add(GLASS, box(center, (0.06, height + 0.1, width + 0.1), split=False))
        frame.add(RUBBER, [box((lip, y + side * (height / 2 - 0.02), z), (depth, 0.24, width + 0.2), split=False) for side in (-1, 1)])
        frame.add(RUBBER, [box((lip, y, z + side * (width / 2 - 0.02)), (depth, height + 0.2, 0.24), split=False) for side in (-1, 1)])
    else:
        spec.cut(box(center, (width, height, 1.0), split=False))
        glass.add(GLASS, box(center, (width + 0.1, height + 0.1, 0.06), split=False))
        frame.add(RUBBER, [box((x, y + side * (height / 2 - 0.02), lip), (width + 0.2, 0.24, depth), split=False) for side in (-1, 1)])
        frame.add(RUBBER, [box((x + side * (width / 2 - 0.02), y, lip), (0.24, height + 0.2, depth), split=False) for side in (-1, 1)])


def rear_door(m, s, side):
    name = f"DoorBack{side}"
    spec = m.mesh(name, role="Panel", allow="gap")
    plane, face = BACK - 0.04, BACK + 0.14
    spec.add(WHITE, box((s * 2.315, 6.5, plane), (4.57, 6.7, 0.36)))
    spec.add(GREEN, box((s * 2.315, sum(STRIPE) / 2, face + 0.03), (4.57, STRIPE[1] - STRIPE[0], 0.1), split=False))
    spec.add(HANDLE, box((s * 0.42, 6.0, face + 0.06), (0.16, 0.9, 0.16), split=False))
    framed(spec, m.mesh(f"{name}Frame", role="Frame"), m.mesh(f"{name}Glass", role="Glass"), (s * 2.3, 8.2, plane), "Z", 3.0, 2.0, face)


def side_door(m):
    spec = m.mesh("DoorSideR", role="Panel", allow="gap")
    z0, z1 = SIDE_DOOR
    mid = (z0 + z1) / 2
    spec.add(WHITE, box((5.27, 6.375, mid), (0.3, 6.45, z1 - z0)))
    spec.add(GREEN, box((5.45, sum(STRIPE) / 2, mid), (0.1, STRIPE[1] - STRIPE[0], z1 - z0), split=False))
    spec.add(HANDLE, box((5.48, 6.0, z0 + 0.45), (0.16, 0.16, 0.9), split=False))
    framed(spec, m.mesh("DoorSideRFrame", role="Frame"), m.mesh("DoorSideRGlass", role="Glass"), (5.27, 8.1, mid), "X", 2.2, 1.9, 5.42)


def interior(trim):
    trim.add(FLOOR, box((0, 2.9, (REAR - 0.8) / 2), (6.3, 0.6, REAR + 0.8), split=False))
    well = (AXLE - 2.7, AXLE + 2.7)
    for s in (-1, 1):
        trim.add(FLOOR, box((s * 4.1, 2.9, (-0.8 + well[0]) / 2), (2.0, 0.6, well[0] + 0.8), split=False))
        trim.add(FLOOR, box((s * 4.1, 2.9, (well[1] + REAR) / 2), (2.0, 0.6, REAR - well[1]), split=False))
        trim.add(FLOOR, box((s * (3.1 + INSIDE) / 2, 3.65, AXLE), (INSIDE - 3.1, 2.1, 5.4), split=False))
        trim.cut(cyl((s * 4.2, RADIUS, AXLE), 2.32, 1.9, axis="X", seg=16), color=FLOOR)
    trim.add(CABINET, box((-(INSIDE + 3.95) / 2, 8.75, 5.6), (INSIDE - 3.95, 2.3, 9.6), split=False))
    trim.add(HANDLE, [box((-3.9, 8.1, z), (0.12, 0.12, 0.8), split=False) for z in (2.0, 4.4, 6.8, 9.2)])
    trim.add(CLOTH, box((4.25, 4.82, AXLE), (1.7, 0.28, 5.2), bevel=0.1, split=False), box((INSIDE - 0.15, 6.2, AXLE), (0.3, 1.9, 5.2), bevel=0.1, split=False))
    for s in (-1, 1):
        seat(trim, s * 2.3, DECK + 0.83, 1.8)


def chassis(trim):
    trim.add(CHASSIS, [box((s * 1.9, 1.95, 1.7), (0.45, 0.6, 20.6)) for s in (-1, 1)])
    trim.add(CHASSIS, [cyl((s * 3.1, RADIUS, z), 0.24, 2.0, axis="X", seg=8) for s in (-1, 1) for z in (-AXLE, AXLE)])
    trim.add(CHASSIS, box((-3.0, 1.65, 2.6), (1.6, 1.1, 3.0), split=False))
    trim.add(CHROME, cyl((-2.6, 1.15, BACK - 1.2), 0.24, 2.6, axis="Z", seg=8))


def lights(m, trim):
    trim.add(RUBBER, box((0, 10.1, -1.42), (6.6, 0.7, 0.4), bevel=0.08, split=False))
    red, blue = [], []
    for s, bucket in ((-1, red), (1, blue)):
        bucket.append(box((s * 1.6, 10.1, -1.68), (2.9, 0.48, 0.3), split=False))
        bucket.append(box((s * 4.62, 10.15, -1.42), (0.7, 0.5, 0.3), split=False))
        bucket.append(box((s * 4.62, 10.15, BACK + 0.1), (0.7, 0.5, 0.3), split=False))
        bucket.append(box((s * 5.37, 10.0, -0.6), (0.3, 0.5, 0.7), split=False))
        bucket.append(box((s * 5.37, 10.0, BACK - 0.72), (0.3, 0.5, 0.7), split=False))
        bucket.append(box((s * 1.55, 3.65, -11.5), (1.2, 0.18, 0.56), split=False))
    m.mesh("LightRed").add(LENS_RED, red)
    m.mesh("LightBlue").add(LENS_BLUE, blue)
    for s, side in ((-1, "L"), (1, "R")):
        m.mesh(f"Tail{side}", role="Tail").add(TAIL, box((s * 4.92, 4.4, BACK + 0.1), (0.5, 1.6, 0.3), split=False))


def Ambulance():
    top = [(-11.3, 4.9), (-10.7, 5.3), (-8.3, 5.55), (-6.2, 5.8), (-0.9, 5.8)]
    r = Rig("Ambulance", PAINT, 25, 5.0, 1.85, top, 4.1, (-AXLE, AXLE), RADIUS, 1.5, arches=(-AXLE,))
    body, trim, m = r.body, r.trim, r.m
    body.allow = "islands"
    r.sheet(-11.3, CAB_DOOR[0] - 0.04)
    body.add(WHITE, car.cowl(r.profile, -6.32, -5.45, r.inner + 0.12))
    shell = m.mesh("Box", role="Body", allow="islands")
    shell.add(WHITE, box_shell(), slab(FRONT, -0.65), slab(REAR, BACK))
    shell.cut(box((0, 6.5, BACK - 0.16), (9.0, 6.5, 0.6), split=False))
    shell.cut(box((5.25, 6.375, sum(SIDE_DOOR) / 2), (0.7, 6.25, SIDE_DOOR[1] - SIDE_DOOR[0] - 0.2), split=False))
    shell.add(GREEN, stripe(-1, FRONT, BACK), stripe(1, FRONT, SIDE_DOOR[0] - 0.02), stripe(1, SIDE_DOOR[1] + 0.02, BACK))
    shell.add(GREEN, cross((-HALF, 7.7, 7.6), 2.8, 0.9, 0.06, (-1, 0, 0)), cross((HALF, 7.7, 7.6), 2.8, 0.9, 0.06, (1, 0, 0)), cross((0, ROOF, 5.8), 4.2, 1.3, 0.06, (0, 1, 0), (0, 0, -1)))
    side_door(m)
    for s, side in ((-1, "L"), (1, "R")):
        rear_door(m, s, side)
    a, b = CAB_DOOR
    r.door("", a, b, 2.15, strip=3.4)
    for s, side in ((-1, "L"), (1, "R")):
        r.part(f"Door{side}").add(GREEN, box((s * 5.01, sum(STRIPE) / 2, (a + 0.04 + b) / 2), (0.12, STRIPE[1] - STRIPE[0], b - a - 0.04), split=False))
    r.cab([-6.2, -0.8], [-4.9, -0.8], 9.0, 4.86, 4.7, [("", a + 0.03, -2.0)], ["GlassFront", "GlassBack"], cuts=(("X", 0), ("Y", 7.3)))
    m.entries = [entry for entry in m.entries if entry.spec.name != "Ambulance_GlassBack"]
    r.hood(-6.2)
    r.nose(4.2, 3.5, lamp=(1.1, 0.9), grille=2.4, bumper_y=2.75)
    step = m.mesh("BumperR", role="Fitting")
    step.add(car.BUMPER, box((0, 2.0, BACK + 0.38), (10.0, 0.5, 0.9), bevel=0.06, split=False))
    step.add(TREAD, [box((x, 2.27, BACK + 0.43), (0.5, 0.1, 0.7), split=False) for x in (-3.0, -1.0, 1.0, 3.0)])
    trim.add(CABINET, box((0, 10.75, BACK - 1.8), (1.4, 0.3, 1.4), split=False), box((0, 10.95, BACK - 1.8), (1.0, 0.16, 1.0), split=False))
    r.sills(a + 0.05, -1.4)
    r.liners(-AXLE, 2.35)
    seats = [(-2.08, 3.43, -2.85), (2.08, 3.43, -2.85), (-2.3, DECK + 0.83, 1.8), (2.3, DECK + 0.83, 1.8)]
    trim.add(CARPET, box((0, 2.44, -3.125), (9.1, 0.32, 3.75), split=False), box((0, 2.44, -5.45), (6.3, 0.32, 0.9), split=False))
    r.dash(-2.08, 3.43, -2.85, 4.6)
    for x, y, z in seats[:2]:
        seat(trim, x, y, z)
    interior(trim)
    chassis(trim)
    engine = r.engine(-8.7, 4.0, 4.6, 4.2)
    wheel(m, (-4.1, RADIUS, -AXLE), RADIUS, 1.5, CHROME, seg=16)
    lights(m, trim)
    m = r.finish(seats, engine, [(-7.6, 0, -2.85), (7.6, 0, -2.85), (7.8, 0, 1.6)], (0, 10.1, -1.68), (-2.6, 1.15, BACK + 0.1))
    m.mark("Stretcher", [-1.7, DECK + 0.02, 7.6])
    m.mark("Bench", [4.25, 4.96, AXLE])
    return m


MODELS = {"Ambulance": Ambulance}
