import math

from propkit import box, cyl, ring, rod, sphere, sweep, torus
from vehiclekit import (
    CHROME,
    DARK,
    FABRIC,
    LENS,
    PAINT,
    RED,
    RIM,
    SEAT,
    STEEL,
    TRIM,
    TYRE,
    WHITE,
    Vehicle,
    plan_prism,
    side_prism,
    spokes,
    tyre,
)


def dense(points, step=0.3):
    out = [points[0]]
    for a, b in zip(points, points[1:]):
        length = math.dist(a, b)
        count = max(1, int(length / step))
        for k in range(1, count + 1):
            t = k / count
            out.append(tuple(a[i] + (b[i] - a[i]) * t for i in range(3)))
    return out


def mirrored(function):
    return [function(-1), function(1)]


def seat_block(x, top, z, width=1.7, depth=1.7, back=1.6, lean=12):
    cushion = box((x, top - 0.16, z), (width, 0.32, depth), bevel=0.08)
    rest = box((x, top + back / 2 - 0.05, z + depth / 2 - 0.12), (width, back, 0.32), bevel=0.08, rot=(-lean, 0, 0))
    return [cushion, rest]


def Car():
    v = Vehicle("Car")
    body = v.mesh("Body", allow="islands,notch")
    profile = [(0.95, -7.0), (1.45, -7.45), (2.3, -7.45), (2.72, -6.7), (3.02, -3.2), (3.1, 3.6), (2.95, 6.9), (2.45, 7.42), (1.35, 7.42), (0.95, 6.9)]
    body.add(PAINT, side_prism(profile, -3.3, 3.3))
    body.cut(
        box((0, 2.75, 1.05), (5.5, 2.0, 6.5), split=False),
        cyl((-3.0, 1.35, -4.8), 1.68, 1.5, axis="X", seg=28),
        cyl((3.0, 1.35, -4.8), 1.68, 1.5, axis="X", seg=28),
        cyl((-3.0, 1.35, 4.8), 1.68, 1.5, axis="X", seg=28),
        cyl((3.0, 1.35, 4.8), 1.68, 1.5, axis="X", seg=28),
    )
    body.add(SEAT, seat_block(-1.35, 1.7, -0.3), seat_block(1.35, 1.7, -0.3), seat_block(0, 1.9, 2.9, width=4.4, back=1.3, lean=8))
    body.add(TRIM, box((0, 2.85, -1.75), (5.3, 0.55, 0.7), bevel=0.12))
    body.add(TRIM, box((0, 1.95, -7.5), (2.8, 0.62, 0.3), bevel=0.05))
    body.add(TRIM, mirrored(lambda s: rod((s * 2.55, 2.95, -1.95), (s * 2.25, 4.45, -1.4), 0.09, seg=8)))
    body.add(TRIM, rod((-2.25, 4.45, -1.4), (2.25, 4.45, -1.4), 0.09, seg=8))
    body.add(DARK, torus((-1.35, 3.05, -1.25), 0.46, 0.07, axis=(0, 0.45, 1), seg=20, sides=6))
    body.add(DARK, rod((-1.35, 2.72, -1.62), (-1.35, 3.05, -1.26), 0.07, seg=8))
    body.add(CHROME, mirrored(lambda s: ring((s * 2.25, 2.42, -7.25), 0.42, 0.29, 0.5, axis="Z", seg=18)))
    body.add(RED, mirrored(lambda s: box((s * 2.2, 2.55, 7.4), (0.95, 0.36, 0.16), bevel=0.05)))
    body.add(PAINT, mirrored(lambda s: box((s * 3.45, 3.15, -1.55), (0.3, 0.3, 0.45), bevel=0.06)))
    body.add(TRIM, mirrored(lambda s: rod((s * 3.25, 3.0, -1.55), (s * 3.4, 3.12, -1.55), 0.05, seg=6)))
    body.add(CHROME, mirrored(lambda s: cyl((s * 1.0, 1.15, 7.5), 0.16, 0.5, axis="Z", seg=12)))
    glass = v.mesh("Glass")
    glass.add(WHITE, box((0, 3.72, -1.66), (4.4, 1.45, 0.08), rot=(-21, 0, 0), split=False))
    glow = v.mesh("Glow", allow="poke")
    glow.add(WHITE, mirrored(lambda s: sphere((s * 2.25, 2.42, -7.56), 0.33, subdiv=3, scale=(1, 1, 0.6))))
    hood = v.mesh("Hood")
    hood.add(PAINT, box((0, 2.93, -4.95), (4.7, 0.2, 3.5), bevel=0.06, rot=(-5, 0, 0)))
    for side, name in ((-1, "DoorL"), (1, "DoorR")):
        door = v.mesh(name)
        door.add(PAINT, box((side * 3.3, 2.18, -1.15), (0.2, 1.62, 2.95), bevel=0.07))
        door.add(CHROME, box((side * 3.42, 2.6, -0.05), (0.08, 0.12, 0.45), bevel=0.02))
    for z, name in ((-7.52, "BumperF"), (7.52, "BumperR")):
        bumper = v.mesh(name)
        bumper.add(TRIM, box((0, 1.32, z * 0.987), (6.3, 0.46, 0.5), bevel=0.15))
    wheel = v.mesh("Wheel", allow="notch")
    center = (-3.0, 1.35, -4.8)
    wheel.add(TYRE, tyre(center, 1.35, 1.05, lug=0.1, lugs=22))
    wheel.add(RIM, cyl((-3.0, 1.35, -4.8), 0.86, 0.86, axis="X", seg=24), cyl((-3.38, 1.35, -4.8), 0.32, 0.2, axis="X", seg=14))
    wheel.add(STEEL, spokes(center, 0.3, 0.8, 0.12, 5, 0.22, offset=-0.42))
    return v


def Truck():
    v = Vehicle("Truck")
    body = v.mesh("Body", allow="islands")
    lower = [(4.0, -8.0), (6.35, -8.0), (6.55, -3.5), (6.55, 7.9), (4.0, 7.9)]
    body.add(PAINT, side_prism(lower, -3.55, 3.55))
    body.add(PAINT, box((0, 7.65, -1.15), (6.9, 2.6, 4.6), bevel=0.25))
    body.cut(
        box((0, 7.75, -1.15), (6.2, 2.3, 3.9), split=False),
        box((0, 6.0, 4.65), (6.4, 2.0, 6.2), split=False),
        box((0, 8.05, -3.3), (5.6, 1.5, 0.8), split=False),
        box((0, 8.05, 1.0), (5.6, 1.5, 0.8), split=False),
        box((-3.4, 8.05, -1.15), (0.8, 1.5, 3.6), split=False),
        box((3.4, 8.05, -1.15), (0.8, 1.5, 3.6), split=False),
        cyl((-4.2, 2.9, -5.6), 3.35, 2.6, axis="X", seg=28),
        cyl((4.2, 2.9, -5.6), 3.35, 2.6, axis="X", seg=28),
        cyl((-4.2, 2.9, 5.6), 3.35, 2.6, axis="X", seg=28),
        cyl((4.2, 2.9, 5.6), 3.35, 2.6, axis="X", seg=28),
    )
    body.add(DARK, mirrored(lambda s: box((s * 1.8, 3.9, 0), (0.6, 0.6, 15.2), bevel=0.08)))
    for zc in (-5.6, 5.6):
        body.add(DARK, mirrored(lambda s: sweep([(s * 3.7, 2.9 + 3.62 * math.sin(math.radians(a)), zc + 3.62 * math.cos(math.radians(a))) for a in range(18, 163, 9)], 0.24, sides=8)))
    body.add(SEAT, seat_block(-1.3, 5.7, -1.0, width=2.2, depth=1.8, back=1.9), seat_block(1.3, 5.7, -1.0, width=2.2, depth=1.8, back=1.9))
    body.add(SEAT, box((0, 5.2, 4.45), (5.8, 0.6, 1.6), bevel=0.1))
    body.add(DARK, sweep([(-3.1, 6.4, 2.2), (-3.0, 8.6, 2.2), (-2.4, 9.3, 2.2), (2.4, 9.3, 2.2), (3.0, 8.6, 2.2), (3.1, 6.4, 2.2)], 0.17, sides=8))
    body.add(DARK, box((0, 9.05, -2.4), (5.4, 0.4, 0.6), bevel=0.1))
    body.add(TRIM, box((0, 7.0, -3.0), (5.9, 0.45, 0.6), bevel=0.12))
    body.add(TRIM, box((0, 5.3, -8.05), (4.6, 1.2, 0.16), bevel=0.05))
    body.add(CHROME, mirrored(lambda s: cyl((s * 2.4, 5.6, -8.0), 0.5, 0.36, axis="Z", seg=18)))
    body.add(RED, mirrored(lambda s: box((s * 3.0, 5.6, 7.95), (0.7, 0.6, 0.2), bevel=0.05)))
    body.add(DARK, mirrored(lambda s: rod((s * 2.4, 4.5, -5.0), (s * 2.6, 3.2, -6.2), 0.2, seg=10)))
    body.add(DARK, mirrored(lambda s: rod((s * 2.4, 4.5, 5.0), (s * 2.6, 3.2, 6.2), 0.2, seg=10)))
    body.add(PAINT, mirrored(lambda s: box((s * 3.7, 8.2, -3.2), (0.35, 0.4, 0.6), bevel=0.08)))
    glass = v.mesh("Glass")
    glass.add(WHITE, box((0, 8.05, -3.3), (5.7, 1.55, 0.1), split=False), box((0, 8.05, 1.0), (5.7, 1.55, 0.1), split=False))
    glass.add(WHITE, mirrored(lambda s: box((s * 3.33, 8.05, -1.15), (0.1, 1.55, 3.7), split=False)))
    glow = v.mesh("Glow")
    glow.add(WHITE, mirrored(lambda s: sphere((s * 2.4, 5.6, -8.18), 0.42, subdiv=3, scale=(1, 1, 0.4))))
    glow.add(WHITE, [box((x, 9.05, -2.8), (0.8, 0.3, 0.12), split=False) for x in (-1.8, -0.6, 0.6, 1.8)])
    hood = v.mesh("Hood")
    hood.add(PAINT, box((0, 6.47, -5.85), (6.3, 0.24, 4.1), bevel=0.08, rot=(-2.5, 0, 0)))
    hood.add(DARK, box((0, 6.85, -5.6), (2.2, 0.35, 2.2), bevel=0.1))
    for side, name in ((-1, "DoorL"), (1, "DoorR")):
        door = v.mesh(name)
        door.add(PAINT, box((side * 3.56, 5.75, -0.82), (0.22, 2.6, 2.75), bevel=0.08))
        door.add(CHROME, box((side * 3.7, 6.55, 0.05), (0.08, 0.14, 0.5), bevel=0.03))
    for z, back, name in ((-8.25, -7.85, "BumperF"), (8.15, 7.75, "BumperR")):
        bumper = v.mesh(name)
        bumper.add(DARK, rod((-3.3, 4.6, z), (3.3, 4.6, z), 0.24, seg=12))
        bumper.add(DARK, mirrored(lambda s: rod((s * 2.0, 4.6, z), (s * 2.0, 4.6, back), 0.18, seg=10)))
    wheel = v.mesh("Wheel", allow="notch")
    center = (-4.2, 2.9, -5.6)
    wheel.add(TYRE, tyre(center, 2.9, 2.3, lug=0.34, lugs=20, seg=32))
    wheel.add(RIM, cyl(center, 1.7, 1.9, axis="X", seg=24), ring((-5.12, 2.9, -5.6), 1.78, 1.25, 0.14, axis="X", seg=24))
    wheel.add(STEEL, cyl((-5.1, 2.9, -5.6), 0.55, 0.3, axis="X", seg=14))
    return v


def Tank():
    v = Vehicle("Tank")
    hull = v.mesh("Hull", allow="islands,notch")
    lower = [(1.2, -7.6), (2.3, -8.9), (3.6, -8.9), (3.6, 8.9), (2.0, 8.9), (1.2, 8.0)]
    hull.add(PAINT, side_prism(lower, -3.3, 3.3))
    upper = [(3.1, -9.55), (3.95, -9.55), (4.6, -6.3), (4.6, 8.7), (3.95, 9.4), (3.1, 9.4)]
    hull.add(PAINT, side_prism(upper, -5.6, 5.6))
    for side in (-1, 1):
        x0, x1 = (3.3, 5.5) if side > 0 else (-5.5, -3.3)
        outer = []
        inner = []
        for centre, base in ((6.4, -90.0), (-6.4, 90.0)):
            for i in range(9):
                angle = math.radians(base + i * 22.5)
                outer.append((1.6 + 1.6 * math.sin(angle), centre + 1.6 * math.cos(angle)))
                inner.append((1.6 + 1.25 * math.sin(angle), centre + 1.25 * math.cos(angle)))
        band = side_prism(outer, x0, x1, step=1.0)
        hull.add(TYRE, band)
        hull.cut(side_prism(inner, x0 - 0.2, x1 + 0.2, step=50), color=TYRE)
        for z in (-3.7, -1.25, 1.25, 3.7):
            hull.add(STEEL, cyl((side * 4.4, 1.27, z), 0.95, 1.7, axis="X", seg=18))
            hull.add(DARK, cyl((side * 4.4, 1.27, z), 0.36, 2.0, axis="X", seg=12))
    hull.add(DARK, [box((0, 4.62, z), (3.6, 0.12, 0.35), split=False) for z in (5.2, 6.0, 6.8, 7.6)])
    hull.add(DARK, mirrored(lambda s: cyl((s * 2.6, 4.45, -5.0), 0.85, 0.5, axis="Y", seg=16)))
    hull.add(STEEL, mirrored(lambda s: cyl((s * 2.6, 4.72, -5.0), 0.7, 0.12, axis="Y", seg=16)))
    hull.add(LENS, mirrored(lambda s: cyl((s * 4.6, 4.25, -9.45), 0.3, 0.3, axis="Z", seg=12)))
    hull.add(DARK, mirrored(lambda s: box((s * 1.6, 2.6, -9.1), (0.5, 0.5, 0.5), bevel=0.08)))
    hull.add(TRIM, mirrored(lambda s: box((s * 4.8, 4.9, 4.0), (0.9, 0.6, 3.2), bevel=0.1)))
    turret = v.mesh("Turret")
    plan = [(-2.2, -2.2), (2.2, -2.2), (3.3, 0.0), (3.3, 4.6), (2.6, 5.6), (-2.6, 5.6), (-3.3, 4.6), (-3.3, 0.0)]
    turret.add(PAINT, plan_prism(plan, 4.4, 6.6))
    turret.add(PAINT, box((0, 5.9, -2.45), (2.2, 1.5, 1.0), bevel=0.15))
    turret.add(TRIM, cyl((1.3, 6.75, 2.6), 0.85, 0.32, axis="Y", seg=18), cyl((-1.4, 6.7, 3.1), 0.6, 0.24, axis="Y", seg=16))
    turret.add(DARK, rod((-2.4, 6.6, 4.6), (-2.4, 9.4, 4.9), 0.1, seg=6))
    turret.add(TRIM, box((0, 5.6, 6.0), (4.8, 1.0, 0.9), bevel=0.12))
    turret.add(DARK, mirrored(lambda s: box((s * 2.1, 6.75, -1.0), (0.7, 0.4, 0.9), bevel=0.08)))
    barrel = v.mesh("Barrel")
    barrel.add(PAINT, cyl((0, 5.9, -4.0), 0.48, 2.6, axis="Z", seg=18))
    barrel.add(PAINT, cyl((0, 5.9, -8.4), 0.32, 6.4, axis="Z", seg=16))
    barrel.add(TRIM, cyl((0, 5.9, -7.2), 0.42, 0.9, axis="Z", seg=16))
    barrel.add(DARK, cyl((0, 5.9, -11.35), 0.48, 0.9, axis="Z", seg=16))
    for side, name in ((-1, "SkirtL"), (1, "SkirtR")):
        skirt = v.mesh(name)
        skirt.add(PAINT, box((side * 5.62, 2.95, 0.4), (0.3, 1.5, 15.6), bevel=0.08))
        skirt.add(TRIM, [box((side * 5.79, 2.95, z), (0.08, 1.1, 0.12), split=False) for z in (-5.0, -2.0, 1.0, 4.0)])
    wheel = v.mesh("Wheel")
    center = (-4.4, 1.6, -6.4)
    wheel.add(STEEL, cyl(center, 0.9, 1.2, axis="X", seg=24))
    wheel.add(STEEL, spokes(center, 0.85, 1.1, 1.05, 12, 0.3))
    wheel.add(DARK, cyl((-4.95, 1.6, -6.4), 0.5, 0.3, axis="X", seg=14), cyl((-3.85, 1.6, -6.4), 0.5, 0.3, axis="X", seg=14))
    return v


def Bicycle():
    v = Vehicle("Bicycle")
    frame = v.mesh("Frame", allow="notch")
    rear, crank, seat_top, head_top, head_low = (0, 1.3, 2.05), (0, 1.12, 0.15), (0, 2.95, 0.7), (0, 3.2, -2.0), (0, 2.88, -2.0)
    frame.add(PAINT, rod(seat_top, head_top, 0.1, seg=10), sweep([(0, 2.95, -2.05), (0, 2.55, -0.55), crank], 0.11, sides=10), rod(crank, seat_top, 0.1, seg=10))
    frame.add(PAINT, mirrored(lambda s: rod((s * 0.13, 1.14, 0.25), (s * 0.15, 1.3, 1.95), 0.07, seg=8)))
    frame.add(PAINT, mirrored(lambda s: rod((s * 0.05, 2.9, 0.75), (s * 0.15, 1.36, 1.98), 0.065, seg=8)))
    frame.add(PAINT, cyl((0, 3.05, -2.05), 0.15, 0.62, axis="Y", seg=12))
    frame.add(STEEL, mirrored(lambda s: cyl((s * 0.17, 1.3, 2.05), 0.12, 0.08, axis="X", seg=10)))
    frame.add(STEEL, rod((0, 2.85, 0.68), (0, 3.08, 0.8), 0.06, seg=8))
    frame.add(DARK, box((0, 3.14, 0.85), (0.5, 0.16, 0.95), bevel=0.06))
    frame.add(STEEL, cyl((0.2, 1.12, 0.15), 0.48, 0.06, axis="X", seg=20))
    frame.add(DARK, mirrored(lambda s: box((s * 0.3, 1.12 + s * -0.32, 0.15), (0.08, 0.72, 0.14), split=False)))
    frame.add(DARK, mirrored(lambda s: box((s * 0.48, 1.12 + s * -0.66, 0.15), (0.34, 0.08, 0.26), bevel=0.02)))
    frame.add(DARK, box((0, 2.72, 2.15), (0.5, 0.08, 1.4), bevel=0.03))
    frame.add(DARK, mirrored(lambda s: rod((s * 0.22, 2.7, 1.55), (s * 0.15, 1.42, 2.05), 0.045, seg=6)))
    fork = v.mesh("Fork", allow="poke")
    fork.add(PAINT, mirrored(lambda s: rod((s * 0.24, 2.6, -2.05), (s * 0.24, 1.3, -2.05), 0.06, seg=8)))
    fork.add(STEEL, rod((-0.3, 1.3, -2.05), (0.3, 1.3, -2.05), 0.05, seg=8))
    fork.add(PAINT, box((0, 2.6, -2.05), (0.6, 0.14, 0.22), bevel=0.04), rod((0, 2.6, -2.05), (0, 3.8, -2.05), 0.07, seg=8))
    fork.add(STEEL, rod((-0.95, 3.8, -1.95), (0.95, 3.8, -1.95), 0.07, seg=8))
    fork.add(DARK, mirrored(lambda s: cyl((s * 0.86, 3.8, -1.95), 0.1, 0.36, axis="X", seg=10)))
    fork.add(CHROME, cyl((0.5, 3.92, -1.95), 0.12, 0.08, axis="Y", seg=12))
    wheel = v.mesh("Wheel")
    center = (0, 1.3, -2.05)
    wheel.add(TYRE, tyre(center, 1.3, 0.25, seg=32, inner=0.8))
    wheel.add(RIM, ring(center, 1.06, 0.9, 0.18, axis="X", seg=32), cyl(center, 0.14, 0.3, axis="X", seg=12))
    wheel.add(STEEL, spokes(center, 0.12, 0.92, 0.06, 6, 0.08))
    return v


def Scooter():
    v = Vehicle("Scooter")
    body = v.mesh("Body", allow="islands,notch")
    body.add(PAINT, sphere((0, 1.72, 1.35), 1.0, subdiv=3, scale=(0.78, 0.72, 1.25)))
    body.add(PAINT, box((0, 1.0, -0.45), (1.2, 0.26, 1.7), bevel=0.08))
    body.add(PAINT, box((0, 1.95, -1.3), (1.3, 1.9, 0.22), bevel=0.1, rot=(14, 0, 0)))
    body.add(PAINT, rod((0, 1.0, 0.3), (0, 1.4, 0.85), 0.32, seg=12))
    body.add(SEAT, sphere((0, 2.5, 0.85), 1.0, subdiv=3, scale=(0.5, 0.18, 0.95)))
    body.add(RED, box((0, 2.05, 2.6), (0.5, 0.25, 0.14), bevel=0.04))
    body.add(CHROME, rod((0.42, 0.75, 1.0), (0.48, 0.95, 2.4), 0.12, seg=10))
    body.add(DARK, cyl((0, 2.55, -1.28), 0.2, 0.9, axis="Y", seg=12))
    cover = v.mesh("Cover", allow=None)
    cover.add(PAINT, sphere((0.62, 1.55, 1.55), 1.0, subdiv=3, scale=(0.26, 0.48, 0.8)))
    fork = v.mesh("Fork")
    fork.add(PAINT, rod((0, 1.3, -2.0), (0, 3.25, -2.0), 0.16, seg=12))
    fork.add(PAINT, sweep([(0, 0.95 + 1.14 * math.sin(math.radians(a)), -2.0 + 1.14 * math.cos(math.radians(a))) for a in range(15, 166, 10)], 0.13, sides=8))
    fork.add(PAINT, box((0, 3.4, -2.0), (1.0, 0.6, 0.8), bevel=0.2, split=False))
    fork.add(LENS, sphere((0, 3.42, -2.4), 0.22, subdiv=3, scale=(1, 1, 0.5)))
    fork.add(STEEL, rod((-0.95, 3.5, -1.92), (0.95, 3.5, -1.92), 0.06, seg=8))
    fork.add(DARK, mirrored(lambda s: cyl((s * 0.82, 3.5, -1.92), 0.09, 0.32, axis="X", seg=10)))
    fork.add(CHROME, mirrored(lambda s: rod((s * 0.55, 3.5, -1.92), (s * 0.7, 4.02, -1.9), 0.035, seg=6)))
    fork.add(CHROME, mirrored(lambda s: cyl((s * 0.72, 4.12, -1.9), 0.17, 0.14, axis="Z", seg=12)))
    wheel = v.mesh("Wheel")
    center = (0, 0.95, -2.0)
    wheel.add(TYRE, tyre(center, 0.95, 0.5, seg=28))
    wheel.add(RIM, cyl(center, 0.62, 0.42, axis="X", seg=20))
    wheel.add(STEEL, cyl((-0.24, 0.95, -2.0), 0.22, 0.08, axis="X", seg=12))
    return v


def Wheelchair():
    v = Vehicle("Wheelchair")
    frame = v.mesh("Frame", allow="islands")
    frame.add(FABRIC, box((0, 1.82, 0.2), (1.8, 0.26, 1.7)))
    frame.add(FABRIC, box((0, 2.62, 1.06), (1.9, 1.4, 0.16), rot=(-8, 0, 0)))
    frame.add(PAINT, mirrored(lambda s: sweep(dense([(s * 1.0, 1.66, -0.75), (s * 1.0, 1.66, 1.1), (s * 1.0, 3.3, 1.22), (s * 0.95, 3.35, 1.45)]), 0.07, sides=8)))
    frame.add(PAINT, mirrored(lambda s: sweep(dense([(s * 1.0, 1.66, -0.7), (s * 0.92, 0.58, -1.38)]), 0.065, sides=8)))
    frame.add(PAINT, mirrored(lambda s: rod((s * 1.0, 1.66, -0.55), (s * 0.85, 0.95, -1.15), 0.06, seg=8)))
    frame.add(PAINT, rod((-1.0, 1.66, 0.45), (1.0, 1.66, 0.45), 0.06, seg=8))
    frame.add(STEEL, rod((-1.05, 1.15, 0.45), (1.05, 1.15, 0.45), 0.07, seg=8))
    frame.add(PAINT, mirrored(lambda s: rod((s * 1.0, 1.66, 0.45), (s * 1.0, 1.15, 0.45), 0.06, seg=8)))
    frame.add(FABRIC, mirrored(lambda s: box((s * 1.02, 2.5, 0.15), (0.24, 0.16, 1.2), bevel=0.05)))
    frame.add(PAINT, mirrored(lambda s: rod((s * 1.02, 2.42, -0.35), (s * 1.0, 1.7, -0.45), 0.05, seg=6)))
    frame.add(DARK, mirrored(lambda s: cyl((s * 0.95, 3.37, 1.55), 0.1, 0.32, axis="Z", seg=10)))
    frame.add(DARK, mirrored(lambda s: box((s * 0.55, 0.52, -1.45), (0.62, 0.08, 0.48), bevel=0.02)))
    caster = v.mesh("Caster")
    center = (-0.85, 0.35, -1.15)
    caster.add(TYRE, cyl(center, 0.35, 0.18, axis="X", seg=18))
    caster.add(STEEL, cyl(center, 0.12, 0.3, axis="X", seg=10))
    caster.add(PAINT, mirrored(lambda s: box((-0.85 + s * 0.15, 0.62, -1.15), (0.06, 0.62, 0.24), split=False)))
    caster.add(PAINT, box((-0.85, 0.92, -1.15), (0.36, 0.08, 0.28), split=False), cyl((-0.85, 1.02, -1.15), 0.1, 0.2, axis="Y", seg=10))
    wheel = v.mesh("Wheel")
    center = (-1.2, 1.15, 0.45)
    wheel.add(TYRE, tyre(center, 1.15, 0.25, seg=32, inner=0.8))
    wheel.add(RIM, ring(center, 0.94, 0.84, 0.18, axis="X", seg=32), cyl((-1.165, 1.15, 0.45), 0.12, 0.38, axis="X", seg=12))
    wheel.add(STEEL, spokes(center, 0.1, 0.88, 0.05, 6, 0.07))
    wheel.add(CHROME, torus((-1.38, 1.15, 0.45), 1.0, 0.045, axis="X", seg=32, sides=6))
    wheel.add(CHROME, [rod((-1.3, 1.15 + 0.98 * math.cos(a), 0.45 + 0.98 * math.sin(a)), (-1.36, 1.15 + 0.98 * math.cos(a), 0.45 + 0.98 * math.sin(a)), 0.035, seg=6) for a in [i * math.pi / 3 for i in range(6)]])
    return v


VEHICLES = {"Car": Car, "Truck": Truck, "Tank": Tank, "Bicycle": Bicycle, "Scooter": Scooter, "Wheelchair": Wheelchair}
SIZES = {"Car": 15, "Truck": 17, "Tank": 20, "Bicycle": 6, "Scooter": 6, "Wheelchair": 3.4}
