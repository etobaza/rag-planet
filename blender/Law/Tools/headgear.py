import math

from lawkit import HEAD_AXIS, WHITE, Model, arc, dummy_origin, ease, head_curve, head_radius, loft, reshape, spin
from propkit import beam, box, cyl, prism, sphere

NAVY = (34, 44, 82)
GLOSS = (20, 20, 24)
GOLD = (212, 170, 60)
SHELL = (38, 40, 45)
STRAP = (22, 22, 25)
FRAME = (54, 57, 63)
LENS = (72, 98, 124)
SHADE = (24, 24, 27)
GAP = 0.04


def worn(name, paint, extent=2.0):
    m = Model(name, "gear", extent, scale=5.0)
    m.wear = "Head"
    m.paint = paint
    m.origin = dummy_origin("Head")
    m.near = [("Head", 0.02, 0.05)]
    m.figure = ["Head"]
    m.mark("Mount", "Head")
    m.mark("Offset", [0, 0, 0])
    return m


def lining(low, coarse=False):
    return list(reversed(head_curve(GAP, low, coarse=coarse)))


def PoliceCap():
    m = worn("PoliceCap", (255, 255, 255))
    cap = m.mesh()
    crown = spin([(0, 0.96), (0.6, 0.94), (0.8, 0.85), (0.8, 0.79), (0.69, 0.62), (0.69, 0.32)] + lining(0.32))
    cap.add(NAVY, reshape(crown, lambda p: (p.x, p.y - 0.12 * p.z * ease((p.y - 0.64) / 0.2), p.z)))
    cap.add(GLOSS, spin([(0.66, 0.35), (0.725, 0.35), (0.725, 0.55), (0.66, 0.55)], closed=True))
    inner = [(0.67 * math.sin(math.radians(a)), 0.66 - 0.67 * math.cos(math.radians(a))) for a in range(-65, 66, 13)]
    outer = [(0.69 * math.sin(math.radians(a)), 0.66 - 0.67 * math.cos(math.radians(a)) - 0.1 - 0.34 * math.cos(math.radians(a * 90 / 60))) for a in range(52, -53, -13)]
    cap.add(GLOSS, prism(inner + outer, -0.045, 0.045, axis="Y", rot=(12, 0, 0), center=(0, 0.4, -0.654), split=False))
    cap.add(GOLD, sphere((0, 0.7, -0.75), 1.0, subdiv=2, scale=(0.15, 0.17, 0.05)))
    return m


def SwatHelmet():
    m = worn("SwatHelmet", (255, 255, 255))
    helmet = m.mesh()
    helmet.add(SHELL, spin(head_curve(0.16, -0.3, coarse=True) + lining(-0.3, True)))
    pad = [(-0.07, -0.29), (0.17, -0.29), (0.23, -0.23), (0.23, 0.07), (0.17, 0.13), (-0.07, 0.13), (-0.13, 0.07), (-0.13, -0.23)]
    helmet.add(SHELL, [prism(pad, *sorted((side * 0.7, side * 0.835)), axis="X", split=False) for side in (-1, 1)])
    helmet.cut(box((0, -0.11, -0.8), (1.04, 0.72, 1.0), split=False), color=SHELL)
    helmet.add(STRAP, spin([(0.68, 0.39), (0.792, 0.4), (0.792, 0.48), (0.68, 0.49)], seg=16, closed=True))
    helmet.add(FRAME, arc([(0.725, 0.3), (0.86, 0.32), (0.86, 0.54), (0.725, 0.56)], -38, 38, 6))
    helmet.add(LENS, [arc([(0.82, 0.36), (0.9, 0.37), (0.9, 0.49), (0.82, 0.5)], side * 4, side * 32, 4) for side in (-1, 1)])
    return m


def ArmyHelmet():
    m = worn("ArmyHelmet", (86, 94, 62))
    helmet = m.mesh()
    shell = spin(head_curve(0.15, 0.24, coarse=True) + [(0.775, 0.17), (0.81, 0.12), (0.81, 0.08)] + lining(0.08, True))
    band = spin([(0.7, 0.27), (0.8, 0.28), (0.8, 0.37), (0.7, 0.38)], closed=True)
    helmet.add(WHITE, [reshape(piece, lambda p: (p.x, p.y - 0.27 * p.z * max(0.0, min(1.0, (0.34 - p.y) / 0.32)), p.z)) for piece in (shell, band)])
    for side in (-1, 1):
        rings = []
        for y in (0.12, -0.15, -0.36, -0.5):
            near, far = side * (head_radius(y) + GAP), side * (head_radius(y) + GAP + 0.035)
            rings.append([(near, y, z) for z in (-0.054, 0.066)] + [(far, y, z) for z in (0.066, -0.054)])
        helmet.add(WHITE, loft(rings))
    chin = [(head_radius(-0.5) + GAP, -0.5), (head_radius(-0.5) + GAP + 0.035, -0.5), (head_radius(-0.44) + GAP + 0.035, -0.44), (head_radius(-0.44) + GAP, -0.44)]
    helmet.add(WHITE, arc(chin, -90, 90, 8))
    m.near += [("UpperTorso", 0.02, None)]
    return m


def Beret():
    m = worn("Beret", (255, 255, 255))
    beret = m.mesh()
    body = spin([(0, 0.8), (0.5, 0.8), (0.82, 0.74), (0.9, 0.64), (0.82, 0.55), (0.69, 0.5), (0.69, 0.34)] + lining(0.34))

    def slouch(p):
        if math.hypot(p.x, p.z - HEAD_AXIS[2]) < 0.66 and p.y < 0.7:
            return p
        t = ease((p.y - 0.52) / 0.1)
        x = p.x + t * (0.16 + 0.22 * max(p.x, 0.0))
        return (x, p.y - t * 0.3 * ease(max(x, 0.0) / 1.1) + t * 0.04 * ease(max(-x, 0.0) / 0.7), p.z)

    beret.add(NAVY, reshape(body, slouch))
    beret.add(NAVY, cyl((0.16, 0.8, 0), 0.05, 0.14, seg=6))
    beret.add(GOLD, sphere((-0.306, 0.42, -0.651), 1.0, subdiv=2, scale=(0.1, 0.11, 0.07)))
    return m


def Beanie():
    m = worn("Beanie", (34, 34, 38))
    beanie = m.mesh()
    beanie.add(WHITE, spin([(0, 0.8), (0.3, 0.77), (0.52, 0.68), (0.65, 0.54), (0.69, 0.38), (0.69, 0.2)] + lining(0.2)))
    beanie.add(WHITE, spin([(0.66, 0.2), (0.735, 0.2), (0.74, 0.4), (0.66, 0.43)], closed=True))
    return m


def Balaclava():
    m = worn("Balaclava", (28, 28, 31))
    m.clear = ((-0.36, 0.36), (0.06, 0.24))
    m.near = [("Head", 0.03, 0.05)]
    hood = m.mesh()
    hood.add(WHITE, spin(head_curve(0.095, -0.5, coarse=True) + list(reversed(head_curve(0.05, -0.5, coarse=True)))))
    hood.cut(box((0, 0.15, -0.8), (0.92, 0.26, 1.0), split=False))
    return m


def Bandana():
    m = worn("Bandana", (150, 30, 34))
    m.clear = ((-0.36, 0.36), (0.1, 0.24))
    m.figure = ["Head", "UpperTorso"]
    m.near += [("UpperTorso", 0.02, None)]
    cloth = m.mesh()
    cloth.add(WHITE, spin(head_curve(0.085, -0.36, 0.02) + list(reversed(head_curve(GAP, -0.36, 0.02))), closed=True))
    drape = []
    for index in range(9):
        angle = -44 + 11 * index
        low = -0.3 - 0.58 * (1 - abs(angle) / 44)
        c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        drape.append([(r * s, y, 0.006 - r * c) for r, y in ((0.66, -0.28), (0.71, -0.28), (0.71, low - 0.02), (0.66, low - 0.02))])
    cloth.add(WHITE, loft(drape))
    cloth.add(WHITE, box((0, -0.17, 0.73), (0.26, 0.2, 0.18), bevel=0.04, split=False))
    cloth.add(WHITE, [beam((side * 0.06, -0.17, 0.75), (side * 0.28, -0.6, 0.84), 0.14, 0.05) for side in (-1, 1)])
    return m


def Shades():
    m = worn("Shades", (255, 255, 255))
    m.clear = ((-0.36, 0.36), (-0.42, -0.06))
    glasses = m.mesh()
    glasses.add(SHADE, [arc([(0.645, -0.02), (0.69, 0), (0.69, 0.22), (0.645, 0.24)], side * 6, side * 42, 4) for side in (-1, 1)])
    glasses.add(SHADE, arc([(0.65, 0.1), (0.68, 0.1), (0.68, 0.17), (0.65, 0.17)], -8, 8, 2))
    glasses.add(SHADE, [arc([(0.648, 0.13), (0.678, 0.13), (0.678, 0.19), (0.648, 0.19)], side * 40, side * 98, 6) for side in (-1, 1)])
    return m


MODELS = {
    "PoliceCap": PoliceCap,
    "SwatHelmet": SwatHelmet,
    "ArmyHelmet": ArmyHelmet,
    "Beret": Beret,
    "Beanie": Beanie,
    "Balaclava": Balaclava,
    "Bandana": Bandana,
    "Shades": Shades,
}
