import math

from kit import (
    BLUE,
    DARKMETAL,
    FABRIC,
    GRAPHITE,
    GUNMETAL,
    OLIVE,
    RED,
    RUBBER,
    STEEL,
    YELLOW,
    box,
    glass,
    lathe,
    look,
    neon,
    prism,
    rod,
    sphere,
    torus,
    tube,
)

LAMP = neon((255, 60, 50))
CORD = look("Fabric", (60, 52, 44))
PAPER = look("SmoothPlastic", (206, 52, 44))
ENDS = look("SmoothPlastic", (232, 214, 176))
GEL = glass((90, 230, 110), 0.2)


def fireworks(t):
    body = lathe([(0.0, -0.5), (0.13, -0.5), (0.14, -0.47), (0.14, 0.5), (0.13, 0.52), (0.0, 0.53)], seg=14)
    t.add("Handle", BLUE, body)
    cone = lathe([(0.0, 0.48), (0.15, 0.49), (0.16, 0.54), (0.1, 0.7), (0.04, 0.8), (0.0, 0.82)], seg=14)
    fins = [prism([(0.1, -0.5), (0.1, -0.18), (0.3, -0.42), (0.3, -0.6)], 0.035, plane="XZ", rot=(0, 0, angle)) for angle in (0, 120, 240)]
    t.add("Cone", RED, cone, fins)
    t.add("Band", YELLOW, lathe([(0.0, -0.08), (0.18, -0.08), (0.18, 0.08), (0.0, 0.08)], seg=14))
    nozzle = lathe([(0.06, -0.56), (0.1, -0.55), (0.11, -0.49), (0.09, -0.46)], seg=12)
    t.add("Metal", DARKMETAL, nozzle)
    fuse = tube([(0.0, 0.0, -0.5), (0.0, 0.0, -0.62), (0.05, 0.03, -0.72), (0.12, 0.06, -0.76)], 0.022, seg=6)
    t.add("Fuse", CORD, fuse, keep=True)
    t.mark("Spark", (0.12, 0.06, -0.76), forward=(1, 0, 0), up=(0, 0, 1))


def c4(t):
    blocks = [box((0.56, 0.86, 0.15), at=(0, 0, z), bevel=0.025) for z in (-0.06, 0.1)]
    t.add("Handle", OLIVE, blocks)
    tape = [box((0.6, 0.12, 0.38), at=(0, y, 0.02), bevel=0.02) for y in (-0.26, 0.26)]
    detonator = box((0.26, 0.3, 0.12), at=(0, -0.02, 0.22), bevel=0.025)
    t.add("Tape", RUBBER, tape, detonator)
    wires = [
        tube([(0.06, 0.1, 0.24), (0.14, 0.2, 0.3), (0.22, 0.16, 0.22), (0.26, 0.1, 0.14)], 0.025, seg=6),
        tube([(-0.06, 0.1, 0.24), (-0.14, 0.2, 0.3), (-0.22, 0.16, 0.22), (-0.26, 0.1, 0.14)], 0.025, seg=6),
    ]
    t.add("Wires", RED, wires)
    t.add("Lamp", LAMP, lathe([(0.0, 0.25), (0.035, 0.25), (0.04, 0.29), (0.025, 0.31), (0.0, 0.315)], at=(0.06, -0.1, 0), seg=8), keep=True)
    t.add("Metal", STEEL, box((0.06, 0.1, 0.06), at=(-0.07, -0.1, 0.29), bevel=0.012))


def mine(t):
    center = (0, -0.55, 0)
    shell = lathe([(0.0, -0.12), (0.5, -0.12), (0.55, -0.08), (0.55, 0.02), (0.48, 0.08), (0.2, 0.1), (0.0, 0.1)], at=center, seg=18)
    t.add("Handle", OLIVE, shell)
    plate = lathe([(0.0, 0.06), (0.2, 0.06), (0.21, 0.13), (0.18, 0.17), (0.0, 0.18)], at=center, seg=14)
    bolts = [rod((center[0] + 0.36 * math.cos(a), center[1] + 0.36 * math.sin(a), 0.06), (center[0] + 0.36 * math.cos(a), center[1] + 0.36 * math.sin(a), 0.13), 0.035, seg=6) for a in [2 * math.pi * i / 6 + 0.5 for i in range(6)]]
    handle = tube([(0.14, -0.08, -0.02), (0.14, 0.1, 0.0), (-0.14, 0.1, 0.0), (-0.14, -0.08, -0.02)], 0.03, seg=6)
    t.add("Metal", DARKMETAL, plate, bolts, handle)
    t.add("Lamp", LAMP, lathe([(0.0, 0.0), (0.04, 0.0), (0.045, 0.05), (0.03, 0.075), (0.0, 0.08)], at=(0.2, -0.9, 0.05), seg=8), keep=True)


def tnt(t):
    sticks = []
    ends = []
    for i, half in enumerate((0.58, 0.6, 0.56)):
        angle = math.pi / 2 + 2 * math.pi * i / 3
        x, y = 0.14 * math.cos(angle), 0.14 * math.sin(angle)
        sticks.append(rod((x, y, -half), (x, y, half), 0.13, seg=12, twist=7 * i))
        ends.append(lathe([(0.0, half - 0.08), (0.09, half - 0.08), (0.09, half + 0.04), (0.06, half + 0.055), (0.0, half + 0.06)], at=(x, y, 0), seg=10))
        ends.append(lathe([(0.0, -half - 0.06), (0.06, -half - 0.055), (0.09, -half - 0.04), (0.09, -half + 0.08), (0.0, -half + 0.08)], at=(x, y, 0), seg=10))
    t.add("Handle", PAPER, sticks)
    t.add("Ends", ENDS, ends)
    t.add("Tape", RUBBER, [lathe([(0.0, z - 0.06), (0.3, z - 0.06), (0.305, z - 0.04), (0.305, z + 0.04), (0.3, z + 0.06), (0.0, z + 0.06)], seg=18) for z in (-0.28, 0.28)])
    fuse = tube([(0.0, 0.14, 0.55), (0.0, 0.14, 0.74), (0.05, 0.1, 0.86), (0.14, 0.06, 0.92)], 0.03, seg=6)
    t.add("Fuse", CORD, fuse, keep=True)
    t.mark("Spark", (0.14, 0.06, 0.92), forward=(1, 0, 0), up=(0, 0, 1))


def sticky_bomb(t):
    blobs = [sphere(0.3, seg=16, rings=10)]
    for i in range(6):
        angle = 2 * math.pi * i / 6 + 0.3
        lat = math.radians(-25 - 12 * (i % 3))
        blobs.append(sphere(0.11 + 0.02 * (i % 2), at=(0.3 * math.cos(lat) * math.cos(angle), 0.3 * math.cos(lat) * math.sin(angle), 0.3 * math.sin(lat)), seg=10, rings=6))
    blobs.append(sphere(0.12, at=(0.03, -0.05, -0.34), seg=10, rings=6, scale=(1.0, 1.0, 1.3)))
    t.add("Handle", GEL, blobs)
    t.add("Core", GRAPHITE, sphere(0.2, seg=14, rings=8))
    cap = lathe([(0.0, 0.2), (0.12, 0.2), (0.13, 0.36), (0.1, 0.4), (0.0, 0.41)], seg=12)
    ring = torus(0.08, 0.02, at=(0, 0, 0.46), axis=(1, 0, 0), seg=10, ring=6)
    t.add("Metal", GUNMETAL, cap, ring)
    t.add("Lamp", LAMP, lathe([(0.0, 0.0), (0.04, 0.0), (0.045, 0.04), (0.0, 0.07)], at=(0.0, -0.08, 0.38), seg=8), keep=True)


MODELS = {
    "Fireworks": fireworks,
    "C4": c4,
    "Mine": mine,
    "TNT": tnt,
    "StickyBomb": sticky_bomb,
}
