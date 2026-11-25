import math

from kit import (
    BLUE,
    BRASS,
    CHROME,
    DARKMETAL,
    FABRIC,
    GUNMETAL,
    ORANGE,
    RED,
    RUBBER,
    STEEL,
    WOOD,
    YELLOW,
    bezier,
    blade,
    box,
    lathe,
    neon,
    prism,
    rod,
    tube,
    wrap,
)


def bat(t):
    t.add(
        "Body",
        WOOD,
        lathe(
            [
                (0.1, -0.47),
                (0.14, -0.45),
                (0.145, -0.4),
                (0.11, -0.37),
                (0.06, -0.35),
                (0.055, 0.2),
                (0.06, 0.58),
                (0.075, 0.7),
                (0.12, 1.4),
                (0.165, 1.95),
                (0.178, 2.45),
                (0.17, 2.66),
                (0.12, 2.73),
                (0.0, 2.75),
            ],
            seg=14,
        ),
    )
    t.add("Handle", RUBBER, wrap(-0.32, 0.55, 0.085, 4))
    t.mark("Base", (0, 0, 1.2)).mark("Tip", (0, 0, 2.7)).mark("Support", (0, 0, -0.24))


def sledgehammer(t):
    t.add("Body", YELLOW, rod((0, 0, -0.5), (0, 0, 3.3), 0.085, 0.075, seg=10, bevel=0.02))
    t.add("Handle", RUBBER, wrap(-0.62, 0.6, 0.11, 5), lathe([(0.0, -0.66), (0.12, -0.64), (0.13, -0.56), (0.1, -0.5)], seg=10))
    head = box((0.36, 0.95, 0.42), at=(0, 0, 3.3), bevel=0.06, segments=2)
    collar = box((0.3, 0.3, 0.2), at=(0, 0, 3.02), bevel=0.04)
    t.add("Head", DARKMETAL, head, collar)
    t.mark("Base", (0, 0, 3.1)).mark("Tip", (0, -0.5, 3.3)).mark("Support", (0, 0, -0.35))


def katana(t):
    outline = [(0.0, 0.62), (0.05, 0.62), (0.13, 1.6), (0.16, 2.4), (0.2, 2.95), (0.05, 3.25), (-0.04, 2.95), (-0.06, 2.4), (-0.06, 1.6), (-0.04, 0.62)]
    factors = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.15, 0.15, 0.15, 0.15]
    t.add("Blade", STEEL, blade(outline, 0.05, 0.04, factors=factors))
    t.add("Guard", BRASS, lathe([(0.17, 0.55), (0.19, 0.57), (0.19, 0.61), (0.17, 0.63)], seg=8, twist=22.5, scale=(1.0, 0.8, 1.0)))
    t.add("Handle", RUBBER, wrap(-0.36, 0.56, 0.075, 6, seg=8))
    t.add("Guard", BRASS, lathe([(0.0, -0.44), (0.07, -0.43), (0.085, -0.38), (0.07, -0.34)], seg=8))
    t.mark("Base", (0, -0.02, 0.8)).mark("Tip", (0, -0.03, 3.2)).mark("Support", (0, 0, -0.22))


def crowbar(t):
    path = [(0, 0.06, -0.55), (0, 0.06, 1.7), (0, 0.04, 1.85), (0, -0.06, 1.95), (0, -0.2, 1.98), (0, -0.33, 1.9), (0, -0.4, 1.78)]
    t.add("Body", RED, tube(path, 0.065, seg=6, twist=30))
    t.add("Body", RED, prism([(0.03, -0.55), (0.1, -0.58), (0.05, -0.85), (0.0, -0.8)], 0.11, bevel=0.01))
    t.add("Handle", RUBBER, wrap(-0.3, 0.55, 0.085, 3, seg=8))
    t.mark("Base", (0, 0.06, 1.2)).mark("Tip", (0, -0.4, 1.78))


def shovel(t):
    t.add("Body", YELLOW, rod((0, 0, -0.42), (0, 0, 2.6), 0.075, seg=10))
    grip = [(-0.08, 0, -0.4), (0.08, 0, -0.4), (0.22, 0, -0.5), (0.24, 0, -0.75), (0.16, 0, -0.82), (-0.16, 0, -0.82), (-0.24, 0, -0.75), (-0.22, 0, -0.5)]
    t.add("Handle", RUBBER, tube(grip, 0.055, seg=8, closed=True), wrap(0.0, 0.6, 0.09, 3))
    socket = rod((0, 0, 2.5), (0, 0, 2.85), 0.11, 0.14, seg=10)
    spade = prism([(-0.36, 2.8), (0.36, 2.8), (0.38, 3.35), (0.0, 3.75), (-0.38, 3.35)], 0.06, plane="XZ", bevel=0.015)
    t.add("Head", GUNMETAL, socket, spade)
    t.mark("Base", (0, 0, 2.9)).mark("Tip", (0, 0, 3.7)).mark("Support", (0, 0, 0.3))


def golf_club(t):
    t.add("Handle", RUBBER, wrap(-0.36, 0.62, 0.075, 5))
    t.add("Handle", RUBBER, lathe([(0.035, 2.6), (0.045, 2.62), (0.06, 2.78), (0.05, 2.8)], seg=10))
    shaft = rod((0, 0, -0.2), (0, 0, 2.75), 0.048, 0.036, seg=10)
    hosel = lathe([(0.045, 2.76), (0.058, 2.79), (0.07, 2.98), (0.06, 3.02)], seg=10)
    head = prism(
        [(-0.08, -0.12), (0.06, -0.14), (0.42, -0.06), (0.52, 0.0), (0.5, 0.12), (0.36, 0.16), (-0.02, 0.1), (-0.09, 0.02)],
        0.11,
        plane="XZ",
        at=(0, -0.01, 2.98),
        rot=(-16, 0, 0),
        bevel=0.018,
    )
    t.add("Body", CHROME, shaft, hosel, head)
    t.mark("Base", (0, 0, 2.5)).mark("Tip", (0.3, -0.05, 3.0)).mark("Support", (0, 0, -0.22))


def fire_axe(t):
    t.add("Handle", RUBBER, wrap(-0.38, 0.55, 0.095, 4))
    t.add("Body", RED, rod((0, 0, -0.52), (0, 0, 3.0), 0.075, 0.07, seg=10), lathe([(0.0, -0.6), (0.09, -0.58), (0.105, -0.52), (0.07, -0.44)], seg=10))
    head = prism(
        [(-0.1, 2.6), (-0.46, 2.47), (-0.72, 2.32), (-0.72, 3.16), (-0.46, 3.0), (-0.1, 2.98), (0.12, 2.98), (0.56, 2.84), (0.58, 2.79), (0.12, 2.64)],
        0.17,
        bevel=0.025,
    )
    t.add("Body", RED, head)
    edge = [(-0.64, 2.34), (-0.86, 2.24), (-0.88, 3.26), (-0.64, 3.14)]
    t.add("Edge", STEEL, blade(edge, 0.08, 0.035, factors=[0.2, 1.0, 1.0, 0.2]))
    t.mark("Base", (0, -0.3, 2.75)).mark("Tip", (0, -0.86, 2.75)).mark("Support", (0, 0, -0.3))


def sword(t):
    t.add("Handle", RUBBER, wrap(-0.55, 0.5, 0.085, 6, seg=8))
    pommel = lathe([(0.0, -0.8), (0.08, -0.79), (0.13, -0.72), (0.12, -0.62), (0.07, -0.56), (0.06, -0.52)], seg=8, twist=22.5)
    guard = prism(
        [(-0.62, 0.62), (-0.5, 0.5), (-0.12, 0.47), (0.12, 0.47), (0.5, 0.5), (0.62, 0.62), (0.56, 0.7), (0.14, 0.64), (-0.14, 0.64), (-0.56, 0.7)],
        0.16,
        bevel=0.02,
    )
    ricasso = box((0.1, 0.24, 0.16), at=(0, 0, 0.7), bevel=0.02)
    t.add("Guard", GUNMETAL, pommel, guard, ricasso)
    outline = [(-0.17, 0.66), (0.17, 0.66), (0.155, 2.95), (0.0, 3.4), (-0.155, 2.95)]
    t.add("Blade", STEEL, blade(outline, 0.08, 0.06))
    t.mark("Base", (0, 0, 0.9)).mark("Tip", (0, 0, 3.35)).mark("Support", (0, 0, -0.35))


def energy_blade(t):
    t.add("Handle", RUBBER, wrap(-0.4, 0.38, 0.08, 4, seg=10))
    pommel = lathe([(0.0, -0.58), (0.06, -0.57), (0.1, -0.52), (0.1, -0.42), (0.07, -0.38)], seg=10)
    emitter = lathe([(0.07, 0.34), (0.1, 0.38), (0.1, 0.5), (0.13, 0.56), (0.13, 0.66), (0.09, 0.7)], seg=10)
    wings = prism([(-0.36, 0.72), (-0.3, 0.5), (-0.1, 0.48), (0.1, 0.48), (0.3, 0.5), (0.36, 0.72), (0.24, 0.62), (-0.24, 0.62)], 0.09, bevel=0.015)
    t.add("Hilt", GUNMETAL, pommel, emitter, wings)
    glow = lathe([(0.0, 0.66), (0.075, 0.68), (0.075, 0.72), (0.0, 0.74)], seg=10)
    t.add("Glow", neon((80, 232, 255)), blade([(-0.085, 0.6), (0.085, 0.6), (0.095, 2.85), (0.0, 3.12), (-0.095, 2.85)], 0.11, 0.045), glow)
    t.add("Hilt", GUNMETAL, lathe([(0.105, -0.12), (0.115, -0.1), (0.115, -0.02), (0.105, 0.0)], seg=10))
    t.mark("Base", (0, 0, 0.8)).mark("Tip", (0, 0, 3.08))


def chainsaw(t):
    body = box((0.5, 0.95, 0.62), at=(0, -0.62, 0.25), bevel=0.07, segments=2)
    cover = lathe([(0.0, 0.0), (0.22, 0.0), (0.25, 0.03), (0.25, 0.08), (0.2, 0.11), (0.0, 0.11)], at=(-0.22, -0.55, 0.28), axis=(-1, 0, 0), seg=12)
    nose = box((0.36, 0.3, 0.56), at=(0, -1.12, 0.18), bevel=0.05)
    t.add("Body", ORANGE, body, cover, nose)
    rear = [(0, 0.06, -0.32), (0, 0.06, 0.26), (0, -0.02, 0.4), (0, -0.2, 0.42)]
    loop = [(0, -0.2, -0.2), (0, -0.04, -0.27), (0, 0.04, -0.27)]
    arch = [(0.18, -0.4, 0.5), (0.18, -0.45, 0.78), (0.0, -0.62, 0.88), (-0.18, -0.8, 0.78), (-0.18, -0.85, 0.5)]
    t.add("Handle", RUBBER, tube(rear, 0.085, seg=8), tube(loop, 0.06, seg=8), tube(arch, 0.055, seg=8))
    bar = [(-1.05, 0.02), (-2.2, 0.06)] + [(p[1], p[2]) for p in [(0, -2.25 - 0.12 * math.sin(math.radians(a)), 0.18 + 0.12 * math.cos(math.radians(a))) for a in range(0, 181, 30)]]
    bar = [(-1.05, 0.07), (-2.22, 0.075), (-2.33, 0.11), (-2.37, 0.18), (-2.33, 0.25), (-2.22, 0.285), (-1.05, 0.29)]
    t.add("Bar", STEEL, prism(bar, 0.05))
    teeth = []
    count = 14
    for i in range(count):
        y = -1.1 - 1.12 * i / count
        teeth += [(y, 0.33), (y - 0.04, 0.39), (y - 0.08, 0.33)]
    tip = [(-2.29, 0.35), (-2.4, 0.3), (-2.45, 0.18), (-2.4, 0.06), (-2.29, 0.01)]
    under = []
    for i in range(count):
        y = -2.22 + 1.12 * i / count
        under += [(y, 0.03), (y + 0.04, -0.03), (y + 0.08, 0.03)]
    chain = teeth + tip + under
    t.add("Chain", DARKMETAL, prism(chain, 0.16), slide=(0, -0.05, 0))
    t.cut("Chain", prism([(-1.0, 0.09), (-2.25, 0.11), (-2.3, 0.18), (-2.25, 0.25), (-1.0, 0.27)], 0.3))
    t.add("Chain", DARKMETAL, slide=(0, -0.05, 0))
    t.mark("Base", (0, -1.1, 0.18)).mark("Tip", (0, -2.42, 0.18)).mark("Support", (0, -0.62, 0.88))


def mop(t):
    t.add("Handle", RUBBER, wrap(-0.36, 0.5, 0.085, 4), lathe([(0.0, -0.66), (0.07, -0.65), (0.085, -0.6), (0.075, -0.56)], seg=10))
    t.add("Shaft", STEEL, rod((0, 0, -0.6), (0, 0, 3.32), 0.06, seg=10))
    t.add("Collar", BLUE, lathe([(0.065, 3.2), (0.09, 3.22), (0.1, 3.3), (0.17, 3.36), (0.17, 3.48), (0.12, 3.5)], seg=10))
    strands = []
    for i in range(8):
        angle = 2 * math.pi * i / 8
        c, s = math.cos(angle), math.sin(angle)
        reach = 0.3 if i % 2 else 0.25
        start = (0.1 * c, 0.1 * s, 3.53)
        points = bezier(start, (0.24 * c, 0.24 * s, 3.55), (reach * c, reach * s, 3.82), (reach * 1.1 * c, reach * 1.1 * s, 4.22 - 0.05 * (i % 3)), 5)
        strands.append(tube(points, 0.05, seg=8, twist=22.5, radii=[0.034, 0.042, 0.05, 0.055, 0.05, 0.042]))
    t.add("Collar", BLUE, lathe([(0.0, 3.4), (0.14, 3.42), (0.155, 3.66), (0.0, 3.74)], seg=10))
    t.add("Strands", FABRIC, strands)
    t.mark("Base", (0, 0, 3.5)).mark("Tip", (0, 0, 4.2))


MODELS = {
    "Bat": bat,
    "Crowbar": crowbar,
    "GolfClub": golf_club,
    "Shovel": shovel,
    "Sledgehammer": sledgehammer,
    "FireAxe": fire_axe,
    "Katana": katana,
    "Sword": sword,
    "EnergyBlade": energy_blade,
    "Chainsaw": chainsaw,
    "Mop": mop,
}
