import math

from kit import (
    BLUE,
    CHROME,
    COPPER,
    DARKMETAL,
    GRAPHITE,
    GUNMETAL,
    LEATHER,
    LIGHTGREY,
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
    neon,
    prism,
    rod,
    torus,
    tube,
    wrap,
)
from parts import barrel, grip, helix, trigger

PILOT = neon((255, 140, 40))
ICE = neon((170, 236, 255))
FROST = glass((190, 230, 255), 0.4)
ARC = neon((110, 200, 255))
LASER = neon((255, 50, 40))
STORM = neon((120, 210, 255))


def flamethrower(t):
    body = prism([(0.55, 0.1), (0.55, 0.38), (0.3, 0.46), (-1.15, 0.46), (-1.25, 0.38), (-1.25, 0.12), (-0.2, 0.06)], 0.28, bevel=0.04, segments=2)
    t.add("Body", GRAPHITE, body)
    t.add("Tank", RED, lathe([(0.0, -0.36), (0.15, -0.35), (0.2, -0.28), (0.2, 0.28), (0.15, 0.35), (0.0, 0.36)], at=(0, -0.68, -0.06), axis=(0, 1, 0), seg=14))
    straps = [lathe([(0.19, -0.04), (0.225, -0.03), (0.225, 0.03), (0.19, 0.04)], at=(0, y, -0.06), axis=(0, 1, 0), seg=14) for y in (-0.9, -0.46)]
    shroud = barrel([(0.13, 0.0), (0.15, 0.04), (0.15, 0.72), (0.12, 0.76), (0.08, 0.78), (0.08, 1.02), (0.11, 1.06), (0.11, 1.14), (0.08, 1.16)], z=0.27, start=1.2)
    hose = tube(bezier((0, -0.32, -0.2), (0, -0.1, -0.35), (0, 0.4, -0.2), (0, 0.42, 0.12), 6), 0.04, seg=8)
    t.add("Metal", STEEL, straps, shroud, hose)
    t.cut("Metal", rod((0, -2.42, 0.27), (0, -2.24, 0.27), 0.05, seg=10))
    vents = [lathe([(0.15, -0.03), (0.2, -0.02), (0.2, 0.02), (0.15, 0.03)], at=(0, -1.35 - 0.14 * i, 0.27), axis=(0, 1, 0), seg=12) for i in range(4)]
    t.add("Handle", RUBBER, grip(top=0.1, bottom=-0.42), trigger(-0.2, 0.08), vents)
    t.add("Handle", RUBBER, grip(top=0.12, bottom=-0.34, front=-1.12, back=-0.94, rake=0.05))
    t.add("Pilot", PILOT, lathe([(0.0, 0.0), (0.035, 0.01), (0.04, 0.06), (0.0, 0.1)], at=(0, -2.28, 0.13), axis=(0, -1, 0), seg=8))
    t.add("Metal", STEEL, rod((0, -2.18, 0.12), (0, -2.29, 0.12), 0.035, seg=8), rod((0, -2.21, 0.22), (0, -2.21, 0.08), 0.028, seg=8))
    t.mark("Muzzle", (0, -2.4, 0.27)).mark("Sight", (0, 0.2, 0.56)).mark("Support", (0, -1.0, -0.1))


def freeze_ray(t):
    shell = prism([(0.5, 0.1), (0.5, 0.42), (0.32, 0.5), (-0.4, 0.5), (-0.46, 0.42), (-0.46, 0.1), (-0.1, 0.05)], 0.3, bevel=0.05, segments=2)
    nose = barrel([(0.2, 0.0), (0.21, 0.04), (0.21, 0.12), (0.16, 0.18)], z=0.3, start=1.1)
    t.add("Body", WHITE, shell, nose)
    cap = lathe([(0.0, 0.0), (0.18, 0.0), (0.2, 0.04), (0.2, 0.14), (0.16, 0.18), (0.0, 0.18)], at=(0, 0.42, 0.3), axis=(0, 1, 0), seg=14)
    tank = lathe([(0.0, -0.2), (0.07, -0.19), (0.08, -0.15), (0.08, 0.15), (0.07, 0.19), (0.0, 0.2)], at=(0, -0.1, 0.62), axis=(0, 1, 0), seg=12)
    pipe = tube([(0, 0.12, 0.62), (0, 0.24, 0.62), (0, 0.3, 0.52), (0, 0.3, 0.45)], 0.025, seg=6)
    nozzle = barrel([(0.12, 0.0), (0.14, 0.03), (0.14, 0.14), (0.1, 0.18), (0.09, 0.3), (0.12, 0.33), (0.12, 0.38)], z=0.3, start=1.26)
    t.add("Accent", BLUE, cap, tank, pipe, nozzle)
    t.add("Chamber", FROST, barrel([(0.15, 0.0), (0.17, 0.03), (0.17, 0.62), (0.15, 0.65)], z=0.3, start=0.42))
    crystals = []
    for i in range(6):
        angle = 2 * math.pi * i / 6
        c, s = math.cos(angle), math.sin(angle)
        crystals.append(lathe([(0.0, 0.0), (0.04, 0.03), (0.0, 0.2)], at=(0.07 * c, -1.6, 0.3 + 0.07 * s), axis=(0.5 * c, -1, 0.5 * s), seg=4))
    t.add("Glow", ICE, helix(0.09, -0.48, -1.02, 4.5, 0.022, z=0.3), rod((0, -0.46, 0.3), (0, -1.04, 0.3), 0.035, seg=8), crystals)
    t.add("Handle", RUBBER, grip(top=0.1, bottom=-0.42), trigger(-0.2, 0.08))
    t.mark("Muzzle", (0, -1.72, 0.3)).mark("Sight", (0, 0.05, 0.74)).mark("Support", (0, -0.75, 0.05))


def taser(t):
    body = prism([(0.18, 0.06), (0.18, 0.38), (0.06, 0.44), (-0.42, 0.44), (-0.46, 0.36), (-0.46, 0.08), (-0.1, 0.04)], 0.24, bevel=0.04, segments=2)
    t.add("Body", YELLOW, body)
    t.add("Handle", RUBBER, grip(top=0.1, bottom=-0.38, back=0.12), trigger(-0.2, 0.08))
    cartridge = box((0.28, 0.2, 0.32), at=(0, -0.5, 0.25), bevel=0.04)
    t.add("Cartridge", GRAPHITE, cartridge)
    prongs = [rod((x, -0.55, 0.25), (x, -0.72, 0.25), 0.022, 0.012, seg=6) for x in (0.08, -0.08)]
    t.add("Metal", STEEL, prongs)
    t.add("Glow", ARC, box((0.25, 0.16, 0.07), at=(0, -0.18, 0.44), bevel=0.02), box((0.3, 0.05, 0.08), at=(0, -0.61, 0.33), bevel=0.015))
    t.mark("Muzzle", (0, -0.72, 0.25)).mark("Sight", (0, 0.05, 0.52))


def lightning(t):
    t.add("Body", GUNMETAL, rod((0, 0, -1.55), (0, 0, 2.6), 0.07, 0.075, seg=10))
    t.add("Handle", LEATHER, wrap(-0.32, 0.34, 0.1, 4, seg=10))
    bands = [lathe([(0.075, z - 0.05), (0.105, z - 0.035), (0.105, z + 0.035), (0.075, z + 0.05)], seg=10) for z in (-0.95, 0.8, 1.6)]
    ferrule = lathe([(0.0, -1.85), (0.05, -1.72), (0.1, -1.6), (0.1, -1.5), (0.075, -1.46)], seg=10)
    collar = lathe([(0.075, 2.5), (0.13, 2.56), (0.15, 2.66), (0.12, 2.74), (0.08, 2.76)], seg=10)
    t.add("Accent", COPPER, bands, ferrule, collar)
    prongs = []
    for i in range(4):
        angle = 2 * math.pi * i / 4 + math.pi / 4
        c, s = math.cos(angle), math.sin(angle)
        points = bezier((0.06 * c, 0.06 * s, 2.66), (0.3 * c, 0.3 * s, 2.82), (0.26 * c, 0.26 * s, 3.18), (0.1 * c, 0.1 * s, 3.36), 6)
        prongs.append(tube(points, 0.035, seg=6, radii=[0.045, 0.045, 0.04, 0.036, 0.032, 0.028, 0.022]))
    t.add("Body", GUNMETAL, prongs)
    t.add("Crystal", STORM, lathe([(0.0, 2.72), (0.15, 2.98), (0.13, 3.12), (0.0, 3.4)], seg=6, twist=30))
    t.mark("Muzzle", (0, 0, 3.4), forward=(0, 0, 1), up=(0, -1, 0)).mark("Tip", (0, 0, 3.4), forward=(0, 0, 1), up=(0, -1, 0))


def laser(t):
    shell = prism([(0.62, 0.08), (0.62, 0.36), (0.44, 0.46), (-0.86, 0.46), (-0.94, 0.38), (-0.94, 0.1), (-0.14, 0.04)], 0.3, bevel=0.04, segments=2)
    t.add("Body", LIGHTGREY, shell)
    panels = [box((0.36, 0.5, 0.12), at=(0, -0.45, 0.47), bevel=0.03), box((0.36, 0.34, 0.2), at=(0, 0.42, 0.28), bevel=0.04)]
    t.add("Accent", RED, panels)
    fins = [box((0.4, 0.05, 0.4), at=(0, -1.02 - 0.1 * i, 0.27), bevel=0.012) for i in range(4)]
    emitter = barrel([(0.14, 0.0), (0.17, 0.05), (0.17, 0.32), (0.21, 0.36), (0.21, 0.48), (0.17, 0.52)], z=0.27, start=0.9)
    t.add("Metal", DARKMETAL, fins, emitter)
    t.cut("Metal", rod((0, -1.5, 0.27), (0, -1.36, 0.27), 0.12, seg=14))
    t.add("Lens", LASER, lathe([(0.0, 0.0), (0.13, 0.0), (0.13, 0.03), (0.08, 0.07), (0.0, 0.08)], at=(0, -1.37, 0.27), axis=(0, -1, 0), seg=14))
    t.add("Handle", RUBBER, grip(top=0.1, bottom=-0.42), trigger(-0.2, 0.08), box((0.12, 0.5, 0.12), at=(0, -0.2, 0.62), bevel=0.03))
    t.add("Handle", RUBBER, rod((0, 0.02, 0.48), (0, 0.02, 0.6), 0.04, seg=8), rod((0, -0.42, 0.48), (0, -0.42, 0.6), 0.04, seg=8))
    t.mark("Muzzle", (0, -1.45, 0.27)).mark("Sight", (0, -0.2, 0.74)).mark("Support", (0, -0.6, 0.08))


def kettle(t):
    t.hold(thumb=(0, -1, 0), fingers=(0, 0, -1))
    body = lathe([(0.0, -1.0), (0.4, -0.99), (0.44, -0.95), (0.45, -0.85), (0.42, -0.7), (0.32, -0.56), (0.2, -0.5), (0.0, -0.49)], seg=18)
    spout = tube(bezier((0, -0.2, -0.82), (0, -0.48, -0.8), (0, -0.62, -0.62), (0, -0.7, -0.48), 6), 0.07, seg=10, radii=[0.08, 0.075, 0.065, 0.058, 0.052, 0.05, 0.048])
    t.add("Body", CHROME, body, spout)
    t.cut("Body", rod((0, -0.66, -0.6), (0, -0.76, -0.4), 0.03, seg=8))
    arch = tube([(0.0, 0.3, -0.56), (0.0, 0.28, -0.3), (0.0, 0.16, -0.02), (0.0, 0.0, 0.04), (0.0, -0.16, -0.02), (0.0, -0.28, -0.3), (0.0, -0.3, -0.56)], 0.055, seg=8)
    knob = lathe([(0.0, -0.52), (0.07, -0.51), (0.06, -0.44), (0.09, -0.4), (0.06, -0.36), (0.0, -0.35)], seg=10)
    t.add("Handle", RUBBER, arch, knob)
    t.add("Accent", RED, lathe([(0.0, -1.06), (0.4, -1.06), (0.47, -1.02), (0.47, -0.92), (0.0, -0.92)], seg=18))
    t.mark("Muzzle", (0, -0.72, -0.46), forward=(0, -0.6, 0.8), up=(0, 0.8, 0.6))


MODELS = {
    "Flamethrower": flamethrower,
    "FreezeRay": freeze_ray,
    "Taser": taser,
    "Lightning": lightning,
    "Laser": laser,
    "BoilingWater": kettle,
}
