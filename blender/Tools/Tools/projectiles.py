from kit import (
    DARKMETAL,
    GRAPHITE,
    GREEN,
    OLIVE,
    PALEWOOD,
    PURPLE,
    RED,
    STEEL,
    WHITE,
    lathe,
    look,
    neon,
    place,
    prism,
    rock,
    rod,
)

WARHEAD = look("SmoothPlastic", (150, 62, 44))
ROT = look("SmoothPlastic", (200, 214, 90))
ROT_GLOW = neon((168, 255, 70))


def fins(start, length, size, thickness=0.018, count=3):
    made = []
    for i in range(count):
        fin = prism([(start, -0.012), (start + length * 0.75, size), (start + length, size), (start + length, -0.012)], thickness)
        made.append(place(fin, rot=(0, 360 * i / count + 90, 0)))
    return made


def head(radius, length, at_y, seg=8):
    return lathe([(radius * 2.0, 0.0), (radius * 1.5, length * 0.4), (0.0, length)], at=(0, at_y, 0), axis=(0, -1, 0), seg=seg)


def arrow(t):
    t.add("Handle", PALEWOOD, rod((0, 0.125, 0), (0, 1.95, 0), 0.026, seg=8))
    t.add("Head", STEEL, head(0.03, 0.14, 0.14, seg=6))
    t.add("Fletch", RED, fins(1.55, 0.36, 0.09))
    t.mark("Tip", (0, 0, 0))


def bolt(t):
    t.add("Handle", GRAPHITE, rod((0, 0.135, 0), (0, 1.3, 0), 0.032, seg=8), fins(1.0, 0.3, 0.08, thickness=0.022))
    t.add("Head", STEEL, head(0.035, 0.15, 0.15, seg=6))
    t.mark("Tip", (0, 0, 0))


def nail(t):
    t.add("Handle", STEEL, lathe([(0.0, 0.0), (0.03, 0.05), (0.03, 0.4), (0.07, 0.41), (0.07, 0.45), (0.0, 0.46)], axis=(0, 1, 0), seg=8))
    t.mark("Tip", (0, 0, 0))


def pebble(t):
    t.add("Handle", GRAPHITE, rock(0.09, seed=3, subdivisions=2, jitter=0.1))


def shell(t):
    body = lathe([(0.0, -0.05), (0.06, -0.04), (0.11, 0.05), (0.11, 0.6), (0.08, 0.66), (0.0, 0.67)], axis=(0, 1, 0), seg=12)
    t.add("Handle", OLIVE, body, fins(0.4, 0.3, 0.12, thickness=0.03, count=4))
    t.add("Warhead", WARHEAD, lathe([(0.0, -0.08), (0.13, -0.06), (0.15, 0.12), (0.12, 0.28), (0.06, 0.38), (0.0, 0.4)], at=(0, 0.02, 0), axis=(0, -1, 0), seg=12))
    t.add("Nozzle", DARKMETAL, lathe([(0.05, 0.62), (0.08, 0.64), (0.09, 0.76), (0.07, 0.78)], axis=(0, 1, 0), seg=10))
    t.mark("Tip", (0, -0.38, 0))


def harpoon_head(t):
    spear = rod((0, 0.2, 0), (0, 2.5, 0), 0.032, seg=8)
    point = lathe([(0.05, 0.0), (0.06, 0.04), (0.0, 0.26)], at=(0, 0.24, 0), axis=(0, -1, 0), seg=8)
    barbs = [place(prism([(0.22, 0.0), (0.38, 0.0), (0.44, 0.09)], 0.03), rot=(0, angle, 0)) for angle in (0, 180)]
    ring = lathe([(0.03, 2.4), (0.06, 2.42), (0.06, 2.5), (0.03, 2.52)], axis=(0, 1, 0), seg=10)
    t.add("Handle", STEEL, spear, point, barbs, ring)
    t.mark("Tip", (0, 0, 0))


def dart(t, body_look, tail_look):
    t.add("Handle", body_look, lathe([(0.035, 0.08), (0.045, 0.14), (0.045, 0.36), (0.03, 0.4), (0.0, 0.41)], axis=(0, 1, 0), seg=8))
    t.add("Tail", tail_look, fins(0.34, 0.2, 0.07, thickness=0.016, count=3))
    t.add("Needle", STEEL, rod((0, 0.0, 0), (0, 0.12, 0), 0.012, seg=6))
    t.mark("Tip", (0, 0, 0))


MODELS = {
    "Arrow": arrow,
    "Bolt": bolt,
    "Nail": nail,
    "Pebble": pebble,
    "Shell": shell,
    "HarpoonHead": harpoon_head,
    "PoisonDartShot": lambda t: dart(t, look("SmoothPlastic", (84, 52, 118)), PURPLE),
    "SleepDartShot": lambda t: dart(t, look("SmoothPlastic", (52, 92, 170)), WHITE),
    "ZombieDartShot": lambda t: dart(t, ROT, ROT_GLOW),
    "MedicineDartShot": lambda t: dart(t, WHITE, GREEN),
}
