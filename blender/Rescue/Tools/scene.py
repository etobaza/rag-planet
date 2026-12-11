import math

from mathutils import Vector

from emblem import GREEN, SNOW, cross
from lawkit import Model, oriented
from propkit import beam, box, cyl, lathe, prism, rod, sweep
from street import placed

FRAME = (70, 74, 80)
CHROME = (190, 196, 202)
RUBBER = (28, 29, 32)
MATTRESS = (40, 104, 150)
STRAP = (30, 31, 34)
ORANGE = (236, 112, 34)
SCREEN = (44, 48, 54)
FLUID = (206, 228, 240)
YELLOW = (242, 200, 40)
PAN = 2.18
BED = 2.22
MAT = 2.8


def bar(a, b, width, pieces=1):
    a, b = Vector(a), Vector(b)
    return sweep([a.lerp(b, k / pieces) for k in range(pieces + 1)], width / math.sqrt(2), sides=4, square=True)


def Stretcher():
    m = placed("Stretcher", 8.0)
    deck = m.mesh()
    deck.add(FRAME, box((0, PAN, 0), (1.72, 0.16, 6.6), split=False), [box((side * 0.92, 2.08, 0), (0.16, 0.16, 6.7), split=False) for side in (-1, 1)])
    deck.add(MATTRESS, box((0, (BED + MAT) / 2, 0), (1.8, MAT - BED, 6.2), bevel=0.1, split=False))
    deck.add(SNOW, box((0, MAT + 0.06, -2.4), (1.3, 0.2, 0.8), bevel=0.07, split=False))
    deck.add(STRAP, [box((0, (2.245 + MAT + 0.075) / 2, z), (1.9, MAT + 0.075 - 2.245, 0.24), split=False) for z in (-1.2, 0.4, 1.7)])
    for side in (-1, 1):
        deck.add(CHROME, bar((side * 0.95, 3.12, -1.65), (side * 0.95, 3.12, 1.05), 0.07, 2))
        deck.add(CHROME, [bar((side * 0.95, 2.1, z), (side * 0.95, 3.14, z), 0.06) for z in (-1.6, -0.3, 1.0)])
        deck.add(CHROME, sweep([(-0.92, 2.1, side * 3.25), (-0.75, 2.45, side * 3.6), (0.75, 2.45, side * 3.6), (0.92, 2.1, side * 3.25)], 0.045, sides=6))
    legs = m.mesh("Legs", role="Fitting")
    for side in (-1, 1):
        legs.add(FRAME, bar((side * 0.62, 0.5, -2.0), (side * 0.62, 2.16, 2.0), 0.1, 4), bar((side * 0.74, 0.5, 2.0), (side * 0.74, 2.16, -2.0), 0.1, 4))
        legs.add(FRAME, bar((side * 0.88, 0.5, -2.6), (side * 0.88, 0.5, 2.6), 0.12, 5), bar((-0.9, 0.5, side * 2.0), (0.9, 0.5, side * 2.0), 0.1, 2))
        legs.add(RUBBER, [cyl((side * 0.88, 0.25, z), 0.25, 0.18, axis="X", seg=8) for z in (-2.5, 2.5)])
    legs.add(FRAME, cyl((0, 1.33, 0), 0.05, 1.54, axis="X", seg=6))
    m.mark("Head", [0, MAT + 0.16, -2.2])
    m.mark("Hips", [0, MAT, 0.3])
    m.mark("GripHead", [0, 2.45, -3.6])
    m.mark("GripFoot", [0, 2.45, 3.6])
    return m


def Defibrillator():
    m = Model("Defibrillator", "prop", 2.0)
    m.paint = (255, 255, 255)
    m.mark("Mount", "None")
    m.mark("Offset", [0, 0, 0])
    cabinet = m.mesh()
    cabinet.add(GREEN, box((0, 0, -0.2), (1.3, 1.6, 0.4), bevel=0.04, split=False))
    cabinet.cut(box((0, -0.2, -0.3), (0.9, 0.8, 0.44), split=False), color=GREEN)
    cabinet.add(ORANGE, box((0, -0.36, -0.15), (0.62, 0.52, 0.18), bevel=0.04, split=False))
    cabinet.add(SCREEN, box((0, -0.3, -0.25), (0.4, 0.24, 0.06), split=False), box((0, -0.09, -0.15), (0.3, 0.06, 0.12), split=False))
    cabinet.add(GREEN, cross((0, -0.52, -0.25), 0.14, 0.05, 0.025, (0, 0, -1)))
    trace = [(-0.45, 0.5), (-0.18, 0.5), (-0.1, 0.62), (0.0, 0.38), (0.11, 0.58), (0.18, 0.5), (0.45, 0.5)]
    cabinet.add(SNOW, sweep([(x, y, -0.4) for x, y in trace], 0.04, sides=4, square=True))
    m.mesh("Window").add(FLUID, box((0, -0.2, -0.33), (0.96, 0.86, 0.03), split=False))
    return m


def DripStand():
    m = placed("DripStand", 6.0)
    stand = m.mesh()
    for angle in (0, 90, 180, 270):
        c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        stand.add(FRAME, beam((0.05 * c, 0.24, 0.05 * s), (0.62 * c, 0.24, 0.62 * s), 0.08, 0.08))
        stand.add(RUBBER, cyl((0.62 * c, 0.09, 0.62 * s), 0.09, 0.08, axis="Z" if angle % 180 == 0 else "X", seg=8))
        stand.add(FRAME, box((0.62 * c, 0.19, 0.62 * s), (0.14, 0.1, 0.14), split=False))
    stand.add(FRAME, cyl((0, 0.24, 0), 0.12, 0.14, seg=10))
    stand.add(CHROME, rod((0, 0.25, 0), (0, 5.15, 0), 0.045, seg=8, step=1.0))
    stand.add(CHROME, beam((-0.36, 5.1, 0), (0.36, 5.1, 0), 0.05, 0.05))
    stand.add(CHROME, [sweep([(side * 0.34, 5.1, 0), (side * 0.36, 4.98, 0), (side * 0.32, 4.92, 0)], 0.022, sides=5) for side in (-1, 1)])
    stand.add(FLUID, cyl((0.33, 4.84, 0), 0.03, 0.14, seg=6))
    stand.add(CHROME, sweep([(0.33, 4.16, 0), (0.32, 3.7, 0.04), (0.22, 3.2, 0.06), (0.1, 2.8, 0.06)], 0.015, sides=4))
    m.mesh("Window").add(FLUID, box((0.33, 4.45, 0), (0.34, 0.66, 0.12), bevel=0.05, split=False))
    return m


def OxygenCart():
    m = placed("OxygenCart", 4.0)
    cart = m.mesh()
    cart.add(GREEN, lathe([(0, 0.06), (0.3, 0.06), (0.32, 0.1), (0.32, 2.55), (0.26, 2.75), (0.12, 2.84), (0, 2.85)], (0, 0, -0.1), seg=16))
    cart.add(SNOW, cyl((0, 1.9, -0.1), 0.35, 0.36, seg=16))
    cart.add(CHROME, cyl((0, 2.95, -0.1), 0.07, 0.26, seg=8), cyl((0, 3.05, -0.1), 0.09, 0.08, axis="X", seg=8))
    cart.add(CHROME, cyl((0, 3.05, -0.18), 0.03, 0.14, axis="Z", seg=6))
    cart.add(SNOW, cyl((0, 3.05, -0.26), 0.1, 0.05, axis="Z", seg=10))
    for y in (0.9, 2.3):
        cart.add(STRAP, cyl((0, y, -0.1), 0.35, 0.14, seg=16))
    cart.add(FRAME, box((0, 0.04, -0.145), (0.76, 0.08, 0.71), split=False))
    for side in (-1, 1):
        cart.add(FRAME, bar((side * 0.3, 0.06, 0.27), (side * 0.3, 3.0, 0.27), 0.08, 4))
        cart.add(RUBBER, cyl((side * 0.44, 0.3, 0.2), 0.3, 0.12, axis="X", seg=12))
    cart.add(FRAME, cyl((0, 0.3, 0.2), 0.05, 0.84, axis="X", seg=6), beam((-0.34, 2.96, 0.27), (0.34, 2.96, 0.27), 0.08, 0.08))
    cart.add(FRAME, [beam((-0.3, y, 0.27), (0.3, y, 0.27), 0.1, 0.06) for y in (0.9, 2.3)])
    return m


def SceneCone():
    m = placed("SceneCone", 2.0)
    cone = m.mesh()
    cone.add(RUBBER, box((0, 0.04, 0), (0.9, 0.08, 0.9), bevel=0.03, split=False))
    cone.add(ORANGE, lathe([(0.36, 0.06), (0.07, 1.6), (0, 1.6)], seg=20))
    for low, high in ((0.62, 0.8), (1.0, 1.16)):
        radius = lambda y: 0.36 - 0.29 * (y - 0.06) / 1.54 + 0.03  # noqa: E731
        cone.add(SNOW, lathe([(radius(low) - 0.08, low), (radius(low), low), (radius(high), high), (radius(high) - 0.08, high)], seg=20, closed=True))
    return m


def SceneSign():
    m = placed("SceneSign", 3.0)
    sign = m.mesh()
    run = math.hypot(0.44, 1.8)
    for side in (-1, 1):
        sign.add(YELLOW, prism([(side * 0.42, 0), (side * 0.5, 0), (side * 0.085, 1.8), (side * 0.005, 1.8)], -0.6, 0.6, axis="X", split=False))
        normal = (0, 0.44 / run, side * 1.8 / run)
        up = (0, 1.8 / run, -side * 0.44 / run)
        at = lambda t: (0, 1.8 * t, side * (0.5 - 0.44 * t))  # noqa: E731
        sign.add(STRAP, oriented(at(0.62), (0.16, 0.6, 0.06), normal, up), oriented(at(0.33), (0.16, 0.16, 0.06), normal, up))
        sign.add(STRAP, [beam((x, 0.03, side * 0.453), (x, 1.5, side * 0.094), 0.1, 0.14) for x in (-0.585, 0.585)])
    sign.add(STRAP, cyl((0, 1.78, 0), 0.07, 1.24, axis="X", seg=10))
    return m


MODELS = {
    "Stretcher": Stretcher,
    "Defibrillator": Defibrillator,
    "DripStand": DripStand,
    "OxygenCart": OxygenCart,
    "SceneCone": SceneCone,
    "SceneSign": SceneSign,
}
