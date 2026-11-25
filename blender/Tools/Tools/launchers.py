import math

from kit import (
    DARKMETAL,
    DARKWOOD,
    FABRIC,
    GRAPHITE,
    GREEN,
    GUNMETAL,
    LEATHER,
    NAVY,
    OLIVE,
    ORANGE,
    PALEWOOD,
    PURPLE,
    RUBBER,
    STEEL,
    WHITE,
    WOOD,
    YELLOW,
    bezier,
    box,
    glass,
    lathe,
    look,
    neon,
    place,
    prism,
    rod,
    rock,
    torus,
    tube,
    wrap,
)

TUBE_OLIVE = look("SmoothPlastic", (104, 112, 70))
BAND = look("Rubber", (196, 92, 48))
VENOM = glass((96, 230, 120), 0.3)
SLEEP = look("SmoothPlastic", (52, 92, 170))
ROT = look("SmoothPlastic", (92, 98, 60))
ROT_GLOW = neon((168, 255, 70))
MEDIC_GLASS = glass((150, 220, 255), 0.35)


def grip(look_, top=0.06, bottom=-0.44, front=-0.12, back=0.1, rake=0.1, depth=0.19):
    outline = [(front, top), (back, top), (back + rake, bottom), (front + rake - 0.02, bottom - 0.02)]
    return prism(outline, depth, bevel=0.03, segments=2)


def trigger(y=-0.2, z=0.04):
    return prism([(y, z + 0.04), (y + 0.01, z - 0.03), (y - 0.03, z - 0.1), (y - 0.06, z - 0.09), (y - 0.035, z - 0.03), (y - 0.04, z + 0.04)], 0.05)


def guard(y=-0.2, z=0.04, scale=1.0):
    path = [(0, y + 0.13 * scale, z), (0, y + 0.1 * scale, z - 0.1 * scale), (0, y - 0.02 * scale, z - 0.16 * scale), (0, y - 0.13 * scale, z - 0.14 * scale), (0, y - 0.17 * scale, z - 0.04 * scale), (0, y - 0.17 * scale, z + 0.03)]
    return tube(path, 0.022, seg=8)


def dart(start, length, z, radius=0.028, fletch=0.09, x=0.0):
    tail = start + length
    shaft = rod((x, tail - 0.04, z), (x, start, z), radius, seg=8)
    tip = lathe([(radius * 0.8, -0.03), (radius * 1.1, 0.02), (radius * 0.6, 0.12), (0.0, 0.2)], at=(x, start, z), axis=(0, -1, 0), seg=8)
    fins = []
    for angle in ((45, 135) if fletch else ()):
        fin = prism([(tail - 0.22, 0.0), (tail - 0.02, -fletch), (tail + 0.02, -fletch), (tail - 0.02, 0.0), (tail + 0.02, fletch), (tail - 0.02, fletch)], 0.018)
        fins.append(place(fin, at=(x, 0, z), rot=(0, angle, 0)))
    return [shaft, tip] + fins


def nail_gun(t):
    t.add("Handle", RUBBER, grip(RUBBER, top=0.1, bottom=-0.42, front=-0.1, back=0.12), trigger(-0.2, 0.06))
    housing = prism([(-0.7, 0.06), (-0.7, 0.44), (-0.52, 0.52), (0.14, 0.52), (0.3, 0.42), (0.3, 0.14), (0.16, 0.06)], 0.3, bevel=0.04, segments=2)
    drum = lathe([(0.16, -0.62), (0.21, -0.6), (0.23, -0.5), (0.23, -0.12), (0.2, -0.04), (0.14, -0.02)], at=(0, 0, 0.3), axis=(0, 1, 0), seg=14)
    t.add("Body", YELLOW, housing, place(drum, at=(0, -0.42, 0.0)))
    nose = box((0.12, 0.3, 0.16), at=(0, -1.12, 0.22), bevel=0.02)
    tip = box((0.06, 0.12, 0.1), at=(0, -1.3, 0.22), bevel=0.01)
    magazine = box((0.11, 1.12, 0.12), at=(0, -0.48, -0.16), rot=(-26, 0, 0), bevel=0.02)
    fitting = rod((0, 0.14, -0.4), (0, 0.3, -0.5), 0.05, seg=10)
    cap = lathe([(0.0, 0.5), (0.12, 0.5), (0.13, 0.56), (0.08, 0.6), (0.0, 0.61)], seg=12, at=(0, -0.2, 0))
    t.add("Metal", STEEL, nose, tip, magazine, fitting, cap)
    t.mark("Muzzle", (0, -1.36, 0.22)).mark("Sight", (0, 0.05, 0.62))


def rocket(t):
    profile = [(0.25, -1.95), (0.27, -1.9), (0.27, -1.78), (0.23, -1.72), (0.22, 1.2), (0.25, 1.3), (0.33, 1.75), (0.35, 1.95), (0.32, 2.0)]
    tube_ = lathe(profile, at=(0, 0, 0.42), axis=(0, 1, 0), seg=16)
    sight = box((0.08, 0.16, 0.22), at=(0.24, -0.35, 0.68), bevel=0.02)
    t.add("Body", TUBE_OLIVE, tube_, sight)
    t.cut("Body", rod((0, -2.1, 0.42), (0, -1.55, 0.42), 0.19, seg=16), rod((0, 2.1, 0.42), (0, 1.6, 0.42), 0.27, seg=16))
    bands = [lathe([(0.24, y - 0.07), (0.3, y - 0.045), (0.3, y + 0.045), (0.24, y + 0.07)], at=(0, 0, 0.42), axis=(0, 1, 0), seg=16) for y in (-1.2, 0.0, 0.9)]
    front = grip(RUBBER, top=0.26, bottom=-0.42, front=-0.11, back=0.1)
    rear = grip(RUBBER, top=0.26, bottom=-0.36, front=-0.85, back=-0.65, rake=0.08)
    pad = box((0.22, 0.6, 0.14), at=(0, 0.75, 0.2), bevel=0.04)
    t.add("Handle", RUBBER, front, rear, pad, trigger(-0.2, 0.08), place(bands[0], at=(0, 0, 0)), bands[1], bands[2])
    lens = box((0.05, 0.12, 0.12), at=(0.24, -0.43, 0.72), bevel=0.01)
    t.add("Lens", glass((120, 186, 255), 0.25), lens)
    warhead = lathe([(0.12, 1.65), (0.15, 1.95), (0.16, 2.1), (0.13, 2.28), (0.07, 2.42), (0.0, 2.48)], at=(0, 0, 0.42), axis=(0, -1, 0), seg=14)
    t.add("Ammo", look("SmoothPlastic", (150, 62, 44)), warhead, keep=True)
    t.mark("Muzzle", (0, -2.0, 0.42)).mark("Back", (0, 2.0, 0.42), forward=(0, 1, 0)).mark("Sight", (0.24, -0.25, 0.85))
    t.mark("Support", (0, -0.75, -0.05))


def limb_points(side):
    return [(x, -1.05 + 0.28 * (abs(x) / 0.85) ** 2) for x in [side * 0.85 * i / 6 for i in range(7)]]


def crossbow(t):
    stock = prism(
        [(1.0, -0.28), (1.0, 0.24), (0.72, 0.24), (0.35, 0.18), (0.15, 0.26), (-1.15, 0.26), (-1.15, 0.13), (-0.25, 0.1), (0.15, 0.06), (0.5, -0.02), (0.78, -0.22)],
        0.2,
        bevel=0.03,
        segments=2,
    )
    t.add("Body", WOOD, stock)
    t.add("Handle", RUBBER, grip(RUBBER, top=0.12, bottom=-0.4), trigger(-0.2, 0.08), box((0.24, 0.1, 0.56), at=(0, 1.02, -0.02), bevel=0.03))
    band = [(x, y - 0.05) for x, y in limb_points(1)] + [(x, y + 0.05) for x, y in reversed(limb_points(1))]
    right = [(x, y - 0.05) for x, y in limb_points(-1)] + [(x, y + 0.05) for x, y in reversed(limb_points(-1))]
    riser = box((0.34, 0.24, 0.32), at=(0, -1.08, 0.2), bevel=0.03)
    stirrup = tube([(0.12, -1.1, 0.2), (0.15, -1.42, 0.2), (0.0, -1.5, 0.2), (-0.15, -1.42, 0.2), (-0.12, -1.1, 0.2)], 0.03, seg=8)
    t.add("Limbs", DARKMETAL, prism(band, 0.08, plane="XY", at=(0, 0, 0.22)), prism(right, 0.08, plane="XY", at=(0, 0, 0.22)), riser, stirrup)
    t.add("Limbs", DARKMETAL, box((0.1, 0.16, 0.1), at=(0, 0.05, 0.33), bevel=0.02))
    tips = [(0.78, -0.81, 0.22), (-0.78, -0.81, 0.22)]
    string = [tube([tips[0], (0.0, 0.03, 0.33)], 0.025, seg=6), tube([tips[1], (0.0, 0.03, 0.33)], 0.025, seg=6)]
    t.add("String", look("Fabric", (60, 58, 54)), string, slide=(0, -0.62, 0))
    t.add("Ammo", GRAPHITE, dart(-1.45, 1.3, 0.28, radius=0.03, fletch=0.08), keep=True)
    t.mark("Muzzle", (0, -1.6, 0.28)).mark("Sight", (0, 0.12, 0.45)).mark("Support", (0, -0.6, 0.06))


def bow(t):
    riser = prism([(0.05, -0.62), (0.14, -0.3), (0.13, 0.3), (0.05, 0.62), (-0.06, 0.6), (-0.07, 0.12), (0.0, 0.08), (0.0, -0.12), (-0.09, -0.3), (-0.05, -0.6)], 0.16, bevel=0.03)
    t.add("Riser", DARKWOOD, riser)
    t.add("Handle", LEATHER, wrap(-0.26, 0.2, 0.12, 3, seg=8, at=(0, 0.06, 0)))
    limbs = []
    for sign in (1, -1):
        points = bezier((0, 0.02, 0.5 * sign), (0, 0.18, 1.05 * sign), (0, 0.42, 1.45 * sign), (0, 0.3, 1.78 * sign), 7)
        limb = tube(points, 0.06, seg=8, radii=[0.08, 0.075, 0.068, 0.06, 0.052, 0.045, 0.04, 0.036])
        limbs.append(place(limb, scale=(1.5, 1.0, 1.0)))
    t.add("Limbs", WOOD, limbs)
    t.add("String", look("Fabric", (232, 226, 210)), rod((0, 0.33, -1.72), (0, 0.33, 1.72), 0.022, seg=6), slide=(0, 0.5, 0))
    t.add("Ammo", PALEWOOD, dart(-1.55, 1.95, 0.0, radius=0.026, fletch=0.08, x=0.07), keep=True)
    t.mark("Muzzle", (0.07, -1.7, 0.0)).mark("Support", (0, 0.36, 0.0), forward=(0, -1, 0))


def harpoon(t):
    barrel = lathe([(0.09, 0.42), (0.1, 0.36), (0.09, 0.28), (0.085, -1.6), (0.11, -1.62), (0.11, -1.86), (0.08, -1.9)], at=(0, 0, 0.26), axis=(0, 1, 0), seg=12)
    head = box((0.2, 0.22, 0.3), at=(0, -1.78, 0.34), bevel=0.04)
    body = prism([(-0.45, 0.08), (-0.45, 0.24), (0.55, 0.24), (0.7, 0.12), (0.7, -0.08), (0.42, -0.1), (0.15, 0.06)], 0.18, bevel=0.03)
    t.add("Body", GUNMETAL, barrel, head, body)
    t.add("Handle", RUBBER, grip(RUBBER, top=0.1, bottom=-0.42), trigger(-0.2, 0.06), box((0.2, 0.14, 0.4), at=(0, 0.74, 0.02), bevel=0.03))
    reel = lathe([(0.0, -0.17), (0.2, -0.17), (0.21, -0.14), (0.12, -0.12), (0.12, 0.12), (0.21, 0.14), (0.2, 0.17), (0.0, 0.17)], at=(0.0, -0.55, -0.12), axis=(1, 0, 0), seg=14)
    arm = box((0.08, 0.1, 0.24), at=(0, -0.55, 0.08), bevel=0.02)
    t.add("Reel", ORANGE, reel, arm)
    t.add("Line", look("Fabric", (214, 190, 140)), lathe([(0.0, -0.11), (0.155, -0.11), (0.165, -0.06), (0.165, 0.06), (0.155, 0.11), (0.0, 0.11)], at=(0.0, -0.55, -0.12), axis=(1, 0, 0), seg=14))
    spear = rod((0, 0.25, 0.46), (0, -2.25, 0.46), 0.032, seg=8)
    point = lathe([(0.05, 0.0), (0.06, 0.04), (0.0, 0.26)], at=(0, -2.22, 0.46), axis=(0, -1, 0), seg=8)
    barbs = [prism([(-2.28, 0.0), (-2.12, 0.0), (-2.06, 0.09)], 0.03, at=(0, 0, 0.46), rot=(0, angle, 0)) for angle in (0, 180)]
    t.add("Ammo", STEEL, spear, point, barbs, keep=True)
    t.mark("Muzzle", (0, -2.48, 0.46)).mark("Sight", (0, 0.3, 0.55)).mark("Support", (0, -1.05, 0.12))


def slingshot(t):
    frame = [
        tube([(0, 0, -0.46), (0, 0, 0.16)], 0.06, seg=10),
        tube(bezier((0, 0, 0.1), (0, 0, 0.3), (0.3, 0, 0.36), (0.34, 0, 0.66), 5), 0.06, seg=10),
        tube(bezier((0, 0, 0.1), (0, 0, 0.3), (-0.3, 0, 0.36), (-0.34, 0, 0.66), 5), 0.06, seg=10),
    ]
    t.add("Body", WOOD, frame, lathe([(0.0, -0.56), (0.07, -0.55), (0.09, -0.5), (0.075, -0.45)], seg=10))
    t.add("Handle", RUBBER, wrap(-0.42, 0.1, 0.095, 3, seg=10))
    bands = [tube([(0.34, 0.02, 0.6), (0.1, 0.3, 0.56)], 0.03, seg=6), tube([(-0.34, 0.02, 0.6), (-0.1, 0.3, 0.56)], 0.03, seg=6)]
    pouch = box((0.26, 0.08, 0.18), at=(0, 0.32, 0.56), bevel=0.02)
    t.add("String", BAND, bands, pouch, slide=(0, 0.4, 0))
    t.add("Ammo", GRAPHITE, rock(0.085, at=(0, 0.25, 0.56), seed=3), keep=True)
    t.mark("Muzzle", (0, -0.05, 0.6)).mark("Support", (0, 0.34, 0.56), forward=(0, -1, 0))


def poison_dart(t):
    body = prism([(-0.55, 0.12), (-0.55, 0.32), (-0.2, 0.38), (0.22, 0.38), (0.26, 0.2), (0.14, 0.08), (-0.1, 0.06)], 0.2, bevel=0.03, segments=2)
    t.add("Body", look("SmoothPlastic", (84, 52, 118)), body)
    t.add("Handle", RUBBER, grip(RUBBER, top=0.1, bottom=-0.4), trigger(-0.2, 0.08), guard(-0.2, 0.08))
    barrel = lathe([(0.05, 0.5), (0.045, 0.95), (0.065, 0.97), (0.065, 1.05), (0.045, 1.07)], at=(0, 0, 0.24), axis=(0, -1, 0), seg=10)
    collar = lathe([(0.1, 0.36), (0.12, 0.38), (0.12, 0.42), (0.1, 0.44)], at=(0, -0.08, 0.0), seg=12)
    t.add("Metal", STEEL, barrel, collar)
    t.add("Canister", VENOM, lathe([(0.0, 0.4), (0.09, 0.41), (0.1, 0.46), (0.1, 0.62), (0.08, 0.67), (0.0, 0.68)], at=(0, -0.08, 0.0), seg=12))
    t.add("Ammo", PURPLE, dart(-1.12, 0.5, 0.24, radius=0.022, fletch=0), keep=True)
    t.mark("Muzzle", (0, -1.36, 0.24)).mark("Tip", (0, -1.4, 0.24)).mark("Sight", (0, 0.15, 0.46))


def sleep_dart(t):
    body = prism([(-0.45, 0.1), (-0.45, 0.36), (0.3, 0.36), (0.34, 0.22), (0.2, 0.06), (-0.12, 0.06)], 0.19, bevel=0.03, segments=2)
    t.add("Body", SLEEP, body)
    t.add("Handle", RUBBER, grip(RUBBER, top=0.1, bottom=-0.42), trigger(-0.2, 0.08), guard(-0.2, 0.08))
    barrel = lathe([(0.055, 0.4), (0.05, 1.3), (0.07, 1.32), (0.07, 1.42), (0.05, 1.44)], at=(0, 0, 0.27), axis=(0, -1, 0), seg=12)
    co2 = lathe([(0.0, -0.1), (0.05, -0.09), (0.065, -0.04), (0.065, 0.55), (0.04, 0.62), (0.0, 0.63)], at=(0, -0.42, 0.06), axis=(0, -1, 0), seg=12)
    sight = box((0.06, 0.16, 0.1), at=(0, 0.1, 0.4), bevel=0.015)
    t.add("Metal", STEEL, barrel, co2, sight)
    t.add("Ammo", WHITE, dart(-1.48, 0.55, 0.27, radius=0.022, fletch=0), keep=True)
    t.mark("Muzzle", (0, -1.46, 0.27)).mark("Tip", (0, -1.75, 0.27)).mark("Sight", (0, 0.1, 0.48))


def zombie_dart(t):
    body = prism([(-0.62, 0.06), (-0.62, 0.4), (-0.4, 0.46), (0.28, 0.46), (0.34, 0.3), (0.3, 0.08), (0.12, 0.02), (-0.15, 0.02)], 0.26, bevel=0.04, segments=2)
    t.add("Body", ROT, body)
    t.cut("Body", box((0.4, 0.42, 0.14), at=(0, -0.2, 0.26)))
    t.add("Handle", RUBBER, grip(RUBBER, top=0.06, bottom=-0.42, depth=0.21), trigger(-0.2, 0.04))
    t.add("Vial", ROT_GLOW, rod((0, 0.02, 0.26), (0, -0.42, 0.26), 0.055, seg=10))
    barrel = lathe([(0.06, 0.55), (0.055, 0.95), (0.08, 0.97), (0.08, 1.06), (0.055, 1.08)], at=(0, 0, 0.27), axis=(0, -1, 0), seg=10)
    rivets = [rod((side * 0.1, y, 0.36), (side * 0.18, y, 0.36), 0.028, seg=8) for side in (1, -1) for y in (-0.5, 0.18)]
    t.add("Metal", DARKMETAL, barrel, rivets)
    t.add("Ammo", look("SmoothPlastic", (200, 214, 90)), dart(-1.14, 0.64, 0.27, radius=0.024, fletch=0), keep=True)
    t.mark("Muzzle", (0, -1.1, 0.27)).mark("Tip", (0, -1.42, 0.27)).mark("Sight", (0, 0.15, 0.54))


def medicine_dart(t):
    shell = lathe([(0.06, -0.62), (0.14, -0.6), (0.19, -0.5), (0.2, -0.1), (0.19, 0.2), (0.14, 0.3), (0.06, 0.32)], at=(0, 0, 0.28), axis=(0, 1, 0), seg=14)
    t.add("Body", WHITE, shell, place(grip(WHITE, top=0.14, bottom=-0.4), at=(0, 0, 0)))
    t.add("Handle", GREEN, box((0.26, 0.16, 0.36), at=(0, 0.07, -0.2), rot=(-11, 0, 0), bevel=0.03), trigger(-0.22, 0.1))
    t.add("Handle", GREEN, lathe([(0.21, -0.37), (0.235, -0.35), (0.235, -0.23), (0.21, -0.21)], at=(0, 0, 0.28), axis=(0, 1, 0), seg=14))
    t.add("Chamber", MEDIC_GLASS, lathe([(0.0, 0.0), (0.07, 0.01), (0.085, 0.05), (0.085, 0.3), (0.07, 0.34), (0.0, 0.35)], at=(0, -0.1, 0.42), axis=(0, 1, 0), seg=12))
    t.add("Metal", STEEL, lathe([(0.05, 0.6), (0.045, 0.9), (0.06, 0.92), (0.06, 0.98), (0.045, 1.0)], at=(0, 0, 0.28), axis=(0, -1, 0), seg=10))
    t.add("Ammo", GREEN, dart(-1.05, 0.5, 0.28, radius=0.022, fletch=0), keep=True)
    t.mark("Muzzle", (0, -1.0, 0.28)).mark("Tip", (0, -1.33, 0.28)).mark("Sight", (0, 0.2, 0.5))


MODELS = {
    "NailGun": nail_gun,
    "Rocket": rocket,
    "Crossbow": crossbow,
    "Bow": bow,
    "Harpoon": harpoon,
    "Slingshot": slingshot,
    "PoisonDart": poison_dart,
    "SleepDart": sleep_dart,
    "ZombieDart": zombie_dart,
    "MedicineDart": medicine_dart,
}
