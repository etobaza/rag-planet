import math

from kit import (
    CHROME,
    DARKMETAL,
    DARKWOOD,
    GRAPHITE,
    GUNMETAL,
    OLIVE,
    POLYMER,
    RUBBER,
    STEEL,
    WOOD,
    box,
    glass,
    lathe,
    prism,
    rod,
    tube,
)

LENS = glass((120, 186, 255), 0.25)


def fluted(radius, depth, count=6, samples=48):
    points = []
    for i in range(samples):
        angle = 2 * math.pi * i / samples
        dip = max(0.0, math.cos(count * angle)) ** 2
        r = radius - depth * dip
        points.append((r * math.cos(angle), r * math.sin(angle)))
    return points


def cylinder(radius, length, y, z, depth=0.025):
    return prism(fluted(radius, depth), length, plane="XZ", at=(0, y, z), bevel=0.02)


def barrel(profile, start, z, seg=12):
    return lathe(profile, at=(0, start, z), axis=(0, -1, 0), seg=seg)


def arc_points(cx, cz, radius, start, end, step=20):
    count = max(1, round(abs(end - start) / step))
    return [
        (cx + radius * math.cos(math.radians(start + (end - start) * i / count)), cz + radius * math.sin(math.radians(start + (end - start) * i / count)))
        for i in range(count + 1)
    ]


def revolver_barrel(radius, z, rib, rib_top, lug_radius, lug_z, neck):
    top = math.degrees(math.atan2(math.sqrt(radius * radius - rib * rib), rib))
    low = math.degrees(math.atan2(math.sqrt(radius * radius - neck * neck), neck))
    lug = math.degrees(math.atan2(math.sqrt(lug_radius * lug_radius - neck * neck), neck))
    points = [(rib, rib_top), (-rib, rib_top)]
    points += arc_points(0, z, radius, 180 - top, 180 + low)
    points += arc_points(0, lug_z, lug_radius, 180 - lug, 360 + lug)
    points += arc_points(0, z, radius, 360 - low, 360 + top)
    return points


def scaled(points, s):
    return [(y * s, z * s) for y, z in points]


def pistol(t):
    frame = prism(
        [
            (-0.86, 0.2),
            (-0.86, 0.07),
            (-0.52, 0.07),
            (-0.47, 0.03),
            (-0.45, -0.1),
            (-0.38, -0.15),
            (-0.14, -0.15),
            (-0.05, -0.46),
            (0.24, -0.46),
            (0.15, 0.1),
            (0.3, 0.14),
            (0.32, 0.2),
        ],
        0.18,
        bevel=0.02,
    )
    base = box((0.2, 0.36, 0.06), at=(0, 0.1, -0.47), bevel=0.015)
    t.add("Handle", GRAPHITE, frame, base)
    t.cut("Handle", prism([(-0.14, 0.03), (-0.14, -0.1), (-0.38, -0.1), (-0.41, -0.06), (-0.41, 0.03)], 0.4))
    trigger = prism([(-0.21, 0.05), (-0.2, -0.02), (-0.24, -0.08), (-0.27, -0.07), (-0.245, -0.02), (-0.25, 0.05)], 0.05)
    panel = prism([(-0.1, 0.06), (0.12, 0.06), (0.19, -0.41), (-0.03, -0.41)], 0.25, bevel=0.015)
    t.add("Grip", RUBBER, panel, trigger)
    slide = box((0.2, 1.2, 0.25), at=(0, -0.37, 0.295), bevel=0.03, div=2)
    front = box((0.05, 0.07, 0.07), at=(0, -0.88, 0.44), bevel=0.01)
    rear = box((0.17, 0.07, 0.07), at=(0, 0.15, 0.44), bevel=0.01)
    t.add("Slide", STEEL, slide, front, rear, slide=(0, 0.2, 0))
    cuts = [box((0.04, 0.1, 0.06), at=(0, 0.15, 0.48)), box((0.08, 0.26, 0.12), at=(-0.1, -0.2, 0.37))]
    for i in range(5):
        for side in (-1, 1):
            cuts.append(box((0.03, 0.022, 0.16), at=(side * 0.1, 0.0 + i * 0.045, 0.3)))
    cuts.append(rod((0, -1.0, 0.3), (0, -0.9, 0.3), 0.045, seg=10))
    t.cut("Slide", cuts)
    t.mark("Muzzle", (0, -0.98, 0.3)).mark("Sight", (0, 0.15, 0.52)).mark("Eject", (-0.12, -0.2, 0.4), forward=(-1, 0, 0.5))


def revolver_frame(t, look, s, depth):
    frame = prism(
        scaled([(-0.42, 0.48), (0.12, 0.48), (0.2, 0.4), (0.22, 0.12), (0.14, -0.02), (-0.04, -0.06), (-0.42, -0.04)], s),
        depth,
        bevel=0.02,
    )
    hammer = prism(scaled([(0.12, 0.44), (0.22, 0.53), (0.29, 0.53), (0.27, 0.48), (0.2, 0.36)], s), 0.06 * s, bevel=0.01)
    trigger = prism(scaled([(-0.15, -0.02), (-0.19, -0.11), (-0.17, -0.16), (-0.14, -0.11), (-0.13, -0.02)], s), 0.05 * s)
    guard_path = [(-0.03, -0.01), (-0.06, -0.12), (-0.14, -0.2), (-0.26, -0.2), (-0.32, -0.12), (-0.33, -0.01)]
    guard = tube([(0, y * s, z * s) for y, z in guard_path], 0.028 * s, seg=8)
    t.add("Body", look, frame, hammer, trigger, guard)
    t.cut(
        "Body",
        box((0.5 * s, 0.33 * s, 0.4 * s), at=(0, -0.165 * s, 0.2 * s)),
        box((0.04 * s, 0.12 * s, 0.04 * s), at=(0, 0.05 * s, 0.48 * s)),
    )


def revolver(t):
    revolver_frame(t, GUNMETAL, 1.0, 0.2)
    outline = revolver_barrel(0.062, 0.31, 0.026, 0.4, 0.045, 0.205, 0.028)
    t.add("Body", GUNMETAL, prism(outline, 0.84, plane="XZ", at=(0, -0.8, 0)))
    t.cut("Body", rod((0, -1.3, 0.31), (0, -1.12, 0.31), 0.03, seg=10))
    t.add(
        "Handle",
        WOOD,
        prism(
            [(-0.02, -0.02), (0.12, 0.0), (0.2, 0.08), (0.24, 0.0), (0.3, -0.3), (0.28, -0.48), (0.16, -0.54), (0.06, -0.5), (0.02, -0.3), (-0.13, -0.21)],
            0.28,
            bevel=0.03,
            segments=2,
        ),
    )
    t.add("Cylinder", STEEL, cylinder(0.16, 0.36, -0.165, 0.2), spin=(0, 1, 0))
    t.mark("Muzzle", (0, -1.22, 0.31)).mark("Sight", (0, 0.06, 0.52))


def hand_cannon(t):
    s = 1.2
    revolver_frame(t, CHROME, s, 0.24)
    outline = [
        (-0.05, 0.11),
        (0.05, 0.11),
        (0.065, 0.13),
        (0.065, 0.45),
        (0.05, 0.47),
        (0.05, 0.54),
        (0.016, 0.54),
        (0.016, 0.515),
        (-0.016, 0.515),
        (-0.016, 0.54),
        (-0.05, 0.54),
        (-0.05, 0.47),
        (-0.065, 0.45),
        (-0.065, 0.13),
    ]
    slab = prism(outline, 1.1, plane="XZ", at=(0, -1.01, 0))
    brake = box((0.19, 0.2, 0.52), at=(0, -1.64, 0.325), bevel=0.02)
    sight = prism([(-1.6, 0.55), (-1.68, 0.55), (-1.68, 0.66), (-1.63, 0.66)], 0.05)
    rear = box((0.12, 0.1, 0.07), at=(0, 0.08, 0.59), bevel=0.01)
    t.add("Body", CHROME, slab, brake, sight, rear)
    ports = [box((0.4, 0.045, 0.1), at=(0, -1.6 - i * 0.07, 0.34)) for i in range(2)]
    t.cut("Body", ports, rod((0, -1.8, 0.34), (0, -1.6, 0.34), 0.04, seg=10), box((0.04, 0.14, 0.05), at=(0, 0.08, 0.63)))
    t.add(
        "Handle",
        RUBBER,
        prism(
            [
                (-0.02, -0.03),
                (0.14, 0.0),
                (0.22, 0.1),
                (0.3, 0.0),
                (0.34, -0.24),
                (0.38, -0.5),
                (0.3, -0.64),
                (0.1, -0.64),
                (-0.02, -0.56),
                (0.02, -0.48),
                (-0.06, -0.4),
                (-0.02, -0.32),
                (-0.1, -0.26),
                (-0.12, -0.22),
            ],
            0.34,
            bevel=0.03,
            segments=2,
        ),
    )
    t.add("Cylinder", STEEL, cylinder(0.2, 0.435, -0.198, 0.24, 0.03), spin=(0, 1, 0))
    t.mark("Muzzle", (0, -1.74, 0.34)).mark("Sight", (0, 0.08, 0.66))


def rifle(t):
    grip = prism([(-0.13, 0.2), (0.1, 0.2), (0.2, -0.42), (0.12, -0.47), (-0.04, -0.45), (-0.06, -0.3)], 0.16, bevel=0.025)
    guard = box((0.24, 1.0, 0.26), at=(0, -1.08, 0.33), bevel=0.05, div=3)
    stock = prism([(0.62, 0.5), (1.24, 0.52), (1.26, -0.02), (1.14, -0.06), (0.96, 0.2), (0.62, 0.26)], 0.17, bevel=0.03)
    t.add("Handle", POLYMER, grip, guard, stock)
    slots = []
    for y in (-0.78, -0.98, -1.18, -1.38):
        for side in (-1, 1):
            slots.append(box((0.06, 0.13, 0.07), at=(side * 0.12, y, 0.33), bevel=0.01))
    t.cut("Handle", slots)
    t.add("Mag", GRAPHITE, prism([(-0.52, 0.06), (-0.26, 0.06), (-0.29, -0.4), (-0.38, -0.66), (-0.62, -0.6), (-0.54, -0.36)], 0.14, bevel=0.02))
    receiver = prism([(-0.6, 0.5), (0.5, 0.5), (0.5, 0.18), (0.1, 0.14), (-0.2, 0.14), (-0.22, -0.04), (-0.58, -0.04), (-0.6, 0.18)], 0.2, bevel=0.025)
    bar = box((0.05, 0.22, 0.04), at=(0, -0.17, -0.015))
    trigger = prism([(-0.12, 0.16), (-0.13, 0.08), (-0.17, 0.04), (-0.19, 0.06), (-0.16, 0.1), (-0.16, 0.16)], 0.05)
    rail = box((0.1, 1.0, 0.07), at=(0, -0.05, 0.52), div=3)
    tube_ = barrel([(0.05, 0.0), (0.05, 1.68), (0.07, 1.7), (0.07, 1.88)], -0.5, 0.34, seg=10)
    block = box((0.14, 0.12, 0.14), at=(0, -1.7, 0.34), bevel=0.015)
    post = prism([(-1.66, 0.38), (-1.74, 0.38), (-1.72, 0.66), (-1.68, 0.66)], 0.06)
    buffer = rod((0, 0.45, 0.38), (0, 0.85, 0.38), 0.075, seg=10)
    peep = box((0.12, 0.1, 0.14), at=(0, 0.36, 0.58), bevel=0.015)
    t.add("Body", GUNMETAL, receiver, bar, trigger, rail, tube_, block, post, buffer, peep)
    rail_cuts = [box((0.2, 0.035, 0.03), at=(0, y, 0.555)) for y in (-0.52, -0.43, -0.34, -0.25, -0.16, -0.07, 0.02, 0.11, 0.2)]
    t.cut("Body", rail_cuts, rod((0, -2.42, 0.34), (0, -2.3, 0.34), 0.03, seg=8), rod((0, 0.3, 0.6), (0, 0.42, 0.6), 0.025, seg=8))
    t.cut("Body", box((0.08, 0.26, 0.12), at=(-0.1, -0.08, 0.36)))
    t.mark("Muzzle", (0, -2.38, 0.34)).mark("Sight", (0, 0.36, 0.6)).mark("Eject", (-0.11, -0.08, 0.38), forward=(-1, 0.3, 0.4))
    t.mark("Support", (0, -1.1, 0.3))


def combat_rifle(t):
    grip = prism([(-0.14, 0.2), (0.1, 0.2), (0.22, -0.44), (0.12, -0.5), (-0.04, -0.47), (-0.07, -0.3)], 0.17, bevel=0.03)
    stock = prism([(0.5, 0.48), (1.4, 0.44), (1.42, -0.14), (1.32, -0.16), (0.9, 0.12), (0.5, 0.2)], 0.18, bevel=0.04)
    guard = box((0.26, 0.95, 0.26), at=(0, -1.1, 0.31), bevel=0.06, segments=2, div=2)
    t.add("Handle", WOOD, grip, stock, guard)
    t.cut("Handle", [box((0.4, 0.05, 0.04), at=(0, -0.8 - i * 0.1, 0.44)) for i in range(6)])
    pad = prism([(1.38, 0.45), (1.49, 0.45), (1.51, -0.15), (1.4, -0.15)], 0.2, bevel=0.02)
    mag = prism([(-0.58, 0.06), (-0.24, 0.06), (-0.26, -0.64), (-0.6, -0.64)], 0.14, bevel=0.025)
    t.add("Mag", RUBBER, mag, pad)
    receiver = prism([(-0.65, 0.52), (0.55, 0.52), (0.55, 0.2), (0.1, 0.14), (-0.2, 0.14), (-0.22, 0.0), (-0.62, 0.0), (-0.65, 0.2)], 0.2, bevel=0.025)
    bar = box((0.05, 0.22, 0.04), at=(0, -0.17, 0.01))
    trigger = prism([(-0.12, 0.16), (-0.13, 0.1), (-0.17, 0.06), (-0.19, 0.08), (-0.16, 0.12), (-0.16, 0.16)], 0.05)
    profile = [(0.055, 0.0), (0.055, 1.98), (0.075, 2.0), (0.088, 2.02), (0.088, 2.08), (0.072, 2.1), (0.088, 2.12), (0.088, 2.18), (0.072, 2.2), (0.088, 2.22), (0.088, 2.28), (0.075, 2.3)]
    tube_ = barrel(profile, -0.55, 0.34, seg=10)
    handle = tube([(0, 0.05, 0.48), (0, 0.02, 0.64), (0, -0.16, 0.72), (0, -0.38, 0.64), (0, -0.42, 0.48)], 0.04, seg=8)
    rear = box((0.12, 0.1, 0.12), at=(0, 0.42, 0.55), bevel=0.02)
    block = box((0.15, 0.12, 0.15), at=(0, -1.79, 0.34), bevel=0.015)
    post = prism([(-1.75, 0.39), (-1.83, 0.39), (-1.81, 0.62), (-1.77, 0.62)], 0.06)
    t.add("Body", DARKMETAL, receiver, bar, trigger, tube_, handle, rear, block, post)
    t.cut("Body", rod((0, -2.9, 0.34), (0, -2.75, 0.34), 0.032, seg=8), box((0.05, 0.14, 0.05), at=(0, 0.42, 0.61)))
    t.cut("Body", box((0.08, 0.3, 0.12), at=(-0.1, -0.15, 0.38)))
    t.mark("Muzzle", (0, -2.85, 0.34)).mark("Sight", (0, 0.42, 0.66)).mark("Eject", (-0.11, -0.15, 0.4), forward=(-1, 0.2, 0.4))
    t.mark("Support", (0, -1.1, 0.26))


def shotgun(t):
    grip = prism([(-0.1, 0.2), (0.14, 0.2), (0.22, -0.4), (0.0, -0.42), (-0.05, -0.3)], 0.17, bevel=0.03)
    stock = prism([(0.05, 0.5), (0.5, 0.46), (1.28, 0.46), (1.3, -0.12), (1.18, -0.14), (0.6, 0.2), (0.05, 0.2)], 0.18, bevel=0.04)
    t.add("Handle", DARKWOOD, grip, stock)
    trigger = prism([(-0.18, 0.18), (-0.19, 0.1), (-0.23, 0.05), (-0.25, 0.07), (-0.22, 0.12), (-0.22, 0.18)], 0.04)
    t.add("Pad", RUBBER, prism([(1.24, 0.47), (1.37, 0.47), (1.39, -0.13), (1.26, -0.13)], 0.2, bevel=0.02), trigger)
    receiver = box((0.22, 0.9, 0.42), at=(0, -0.33, 0.35), bevel=0.04)
    tube_ = barrel([(0.075, 0.0), (0.075, 1.68), (0.085, 1.69), (0.085, 1.75)], -0.7, 0.43)
    magtube = barrel([(0.06, 0.0), (0.06, 1.52), (0.07, 1.53), (0.07, 1.6), (0.055, 1.62)], -0.7, 0.26)
    band = box((0.17, 0.08, 0.36), at=(0, -2.12, 0.35), bevel=0.015)
    bead = prism([(-2.39, 0.49), (-2.44, 0.49), (-2.44, 0.55), (-2.41, 0.55)], 0.03)
    guard = prism([(-0.36, 0.2), (-0.36, 0.05), (-0.3, -0.02), (-0.08, -0.02), (-0.06, 0.2)], 0.06)
    t.add("Body", GUNMETAL, receiver, tube_, magtube, band, bead, guard)
    t.cut(
        "Body",
        prism([(-0.3, 0.12), (-0.3, 0.06), (-0.26, 0.03), (-0.12, 0.03), (-0.12, 0.12)], 0.3),
        box((0.08, 0.3, 0.14), at=(-0.11, -0.35, 0.4)),
        rod((0, -2.5, 0.43), (0, -2.38, 0.43), 0.045, seg=10),
    )
    ridges = [(0.1, 0.0)]
    for i in range(5):
        y = 0.04 + i * 0.11
        ridges += [(0.1, y), (0.118, y + 0.02), (0.118, y + 0.07), (0.1, y + 0.09)]
    ridges += [(0.1, 0.6)]
    t.add("Pump", DARKWOOD, lathe(ridges, at=(0, -0.95, 0.26), axis=(0, -1, 0), seg=10), slide=(0, 0.3, 0))
    t.mark("Muzzle", (0, -2.45, 0.43)).mark("Sight", (0, 0.08, 0.6)).mark("Eject", (-0.12, -0.35, 0.4), forward=(-1, 0, 0.5))
    t.mark("Support", (0, -1.25, 0.24))


def sniper(t):
    forend = box((0.24, 1.2, 0.18), at=(0, -0.95, 0.25), bevel=0.05, div=2)
    grip = prism([(-0.12, 0.22), (0.12, 0.22), (0.2, -0.42), (-0.02, -0.44), (-0.06, -0.3)], 0.17, bevel=0.03)
    stock = prism(
        [(-0.4, 0.37), (0.32, 0.37), (0.36, 0.32), (0.62, 0.32), (0.78, 0.46), (1.5, 0.46), (1.52, -0.18), (1.4, -0.2), (1.32, -0.02), (0.9, 0.1), (0.5, 0.18), (-0.4, 0.18)],
        0.2,
        bevel=0.035,
    )
    cheek = box((0.14, 0.5, 0.16), at=(0, 1.08, 0.48), bevel=0.03)
    t.add("Handle", OLIVE, forend, grip, stock, cheek)
    t.add("Pad", RUBBER, prism([(1.46, 0.47), (1.58, 0.47), (1.6, -0.19), (1.48, -0.21)], 0.24, bevel=0.02))
    receiver = rod((0, -0.45, 0.45), (0, 0.3, 0.45), 0.1, seg=12)
    tube_ = barrel([(0.07, 0.0), (0.055, 2.35)], -0.4, 0.45)
    brake = box((0.18, 0.22, 0.18), at=(0, -2.82, 0.45), bevel=0.02)
    scope = lathe(
        [(0.08, 0.0), (0.1, 0.03), (0.1, 0.2), (0.065, 0.3), (0.065, 0.8), (0.11, 0.95), (0.11, 1.18), (0.1, 1.2)],
        at=(0, 0.28, 0.72),
        axis=(0, -1, 0),
        seg=14,
    )
    rings = [box((0.17, 0.08, 0.32), at=(0, y, 0.66), bevel=0.015) for y in (-0.38, -0.08)]
    turret = box((0.16, 0.14, 0.17), at=(0, -0.23, 0.72), bevel=0.02)
    cap = rod((0, -0.23, 0.78), (0, -0.23, 0.86), 0.045, seg=10)
    knob = rod((-0.06, -0.23, 0.72), (-0.13, -0.23, 0.72), 0.045, seg=10)
    t.add("Body", DARKMETAL, receiver, tube_, brake, scope, rings, turret, cap, knob)
    t.cut(
        "Body",
        box((0.3, 0.05, 0.06), at=(0, -2.78, 0.45)),
        box((0.3, 0.05, 0.06), at=(0, -2.86, 0.45)),
        rod((0, -2.96, 0.45), (0, -2.85, 0.45), 0.03, seg=8),
        rod((0, -0.96, 0.72), (0, -0.88, 0.72), 0.085, seg=14),
        box((0.08, 0.2, 0.1), at=(-0.09, -0.1, 0.48)),
    )
    t.add("Lens", LENS, rod((0, -0.89, 0.72), (0, -0.905, 0.72), 0.09, seg=14))
    body = rod((0, 0.18, 0.45), (0, 0.56, 0.45), 0.055, seg=10)
    collar = box((0.13, 0.08, 0.13), at=(0, 0.46, 0.45), bevel=0.01)
    direction = (-0.2, 0.03, -0.09)
    lever = lathe([(0.028, 0.0), (0.028, 0.17), (0.05, 0.185), (0.058, 0.21), (0.05, 0.235), (0.0, 0.25)], at=(-0.04, 0.46, 0.45), axis=direction, seg=8)
    t.add("Bolt", STEEL, body, collar, lever, slide=(0, 0.3, 0))
    t.mark("Muzzle", (0, -2.93, 0.45)).mark("Sight", (0, 0.42, 0.72)).mark("Eject", (-0.1, -0.1, 0.5), forward=(-1, 0, 0.6))
    t.mark("Support", (0, -1.0, 0.2))


def minigun(t):
    rear = prism([(-0.12, 0.2), (0.12, 0.2), (0.2, -0.42), (-0.02, -0.44), (-0.06, -0.3)], 0.17, bevel=0.03)
    front = prism([(-0.78, 0.25), (-0.58, 0.25), (-0.56, -0.35), (-0.76, -0.37)], 0.16, bevel=0.03)
    t.add("Handle", RUBBER, rear, front)
    housing = lathe(
        [(0.18, 0.0), (0.28, 0.05), (0.3, 0.12), (0.3, 0.9), (0.24, 0.96), (0.24, 1.35), (0.2, 1.45)],
        at=(0, 0.55, 0.42),
        axis=(0, -1, 0),
        seg=12,
    )
    carry = tube([(0, 0.35, 0.66), (0, 0.3, 0.88), (0, 0.05, 0.95), (0, -0.25, 0.88), (0, -0.3, 0.66)], 0.045, seg=8)
    motor = box((0.2, 0.5, 0.3), at=(0.27, 0.2, 0.42), bevel=0.04)
    t.add("Body", GUNMETAL, housing, carry, motor)
    t.add("Box", OLIVE, box((0.34, 0.55, 0.42), at=(0.4, 0.0, 0.15), bevel=0.04))
    barrels = [rod((0, -0.85, 0.42), (0, -2.85, 0.42), 0.05, seg=12)]
    for i in range(6):
        angle = 2 * math.pi * i / 6
        x, z = 0.12 * math.cos(angle), 0.42 + 0.12 * math.sin(angle)
        barrels.append(rod((x, -0.85, z), (x, -2.95, z), 0.04, seg=6))
    barrels.append(rod((0, -1.7, 0.42), (0, -1.78, 0.42), 0.19, seg=12))
    barrels.append(rod((0, -2.72, 0.42), (0, -2.8, 0.42), 0.19, seg=12))
    t.add("Barrels", STEEL, barrels, spin=(0, 1, 0))
    t.mark("Muzzle", (0, -2.95, 0.42)).mark("Sight", (0, 0.05, 1.02)).mark("Eject", (-0.3, 0.1, 0.3), forward=(-1, 0, -0.6))
    t.mark("Support", (0, -0.67, -0.05))


MODELS = {
    "Pistol": pistol,
    "Revolver": revolver,
    "HandCannon": hand_cannon,
    "Rifle": rifle,
    "CombatRifle": combat_rifle,
    "Shotgun": shotgun,
    "Sniper": sniper,
    "Minigun": minigun,
}
