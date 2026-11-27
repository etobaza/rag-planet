import math

from propkit import box, cyl, ring, rod, sweep, torus
from vehiclekit import (
    CHROME, DARK, FABRIC, LENS, PAINT, RED, RIM, STEEL, TRIM, TYRE, WHITE,
    Vehicle, loft, panel, side_prism, spokes, tyre,
)

GLASS = (73, 97, 116)
BELT = (28, 38, 47)
TEAL = (112, 191, 177)
OLIVE = (149, 159, 110)


def both(function):
    return [function(side) for side in (-1, 1)]


def seat(x, top, z, width=1.9, depth=1.65, height=1.55):
    back = z + depth * 0.42
    return [
        box((x, top - 0.13, z), (width, 0.26, depth), bevel=0.10),
        box((x, top + height * 0.43, back), (width, height, 0.35), bevel=0.13, rot=(-9, 0, 0)),
        box((x, top + height - 0.04, back + 0.105), (width * 0.61, 0.51, 0.40), bevel=0.12),
    ]


def cabin(v, bottom_y, roof_y, bottom_front, top_front, top_back, bottom_back, width, top_width):
    base = [(-width, bottom_y, bottom_front), (width, bottom_y, bottom_front),
            (width, bottom_y, bottom_back), (-width, bottom_y, bottom_back)]
    top = [(-top_width, roof_y, top_front), (top_width, roof_y, top_front),
           (top_width, roof_y, top_back), (-top_width, roof_y, top_back)]
    glass = v.mesh("Glass", allow="sliver,poke,zfight")
    for i, j in ((0, 1), (1, 2), (2, 3), (3, 0)):
        glass.add(GLASS, panel([base[i], base[j], top[j], top[i]], 0.075))
    trim = v.mesh("Trim", allow="poke,zfight")
    trim.add(BELT, [rod(a, b, 0.14, seg=8) for a, b in zip(base, top)])
    for a, b in ((0, 3), (1, 2)):
        xa, ya, za = base[a]
        xb, yb, zb = base[b]
        trim.add(TRIM, rod((xa, ya - 0.08, za + 0.15), (xb, yb - 0.08, zb - 0.15), 0.10, seg=8))
        zb = (base[a][2] + base[b][2]) / 2
        zt = (top[a][2] + top[b][2]) / 2
        trim.add(BELT, rod((base[a][0], bottom_y, zb), (top[a][0], roof_y, zt), 0.11, seg=8))
    roof = v.mesh("Roof")
    roof.add(PAINT, loft([
        (top_front - 0.09, top_width - 0.09, roof_y - 0.10, roof_y + 0.15, 0.09),
        (top_front + 0.24, top_width + 0.08, roof_y - 0.10, roof_y + 0.31, 0.12),
        (top_back - 0.25, top_width + 0.08, roof_y - 0.10, roof_y + 0.31, 0.12),
        (top_back + 0.09, top_width - 0.09, roof_y - 0.10, roof_y + 0.15, 0.09),
    ]))
    return trim


def doors(v, width, bottom, top, front, rear, split=None):
    for s, side in ((-1, "L"), (1, "R")):
        panels = (("Door", front, rear),) if split is None else (
            ("Door", front, split - 0.055), ("DoorRear", split + 0.055, rear))
        for key, a, b in panels:
            door = v.mesh(key + side, allow="poke,zfight")
            door.add(PAINT, box((s * (width - 0.09), (bottom + top) / 2, (a + b) / 2),
                                (0.57, top - bottom, b - a), bevel=0.105))
            door.add(BELT, box((s * (width + 0.20), top - 0.32, b - 0.43),
                               (0.17, 0.18, 0.56), bevel=0.065))


def steering(v, trim, center, radius):
    x, y, z = center
    axis = (0, 0.45, 1)
    trim.add(DARK, rod((x, y - 0.22, z - 0.49), (x, y, z), 0.107, seg=12))
    v.mesh("Steering").add(DARK,
        torus(center, radius, 0.076, axis=axis, seg=28, sides=8),
        rod((x, y - 0.037, z - 0.081), (x, y + 0.037, z + 0.081), 0.17, seg=12),
        rod((x - radius, y, z), (x + radius, y, z), 0.076, seg=8),
        rod(center, (x, y - radius * 0.91, z + radius * 0.41), 0.071, seg=8),
    )


def lights(v, width, y, front, height, length):
    v.mesh("Glow").add(WHITE, both(lambda s: box(
        (s * width, y, front), (length, height, 0.26), bevel=min(height * 0.38, 0.13))))


def road_wheel(v, center, radius, width, tread=0):
    wheel = v.mesh("Wheel")
    wheel.add(TYRE, tyre(center, radius, width, lug=tread, lugs=20 if tread else 0, seg=32))
    rim_width = width * 0.63
    rim_radius = radius * 0.76
    wheel.add(RIM, ring(center, rim_radius, rim_radius * 0.79, rim_width, axis="X", seg=28))
    wheel.add(RIM, cyl(center, radius * 0.25, width * 0.94, axis="X", seg=16))
    wheel.add(RIM, spokes(center, radius * 0.18, rim_radius * 0.89,
                         radius * 0.18, 5, width * 0.47))
    return wheel


def Car():
    v = Vehicle("Car")
    body = v.mesh("Body")
    body.add(PAINT, loft([
        (-7.46, 2.76, 1.15, 2.36, 0.28), (-6.95, 3.20, 0.96, 2.73, 0.24),
        (-4.84, 3.28, 0.93, 3.61, 0.18), (-3.04, 3.14, 0.92, 3.14, 0.17),
        (0.0, 3.08, 0.91, 3.02, 0.18), (3.15, 3.14, 0.94, 3.14, 0.21),
        (4.84, 3.22, 0.98, 3.36, 0.22), (6.92, 3.21, 1.02, 2.94, 0.26),
        (7.44, 2.94, 1.24, 2.69, 0.25),
    ], split=True))
    body.cut(box((0, 2.86, 0.59), (5.74, 3.34, 7.32), split=False),
             both(lambda s: box((s * 3.26, 2.17, 0.18), (1.21, 1.71, 5.61), bevel=0.095)),
             [cyl((s * 3.28, 1.58 if zz < 0 else 1.39, zz), 1.92 if zz < 0 else 1.72, 3.13 if zz < 0 else 1.84,
                  axis="X", seg=26) for s in (-1, 1) for zz in (-4.8, 4.8)])
    body.add(FABRIC, [piece for s in (-1, 1) for top, z in ((1.7, -0.3), (1.9, 2.9))
                      for piece in seat(s * 1.35, top, z)])
    body.add(DARK, box((0, 2.58, -2.52), (5.65, 0.62, 0.75), bevel=0.14),
             box((0, 1.78, 0.32), (0.63, 0.52, 4.95), bevel=0.14))
    trim = cabin(v, 3.09, 5.32, -3.13, -1.68, 3.45, 4.48, 3.01, 2.61)
    trim.add(STEEL, both(lambda s: box((s * 3.19, 3.20, -2.68), (0.54, 0.25, 0.52), bevel=0.10)))
    trim.add(BELT, box((0, 2.11, -7.38), (5.18, 0.64, 0.32), bevel=0.18),
             box((0, 2.51, 7.38), (5.0, 0.56, 0.25), bevel=0.12))
    trim.add(RED, both(lambda s: box((s * 2.14, 2.53, 7.50), (1.05, 0.29, 0.20), bevel=0.08)))
    trim.add(CHROME, box((0, 2.47, 7.52), (0.94, 0.25, 0.14), bevel=0.06))
    lights(v, 1.99, 2.23, -7.54, 0.31, 1.31)
    v.mesh("Hood", allow="zfight").add(PAINT, loft([(-7.14, 2.28, 2.52, 2.72, 0.075),
                                    (-6.21, 2.48, 2.94, 3.13, 0.08),
                                    (-4.86, 2.39, 3.46, 3.66, 0.08),
                                    (-3.12, 2.60, 3.05, 3.23, 0.08)]))
    doors(v, 3.14, 1.13, 3.03, -2.93, 3.16, split=0.65)
    for z, name in ((-7.39, "BumperF"), (7.32, "BumperR")):
        v.mesh(name).add(TRIM, box((0, 1.35, z), (5.93, 0.48, 0.62), bevel=0.20))
    steering(v, trim, (-1.35, 2.95, -1.93), 0.50)
    road_wheel(v, (-3, 1.35, -4.8), 1.35, 1.05)
    return v


def Truck():
    v = Vehicle("Truck")
    body = v.mesh("Body")
    body.add(PAINT, loft([
        (-8.12, 3.03, 4.22, 6.35, 0.32), (-7.65, 3.44, 4.04, 6.52, 0.23),
        (-3.45, 3.50, 4.05, 6.60, 0.24), (2.3, 3.49, 4.13, 6.50, 0.23),
        (7.55, 3.43, 4.11, 6.45, 0.25), (8.05, 3.15, 4.27, 6.24, 0.28),
    ], split=True))
    body.cut(box((0, 6.89, -1.17), (5.84, 3.21, 5.19), bevel=0.22, split=False),
             box((0, 6.70, 4.94), (5.66, 2.66, 5.75), bevel=0.24, split=False),
             [cyl((s * 3.78, 3.91, z), 3.52, 4.07 if z < 0 else 3.04, axis="X", seg=30)
              for s in (-1, 1) for z in (-5.6, 5.6)])
    body.add(FABRIC, [piece for x, y, z in ((-1.3, 5.7, -1), (1.3, 5.7, -1), (-1.5, 5.5, 4.4), (1.5, 5.5, 4.4))
                      for piece in seat(x, y, z, 2.0)])
    body.add(DARK, box((0, 6.79, -3.45), (5.65, 0.52, 0.71), bevel=0.17))
    trim = cabin(v, 6.49, 9.33, -3.87, -2.77, 0.91, 1.78, 3.26, 2.94)
    trim.add(BELT, box((0, 5.86, -8.05), (6.28, 0.96, 0.39), bevel=0.13))
    trim.add(STEEL, [box((0, y, -8.27), (3.19, 0.17, 0.16), bevel=0.047) for y in (5.63, 5.97)])
    trim.add(RED, both(lambda s: box((s * 2.24, 5.83, 8.06), (0.55, 0.72, 0.25), bevel=0.13)))
    for z in (-5.6, 5.6):
        trim.add(DARK, rod((-3.28, 2.88, z), (3.28, 2.88, z), 0.25, seg=12))
        trim.add(TEAL, both(lambda s: rod((s * 2.25, 4.46, z + 0.36), (s * 2.77, 2.88, z), 0.20, seg=12)))
        trim.add(STEEL, both(lambda s: rod((s * 0.91, 4.08, z * 0.57), (s * 2.39, 2.89, z), 0.17, seg=10)))
    trim.add(STEEL, both(lambda s: box((s * 3.48, 6.90, -3.50), (0.52, 0.32, 0.65), bevel=0.12)))
    lights(v, 2.54, 5.98, -8.21, 0.47, 1.17)
    v.mesh("Hood", allow="zfight").add(PAINT, loft([(-7.96, 2.65, 6.20, 6.51, 0.12),
                                    (-7.29, 2.15, 6.42, 6.78, 0.13),
                                    (-3.83, 2.20, 6.50, 6.86, 0.13)]))
    doors(v, 3.43, 4.84, 6.54, -2.68, 1.64)
    for z, name in ((-8.31, "BumperF"), (8.10, "BumperR")):
        v.mesh(name).add(TRIM, box((0, 4.78, z), (5.08, 0.66, 0.73), bevel=0.22))
    steering(v, trim, (-1.3, 7.15, -2.75), 0.54)
    road_wheel(v, (-4.2, 2.9, -5.6), 2.9, 2.3, tread=0.26)
    return v


def tracks(v):
    trim = v.mesh("Tracks")
    for x in (-4.4, 4.4):
        outer = []
        inner = []
        for center, base in ((6.4, -90), (-6.4, 90)):
            for i in range(11):
                angle = math.radians(base + i * 18)
                c, s = math.cos(angle), math.sin(angle)
                outer.append((1.63 + 1.59 * s, center + 1.59 * c))
                inner.append((1.63 + 1.31 * s, center + 1.31 * c))
        trim.add(TYRE, side_prism(outer, x - 1.01, x + 1.01, step=2.0))
        trim.cut(side_prism(inner, x - 1.14, x + 1.14, step=99), color=TYRE)
        for y, z, a in [(y, z, 0) for y in (0.105, 3.155) for z in (-6, -5, -4, -3, -2, -1, 0, 1, 2, 3, 4, 5, 6)] + [
            (1.63 + 1.52 * math.sin(a), z + 1.52 * math.cos(a), math.degrees(a) - 90)
            for z, first in ((6.4, -66), (-6.4, 114))
            for a in (math.radians(first + i * 44) for i in range(4))
        ]:
            trim.add(TRIM, box((x, y, z), (2.21, 0.20, 0.65), bevel=0.041, rot=(a, 0, 0)))
        for z in (-4.45, -2.23, 0.0, 2.23, 4.45):
            trim.add(DARK, cyl((x, 1.19, z), 1.04, 1.8, axis="X", seg=20))
            trim.add(STEEL, cyl((x, 1.19, z), 0.77, 2.08, axis="X", seg=20))
    return trim


def Tank():
    v = Vehicle("Tank")
    hull = v.mesh("Hull")
    hull.add(PAINT, loft([
        (-9.40, 4.83, 2.27, 3.51, 0.31), (-8.68, 5.37, 1.55, 4.12, 0.35),
        (-5.45, 5.50, 1.25, 4.51, 0.32), (6.88, 5.50, 1.26, 4.59, 0.32),
        (8.88, 5.42, 1.56, 4.46, 0.34), (9.40, 4.95, 2.12, 3.93, 0.25),
    ]))
    hull.cut(both(lambda s: box((s * 4.53, 1.80, 0), (2.45, 3.16, 17.0), bevel=0.18)))
    hull.add(TRIM, cyl((0, 4.55, 1), 2.65, 0.27, axis="Y", seg=36),
             box((0, 4.58, 7.15), (3.65, 0.27, 2.32), bevel=0.11))
    hull.add(TRIM, box((-2.6, 4.55, -5.0), (1.98, 0.31, 1.98), bevel=0.15))
    hull.add(RED, box((0, 3.70, 9.34), (5.05, 0.24, 0.24), bevel=0.075))
    lights(v, 3.96, 3.44, -9.45, 0.22, 0.80)
    tracks(v)
    for s, name in ((-1, "SkirtL"), (1, "SkirtR")):
        skirt = v.mesh(name)
        skirt.add(PAINT, loft([(-8.25, 0.18, 2.88, 3.82, 0.12), (-7.65, 0.22, 2.59, 3.96, 0.13),
                               (7.75, 0.22, 2.59, 3.96, 0.13), (8.24, 0.18, 2.91, 3.84, 0.12)], s * 5.52))
    turret = v.mesh("Turret")
    turret.add(PAINT, loft([
        (-3.13, 1.44, 5.19, 6.14, 0.20), (-2.75, 2.45, 4.92, 6.30, 0.25),
        (-0.88, 3.14, 4.69, 6.61, 0.34), (3.95, 3.17, 4.73, 6.61, 0.31),
        (5.27, 2.44, 4.92, 6.18, 0.26),
    ]))
    turret.add(TRIM, cyl((1.29, 6.62, 1.7), 0.87, 0.29, axis="Y", seg=24),
               cyl((-1.25, 6.62, 2.1), 0.68, 0.26, axis="Y", seg=24))
    turret.add(DARK, box((-1.25, 6.81, 1.60), (0.63, 0.22, 0.57), bevel=0.09))
    turret.add(OLIVE, box((0, 5.90, -3.08), (1.65, 1.15, 1.00), bevel=0.19))
    barrel = v.mesh("Barrel")
    barrel.add(TRIM, rod((0, 5.9, -2.38), (0, 5.9, -6.02), 0.48, seg=20),
               rod((0, 5.9, -5.88), (0, 5.9, -11.69), 0.33, seg=20))
    barrel.add(OLIVE, cyl((0, 5.9, -11.55), 0.45, 0.53, axis="Z", seg=20),
               cyl((0, 5.9, -7.4), 0.43, 0.72, axis="Z", seg=20))
    wheel = v.mesh("Wheel")
    center = (-4.4, 1.6, -6.4)
    wheel.add(DARK, cyl(center, 1.15, 1.65, axis="X", seg=24))
    wheel.add(STEEL, ring(center, 1.00, 0.78, 2.28, axis="X", seg=24),
              cyl(center, 0.41, 2.28, axis="X", seg=16),
              spokes(center, 0.34, 0.89, 0.20, 8, 1.80))
    return v


def wire_wheel(v, center, radius, width, count, grab=False):
    wheel = v.mesh("Wheel")
    wheel.add(TYRE, tyre(center, radius, width, seg=36, inner=0.77))
    wheel.add(RIM, ring(center, radius * 0.86, radius * 0.71, width * 0.64, axis="X", seg=36),
              cyl(center, radius * 0.15, width * 0.96, axis="X", seg=14),
              spokes(center, radius * 0.12, radius * 0.80, width * 0.29, count, width * 0.26))
    if grab:
        x, y, z = center
        wheel.add(CHROME, torus((x - 0.26, y, z), radius * 0.77, 0.057, axis="X", seg=36, sides=8))
        wheel.add(CHROME, [rod((x - 0.080, y + radius * 0.81 * math.cos(a), z + radius * 0.81 * math.sin(a)),
                               (x - 0.26, y + radius * 0.77 * math.cos(a), z + radius * 0.77 * math.sin(a)),
                               0.046, seg=8) for a in (i * math.tau / 5 for i in range(5))])
        wheel.add(RIM, cyl((x + 0.15, y, z), radius * 0.12, 0.334, axis="X", seg=14))
    return wheel


def Bicycle():
    v = Vehicle("Bicycle")
    frame = v.mesh("Frame")
    crank, upper, top = (0, 1.02, 0.36), (0, 2.88, 0.80), (0, 3.18, -2.05)
    frame.add(PAINT, rod(upper, top, 0.15, seg=12),
              sweep([crank, (0, 1.57, -0.29), (0, 1.96, -0.73), (0, 2.65, -1.35),
                     (0, 3.01, -2.11)], 0.154, sides=12),
              rod((0, 1.11, 0.40), (0, 2.99, 0.79), 0.148, seg=12),
              rod((0, 2.81, -2.05), (0, 3.29, -2.05), 0.235, seg=14),
              both(lambda s: sweep([(s * 0.21, 1.08, 0.48), (s * 0.24, 1.26, 2.01),
                                    (s * 0.21, 1.46, 1.89), (s * 0.06, 2.71, 1.03)], 0.091, sides=10)))
    frame.add(STEEL, rod((0, 2.72, 0.97), (0, 3.17, 0.97), 0.093, seg=12),
              cyl(crank, 0.21, 0.52, axis="X", seg=16),
              cyl((0.26, 1.02, 0.36), 0.39, 0.16, axis="X", seg=20),
              both(lambda s: rod((s * 0.25, 1.02, 0.36), (s * 0.36, 1.02, 0.36 + s * 0.55), 0.084, seg=10)))
    frame.add(DARK, loft([(0.39, 0.17, 3.08, 3.24, 0.053),
                         (0.76, 0.24, 3.05, 3.24, 0.056), (1.28, 0.35, 3.03, 3.24, 0.067)]),
              both(lambda s: box((s * 0.50, 1.02, 0.36 + s * 0.55), (0.37, 0.13, 0.30), bevel=0.047)))
    fork = v.mesh("Fork")
    fork.add(PAINT, both(lambda s: sweep([(s * 0.19, 2.60, -2.05), (s * 0.24, 2.37, -2.05),
                                        (s * 0.24, 1.85, -2.07), (s * 0.22, 1.31, -2.05)], 0.11, sides=10)),
             box((0, 2.60, -2.05), (0.59, 0.23, 0.31), bevel=0.08))
    fork.add(STEEL, rod((0, 2.62, -2.05), (0, 3.52, -2.05), 0.09, seg=12),
             sweep([(-1.03, 4.08, -1.98), (-0.64, 4.08, -2.00), (-0.46, 3.71, -2.04),
                    (0, 3.51, -2.05), (0.46, 3.71, -2.04), (0.64, 4.08, -2.00),
                    (1.03, 4.08, -1.98)], 0.077, sides=10))
    fork.add(DARK, both(lambda s: cyl((s * 0.91, 4.08, -1.99), 0.114, 0.39, axis="X", seg=14)))
    wire_wheel(v, (0, 1.3, -2.05), 1.3, 0.25, 14)
    return v


def Scooter():
    v = Vehicle("Scooter")
    body = v.mesh("Body")
    body.add(PAINT, loft([(-1.07, 0.39, 0.68, 1.18, 0.11), (-0.86, 0.66, 0.56, 1.10, 0.13),
                          (0.20, 0.68, 0.57, 1.05, 0.13), (0.55, 0.54, 0.65, 1.39, 0.13)]),
             loft([(0.20, 0.40, 0.89, 1.53, 0.17), (0.67, 0.64, 0.88, 2.47, 0.18),
                   (1.66, 0.71, 1.60, 2.49, 0.22), (2.48, 0.56, 1.69, 2.34, 0.18),
                   (2.74, 0.45, 1.86, 2.18, 0.13)]),
             sweep([(0, 0.84, -0.89), (0, 1.58, -0.98), (0, 2.34, -1.47), (0, 2.86, -1.66)],
                   0.22, sides=14))
    body.add(DARK, box((0, 1.10, -0.45), (1.13, 0.15, 1.17), bevel=0.102),
             loft([(0.27, 0.44, 2.34, 2.68, 0.13), (0.67, 0.53, 2.34, 2.71, 0.11),
                   (1.92, 0.54, 2.40, 2.78, 0.13), (2.34, 0.42, 2.37, 2.69, 0.13)]))
    body.add(RED, box((0, 2.11, 2.69), (0.71, 0.22, 0.22), bevel=0.075))
    body.add(STEEL, sweep([(-0.38, 2.27, 1.94), (-0.38, 2.60, 2.47), (0.38, 2.60, 2.47),
                           (0.38, 2.27, 1.94)], 0.064, sides=10))
    v.mesh("Cover").add(TRIM, box((0.39, 1.01, 1.11), (0.31, 0.52, 1.70), bevel=0.21, rot=(4, 0, 0)))
    fork = v.mesh("Fork")
    fork.add(PAINT, loft([(-2.29, 0.44, 2.08, 2.99, 0.16), (-2.01, 0.60, 1.98, 3.15, 0.17),
                          (-1.64, 0.51, 2.08, 3.20, 0.16)]),
             sweep([(0, 0.95 + 1.13 * math.sin(a), -2 + 1.13 * math.cos(a))
                    for a in (math.radians(d) for d in range(24, 162, 12))], 0.13, sides=10))
    fork.add(STEEL, both(lambda s: rod((s * 0.28, 0.95, -2), (s * 0.25, 2.72, -2), 0.105, seg=12)),
             rod((0, 2.85, -2.0), (0, 3.63, -2.0), 0.16, seg=12),
             rod((-1.04, 3.55, -1.99), (1.04, 3.55, -1.99), 0.079, seg=12))
    fork.add(DARK, both(lambda s: cyl((s * 0.97, 3.55, -1.99), 0.141, 0.36, axis="X", seg=12)))
    fork.add(LENS, box((0, 2.76, -2.31), (0.68, 0.40, 0.24), bevel=0.14))
    road_wheel(v, (0, 0.95, -2.0), 0.95, 0.50)
    return v


def Wheelchair():
    v = Vehicle("Wheelchair")
    frame = v.mesh("Frame")
    for s in (-1, 1):
        frame.add(PAINT, sweep([(s * 0.63, 0.52, -1.80), (s * 0.79, 0.62, -1.48),
                               (s * 0.85, 0.80, -1.15), (s * 0.90, 1.08, -1.13),
                               (s * 0.96, 1.61, -0.78), (s * 0.98, 1.72, 0.95),
                               (s * 0.98, 2.61, 1.11), (s * 0.97, 3.34, 1.28),
                               (s * 0.97, 3.37, 1.61)], 0.096, sides=10))
        frame.add(STEEL, rod((s * 0.98, 1.16, 0.45), (s * 0.98, 1.71, 0.45), 0.079, seg=10),
                  rod((s * 0.98, 1.67, -0.34), (s * 0.95, 2.47, -0.41), 0.067, seg=10))
        frame.add(FABRIC, box((s * 0.95, 2.52, 0.10), (0.26, 0.20, 1.36), bevel=0.072))
        frame.add(DARK, cyl((s * 0.97, 3.37, 1.56), 0.152, 0.38, axis="Z", seg=14))
    frame.add(TRIM, rod((-1.11, 1.15, 0.45), (1.11, 1.15, 0.45), 0.076, seg=14))
    frame.add(STEEL, rod((-0.96, 1.74, -0.055), (0.96, 1.74, -0.055), 0.10, seg=10))
    frame.add(FABRIC, box((0, 1.82, 0.18), (1.84, 0.28, 1.68), bevel=0.10),
              box((0, 2.59, 1.01), (1.95, 1.40, 0.23), bevel=0.09, rot=(-8, 0, 0)))
    frame.add(TRIM, box((0, 0.54, -1.65), (1.43, 0.16, 0.57), bevel=0.095))
    caster = v.mesh("Caster")
    center = (-0.85, 0.35, -1.15)
    caster.add(TYRE, cyl(center, 0.35, 0.21, axis="X", seg=22, bevel=0.043))
    caster.add(STEEL, cyl(center, 0.13, 0.32, axis="X", seg=14))
    caster.add(PAINT, sweep([(-1.03, 0.34, -1.15), (-1.03, 0.68, -1.15), (-0.96, 0.76, -1.15),
                             (-0.74, 0.76, -1.15), (-0.67, 0.68, -1.15), (-0.67, 0.34, -1.15)],
                            0.066, sides=10),
               cyl((-0.85, 0.77, -1.15), 0.153, 0.15, axis="Y", seg=12))
    wire_wheel(v, (-1.2, 1.15, 0.45), 1.15, 0.25, 12, grab=True)
    return v


VEHICLES = {"Car": Car, "Truck": Truck, "Tank": Tank, "Bicycle": Bicycle, "Scooter": Scooter, "Wheelchair": Wheelchair}
SIZES = {"Car": 15, "Truck": 17, "Tank": 20, "Bicycle": 6, "Scooter": 6, "Wheelchair": 3.4}
