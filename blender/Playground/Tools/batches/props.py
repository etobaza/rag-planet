import math

import bmesh

from propkit import beam, box, cyl, lathe, model, prism, ring, rock, rod, span, sphere, torus


@model
def ButtonPost(m):
    housing = control_housing(m, "Post")
    housing.cut(cyl((0, 3.13, 0), .66, .46, seg=24))

    bezel = m.part("Bezel", "SteelDark", color=(71, 76, 83), collide="None", shadow=False, sharp=34)
    bezel.add(box((0, 3.38, 0), (1.98, .23, 1.54), bevel=.075))
    bezel.cut(cyl((0, 3.44, 0), .50, .50, seg=24))
    shoulder = m.part("BezelShoulder", "SteelDark", color=(71, 76, 83), collide="None", shadow=False, sharp=34)
    shoulder.add(lathe([(.56, 3.44), (.71, 3.44), (.70, 3.54), (.68, 3.61), (.56, 3.61)], seg=24, closed=True))

    collar = m.part("Collar", "Steel", collide="None", shadow=False, sharp=34)
    collar.add(lathe([(.51, 3.54), (.59, 3.54), (.61, 3.59), (.57, 3.72),
                      (.50, 3.73), (.465, 3.69), (.465, 3.57)], seg=24, closed=True))
    bolts = m.part("BezelBolts", "Steel", collide="None", shadow=False)
    for x in (-.77, .77):
        for z in (-.54, .54):
            bolts.add(lathe([(.10, 3.29), (.10, 3.53), (.077, 3.553)], center=(x, 0, z), seg=12))

    cap = m.part("Cap", "Red", color=(176, 32, 31), collide="None", motion="Slide", axis=(0, -1, 0),
                 pivot=(0, 3.85, 0), travel=.35, sharp=38)
    cap.add(lathe([
        (.38, 3.55), (.38, 4.045), (.43, 4.10), (.70, 4.10),
        (.79, 4.16), (.79, 4.33), (.72, 4.41), (.64, 4.44),
    ], seg=24))
    m.collide("Post", (0, 1.66, 0), (2.42, 3.32, 1.82))
    m.collide("Post", (0, .23, 0), (2.94, .46, 2.28))
    m.marker("Button", (0, 4.4, 0), look=(0, 1, 0), up=(0, 0, -1))
    m.marker("Top", (0, 3.85, 0))


def control_housing(m, part_name):
    body = bmesh.new()
    sections = []
    profile = (
        (0.32, 1.12, .84), (0.43, 1.20, .91), (2.64, 1.20, .91),
        (2.82, 1.34, 1.03), (3.16, 1.34, 1.03), (3.31, 1.22, .91),
    )
    corner = 0.16
    for height, x, z in profile:
        outline = ((-x + corner, -z), (x - corner, -z), (x, -z + corner), (x, z - corner),
                   (x - corner, z), (-x + corner, z), (-x, z - corner), (-x, -z + corner))
        sections.append([body.verts.new((px, height, pz)) for px, pz in outline])
    body.faces.new(sections[0])
    for lower, upper in zip(sections, sections[1:]):
        for index in range(len(lower)):
            after = (index + 1) % len(lower)
            body.faces.new((lower[index], lower[after], upper[after], upper[index]))
    body.faces.new(list(reversed(sections[-1])))
    housing = m.part(part_name, "Yellow", color=(233, 164, 33), sharp=32)
    housing.add(body)

    base = m.part("Base", "SteelDark", color=(60, 65, 71), collide="None", shadow=False, sharp=32)
    base.add(box((0, .23, 0), (2.94, .46, 2.28), bevel=.14))

    panel = m.part("Panel", "SteelDark", color=(65, 69, 73), collide="None", shadow=False, sharp=32)
    panel.add(box((0, 1.59, -.894), (1.34, 1.68, .18), bevel=.073))
    fasteners = m.part("PanelBolts", "Steel", collide="None", shadow=False)
    for y in (1.01, 2.17):
        fasteners.add(cyl((0, y, -.957), .121, .19, axis="Z", seg=16, bevel=.029))
    return housing


@model
def LeverPost(m):
    control_housing(m, "Box")

    pivot = (0, 3.84, 0)
    bearing = m.part("Bearing", "SteelDark", color=(71, 76, 83), collide="None", shadow=False)
    bearing.add(box((0, 3.35, 0), (1.68, .22, 1.43), bevel=.075))
    ear = ((-.59, 3.37), (.59, 3.37), (.45, 3.75), (.31, 4.07), (.18, 4.23),
           (-.18, 4.23), (-.31, 4.07), (-.45, 3.75))
    axle_caps = m.part("AxleCaps", "Steel", collide="None", shadow=False)
    for side in (-1, 1):
        center = side * .61
        bearing.add(prism(ear, center - .16, center + .16, axis="X", split=False))
        axle_caps.add(cyl((side * .79, pivot[1], 0), .237, .105, axis="X", seg=20, bevel=.035))

    grip = (0, 5.88, -.69)
    lever = m.part("Lever", "SmoothPlastic", collide="None", motion="Hinge", axis=(1, 0, 0),
                   pivot=pivot, travel=40, union=False, sharp=36,
                   paint=lambda point, face, normal: (176, 32, 31) if face.y > 5.6 and abs(face.x) > .20 else (188, 197, 205))
    lever.add(lathe([(.235, -.51), (.269, -.393), (.269, .393), (.235, .51)], center=pivot, axis="X", seg=20))
    lever.add(rod((0, 3.98, -.047), (0, 5.80, -.663), .15, seg=16))
    lever.add(lathe([(.156, -.85), (.224, -.799), (.257, -.72), (.257, .72), (.224, .799), (.156, .85)],
                   center=grip, axis="X", seg=20))
    m.collide("Box", (0, 1.66, 0), (2.42, 3.32, 1.82))
    m.collide("Box", (0, .23, 0), (2.94, .46, 2.28))
    m.marker("Lever", (0, 5.2, -.46))


@model
def Crate(m):
    crate = m.part("Crate", "Wood", material="WoodPlanks", color=(170, 124, 78))
    crate.add(box((0, 2, 0), (3.7, 3.7, 3.7)))
    edge = 0.5
    for sx in (-1, 1):
        for sz in (-1, 1):
            crate.add(box((sx * (2 - edge / 2), 2, sz * (2 - edge / 2)), (edge + 0.1, 4, edge + 0.1), bevel=0.05))
    for sy in (0, 1):
        y = edge / 2 if sy == 0 else 4 - edge / 2
        for sz in (-1, 1):
            crate.add(box((0, y, sz * (2 - edge / 2)), (3.6, edge, edge)))
        for sx in (-1, 1):
            crate.add(box((sx * (2 - edge / 2), y, 0), (edge, edge, 3.6)))
    for sx in (-1, 1):
        crate.add(box((sx * 1.8, 2, 0), (0.3, 0.55, 3.2)))
    for sz in (-1, 1):
        crate.add(box((0, 2, sz * 1.8), (3.2, 0.55, 0.3)))
    m.collide("Crate", (0, 2, 0), (4, 4, 4))


def drum(part, height, radius, hoops):
    part.add(lathe([(radius - 0.12, 0.0), (radius, 0.06), (radius, height - 0.06), (radius - 0.12, height), (0.0, height)], seg=20))
    for y in hoops:
        part.add(torus((0, y, 0), radius, 0.09, seg=20, sides=6))


@model
def Barrel(m):
    body = m.part("Drum", "Blue", color=(40, 92, 150))
    drum(body, 4.0, 1.4, (1.33, 2.67))
    lid = m.part("Lid", "SteelDark", collide="None", shadow=False)
    lid.add(ring((0, 4.0, 0), 1.38, 1.1, 0.24, seg=20))
    lid.add(cyl((0.6, 4.05, 0.3), 0.22, 0.2, seg=10))
    m.collide("Drum", (0, 2, 0), (2.8, 4, 2.8))
    m.marker("Top", (0, 4.1, 0), look=(0, 1, 0), up=(0, 0, -1))


@model
def Pallet(m):
    pallet = m.part("Pallet", "Wood", material="WoodPlanks", color=(186, 150, 104))
    for x in (-1.85, 0, 1.85):
        pallet.add(box((x, 0.22, 0), (0.7, 0.44, 4.0), bevel=0.04))
    for index in range(7):
        z = -1.75 + index * (3.5 / 6)
        pallet.add(box((0, 0.58, z), (4.5, 0.26, 0.42), bevel=0.04))
    m.collide("Pallet", (0, 0.35, 0), (4.5, 0.7, 4.0))


@model
def Bench(m):
    frame = m.part("Frame", "SteelDark", material="Metal", color=(38, 64, 46))
    for sx in (-1, 1):
        x = sx * 3.0
        frame.add(box((x, 0.95, -0.85), (0.3, 1.9, 0.3)))
        frame.add(beam((x, 0.0, 0.85), (x, 3.5, 1.35), 0.3, 0.3, up=(1, 0, 0)))
        frame.add(box((x, 1.65, 0.0), (0.3, 0.3, 2.1)))
        frame.add(box((x, 2.55, -0.25), (0.3, 0.24, 1.6)))
        frame.add(box((x, 2.1, -0.95), (0.3, 0.9, 0.3)))
        frame.add(box((x, 0.12, -0.85), (0.6, 0.24, 0.6)))
        frame.add(box((x, 0.12, 0.85), (0.6, 0.24, 0.6)))
    slats = m.part("Slats", "Wood", material="WoodPlanks", color=(160, 112, 70))
    for k in range(3):
        slats.add(box((0, 1.92, -0.7 + k * 0.62), (7.0, 0.22, 0.5)))
    for k in range(3):
        y = 2.35 + k * 0.42
        z = 1.02 + (y - 2.35) * 0.143
        slats.add(box((0, y, z + 0.18), (7.0, 0.36, 0.2), rot=(-8, 0, 0)))
    m.collide("Slats", (0, 1.9, 0), (7.0, 0.3, 2.0))
    m.collide("Slats", (0, 2.8, 1.3), (7.0, 1.4, 0.3))
    m.collide("Frame", (0, 0.9, 0), (6.4, 1.8, 2.0))
    m.marker("Seat1", (-1.6, 2.0, -0.1))
    m.marker("Seat2", (1.6, 2.0, -0.1))


@model
def LogBench(m):
    log = m.part("Log", "Bark", color=(110, 82, 56))
    log.add(cyl((0, 1.0, 0), 1.2, 8.0, axis="X", seg=14))
    log.cut(box((0, 2.6, 0), (9.0, 2.0, 3.0)))
    ends = m.part("Ends", "Wood", color=(196, 160, 112), collide="None", shadow=False)
    for sx in (-1, 1):
        ends.add(cyl((sx * 4.07, 1.0, 0), 1.0, 0.18, axis="X", seg=14))
        ends.cut(box((sx * 4.0, 2.4, 0), (1.0, 2.0, 3.0)))
    m.collide("Log", (0, 0.8, 0), (8, 1.6, 2.4))
    m.marker("Seat1", (-1.8, 1.6, 0))
    m.marker("Seat2", (1.8, 1.6, 0))


@model
def Planter(m):
    planter = m.part("Box", "Concrete", color=(186, 182, 172))
    planter.add(box((0, 1.6, 0), (6.0, 3.2, 6.0), bevel=0.15))
    planter.cut(box((0, 3.0, 0), (5.0, 1.0, 5.0)))
    soil = m.part("Soil", "Dirt", color=(76, 58, 42), collide="None", shadow=False)
    soil.add(box((0, 2.55, 0), (5.2, 0.2, 5.2)))
    shrub = m.part("Shrub", "Leaves", collide="None", sharp=22)
    for k, (x, z, s) in enumerate(((0, 0, 3.6), (1.2, 1.0, 2.6), (-1.2, -0.9, 2.4), (-1.1, 1.2, 2.2), (1.3, -1.1, 2.2))):
        shrub.add(rock((x, 2.4, z), (s, s * 0.85, s), seed=400 + k, rough=0.3, flat=0.1, subdiv=2, facets=8))
    m.collide("Box", (0, 1.6, 0), (6, 3.2, 6))


@model
def TrashBin(m):
    bin_part = m.part("Bin", "Green", color=(46, 92, 60))
    bin_part.add(lathe([(0, 0.0), (1.1, 0.0), (1.2, 0.2), (1.25, 3.2), (1.15, 3.3), (0, 3.3)], seg=16))
    for y in (0.8, 2.2):
        bin_part.add(torus((0, y, 0), 1.26, 0.09, seg=16, sides=6))
    lid = m.part("Lid", "SteelDark", collide="None", shadow=False)
    lid.add(lathe([(1.35, 3.2), (1.35, 3.45), (1.0, 3.8), (0.4, 4.0), (0, 4.02)], seg=16))
    m.collide("Bin", (0, 1.9, 0), (2.5, 3.8, 2.5))


@model
def Sign(m):
    post = m.part("Post", "Steel")
    post.add(cyl((0, 4.0, 0.5), 0.18, 8.0, seg=8))
    post.add(cyl((0, 0.1, 0.5), 0.4, 0.2, seg=10))
    panel = m.part("Panel", "Green", color=(30, 110, 70))
    panel.add(box((0, 7.6, 0.25), (4.0, 3.2, 0.4)))
    face = m.part("Face", "White", color=(236, 236, 230), collide="None", shadow=False)
    face.add(box((0, 7.6, 0.05), (3.4, 2.6, 0.2)))
    m.collide("Post", (0, 4.0, 0.5), (0.4, 8.0, 0.4))
    m.collide("Panel", (0, 7.6, 0.1), (4.0, 3.2, 0.4))
    m.meta["Breakable"] = True
    m.marker("Face", (0, 7.6, -0.1))


@model
def Hydrant(m):
    body = m.part("Body", "Red", color=(196, 42, 34))
    body.add(lathe([(0, 0.0), (0.85, 0.0), (0.85, 0.3), (0.62, 0.42), (0.6, 2.4), (0.75, 2.5), (0.75, 2.75), (0.55, 3.0), (0.3, 3.2), (0, 3.25)], seg=16))
    for sx in (-1, 1):
        body.add(cyl((sx * 0.75, 1.9, 0), 0.32, 0.5, axis="X", seg=12))
    body.add(cyl((0, 1.8, -0.72), 0.4, 0.5, axis="Z", seg=12))
    caps = m.part("Caps", "Yellow", color=(232, 196, 60), collide="None", shadow=False)
    for sx in (-1, 1):
        caps.add(cyl((sx * 1.05, 1.9, 0), 0.36, 0.25, axis="X", seg=6))
    caps.add(cyl((0, 1.8, -1.02), 0.45, 0.25, axis="Z", seg=6))
    caps.add(cyl((0, 3.3, 0), 0.18, 0.3, seg=5))
    m.collide("Body", (0, 1.6, 0), (1.7, 3.2, 1.7))
    m.marker("Nozzle", (0, 3.4, 0), look=(0, 1, 0), up=(0, 0, -1))


@model
def NewsBox(m):
    body = m.part("Box", "Blue", color=(32, 82, 160))
    body.add(box((0, 2.5, 0), (1.9, 2.6, 1.7), bevel=0.08))
    body.add(box((0, 3.95, 0.05), (2.0, 0.3, 1.85), bevel=0.06))
    body.cut(box((0, 2.9, -0.85), (1.3, 1.0, 0.4)))
    legs = m.part("Legs", "SteelDark", shadow=False)
    for sx in (-1, 1):
        for sz in (-1, 1):
            legs.add(box((sx * 0.75, 0.65, sz * 0.65), (0.2, 1.3, 0.2)))
    legs.add(box((0, 3.6, -0.95), (0.5, 0.3, 0.3)))
    window = m.part("Window", "Glass", collide="None", transparency=0.3, shadow=False)
    window.add(box((0, 2.9, -0.73), (1.3, 1.0, 0.14)))
    m.collide("Box", (0, 2.0, 0), (2.0, 4.0, 1.85))
    m.marker("Face", (0, 2.9, -0.95))


@model
def QueueRail(m):
    posts = m.part("Post", "Chrome")
    posts.add(lathe([(0, 0.0), (0.7, 0.0), (0.7, 0.15), (0.2, 0.3), (0.16, 3.1), (0.25, 3.2), (0.2, 3.35), (0, 3.4)], center=(-4.0, 0, 0), seg=12))
    belt = m.part("Belt", "Red", material="Fabric", color=(170, 30, 36), shadow=False)
    belt.add(box((0.1, 2.9, 0), (7.9, 0.4, 0.08)))
    m.collide("Belt", (0, 1.7, 0), (8.0, 3.4, 0.3))
    m.marker("Start", (-4.0, 0, 0), look=(1, 0, 0))
    m.marker("End", (4.0, 0, 0), look=(1, 0, 0))


@model
def SubwayGrate(m):
    frame = m.part("Frame", "SteelDark")
    frame.add(box((0, 0.3, 0), (10.0, 0.6, 6.0)))
    frame.cut(box((0, 0.6, 0), (9.0, 0.7, 5.0)))
    bars = m.part("Bars", "Steel", material="Metal", color=(110, 114, 118))
    for k in range(17):
        bars.add(box((-4.25 + k * 0.53, 0.285, 0), (0.18, 0.27, 5.2)))
    m.collide("Frame", (0, 0.3, 0), (10, 0.6, 6))
    m.marker("Vent", (0, 0.6, 0), look=(0, 1, 0), up=(0, 0, -1))
