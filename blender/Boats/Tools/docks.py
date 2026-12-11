import math

from lawkit import Model
from propkit import beam, box, cyl, lathe, ring, rod, sweep, torus

GALV = (168, 174, 180)
STEEL = (96, 102, 110)
DARK = (40, 43, 50)
ORANGE = (240, 112, 30)
SNOW = (240, 240, 236)
BOARD = (44, 78, 124)
TIMBER = (112, 84, 58)
TAR = (34, 34, 36)
SHELL = (232, 234, 232)
BLUE = (36, 92, 170)
GLOW = (255, 232, 180)
ROPE = (206, 190, 150)


def prop(name, extent):
    m = Model(name, "prop", extent)
    m.paint = (255, 255, 255)
    m.mark("Mount", "None")
    m.mark("Offset", [0, 0, 0])
    return m


def DockLifebuoy():
    m = prop("DockLifebuoy", 6.0)
    stand = m.mesh(allow="islands")
    stand.add(GALV, cyl((0, 2.4, 0), 0.16, 4.8, seg=10), cyl((0, 0.06, 0), 0.42, 0.12, seg=10))
    stand.add(BOARD, box((0, 3.75, -0.2), (2.9, 3.1, 0.22), bevel=0.06, split=False))
    stand.add(SNOW, box((0, 5.38, -0.3), (3.2, 0.16, 0.7), bevel=0.04, split=False))
    stand.add(ORANGE, torus((0, 3.7, -0.52), 1.0, 0.26, axis="Z", seg=24, sides=8))
    for turn in (45, 135, 225, 315):
        stand.add(SNOW, torus((0, 3.7, -0.52), 1.0, 0.32, axis="Z", seg=3, sides=8, arc=26, rot=(0, 0, turn - 13)))
    stand.add(GALV, [box((x, 3.7, -0.36), (0.16, 0.5, 0.2), split=False) for x in (-1.0, 1.0)])
    return m


def DockCleat():
    m = prop("DockCleat", 2.0)
    cleat = m.mesh(allow="islands")
    cleat.add(GALV, box((0, 0.05, 0), (1.3, 0.1, 0.5), split=False))
    cleat.add(GALV, [box((x, 0.24, 0), (0.2, 0.36, 0.2), split=False) for x in (-0.32, 0.32)])
    horn = [(-0.95, 0.5, 0), (-0.7, 0.44, 0), (-0.32, 0.42, 0), (0.32, 0.42, 0), (0.7, 0.44, 0), (0.95, 0.5, 0)]
    cleat.add(GALV, sweep(horn, 0.1, sides=8))
    return m


def DockPile():
    m = prop("DockPile", 24.0)
    pile = m.mesh(allow="islands")
    pile.add(TIMBER, cyl((0, -3.0, 0), 0.62, 18.0, seg=12))
    pile.add(TAR, cyl((0, -5.0, 0), 0.66, 5.0, seg=12))
    pile.add(SNOW, lathe([(0, 7.0), (0.3, 6.8), (0.7, 6.1), (0.7, 5.85), (0, 5.85)], seg=12))
    pile.add(STEEL, ring((0, -0.5, 0), 0.98, 0.72, 0.3, seg=16))
    pile.add(STEEL, [beam((side * 0.8, -0.5, -0.4), (side * 0.8, -0.5, -1.7), 0.2, 0.3) for side in (-1, 1)])
    pile.add(STEEL, box((0, -0.5, -1.7), (2.0, 0.34, 0.24), split=False))
    return m


def DockLamp():
    m = prop("DockLamp", 12.0)
    post = m.mesh(allow="islands")
    post.add(DARK, cyl((0, 0.2, 0), 0.34, 0.4, seg=10), rod((0, 0.3, 0), (0, 9.2, 0), 0.13, seg=8, step=1.1))
    post.add(DARK, sweep([(0, 9.1, 0), (0, 9.9, -0.1), (0, 10.3, -0.5), (0, 10.4, -1.1), (0, 10.3, -1.5)], 0.09, sides=6))
    post.add(DARK, lathe([(0, 10.42), (0.3, 10.36), (0.72, 9.98), (0.74, 9.9), (0, 9.9)], (0, 0, -1.55), seg=12))
    post.add(GALV, [ring((0, y, 0), 0.2, 0.13, 0.12, seg=10) for y in (1.4, 8.9)])
    m.mesh("Lamp", role="Lamp").add(GLOW, lathe([(0, 9.92), (0.5, 9.92), (0.4, 9.62), (0, 9.56)], (0, 0, -1.55), seg=10))
    return m


def DockPedestal():
    m = prop("DockPedestal", 5.0)
    body = m.mesh(allow="islands")
    body.add(SHELL, box((0, 1.6, 0), (0.95, 2.9, 0.8), bevel=0.1, split=False))
    body.add(BLUE, box((0, 3.12, 0), (1.05, 0.3, 0.9), bevel=0.08, split=False), box((0, 0.1, 0), (1.15, 0.2, 1.0), bevel=0.04, split=False))
    for y in (1.3, 2.0):
        body.add(DARK, box((0, y, -0.4), (0.5, 0.4, 0.08), bevel=0.02, split=False))
        body.add(BLUE, cyl((0, y, -0.45), 0.13, 0.06, axis="Z", seg=8))
    body.add(GALV, cyl((0.36, 0.8, -0.42), 0.07, 0.14, axis="Z", seg=6), cyl((0.36, 0.8, -0.52), 0.1, 0.06, axis="Z", seg=6))
    m.mesh("Lamp", role="Lamp").add(GLOW, box((0, 2.82, 0), (1.05, 0.16, 0.9), split=False))
    return m


def DockFender():
    m = prop("DockFender", 5.0)
    fender = m.mesh(allow="islands")
    profile = [(0, -3.3), (0.16, -3.28), (0.42, -3.0), (0.46, -2.6), (0.46, -1.3), (0.42, -0.9), (0.16, -0.62), (0, -0.6)]
    fender.add(SNOW, lathe(profile, (0, 0, -0.5), seg=12))
    fender.add(BLUE, [cyl((0, y, -0.5), 0.2, 0.3, seg=10) for y in (-3.34, -0.56)])
    fender.add(ROPE, sweep([(0, -0.5, -0.5), (0, -0.1, -0.46), (0, 0.06, -0.3), (0, 0.1, 0.1)], 0.045, sides=5))
    fender.add(GALV, box((0, 0.06, 0.16), (0.36, 0.12, 0.3), split=False))
    return m


def DockLadder():
    m = prop("DockLadder", 10.0)
    ladder = m.mesh(allow="islands")
    for side in (-1, 1):
        x = side * 0.62
        run = [(x, -6.2 + 0.975 * k, -0.34) for k in range(9)]
        ladder.add(GALV, sweep(run + [(x, 2.3, -0.2), (x, 2.5, 0.3), (x, 2.3, 0.8), (x, 1.15, 0.88), (x, 0.0, 0.9)], 0.085, sides=6))
        ladder.add(GALV, box((x, 0.05, 0.9), (0.34, 0.1, 0.34), split=False))
    ladder.add(GALV, [rod((-0.62, y, -0.34), (0.62, y, -0.34), 0.07, seg=6) for y in (-5.6, -4.5, -3.4, -2.3, -1.2, -0.1)])
    return m


MODELS = {
    "DockLifebuoy": DockLifebuoy,
    "DockCleat": DockCleat,
    "DockPile": DockPile,
    "DockLamp": DockLamp,
    "DockPedestal": DockPedestal,
    "DockFender": DockFender,
    "DockLadder": DockLadder,
}
