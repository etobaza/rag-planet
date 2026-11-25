import math

from kit import (
    BLUE,
    BRASS,
    COPPER,
    DARKMETAL,
    FABRIC,
    GRAPHITE,
    GREEN,
    LIGHTGREY,
    PURPLE,
    RED,
    RUBBER,
    STEEL,
    WHITE,
    YELLOW,
    bezier,
    blade,
    box,
    glass,
    lathe,
    look,
    neon,
    place,
    prism,
    rod,
    sphere,
    torus,
    tube,
)
from parts import barrel, grip, trigger

CORE = neon((80, 190, 255))
VOID = look("SmoothPlastic", (18, 14, 26))
VOID_SHELL = glass((150, 90, 230), 0.55)
VIOLET = neon((178, 92, 255))
GROW = neon((110, 255, 90))
GROW_DISH = glass((110, 230, 90), 0.25)
TEAL = neon((40, 230, 220))
PINK = neon((255, 90, 190))
ROPE = look("Fabric", (196, 160, 104))
LASSO = look("Fabric", (150, 104, 62))
BALLOON = look("SmoothPlastic", (214, 40, 52))


def shell(front, back, bottom=0.08, top=0.46, depth=0.3, bevel=0.05):
    return prism(
        [(back, bottom + 0.04), (back, top - 0.06), (back - 0.12, top), (front + 0.08, top), (front, top - 0.08), (front, bottom), (-0.12, bottom - 0.04)],
        depth,
        bevel=bevel,
        segments=2,
    )


def gravity_gun(t):
    t.add("Body", LIGHTGREY, shell(-0.62, 0.55))
    t.add("Accent", BLUE, box((0.36, 0.42, 0.44), at=(0, 0.42, 0.28), bevel=0.05), barrel([(0.24, 0.0), (0.26, 0.04), (0.26, 0.12), (0.22, 0.16)], z=0.27, start=1.04))
    t.add("Core", CORE, barrel([(0.17, 0.0), (0.17, 0.42)], z=0.27, start=0.62))
    rings = [barrel([(0.17, 0.0), (0.21, 0.03), (0.21, 0.07), (0.17, 0.1)], z=0.27, start=y) for y in (0.56, 0.98)]
    claws = []
    for angle in (90, 210, 330):
        c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        points = bezier((0.12 * c, -1.08, 0.27 + 0.12 * s), (0.36 * c, -1.2, 0.27 + 0.36 * s), (0.38 * c, -1.55, 0.27 + 0.38 * s), (0.16 * c, -1.78, 0.27 + 0.16 * s), 7)
        claws.append(tube(points, 0.045, seg=6, radii=[0.06, 0.055, 0.05, 0.048, 0.045, 0.04, 0.034, 0.026]))
    spike = barrel([(0.07, 0.0), (0.06, 0.3), (0.0, 0.5)], z=0.27, start=1.12, seg=8)
    t.add("Claws", GRAPHITE, rings, claws, spike)
    t.add("Handle", RUBBER, grip(top=0.1, bottom=-0.42), trigger(-0.2, 0.08), tube([(0, 0.3, 0.44), (0, 0.24, 0.62), (0, -0.3, 0.62), (0, -0.36, 0.44)], 0.045, seg=8))
    t.mark("Muzzle", (0, -1.66, 0.27)).mark("Sight", (0, -0.03, 0.72)).mark("Support", (0, -0.75, 0.05))


def push_gun(t):
    body = shell(-0.55, 0.5)
    collar = barrel([(0.18, 0.0), (0.2, 0.03), (0.2, 0.22), (0.17, 0.26)], z=0.27, start=0.5)
    rim = torus(0.52, 0.045, at=(0, -1.62, 0.27), axis=(0, 1, 0), seg=20, ring=8)
    t.add("Body", YELLOW, body, collar, rim)
    horn = lathe([(0.12, 0.0), (0.16, 0.2), (0.27, 0.55), (0.5, 0.85), (0.53, 0.88), (0.47, 0.88), (0.24, 0.6), (0.1, 0.3), (0.0, 0.3)], at=(0, -0.74, 0.27), axis=(0, -1, 0), seg=20)
    t.add("Horn", GRAPHITE, horn)
    t.add("Handle", RUBBER, grip(top=0.1, bottom=-0.42), trigger(-0.2, 0.08), tube([(0, 0.32, 0.44), (0, 0.26, 0.6), (0, -0.28, 0.6), (0, -0.34, 0.44)], 0.045, seg=8))
    t.mark("Muzzle", (0, -1.64, 0.27)).mark("Sight", (0, 0.0, 0.7)).mark("Support", (0, -0.6, 0.05))


def black_hole(t):
    body = shell(-0.5, 0.8, top=0.5, depth=0.34)
    front = barrel([(0.16, 0.0), (0.2, 0.05), (0.2, 0.32), (0.24, 0.36), (0.24, 0.48), (0.2, 0.52)], z=0.29, start=1.52)
    cage = [tube([(x, -0.62, 0.29 + z), (x * 1.4, -1.02, 0.29 + z * 1.4), (x, -1.42, 0.29 + z)], 0.035, seg=6) for x, z in ((0.22, 0.22), (-0.22, 0.22), (0.22, -0.22), (-0.22, -0.22))]
    t.add("Body", GRAPHITE, body, front, cage)
    t.add("Void", VOID, sphere(0.22, at=(0, -1.02, 0.29), seg=14, rings=10))
    t.add("Shell", VOID_SHELL, sphere(0.3, at=(0, -1.02, 0.29), seg=16, rings=10))
    rings = [torus(radius, 0.022, at=(0, -1.02, 0.29), axis=axis, seg=20, ring=6) for radius, axis in ((0.35, (0.3, 0.2, 1.0)), (0.43, (-0.4, 0.1, 1.0)))]
    stripes = [box((0.46, 0.5, 0.045), at=(0, 0.15, z), bevel=0.012) for z in (0.24, 0.36)]
    t.add("Glow", VIOLET, rings, stripes)
    t.add("Handle", RUBBER, grip(top=0.1, bottom=-0.42), trigger(-0.2, 0.08), grip(top=0.12, bottom=-0.32, front=-0.44, back=-0.26, rake=0.05))
    t.mark("Muzzle", (0, -2.04, 0.29)).mark("Sight", (0, 0.2, 0.6)).mark("Support", (0, -0.35, -0.08))


def balloon(t):
    t.add("Handle", LIGHTGREY, lathe([(0.0, -0.4), (0.12, -0.39), (0.14, -0.34), (0.14, 0.24), (0.1, 0.32), (0.05, 0.36), (0.0, 0.37)], seg=14))
    valve = lathe([(0.0, 0.33), (0.045, 0.33), (0.05, 0.44), (0.07, 0.46), (0.07, 0.52), (0.04, 0.54), (0.035, 0.62), (0.0, 0.63)], seg=10)
    knob = rod((0.0, 0.0, 0.49), (0.12, 0.0, 0.49), 0.03, seg=8)
    t.add("Valve", BRASS, valve, knob)
    neck = lathe([(0.03, 0.58), (0.045, 0.6), (0.05, 0.68), (0.08, 0.74), (0.16, 0.82)], seg=12)
    body = sphere(0.34, at=(0, 0, 1.08), seg=16, rings=12, scale=(1.0, 1.0, 1.15))
    t.add("Balloon", BALLOON, neck, body)
    ribbon = tube(bezier((0.0, 0.03, 0.64), (0.12, 0.05, 0.5), (0.2, 0.1, 0.2), (0.22, 0.12, -0.05), 6), 0.016, seg=4)
    t.add("Ribbon", FABRIC, ribbon)
    t.mark("Muzzle", (0, 0, 0.62), forward=(0, 0, 1), up=(0, -1, 0))


def coil(major, minor, center, count, spread, seg=20):
    loops = []
    for i in range(count):
        offset = (i - (count - 1) / 2) * spread
        loops.append(torus(major * (1 - 0.04 * abs(i - (count - 1) / 2)), minor, at=(center[0] + offset, center[1], center[2]), axis=(1, 0, 0), seg=seg, ring=7))
    return loops


def rope(t):
    t.hold(thumb=(0, -1, 0), fingers=(0, 0, -1))
    t.add("Handle", ROPE, coil(0.34, 0.06, (0, 0, -0.34), 3, 0.115))
    wraps = [torus(0.13, 0.035, at=(0, y, -0.34), axis=(0, 0, 1), seg=10, ring=6, scale=(1.32, 0.5, 1.0)) for y in (0.34, -0.34)]
    t.add("Wrap", RED, wraps)
    tail = tube([(0.0, 0.0, -0.62), (0.0, 0.02, -0.8), (0.02, 0.05, -0.95)], 0.042, seg=7)
    t.add("Handle", ROPE, tail)
    hook = tube([(0.011, 0.036, -0.87), (0.02, 0.05, -0.95), (0.02, 0.05, -1.1), (0.02, -0.01, -1.2), (0.02, -0.11, -1.18), (0.02, -0.15, -1.1)], 0.035, seg=8)
    t.add("Hook", STEEL, hook)
    t.mark("Tip", (0.02, -0.15, -1.1), forward=(0, 0, -1), up=(0, -1, 0))


def growth_ray(t):
    body = shell(-0.42, 0.34, top=0.44, depth=0.28)
    t.add("Body", LIGHTGREY, body)
    panels = [box((0.33, 0.2, 0.3), at=(0, 0.22, 0.26), bevel=0.04), barrel([(0.12, 0.0), (0.15, 0.04), (0.15, 0.14), (0.11, 0.18)], z=0.27, start=0.44)]
    tank_caps = [lathe([(0.0, -0.17), (0.07, -0.16), (0.08, -0.12), (0.0, -0.11)], at=(0, -0.08, 0.6), axis=(0, 1, 0), seg=10), lathe([(0.0, 0.11), (0.08, 0.12), (0.07, 0.16), (0.0, 0.17)], at=(0, -0.08, 0.6), axis=(0, 1, 0), seg=10)]
    posts = [rod((0, y, 0.42), (0, y, 0.56), 0.03, seg=8) for y in (-0.22, 0.06)]
    t.add("Accent", GREEN, panels, tank_caps, posts)
    dish = lathe([(0.06, 0.0), (0.12, 0.05), (0.38, 0.28), (0.4, 0.31), (0.35, 0.31), (0.1, 0.12), (0.0, 0.12)], at=(0, -0.6, 0.27), axis=(0, -1, 0), seg=18)
    t.add("Dish", GROW_DISH, dish)
    t.add("Glow", GROW, lathe([(0.0, -0.11), (0.06, -0.1), (0.065, 0.1), (0.0, 0.11)], at=(0, -0.08, 0.6), axis=(0, 1, 0), seg=10), barrel([(0.05, 0.0), (0.04, 0.32), (0.07, 0.34), (0.07, 0.4), (0.0, 0.46)], z=0.27, start=0.6, seg=8))
    t.add("Handle", RUBBER, grip(top=0.1, bottom=-0.4), trigger(-0.2, 0.08))
    t.mark("Muzzle", (0, -1.06, 0.27)).mark("Sight", (0, 0.1, 0.52))


def shrink_ray(t):
    capsule = lathe([(0.0, -0.5), (0.1, -0.49), (0.17, -0.43), (0.2, -0.3), (0.2, 0.1), (0.16, 0.2), (0.0, 0.24)], at=(0, 0, 0.3), axis=(0, 1, 0), seg=16)
    t.add("Body", WHITE, capsule)
    rings = [barrel([(0.08 + 0.04 * (3 - i), 0.0), (0.1 + 0.05 * (3 - i), 0.02), (0.1 + 0.05 * (3 - i), 0.06), (0.08 + 0.04 * (3 - i), 0.08)], z=0.3, start=0.56 + 0.16 * i) for i in range(4)]
    spine = barrel([(0.06, 0.0), (0.06, 0.7)], z=0.3, start=0.45, seg=10)
    fin = prism([(0.1, 0.5), (0.3, 0.5), (0.22, 0.64), (0.12, 0.64)], 0.06, bevel=0.01)
    t.add("Accent", PURPLE, rings, spine, fin)
    t.add("Glow", VIOLET, barrel([(0.05, 0.0), (0.03, 0.22), (0.0, 0.3)], z=0.3, start=1.12, seg=8), lathe([(0.0, -0.3), (0.08, -0.28), (0.09, -0.1), (0.0, -0.08)], at=(0, 0, 0.5), seg=10))
    t.add("Handle", RUBBER, grip(top=0.14, bottom=-0.4), trigger(-0.22, 0.12))
    t.mark("Muzzle", (0, -1.42, 0.3)).mark("Sight", (0, 0.05, 0.54))


def magnet(t):
    body = shell(-0.7, 0.6, top=0.48, depth=0.32)
    t.add("Body", LIGHTGREY, body)
    coils = [barrel([(0.15, 0.0), (0.23, 0.02), (0.23, 0.07), (0.15, 0.09)], z=0.28, start=-0.66 - 0.1 * i) for i in range(4)]
    t.add("Coil", COPPER, coils)
    t.add("Body", LIGHTGREY, rod((0, 0.5, 0.28), (0, 1.1, 0.28), 0.17, seg=14))
    shoe = tube([(0.27, -1.62, 0.28), (0.27, -1.1, 0.28), (0.22, -0.92, 0.28), (0.0, -0.84, 0.28), (-0.22, -0.92, 0.28), (-0.27, -1.1, 0.28), (-0.27, -1.62, 0.28)], 0.13, seg=10)
    shoe = place(shoe, scale=(1.0, 1.0, 1.15))
    shoe = place(shoe, at=(0, 0, -0.28 * 0.15))
    t.add("Magnet", RED, shoe, barrel([(0.14, 0.0), (0.16, 0.04), (0.16, 0.14)], z=0.28, start=0.7))
    tips = [box((0.27, 0.22, 0.31), at=(x, -1.66, 0.28), bevel=0.03) for x in (0.27, -0.27)]
    t.add("Tips", STEEL, tips)
    t.add("Handle", RUBBER, grip(top=0.1, bottom=-0.42), trigger(-0.2, 0.08), grip(top=0.12, bottom=-0.32, front=-0.62, back=-0.44, rake=0.05))
    t.mark("Muzzle", (0, -1.75, 0.28)).mark("Sight", (0, 0.1, 0.58)).mark("Support", (0, -0.55, -0.08))


def portal_gun(t):
    body = lathe([(0.0, -0.3), (0.12, -0.29), (0.2, -0.22), (0.23, -0.08), (0.23, 0.18), (0.2, 0.3), (0.12, 0.36), (0.0, 0.37)], at=(0, 0.02, 0.3), axis=(0, 1, 0), seg=16)
    nose = barrel([(0.17, 0.0), (0.19, 0.04), (0.19, 0.2), (0.14, 0.26)], z=0.3, start=0.62)
    t.add("Body", WHITE, body, nose)
    t.add("Teal", TEAL, barrel([(0.16, 0.0), (0.16, 0.18)], z=0.3, start=0.3))
    t.add("Pink", PINK, barrel([(0.16, 0.0), (0.16, 0.18)], z=0.3, start=0.48))
    prongs = []
    for angle in (90, 210, 330):
        c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        points = bezier((0.12 * c, -0.84, 0.3 + 0.12 * s), (0.22 * c, -0.9, 0.3 + 0.22 * s), (0.24 * c, -1.08, 0.3 + 0.24 * s), (0.12 * c, -1.22, 0.3 + 0.12 * s), 6)
        prongs.append(tube(points, 0.035, seg=6, radii=[0.045, 0.042, 0.04, 0.036, 0.032, 0.028, 0.022]))
    t.add("Prongs", DARKMETAL, prongs, barrel([(0.16, 0.0), (0.2, 0.03), (0.2, 0.08), (0.16, 0.1)], z=0.3, start=0.82))
    t.add("Handle", RUBBER, grip(top=0.12, bottom=-0.4), trigger(-0.22, 0.1))
    t.mark("Muzzle", (0, -1.16, 0.3)).mark("Sight", (0, 0.0, 0.58))


def lasso(t):
    t.hold(thumb=(0, -1, 0), fingers=(0, 0, -1))
    t.add("Handle", LASSO, coil(0.28, 0.05, (0, 0, -0.28), 3, 0.08, seg=18))
    loop = torus(0.4, 0.045, at=(0.06, -0.12, -1.3), axis=(1.0, 0.25, 0.0), seg=24, ring=6, scale=(1.0, 1.1, 1.0))
    line = tube([(0.04, -0.06, -0.5), (0.05, -0.07, -0.7), (0.06, -0.08, -0.9)], 0.045, seg=6)
    t.add("Handle", LASSO, loop, line)
    t.add("Knot", BRASS, torus(0.075, 0.03, at=(0.06, -0.08, -0.92), axis=(0, 0, 1), seg=10, ring=6))
    t.mark("Tip", (0.06, -0.12, -1.74), forward=(0, 0, -1), up=(0, -1, 0))


def handcuffs(t):
    cuff = lathe([(0.2, -0.05), (0.26, -0.05), (0.27, -0.03), (0.27, 0.03), (0.26, 0.05), (0.2, 0.05)], axis=(1, 0, 0), seg=18)
    hinge = box((0.12, 0.12, 0.14), at=(0, -0.28, 0.0), bevel=0.025)
    lock = box((0.14, 0.18, 0.12), at=(0, 0.0, 0.26), bevel=0.03)
    first = [cuff, hinge, lock]
    second = [place(prim.copy(), at=(0, -1.1, 0.0), scale=(1, -1, 1)) for prim in (cuff, hinge, lock)]
    t.add("Handle", STEEL, first)
    t.add("Handle", STEEL, second)
    links = []
    for i in range(3):
        axis = (0, 0, 1) if i % 2 == 0 else (1, 0, 0)
        links.append(torus(0.075, 0.022, at=(0, -0.42 - 0.13 * i, 0.0), axis=axis, seg=10, ring=6, scale=(1.0, 1.35, 1.0)))
    t.add("Chain", DARKMETAL, links)
    t.mark("Tip", (0, -1.1, 0.0))


def swap_ray(t):
    body = shell(-0.36, 0.36, top=0.44, depth=0.28)
    nose = barrel([(0.13, 0.0), (0.15, 0.03), (0.15, 0.2), (0.1, 0.24), (0.06, 0.24), (0.06, 0.44)], z=0.27, start=0.36)
    t.add("Body", GRAPHITE, body, nose, box((0.3, 0.22, 0.12), at=(0, 0.1, 0.48), bevel=0.03))
    t.add("Accent", YELLOW, box((0.33, 0.12, 0.3), at=(0, 0.22, 0.27), bevel=0.03), box((0.33, 0.1, 0.3), at=(0, -0.2, 0.27), bevel=0.03))
    ring = torus(0.22, 0.04, at=(0, -0.72, 0.27), axis=(0, 1, 0), seg=18, ring=8)
    spokes = [rod((0, -0.72, 0.27), (0.22 * math.cos(a), -0.72, 0.27 + 0.22 * math.sin(a)), 0.025, seg=6) for a in (0.0, math.pi)]
    t.add("Ring", YELLOW, ring, spokes, spin=(0, 1, 0))
    orbs = [sphere(0.09, at=(0.22 * math.cos(a), -0.72, 0.27 + 0.22 * math.sin(a)), seg=10, rings=6) for a in (math.pi / 2, -math.pi / 2)]
    t.add("Orbs", neon((120, 240, 255)), orbs, spin=(0, 1, 0))
    t.add("Handle", RUBBER, grip(top=0.1, bottom=-0.4), trigger(-0.2, 0.08))
    t.mark("Muzzle", (0, -0.84, 0.27)).mark("Sight", (0, 0.1, 0.6))


def bubble_wrap(t):
    roll = lathe([(0.0, -0.3), (0.24, -0.3), (0.26, -0.27), (0.26, 0.27), (0.24, 0.3), (0.0, 0.3)], seg=18)
    bumps = []
    for row, z in enumerate((-0.16, 0.0, 0.16)):
        for i in range(8):
            angle = 2 * math.pi * (i + 0.5 * (row % 2)) / 8
            bumps.append(sphere(0.055, at=(0.26 * math.cos(angle), 0.26 * math.sin(angle), z), seg=8, rings=5))
    flap = box((0.05, 0.42, 0.5), at=(0.3, 0.28, -0.02), rot=(0, 0, 50), bevel=0.015)
    t.add("Handle", glass((214, 236, 246), 0.3), roll, bumps, flap)
    t.add("Core", look("Cardboard", (176, 140, 96)), lathe([(0.0, -0.34), (0.09, -0.34), (0.09, 0.34), (0.0, 0.34)], seg=12))
    t.cut("Core", rod((0, 0, -0.5), (0, 0, 0.5), 0.06, seg=12))


def megaphone(t):
    horn = lathe([(0.1, 0.0), (0.14, 0.15), (0.3, 0.68), (0.33, 0.72), (0.29, 0.72), (0.12, 0.2), (0.0, 0.2)], at=(0, -0.1, 0.3), axis=(0, -1, 0), seg=18)
    back = lathe([(0.0, -0.05), (0.1, -0.05), (0.13, 0.0), (0.13, 0.36), (0.1, 0.4), (0.0, 0.41)], at=(0, -0.2, 0.3), axis=(0, 1, 0), seg=14)
    t.add("Body", WHITE, horn, back)
    t.add("Band", RED, torus(0.31, 0.055, at=(0, -0.82, 0.3), axis=(0, 1, 0), seg=20, ring=8), barrel([(0.12, 0.0), (0.17, 0.02), (0.17, 0.08), (0.12, 0.1)], z=0.3, start=-0.1))
    t.add("Handle", RUBBER, grip(top=0.2, bottom=-0.36), trigger(-0.2, 0.14), lathe([(0.0, 0.0), (0.11, 0.0), (0.11, 0.06), (0.0, 0.07)], at=(0, 0.2, 0.3), axis=(0, 1, 0), seg=14))
    t.mark("Muzzle", (0, -0.84, 0.3))


def cape(t):
    t.hold(thumb=(1, 0, 0), fingers=(0, 0, -1))
    outline = [(-0.16, -0.04), (0.16, -0.04), (0.3, -0.4), (0.44, -1.0), (0.4, -1.12), (0.2, -1.06), (0.0, -1.14), (-0.2, -1.06), (-0.4, -1.12), (-0.44, -1.0), (-0.3, -0.4)]
    t.add("Cloth", look("Fabric", (196, 36, 44)), blade(outline, 0.09, 0.03, plane="XZ", at=(0, 0.06, 0)))
    folds = [blade([(x - 0.05, -0.2), (x + 0.05, -0.2), (x * 1.5 + 0.07, -1.0), (x * 1.5 - 0.07, -1.0)], 0.06, 0.02, plane="XZ", at=(0, 0.14, 0)) for x in (-0.14, 0.14)]
    t.add("Cloth", look("Fabric", (196, 36, 44)), folds)
    t.add("Handle", BRASS, rod((-0.22, 0.04, 0.0), (0.22, 0.04, 0.0), 0.06, seg=10), lathe([(0.0, 0.0), (0.1, 0.0), (0.1, 0.07), (0.0, 0.08)], at=(0, 0.01, -0.02), axis=(0, -1, 0), seg=6))


def sign(t):
    board = box((0.9, 0.05, 0.62), at=(0, 0, 0.42), bevel=0.012, div=1)
    t.add("Handle", look("Cardboard", (214, 178, 120)), board)
    boot = [(-0.22, 0.24), (-0.22, 0.6), (-0.06, 0.6), (-0.06, 0.38), (0.2, 0.34), (0.26, 0.26), (0.2, 0.24)]
    t.add("Ink", RUBBER, prism(boot, 0.09, plane="XZ", at=(0, 0, 0)))
    tape = [box((0.18, 0.1, 0.07), at=(x, 0, 0.7), rot=(0, 30 if x > 0 else -30, 0), bevel=0.01) for x in (-0.38, 0.38)]
    t.add("Tape", glass((236, 230, 200), 0.25), tape)


def banana(t):
    peel = look("SmoothPlastic", (244, 206, 60))
    petals = []
    for i in range(4):
        angle = 90 * i + 20
        leaf = blade([(0.02, -0.06), (0.02, 0.06), (0.32, 0.09), (0.56, 0.03), (0.6, -0.01), (0.32, -0.08)], 0.06, 0.025, plane="XY")
        petals.append(place(leaf, rot=(0, -12, angle)))
    body = lathe([(0.0, -0.06), (0.1, -0.05), (0.11, 0.04), (0.07, 0.14), (0.0, 0.16)], seg=10)
    t.add("Handle", peel, petals, body)
    t.add("Stem", look("SmoothPlastic", (104, 78, 44)), lathe([(0.04, 0.12), (0.045, 0.2), (0.04, 0.3), (0.06, 0.32), (0.0, 0.34)], seg=8))


MODELS = {
    "SwapRay": swap_ray,
    "BubbleWrap": bubble_wrap,
    "Megaphone": megaphone,
    "Cape": cape,
    "Sign": sign,
    "Banana": banana,
    "GravityGun": gravity_gun,
    "PushGun": push_gun,
    "BlackHole": black_hole,
    "Balloon": balloon,
    "Rope": rope,
    "GrowthRay": growth_ray,
    "ShrinkRay": shrink_ray,
    "Magnet": magnet,
    "PortalGun": portal_gun,
    "Lasso": lasso,
    "Handcuffs": handcuffs,
}
