from lawkit import WHITE, Model, bend, dummy_origin, dummy_tree, loft, mirrored, moved, ribbon, rrect, wrap
from propkit import box, cyl, lathe, prism, sweep, torus

PLATE = (30, 34, 44)
HARDWARE = (74, 78, 86)
PANE = (132, 160, 178)
STICK = (30, 31, 35)
RUBBER = (16, 16, 18)
STEEL = (150, 155, 162)
LOCK = (96, 100, 108)
GRIP = (0.015, -0.16, -0.006)
ARMS = ["LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm"]


def held(name, mount, paint, extent, scale, offset):
    m = Model(name, "gear", extent, scale=scale)
    m.paint = paint
    m.mark("Mount", mount)
    m.mark("Offset", offset)
    return m


def Vest():
    m = held("Vest", "UpperTorso", (44, 48, 40), 3.0, 4.0, [0, 0, 0])
    m.near = [("UpperTorso", 0.02, 0.05), ("LowerTorso", 0.02, None), ("Head", 0.02, None)] + [(arm, 0.02, None) for arm in ARMS]
    m.figure = ["UpperTorso", "LowerTorso", "Head"] + ARMS
    body = dummy_tree(["UpperTorso", "LowerTorso"])[0]
    angles = [0, 21, 42, 62, 90, 118, 138, 159, 180, 201, 222, 242, 270, 298, 318, 339]
    levels = [-0.84, -0.56, -0.28, 0.1, 0.48, 0.84]

    def plated(angle):
        return angle <= 62 or 118 <= angle <= 242 or angle >= 298

    vest = m.mesh()
    carrier = wrap(
        body,
        levels,
        angles,
        0.045,
        lambda i, j: 0.17 if plated(angles[j]) else 0.12,
        keep=lambda i, j: i < 2 or (plated(angles[j]) and plated(angles[(j + 1) % len(angles)])),
        floor=0.032,
    )
    vest.add(WHITE, carrier)
    for side in (-1, 1):
        strap = ribbon(body, side * 0.655, 0.07, (0.3, 0), [38, 50, 66, 78, 90, 102, 114, 130, 142], [0.1, 0.1, 0.1, 0.045, 0.045, 0.045, 0.1, 0.1, 0.1], [0.2, 0.2, 0.19, 0.1, 0.1, 0.1, 0.19, 0.2, 0.2], floor=0.032, level=(0, 1, 2, 6, 7, 8))
        vest.add(WHITE, strap)
    vest.add(WHITE, [wrap(body, [-0.74, -0.38], [centre - 11, centre + 11], 0.11, 0.29) for centre in (-27, 0, 27)])
    vest.add(WHITE, wrap(body, [0.18, 0.56], [15, 39], 0.11, 0.27), wrap(body, [-0.16, 0.52], [158, 202], 0.11, 0.24))
    return m


def Shield():
    m = held("Shield", "LeftLowerArm", None, 4.0, 2.5, [-0.061, -0.659, 0])
    m.origin = dummy_origin("LeftGrip")
    m.near = [("LeftLowerArm", 0.02, None), ("LeftUpperArm", 0.02, None), ("UpperTorso", 0.02, None), ("LowerTorso", 0.02, None)]
    m.figure = ["LeftLowerArm", "LeftUpperArm", "UpperTorso", "LowerTorso"]
    frame = m.mesh("Frame")
    plate = bend(prism(rrect(1.2, 1.8, 0.25), -0.1, 0, axis="Z", split=False), 3.6)
    frame.add(PLATE, moved(plate, (0, 0.3, -0.86)))
    frame.cut(box((0, 1.5, -0.9), (1.6, 0.7, 0.5), split=False))
    frame.add(HARDWARE, cyl((0.07, 0, 0), 0.07, 1.02, axis="X", seg=8))
    frame.add(HARDWARE, [box((x, 0, -0.4275), (0.1, 0.16, 0.895), split=False) for x in (-0.4, 0.54)])
    frame.add(HARDWARE, [box((x, 0.72, -0.1775), (0.07, 0.3, 1.395), split=False) for x in (-0.4, 0.54)], box((0.07, 0.72, 0.49), (1.01, 0.3, 0.07), split=False))
    window = bend(box((0, 1.2, -0.05), (1.72, 0.82, 0.05), split=False), 3.6)
    m.mesh("Window").add(PANE, moved(window, (0, 0.3, -0.86)))
    return m


def Baton():
    m = held("Baton", "RightHand", (255, 255, 255), 2.6, 4.0, [*GRIP, -90, 0, 0])
    m.origin = dummy_origin("RightGrip")
    m.turn = (-90, 0, 0)
    m.near = [("RightLowerArm", 0.02, None)]
    m.figure = ["RightLowerArm"]
    baton = m.mesh()
    shaft = [(0, -0.5), (0.085, -0.5), (0.105, -0.47), (0.105, -0.41), (0.085, -0.37), (0.085, 1.85), (0.065, 1.9), (0, 1.9)]
    baton.add(STICK, lathe(shaft, seg=10), cyl((0.3, 0.62, 0), 0.07, 0.6, axis="X", seg=8), cyl((0.2, 0.62, 0), 0.098, 0.06, axis="X", seg=8))
    baton.add(STICK, lathe([(0.07, 0), (0.095, 0.02), (0.095, 0.08), (0, 0.1)], (0.58, 0.62, 0), axis="X", seg=8))
    baton.add(RUBBER, [torus((0, y, 0), 0.092, 0.028, seg=10, sides=5) for y in (-0.24, -0.08, 0.08, 0.24)])
    return m


def Cuffs():
    m = held("Cuffs", "None", (255, 255, 255), 1.4, 6.0, [0, 0, 0])
    cuffs = m.mesh()
    cuffs.add(STEEL, [torus((side * 0.38, 0, 0), 0.25, 0.04, axis="Z", seg=18, sides=6) for side in (-1, 1)])
    cuffs.add(LOCK, [box((side * 0.165, 0, 0), (0.17, 0.24, 0.11), bevel=0.02, split=False) for side in (-1, 1)])
    cuffs.add(STEEL, torus((0, 0, 0), 0.1, 0.026, axis="Y", seg=10, sides=5))
    return m


def LootBag():
    m = held("LootBag", "RightHand", (58, 60, 54), 2.4, 4.0, list(GRIP))
    m.origin = dummy_origin("RightGrip")
    m.near = [("RightLowerArm", 0.02, None), ("LowerTorso", 0.02, None)]
    m.figure = ["RightLowerArm", "LowerTorso", "UpperTorso"]
    bag = m.mesh()
    stations = [(-1.1, 0.5), (-1.04, 0.8), (-0.85, 0.97), (0, 1.03), (0.85, 0.97), (1.04, 0.8), (1.1, 0.5)]
    bag.add(WHITE, loft([[(x * scale, -1.02 + y * scale, z) for x, y in rrect(0.5, 0.45, 0.22)] for z, scale in stations]))
    for z in (-0.45, 0.45):
        bag.add(WHITE, loft([[(x, -1.02 + y, z + offset) for x, y in rrect(0.55, 0.5, 0.24)] for offset in (-0.07, 0.07)]))
    handle = [(0.34, -0.62, -0.45), (0.22, -0.3, -0.42), (0.05, 0, -0.2), (0.05, 0, 0.2), (0.22, -0.3, 0.42), (0.34, -0.62, 0.45)]
    bag.add(WHITE, mirrored(sweep(handle, 0.045, sides=6)), cyl((0, 0, 0), 0.11, 0.46, axis="Z", seg=8))
    bag.add(WHITE, box((0, -0.54, 0), (0.08, 0.1, 1.6)))
    return m


MODELS = {"Vest": Vest, "Shield": Shield, "Baton": Baton, "Cuffs": Cuffs, "LootBag": LootBag}
