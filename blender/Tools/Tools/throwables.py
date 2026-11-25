import math

from kit import (
    DARKMETAL,
    FABRIC,
    GUNMETAL,
    OLIVE,
    RED,
    RUBBER,
    STEEL,
    WOOD,
    blade,
    box,
    glass,
    lathe,
    look,
    neon,
    place,
    prism,
    rock,
    rod,
    torus,
    tube,
    wrap,
)

CLAY = look("Concrete", (178, 84, 58))
STONE = look("Slate", (128, 124, 116))
AMBER = glass((168, 112, 52), 0.3)
FUEL = look("SmoothPlastic", (226, 132, 40))
FLAME = neon((255, 150, 40))
BOTTLE = glass((70, 150, 96), 0.25)
FLASK = glass((214, 236, 240), 0.45)
GAS = neon((120, 255, 110))
CORK = look("Wood", (196, 150, 100))


def brick(t):
    body = box((0.5, 1.0, 0.32), bevel=0.025, div=2)
    t.add("Handle", CLAY, body)
    t.cut("Handle", [rod((0, y, -0.3), (0, y, 0.3), 0.075, seg=10) for y in (-0.3, 0.0, 0.3)])


def throwing_rock(t):
    t.add("Handle", STONE, rock(0.38, subdivisions=3, jitter=0.09, seed=7, scale=(1.0, 0.88, 0.72)))


def knife(t):
    outline = [(-0.07, 0.16), (0.07, 0.16), (0.09, 0.42), (0.0, 0.78), (-0.09, 0.42)]
    t.add("Blade", STEEL, blade(outline, 0.05, 0.035))
    t.add("Handle", RUBBER, wrap(-0.3, 0.12, 0.06, 4, seg=8))
    guard = box((0.08, 0.26, 0.05), at=(0, 0, 0.15), bevel=0.015)
    pommel = torus(0.07, 0.022, at=(0, 0, -0.4), axis=(1, 0, 0), seg=12, ring=6)
    tang = rod((0, 0, -0.34), (0, 0, 0.14), 0.035, seg=8)
    t.add("Metal", DARKMETAL, guard, pommel, tang)
    t.mark("Tip", (0, 0, 0.77), forward=(0, 0, 1), up=(0, -1, 0))


def star(t):
    points = []
    for i in range(8):
        angle = math.pi / 2 + math.pi * i / 4
        radius = 0.38 if i % 2 == 0 else 0.11
        points.append((radius * math.cos(angle), radius * math.sin(angle)))
    t.add("Handle", STEEL, blade(points, 0.05, 0.05, plane="XZ", factors=[1.0 if i % 2 == 0 else 0.4 for i in range(8)]))
    t.cut("Handle", rod((0, -0.2, 0), (0, 0.2, 0), 0.08, seg=10))
    hub = lathe([(0.06, -0.07), (0.15, -0.07), (0.17, -0.045), (0.17, 0.045), (0.15, 0.07), (0.06, 0.07)], axis=(0, 1, 0), seg=12)
    t.add("Hub", DARKMETAL, hub)
    t.cut("Hub", rod((0, -0.2, 0), (0, 0.2, 0), 0.05, seg=10))
    t.mark("Tip", (0, 0, 0.38), forward=(0, 0, 1), up=(0, -1, 0))


def spear(t):
    t.add("Body", WOOD, rod((0, 0, -1.84), (0, 0, 2.3), 0.055, 0.05, seg=10))
    t.add("Handle", RUBBER, wrap(-0.28, 0.28, 0.08, 4, seg=10))
    socket = lathe([(0.055, 2.2), (0.075, 2.24), (0.075, 2.36), (0.06, 2.4)], seg=10)
    head = blade([(-0.06, 2.36), (0.06, 2.36), (0.12, 2.5), (0.0, 2.78), (-0.12, 2.5)], 0.06, 0.04, plane="XZ")
    butt = lathe([(0.0, -1.96), (0.05, -1.95), (0.07, -1.9), (0.07, -1.8), (0.055, -1.76)], seg=10)
    t.add("Metal", STEEL, socket, head, butt)
    t.mark("Tip", (0, 0, 2.77), forward=(0, 0, 1), up=(0, -1, 0))


def boomerang(t):
    def arm(start, end, width):
        dx, dy = end[0] - start[0], end[1] - start[1]
        length = math.hypot(dx, dy)
        nx, ny = -dy / length * width, dx / length * width
        return [(start[0] + nx, start[1] + ny), (end[0] + nx * 0.7, end[1] + ny * 0.7), (end[0] - nx * 0.7, end[1] - ny * 0.7), (start[0] - nx, start[1] - ny)]

    elbow = (0.0, -0.55)
    left = (-0.62, -0.05)
    right = (0.64, -0.1)
    body = [
        prism(arm(elbow, left, 0.13), 0.07, plane="XY", bevel=0.02),
        prism(arm(elbow, right, 0.13), 0.07, plane="XY", bevel=0.02),
        lathe([(0.0, -0.035), (0.13, -0.035), (0.14, 0.0), (0.13, 0.035), (0.0, 0.035)], at=(elbow[0], elbow[1], 0), seg=12),
        lathe([(0.0, -0.035), (0.09, -0.035), (0.095, 0.0), (0.09, 0.035), (0.0, 0.035)], at=(left[0], left[1], 0), seg=10),
        lathe([(0.0, -0.035), (0.09, -0.035), (0.095, 0.0), (0.09, 0.035), (0.0, 0.035)], at=(right[0], right[1], 0), seg=10),
    ]
    t.add("Body", WOOD, body)
    bands = []
    for tip in (left, right):
        mid = (elbow[0] + (tip[0] - elbow[0]) * 0.55, elbow[1] + (tip[1] - elbow[1]) * 0.55)
        angle = math.degrees(math.atan2(tip[1] - elbow[1], tip[0] - elbow[0]))
        bands.append(box((0.1, 0.34, 0.15), at=(mid[0], mid[1], 0), rot=(0, 0, angle + 90), bevel=0.02))
    t.add("Handle", RED, bands[0])
    t.add("Handle", RED, bands[1])
    t.mark("Tip", (right[0], right[1], 0), forward=(1, 0, 0), up=(0, 0, 1))


def grenade(t):
    body = lathe([(0.0, -0.27), (0.12, -0.26), (0.2, -0.2), (0.235, -0.08), (0.235, 0.02), (0.21, 0.12), (0.15, 0.19), (0.1, 0.21), (0.0, 0.22)], seg=16)
    t.add("Handle", OLIVE, body, lathe([(0.24, -0.06), (0.255, -0.04), (0.255, 0.0), (0.24, 0.02)], seg=16))
    fuse = lathe([(0.0, 0.17), (0.085, 0.17), (0.09, 0.3), (0.075, 0.34), (0.0, 0.35)], seg=12)
    lever = prism([(-0.02, 0.33), (0.08, 0.35), (0.2, 0.26), (0.3, 0.1), (0.3, -0.12), (0.19, -0.12), (0.19, 0.06), (0.13, 0.18), (0.06, 0.28), (-0.02, 0.29)], 0.07, plane="YZ", bevel=0.01)
    lever = place(lever, rot=(0, 0, -90))
    ring = torus(0.07, 0.016, at=(-0.14, 0.0, 0.28), axis=(0, 1, 0), seg=12, ring=6)
    pin = rod((-0.1, 0.0, 0.28), (0.06, 0.0, 0.28), 0.018, seg=6)
    t.add("Metal", GUNMETAL, fuse, lever, ring, pin)


def fire_jar(t):
    t.add("Handle", AMBER, lathe([(0.0, -0.42), (0.17, -0.41), (0.19, -0.36), (0.19, 0.1), (0.15, 0.2), (0.075, 0.28), (0.07, 0.42), (0.085, 0.44), (0.085, 0.48), (0.0, 0.49)], seg=14))
    t.add("Fuel", FUEL, lathe([(0.0, -0.36), (0.13, -0.355), (0.14, -0.32), (0.14, 0.02), (0.0, 0.05)], seg=12))
    rag = tube([(0, 0, 0.3), (0, 0, 0.5), (0.03, -0.05, 0.62), (0.1, -0.12, 0.66)], 0.05, seg=8, radii=[0.035, 0.05, 0.055, 0.045])
    t.add("Rag", FABRIC, rag)
    t.add("Fuse", FLAME, lathe([(0.0, 0.0), (0.05, 0.02), (0.06, 0.08), (0.03, 0.16), (0.0, 0.22)], at=(0.1, -0.12, 0.64), seg=8), keep=True)
    t.mark("Spark", (0.1, -0.12, 0.72), forward=(0, 0, 1), up=(0, -1, 0))


def bottle(t):
    t.add(
        "Handle",
        BOTTLE,
        lathe(
            [(0.0, -0.36), (0.2, -0.35), (0.22, -0.3), (0.22, -0.02), (0.16, 0.1), (0.07, 0.17), (0.065, 0.36), (0.085, 0.38), (0.085, 0.42), (0.065, 0.44), (0.0, 0.45)],
            seg=14,
        ),
    )
    t.add("Cap", STEEL, lathe([(0.0, 0.41), (0.09, 0.41), (0.095, 0.45), (0.085, 0.48), (0.0, 0.49)], seg=12))


def poison_splash(t):
    t.add(
        "Handle",
        FLASK,
        lathe([(0.0, -0.3), (0.12, -0.29), (0.22, -0.2), (0.26, -0.06), (0.24, 0.08), (0.16, 0.18), (0.08, 0.22), (0.075, 0.42), (0.095, 0.44), (0.095, 0.47), (0.0, 0.48)], seg=14),
    )
    t.add("Gas", GAS, lathe([(0.0, -0.24), (0.1, -0.235), (0.18, -0.16), (0.21, -0.05), (0.2, 0.04), (0.0, 0.06)], seg=12))
    t.add("Cork", CORK, lathe([(0.0, 0.4), (0.06, 0.4), (0.075, 0.5), (0.09, 0.55), (0.08, 0.58), (0.0, 0.59)], seg=10))


MODELS = {
    "Brick": brick,
    "Rock": throwing_rock,
    "Knife": knife,
    "Star": star,
    "Spear": spear,
    "Boomerang": boomerang,
    "Grenade": grenade,
    "FireJar": fire_jar,
    "Bottle": bottle,
    "PoisonSplash": poison_splash,
}
