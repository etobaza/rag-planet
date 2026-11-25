import math

from kit import (
    BLUE,
    DARKMETAL,
    GRAPHITE,
    GREEN,
    LIGHTGREY,
    ORANGE,
    RUBBER,
    STEEL,
    WHITE,
    YELLOW,
    arc,
    box,
    glass,
    lathe,
    look,
    neon,
    prism,
    rod,
    tube,
)

GAUZE = look("Fabric", (236, 226, 204))
KIT_GREEN = look("SmoothPlastic", (46, 150, 92))
PULSE = neon((90, 255, 160))
ANTIDOTE = neon((120, 255, 120))
CLEAR = glass((220, 236, 244), 0.4)
AMBER = glass((255, 196, 90), 0.3)
GOO = look("SmoothPlastic", (122, 38, 196))
POUCH = look("Fabric", (48, 66, 118))
THREAD = look("Fabric", (232, 232, 236))


def ribbon(points, half):
    count = len(points)
    left, right = [], []
    for i, (x, z) in enumerate(points):
        a = points[max(0, i - 1)]
        b = points[min(count - 1, i + 1)]
        normals = []
        for start, end in ((a, (x, z)), ((x, z), b)):
            dx, dz = end[0] - start[0], end[1] - start[1]
            length = math.hypot(dx, dz)
            if length > 1e-9:
                normals.append((-dz / length, dx / length))
        nx = sum(n[0] for n in normals)
        nz = sum(n[1] for n in normals)
        size = math.hypot(nx, nz)
        nx, nz = nx / size, nz / size
        scale = half / max(0.3, nx * normals[0][0] + nz * normals[0][1])
        left.append((x + nx * scale, z + nz * scale))
        right.append((x - nx * scale, z - nz * scale))
    return left + list(reversed(right))


def bandage(t):
    roll = lathe([(0.0, -0.15), (0.21, -0.15), (0.225, -0.135), (0.225, 0.135), (0.21, 0.15), (0.0, 0.15)], seg=18)
    flap = prism([(0.12, -0.1), (0.2, -0.16), (0.36, 0.02), (0.4, 0.22), (0.36, 0.3), (0.34, 0.22), (0.3, 0.05)], 0.27, plane="XY")
    t.add("Handle", GAUZE, roll, flap)
    t.cut("Handle", rod((0, 0, -0.3), (0, 0, 0.3), 0.075, seg=12))
    clip = box((0.1, 0.1, 0.33), at=(0.38, 0.22, 0.0), rot=(0, 0, 25), bevel=0.015)
    t.add("Clip", STEEL, clip)


def splint(t):
    boards = [box((0.3, 0.07, 1.3), at=(0, y, 0.4), bevel=0.025, segments=2) for y in (0.0, -0.26)]
    t.add("Handle", look("SmoothPlastic", (236, 120, 40)), boards)
    straps = []
    for z in (-0.05, 0.45, 0.9):
        straps.append(box((0.36, 0.42, 0.1), at=(0, -0.13, z), bevel=0.02))
    t.add("Straps", RUBBER, straps)
    t.cut("Straps", [box((0.26, 0.3, 0.2), at=(0, -0.13, z)) for z in (-0.05, 0.45, 0.9)])
    t.add("Buckles", STEEL, [box((0.14, 0.06, 0.12), at=(0, 0.23, z), bevel=0.015) for z in (-0.05, 0.45, 0.9)])


def medkit(t):
    t.hold(thumb=(1, 0, 0), fingers=(0, 0, -1))
    case = box((1.1, 0.42, 0.78), at=(0, 0, -0.56), bevel=0.06, segments=2)
    t.add("Body", KIT_GREEN, case)
    crosses = []
    for y in (-0.23, 0.23):
        crosses.append(box((0.4, 0.06, 0.13), at=(0, y, -0.56), bevel=0.012))
        crosses.append(box((0.13, 0.06, 0.4), at=(0, y, -0.56), bevel=0.012))
    t.add("Cross", WHITE, crosses)
    bar = rod((-0.22, 0, 0.0), (0.22, 0, 0.0), 0.075, seg=10)
    posts = [rod((x, 0, 0.02), (x, 0, -0.2), 0.06, seg=8) for x in (-0.24, 0.24)]
    guards = [box((0.16, 0.48, 0.16), at=(x, 0, z), bevel=0.03) for x in (-0.52, 0.52) for z in (-0.2, -0.92)]
    t.add("Handle", RUBBER, bar, posts, guards)
    t.add("Latches", STEEL, [box((0.1, 0.06, 0.14), at=(x, -0.22, -0.26), bevel=0.015) for x in (-0.3, 0.3)])


def defibrillator(t):
    t.hold(thumb=(1, 0, 0), fingers=(0, 0, -1))
    unit = box((0.82, 0.42, 0.56), at=(0, 0, -0.5), bevel=0.06, segments=2)
    t.add("Body", YELLOW, unit)
    bezel = box((0.52, 0.06, 0.32), at=(0, -0.22, -0.46), bevel=0.02)
    bar = rod((-0.2, 0, 0.0), (0.2, 0, 0.0), 0.07, seg=10)
    posts = [rod((x, 0, 0.02), (x, 0, -0.24), 0.055, seg=8) for x in (-0.22, 0.22)]
    cords = [tube([(sign * 0.36, 0.1, -0.7), (sign * 0.5, 0.14, -0.82), (sign * 0.56, 0.06, -0.7)], 0.03, seg=6) for sign in (1, -1)]
    t.add("Handle", RUBBER, bezel, bar, posts, cords)
    line = ribbon([(-0.2, -0.46), (-0.08, -0.46), (-0.05, -0.36), (-0.01, -0.58), (0.03, -0.4), (0.06, -0.46), (0.2, -0.46)], 0.018)
    t.add("Screen", PULSE, prism(line, 0.05, plane="XZ", at=(0, -0.26, 0)), keep=True)
    paddles = []
    for sign in (1, -1):
        plate = box((0.08, 0.36, 0.3), at=(sign * 0.45, 0, -0.52), bevel=0.03)
        grip = rod((sign * 0.48, 0, -0.42), (sign * 0.58, 0, -0.42), 0.05, seg=8)
        knob = box((0.14, 0.12, 0.2), at=(sign * 0.6, 0, -0.42), bevel=0.03)
        paddles += [plate, grip, knob]
    t.add("Paddles", LIGHTGREY, paddles, keep=True)
    t.mark("Tip", (0.41, 0, -0.52), forward=(-1, 0, 0), up=(0, 0, 1))


def adrenaline(t):
    barrel = lathe([(0.0, -0.36), (0.1, -0.36), (0.1, -0.13), (0.06, -0.13), (0.06, 0.03), (0.1, 0.03), (0.1, 0.36), (0.07, 0.4), (0.0, 0.41)], seg=14)
    t.add("Handle", LIGHTGREY, barrel)
    t.add("Window", AMBER, lathe([(0.0, -0.14), (0.085, -0.14), (0.085, 0.04), (0.0, 0.04)], seg=14))
    t.add("Cap", ORANGE, lathe([(0.0, -0.56), (0.07, -0.56), (0.11, -0.52), (0.115, -0.34), (0.0, -0.34)], seg=14))
    t.add("Safety", BLUE, lathe([(0.0, 0.38), (0.06, 0.38), (0.075, 0.44), (0.06, 0.52), (0.0, 0.53)], seg=12))
    t.mark("Tip", (0, 0, -0.56), forward=(0, 0, -1), up=(0, -1, 0))


def antidote(t):
    t.add("Handle", CLEAR, lathe([(0.0, -0.3), (0.09, -0.3), (0.095, -0.27), (0.095, 0.3), (0.0, 0.3)], seg=14))
    t.add("Liquid", ANTIDOTE, lathe([(0.0, -0.26), (0.055, -0.26), (0.055, 0.1), (0.0, 0.1)], seg=12))
    flange = box((0.38, 0.12, 0.05), at=(0, 0, 0.3), bevel=0.015)
    plunger = rod((0, 0, 0.16), (0, 0, 0.56), 0.035, seg=8)
    stopper = lathe([(0.0, 0.1), (0.06, 0.1), (0.06, 0.18), (0.0, 0.18)], seg=12)
    thumb = lathe([(0.0, 0.54), (0.11, 0.54), (0.12, 0.57), (0.11, 0.6), (0.0, 0.6)], seg=12)
    t.add("Plunger", WHITE, flange, plunger, thumb)
    t.add("Stopper", RUBBER, stopper)
    hub = lathe([(0.0, -0.42), (0.03, -0.42), (0.06, -0.33), (0.06, -0.28), (0.0, -0.28)], seg=10)
    needle = rod((0, 0, -0.4), (0, 0, -0.66), 0.018, 0.01, seg=6)
    t.add("Needle", STEEL, hub, needle)
    t.mark("Tip", (0, 0, -0.66), forward=(0, 0, -1), up=(0, -1, 0))


def prosthetic(t):
    socket = lathe([(0.17, -0.2), (0.21, -0.16), (0.24, 0.1), (0.25, 0.18), (0.22, 0.22)], axis=(0, 1, 0), seg=14)
    t.add("Handle", GRAPHITE, socket)
    t.cut("Handle", lathe([(0.0, 0.0), (0.18, 0.0), (0.2, 0.3), (0.0, 0.3)], at=(0, 0.06, 0), axis=(0, 1, 0), seg=14))
    plates = [prism([(-0.15, -0.14), (-0.15, 0.12), (-0.95, 0.1), (-0.95, -0.12)], 0.06, at=(x, 0, 0), bevel=0.015) for x in (0.13, -0.13)]
    palm = box((0.3, 0.2, 0.24), at=(0, -1.15, 0), bevel=0.04)
    t.add("Plates", LIGHTGREY, plates, palm)
    spine = rod((0, -0.1, -0.03), (0, -1.05, -0.03), 0.06, seg=10)
    piston = [rod((0, -0.25, 0.14), (0, -0.62, 0.14), 0.05, seg=8), rod((0, -0.55, 0.14), (0, -0.92, 0.14), 0.028, seg=8)]
    fingers = []
    for x, z in ((0.09, 0.03), (-0.09, 0.03), (0.0, -0.08)):
        bend = -1 if z < 0 else 1
        fingers.append(tube([(x, -1.2, z), (x, -1.42, z + 0.02 * bend), (x, -1.58, z + 0.1 * bend)], 0.04, seg=6))
    t.add("Metal", DARKMETAL, spine, piston, fingers)
    joints = [lathe([(0.0, -0.22), (0.14, -0.22), (0.15, -0.2), (0.15, 0.2), (0.14, 0.22), (0.0, 0.22)], at=(0, -1.0, 0), axis=(1, 0, 0), seg=14)]
    joints.append(lathe([(0.0, -0.1), (0.07, -0.1), (0.07, 0.1), (0.0, 0.1)], at=(0, -0.25, 0.14), axis=(1, 0, 0), seg=10))
    t.add("Joints", ORANGE, joints)
    t.mark("Tip", (0, -1.58, 0.0))


def burn_gel(t):
    can = lathe([(0.0, -0.42), (0.15, -0.42), (0.17, -0.39), (0.17, 0.22), (0.13, 0.3), (0.06, 0.33), (0.0, 0.34)], seg=16)
    t.add("Handle", BLUE, can)
    band = lathe([(0.0, -0.12), (0.2, -0.12), (0.2, 0.02), (0.0, 0.02)], seg=16)
    head = lathe([(0.0, 0.3), (0.08, 0.3), (0.09, 0.44), (0.07, 0.48), (0.0, 0.49)], seg=12)
    nozzle = rod((0, 0.0, 0.43), (0, -0.14, 0.43), 0.03, seg=8)
    t.add("Cap", WHITE, band, head, nozzle)
    t.mark("Muzzle", (0, -0.14, 0.43))


def stitch_kit(t):
    t.hold(thumb=(1, 0, 0), fingers=(0, 0, -1))
    pouch = box((0.72, 0.26, 0.46), at=(0, 0, -0.38), bevel=0.08, segments=2)
    loop = tube([(-0.12, 0, -0.18), (-0.1, 0, -0.04), (0.0, 0, 0.02), (0.1, 0, -0.04), (0.12, 0, -0.18)], 0.04, seg=8)
    t.add("Handle", POUCH, pouch, loop)
    zipper = box((0.66, 0.05, 0.05), at=(0, 0, -0.16), bevel=0.012)
    pull = box((0.05, 0.04, 0.12), at=(0.26, -0.03, -0.24), rot=(10, 0, 0), bevel=0.01)
    t.add("Zipper", STEEL, zipper, pull)
    hook = [(x, -0.14, z) for x, _, z in arc((0.0, -0.38), 0.15, 200, 340, 8, plane="XZ")]
    needle = tube(hook, 0.022, seg=6, radii=[0.022, 0.024, 0.024, 0.024, 0.022, 0.02, 0.016, 0.012, 0.008])
    t.add("Needle", STEEL, needle)
    thread = tube([(hook[0][0], -0.14, hook[0][2]), (hook[0][0] - 0.06, -0.14, hook[0][2] - 0.06), (hook[0][0] - 0.04, -0.12, hook[0][2] - 0.16)], 0.014, seg=4)
    t.add("Thread", THREAD, thread)
    t.mark("Tip", hook[-1], forward=(1, 0, 0), up=(0, 0, 1))


def blood_bag(t):
    t.hold(thumb=(1, 0, 0), fingers=(0, 0, -1))
    bag = box((0.5, 0.14, 0.66), at=(0, 0, -0.5), bevel=0.06, segments=2)
    t.add("Bag", CLEAR, bag)
    t.add("Goo", GOO, box((0.38, 0.05, 0.46), at=(0, 0, -0.56), bevel=0.02))
    tab = box((0.34, 0.06, 0.18), at=(0, 0, -0.1), bevel=0.02)
    port = rod((0, 0, -0.76), (0, 0, -0.98), 0.04, seg=8)
    clamp = box((0.14, 0.08, 0.06), at=(0, 0, -0.93), bevel=0.012)
    t.add("Handle", WHITE, tab, port, clamp)
    t.cut("Handle", box((0.16, 0.2, 0.06), at=(0, 0, -0.07)))
    t.mark("Tip", (0, 0, -0.98), forward=(0, 0, -1), up=(0, -1, 0))


MODELS = {
    "Bandage": bandage,
    "Splint": splint,
    "Medkit": medkit,
    "Defibrillator": defibrillator,
    "Adrenaline": adrenaline,
    "Antidote": antidote,
    "Prosthetic": prosthetic,
    "BurnGel": burn_gel,
    "StitchKit": stitch_kit,
    "BloodBag": blood_bag,
}
