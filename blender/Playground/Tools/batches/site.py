import math
import random

from propkit import beam, box, cyl, ladder, lathe, model, prism, railing, ring, rock, rod, sphere, torus, wheel

BELT = 3.6


def lattice(chords, web, x0, z0, width, y0, y1, step):
    half = width / 2
    for sx in (-1, 1):
        for sz in (-1, 1):
            chords.add(box((x0 + sx * half, (y0 + y1) / 2, z0 + sz * half), (0.7, y1 - y0, 0.7)))
    count = int((y1 - y0) / step)
    for i in range(count + 1):
        y = y0 + i * step
        for sz in (-1, 1):
            chords.add(box((x0, y, z0 + sz * half), (width, 0.45, 0.45)))
        for sx in (-1, 1):
            chords.add(box((x0 + sx * half, y, z0), (0.45, 0.45, width)))
    for i in range(count):
        ya, yb = y0 + i * step + 0.3, y0 + (i + 1) * step - 0.3
        flip = 1 if i % 2 == 0 else -1
        for sz in (-1, 1):
            web.add(rod((x0 - flip * (half - 0.3), ya, z0 + sz * half), (x0 + flip * (half - 0.3), yb, z0 + sz * half), 0.17, seg=6))
        for sx in (-1, 1):
            web.add(rod((x0 + sx * half, ya, z0 + flip * (half - 0.3)), (x0 + sx * half, yb, z0 - flip * (half - 0.3)), 0.17, seg=6))


def gantry(part, stripes, width, height, depth=1.4):
    for sx in (-1, 1):
        part.add(box((sx * width / 2, height / 2, 0), (1.2, height, depth)))
        part.add(box((sx * width / 2, 0.3, 0), (2.4, 0.6, depth + 1.6)))
        for i in range(3):
            stripes.add(box((sx * width / 2, 2.0 + i * 1.6, 0), (1.5, 0.7, depth + 0.3), rot=(0, 0, 30)))
    part.add(box((0, height + 0.6, 0), (width + 2.0, 1.2, depth + 0.4)))


@model
def TowerCrane(m):
    slew = (0, 131.0, 0)
    footing = m.part("Base", "Concrete")
    footing.add(box((0, 1.0, 0), (16.0, 2.0, 16.0)))
    for sx in (-1, 1):
        footing.add(box((sx * 5.0, 3.0, 0), (3.0, 2.0, 10.0)))
    mast = m.part("Mast", "Yellow")
    web = m.part("Lattice", "Yellow", union=False, collide="None", shadow=False)
    lattice(mast, web, 0, 0, 6.0, 2.0, 128.0, 6.0)
    mast.add(box((0, 129.2, 0), (7.4, 1.6, 7.4)))
    turntable = m.part("Turntable", "SteelDark")
    turntable.add(cyl((0, 130.4, 0), 3.6, 1.2, seg=20))
    spin = {"motion": "Spin", "axis": (0, 1, 0), "pivot": slew, "travel": 0}
    jib = m.part("Jib", "Yellow", **spin)
    jib_web = m.part("JibLattice", "Yellow", collide="None", union=False, shadow=False, **spin)
    for sx in (-1, 1):
        jib.add(box((sx * 1.2, 132.0, -24.0), (0.6, 0.6, 52.0)))
    jib.add(box((0, 134.6, -24.0), (0.6, 0.6, 52.0)))
    jib.add(box((0, 132.0, 0), (4.6, 1.2, 4.6)))
    for i in range(1, 13):
        z = 1.0 - i * 4.0
        jib.add(box((0, 132.0, z), (2.4, 0.45, 0.45)))
        for sx in (-1, 1):
            jib_web.add(rod((sx * 1.15, 132.2, z), (0, 134.5, z - 2.0), 0.15, seg=6))
            jib_web.add(rod((0, 134.5, z - 2.0), (sx * 1.15, 132.2, z - 4.0), 0.15, seg=6))
    for sx in (-1, 1):
        jib.add(box((sx * 1.2, 132.0, 9.0), (0.6, 0.6, 18.0)))
    jib.add(box((0, 132.0, 17.6), (3.0, 0.5, 0.5)))
    apex = m.part("Apex", "Yellow", **spin)
    for sx in (-1, 1):
        for sz in (-1, 1):
            apex.add(beam((sx * 1.4, 132.4, sz * 1.4), (sx * 0.3, 141.0, sz * 0.3), 0.6, 0.6, up=(1, 0, 0)))
    apex.add(box((0, 141.2, 0), (1.6, 1.0, 1.6)))
    ties = m.part("Ties", "SteelDark", collide="None", union=False, shadow=False, **spin)
    ties.add(rod((0, 141.0, -0.4), (0, 134.8, -34.0), 0.16, seg=6))
    ties.add(rod((0, 141.0, 0.4), (0, 132.4, 16.0), 0.16, seg=6))
    counterweight = m.part("Counterweight", "Concrete", **spin)
    for i in range(3):
        counterweight.add(box((0, 130.6, 13.0 + i * 1.6), (3.6, 2.6, 1.5), bevel=0.1))
    cab = m.part("Cab", "White", **spin)
    cab.add(box((3.4, 132.4, -2.6), (2.4, 2.8, 3.0), bevel=0.15))
    cab_glass = m.part("CabGlass", "Glass", collide="None", transparency=0.35, shadow=False, **spin)
    cab_glass.add(box((3.4, 132.7, -4.15), (2.0, 1.6, 0.3)))
    trolley = m.part("Trolley", "SteelDark", motion="Slide", axis=(0, 0, -1), pivot=(0, 131.4, -10.0), travel=38)
    trolley.add(box((0, 131.3, -10.0), (2.0, 0.6, 2.4)))
    for sx in (-1, 1):
        trolley.add(cyl((sx * 1.2, 131.75, -10.0), 0.35, 0.3, axis="X", seg=10))
    hook = m.part("Hook", "Red", motion="Slide", axis=(0, -1, 0), pivot=(0, 126.0, -10.0), travel=100)
    hook.add(box((0, 126.0, -10.0), (1.4, 1.8, 1.0), bevel=0.15))
    hook.add(torus((0, 124.3, -10.0), 0.6, 0.18, axis="Z", seg=12, sides=6, arc=270, rot=(0, 0, 135)))
    hook.add(cyl((0, 125.0, -10.0), 0.22, 0.6, seg=8))
    cable = m.part("Cable", "Black", collide="None", shadow=False, motion="Slide", axis=(0, -1, 0), pivot=(0, 126.0, -10.0), travel=100)
    cable.add(rod((0, 126.8, -10.0), (0, 131.1, -10.0), 0.1, seg=6))
    m.collide("Base", (0, 1.5, 0), (16, 3, 16))
    m.collide("Mast", (0, 66.0, 0), (6.6, 128.0, 6.6))
    m.collide("Jib", (0, 133.2, -20.0), (3.0, 3.2, 60.0))
    m.collide("Counterweight", (0, 130.6, 14.6), (3.6, 2.6, 4.8))
    m.collide("Hook", (0, 125.6, -10.0), (1.4, 2.6, 1.2))
    m.marker("Slew", slew)
    m.marker("Hook", (0, 124.0, -10.0))
    m.marker("Drop", (0, 130.0, -30.0), look=(0, -1, 0), up=(0, 0, -1))
    m.marker("TrolleyEnd", (0, 131.4, -48.0))


@model
def SteelBeam(m):
    steel = m.part("Beam", "Rust", material="CorrodedMetal", color=(140, 70, 46))
    steel.add(prism([(-1.0, 0.0), (1.0, 0.0), (1.0, 0.3), (0.18, 0.3), (0.18, 1.7), (1.0, 1.7), (1.0, 2.0), (-1.0, 2.0), (-1.0, 1.7), (-0.18, 1.7), (-0.18, 0.3), (-1.0, 0.3)], -12.0, 12.0, axis="Z"))
    plate = m.part("Plate", "White", collide="None", shadow=False)
    plate.add(box((0.3, 1.0, 0), (0.24, 1.1, 2.4)))
    m.collide("Beam", (0, 1.0, 0), (2.0, 2.0, 24.0))
    m.marker("Center", (0, 1.0, 0))
    m.marker("Number", (0.45, 1.0, 0), look=(1, 0, 0))


@model
def PipeRack(m):
    frame = m.part("Rack", "Blue", color=(40, 84, 150))
    for x in (-11.0, 0.0, 11.0):
        frame.add(box((x, 4.55, 3.6), (0.8, 9.1, 0.8)))
        frame.add(box((x, 2.8, -3.6), (0.8, 5.6, 0.8)))
        frame.add(prism([(-4.0, 5.2), (4.0, 7.6), (4.0, 8.2), (-4.0, 5.8)], x - 0.4, x + 0.4, axis="X"))
        frame.add(box((x, 0.3, 0), (1.6, 0.6, 9.0)))
    frame.add(box((0, 8.8, 3.6), (23.0, 0.6, 0.8)))
    stops = m.part("Stops", "Yellow", collide="Boxes", motion="Hinge", axis=(1, 0, 0), pivot=(0, 5.6, -3.9), travel=80)
    for x in (-11.0, 0.0, 11.0):
        stops.add(box((x, 6.6, -3.9), (0.5, 2.4, 0.4)))
        stops.add(cyl((x, 5.6, -3.9), 0.4, 1.2, axis="X", seg=10))
    m.collide("Rack", (0, 4.0, 3.6), (23, 8, 0.8))
    for x in (-11.0, 0.0, 11.0):
        m.collide("Rack", (x, 6.7, 0), (0.8, 0.6, 8.4), rot=(-17, 0, 0))
    m.collide("Stops", (0, 6.6, -3.9), (23, 2.4, 0.4))
    for index in range(4):
        z = -2.6 + index * 2.0
        y = 5.8 + (z + 4.0) * 0.3 + 1.3
        m.marker(f"Pipe{index + 1}", (0, y, z), look=(1, 0, 0))


@model
def Pipe(m):
    pipe = m.part("Pipe", "Concrete", color=(150, 146, 138))
    pipe.add(ring((0, 1.3, 0), 1.3, 0.95, 22.0, axis="Z", seg=20))
    for sz in (-1, 1):
        pipe.add(ring((0, 1.3, sz * 10.6), 1.45, 0.95, 0.8, axis="Z", seg=20))
    m.collide("Pipe", (0, 1.3, 0), (2.6, 2.6, 22.0))
    m.marker("Center", (0, 1.3, 0))


@model
def CementMixer(m):
    tilt = math.radians(18)
    direction = (0, math.sin(tilt), math.cos(tilt))
    centre = (0, 5.4, 0.5)
    chassis = m.part("Frame", "SteelDark")
    for sx in (-1, 1):
        chassis.add(box((sx * 1.8, 1.9, 0.5), (0.6, 0.8, 13.0)))
    chassis.add(box((0, 2.4, -5.2), (4.4, 1.6, 1.2)))
    chassis.add(box((0, 2.4, 6.0), (4.4, 1.2, 1.2)))
    chassis.add(box((0, 3.6, -3.6), (1.2, 2.0, 1.2)))
    chassis.add(box((0, 3.6, 4.4), (1.2, 2.2, 1.2)))
    chassis.add(beam((0, 1.9, -6.6), (0, 1.2, -9.0), 0.6, 0.6))
    wheels = m.part("Wheels", "Rubber", shadow=False)
    rims = m.part("Rims", "Steel", collide="None", shadow=False)
    for z in (-2.8, 3.2):
        for sx in (-1, 1):
            tire, rim = wheel((sx * 2.75, 1.3, z), 1.3, 0.8, axis="X", seg=16)
            wheels.add(tire)
            rims.add(rim)
        rims.add(cyl((0, 1.3, z), 0.25, 5.0, axis="X", seg=8))
    drum = m.part("Drum", "Orange", color=(224, 120, 40), motion="Spin", axis=direction, pivot=centre)
    drum.add(lathe([(0, -5.4), (1.2, -5.4), (1.4, -5.0), (2.9, -2.8), (3.0, -1.0), (2.8, 1.0), (1.8, 3.6), (1.4, 4.4), (0, 4.4)], center=centre, axis=direction, seg=20))
    mouth = (0, centre[1] + direction[1] * 4.5, centre[2] + direction[2] * 4.5)
    m.collide("Frame", (0, 2.2, 0.5), (4.4, 1.6, 13))
    m.collide("Wheels", (0, 1.3, 0.2), (6.0, 2.6, 8.8))
    m.collide("Drum", centre, (6.0, 6.0, 9.6), rot=(-18, 0, 0))
    m.marker("Mouth", mouth, look=direction)


@model
def BuildingFrame(m):
    storey = 16.0
    concrete = {"color": (170, 166, 158)}
    columns = [(-22.0, -18.0), (0.0, -18.0), (22.0, -18.0), (-22.0, 0.0), (22.0, 0.0), (-22.0, 18.0), (0.0, 18.0), (22.0, 18.0)]
    for level in range(5):
        y0 = level * storey
        part = m.part(f"Floor{level + 1}", "Concrete", **concrete)
        part.add(box((0, y0 + 0.6, 0), (48.0, 1.2, 40.0)))
        for x, z in columns:
            part.add(box((x, y0 + 1.2 + (storey - 1.2) / 2, z), (1.6, storey - 1.2 + 0.2, 1.6)))
        for sz in (-1, 1):
            part.add(box((0, y0 + storey - 0.6, sz * 18.0), (45.6, 1.0, 1.0)))
        for sx in (-1, 1):
            part.add(box((sx * 22.0, y0 + storey - 0.6, 0), (1.0, 1.0, 35.6)))
        if level == 4:
            part.add(box((0, 80.6, 0), (48.0, 1.2, 40.0)))
        m.collide(f"Floor{level + 1}", (0, y0 + 0.6, 0), (48, 1.2, 40))
        for x, z in columns:
            m.collide(f"Floor{level + 1}", (x, y0 + 8.6, z), (1.6, 14.8, 1.6))
    m.collide("Floor5", (0, 80.6, 0), (48, 1.2, 40))
    rebar = m.part("Rebar", "Rust", collide="None", shadow=False)
    for x in (-22.0, 0.0, 22.0):
        for dx in (-0.4, 0.4):
            rebar.add(rod((x + dx, 81.1, 18.0), (x + dx, 84.0, 18.0), 0.1, seg=5))
    hoist = m.part("Hoist", "Yellow")
    hoist.add(ladder((26.0, 0.0, 0.0), 82.0, width=3.0, rung=2.0, facing=(1, 0, 0), stile=0.5))
    hoist.add(box((25.2, 0.3, 0), (3.0, 0.6, 5.0)))
    m.collide("Hoist", (26.0, 41.0, 0), (0.6, 82.0, 3.4))
    m.meta["Breakable"] = True
    for level in range(5):
        m.marker(f"Floor{level + 1}", (0, level * storey + 1.2, 0))
    m.marker("Roof", (0, 81.2, 0))


@model
def Scaffold(m):
    tubes = m.part("Tubes", "Steel")
    for sx in (-1, 1):
        for sz in (-1, 1):
            tubes.add(rod((sx * 7.6, 0.0, sz * 2.6), (sx * 7.6, 16.0, sz * 2.6), 0.22, seg=8))
    for y in (0.6, 8.0, 15.6):
        for sz in (-1, 1):
            tubes.add(rod((-7.9, y, sz * 2.6), (7.9, y, sz * 2.6), 0.18, seg=8))
        for sx in (-1, 1):
            tubes.add(rod((sx * 7.6, y, -2.9), (sx * 7.6, y, 2.9), 0.18, seg=8))
    braces = m.part("Braces", "Steel", union=False, collide="None", shadow=False)
    braces.add(rod((-7.3, 0.9, 2.95), (7.3, 7.7, 2.95), 0.16, seg=6))
    braces.add(rod((-7.3, 8.3, 2.95), (7.3, 15.3, 2.95), 0.16, seg=6))
    boards = m.part("Boards", "Wood", material="WoodPlanks", color=(176, 140, 92))
    for y in (8.35, 15.95):
        for k in range(4):
            boards.add(box((0, y, -1.95 + k * 1.3), (15.6, 0.3, 1.1)))
    lad = m.part("Ladder", "Steel", shadow=False)
    lad.add(ladder((5.0, 0.0, -3.4), 16.4, width=1.8, facing=(0, 0, -1), stile=0.3))
    m.collide("Boards", (0, 8.35, 0), (15.6, 0.3, 5.2))
    m.collide("Boards", (0, 15.95, 0), (15.6, 0.3, 5.2))
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.collide("Tubes", (sx * 7.6, 8.0, sz * 2.6), (0.45, 16.0, 0.45))
    m.marker("Top", (0, 16.1, 0))
    m.marker("Ladder", (5.0, 0, -4.0), look=(0, 0, 1))


@model
def SiteCabin(m):
    body = m.part("Body", "White", color=(222, 222, 216))
    body.add(box((0, 4.6, 0), (20.0, 7.6, 8.6)))
    for sz in (-1, 1):
        for i in range(9):
            x = -8.0 + i * 2.0
            if i in (3, 4, 6) or (sz < 0 and i in (0, 1)):
                continue
            body.add(box((x, 4.6, sz * 4.38), (0.3, 7.2, 0.3)))
    body.cut(box((-1.0, 4.4, -4.3), (5.4, 2.6, 1.0)))
    body.cut(box((5.8, 4.4, -4.3), (2.6, 2.6, 1.0)))
    trim = m.part("Trim", "Blue", color=(36, 78, 150), shadow=False)
    trim.add(box((0, 8.55, 0), (20.4, 0.5, 9.4)))
    trim.add(box((0, 0.8, 0), (20.4, 0.6, 9.4)))
    for sx in (-1, 1):
        trim.add(box((sx * 10.05, 4.75, 0), (0.3, 7.2, 9.4)))
    glass = m.part("Glass", "Glass", collide="None", transparency=0.35, shadow=False)
    glass.add(box((-1.0, 4.4, -4.185), (5.4, 2.6, 0.13)))
    glass.add(box((5.8, 4.4, -4.185), (2.6, 2.6, 0.13)))
    door = m.part("Door", "Blue", color=(36, 78, 150))
    door.add(box((-7.0, 3.95, -4.45), (2.6, 5.8, 0.3)))
    door.add(box((-6.0, 4.0, -4.7), (0.3, 0.3, 0.3)))
    skids = m.part("Skids", "SteelDark", shadow=False)
    for sz in (-1, 1):
        skids.add(box((0, 0.4, sz * 3.4), (20.0, 0.8, 0.8)))
    for i in range(3):
        skids.add(box((-7.6 + i * 1.0, 0.25 + i * 0.25, -5.6), (1.2, 0.5 + i * 0.5, 2.0)))
    m.collide("Body", (0, 4.75, 0), (20.4, 7.9, 9.0))
    m.collide("Skids", (-6.6, 0.4, -5.6), (3.2, 1.4, 2.0))
    m.marker("Door", (-7.0, 0.9, -5.6))


@model
def Skip(m):
    skip = m.part("Skip", "Orange", color=(220, 110, 30))
    outer = [(-6.0, 0.4), (6.0, 0.4), (7.0, 4.8), (-7.0, 4.8)]
    inner = [(-5.6, 0.8), (5.6, 0.8), (6.55, 5.2), (-6.55, 5.2)]
    skip.add(prism(outer, -3.0, 3.0, axis="Z"))
    skip.cut(prism(inner, -2.6, 2.6, axis="Z", split=False))
    skip.add(box((0, 0.25, 0), (11.4, 0.5, 5.0)))
    for sx in (-1, 1):
        skip.add(box((sx * 6.7, 3.6, 0), (0.6, 0.9, 6.6)))
    dirt = m.part("Rubble", "Rock", color=(110, 100, 90), collide="None", sharp=24)
    rng = random.Random(4)
    for i in range(5):
        dirt.add(rock((rng.uniform(-3.4, 3.4), 0.6, rng.uniform(-0.8, 0.8)), (3.0, 2.6, 2.4), seed=200 + i, rough=0.2, flat=0.1, subdiv=1, facets=7))
    m.collide("Skip", (0, 0.6, 0), (12, 0.8, 6))
    for sx in (-1, 1):
        m.collide("Skip", (sx * 6.3, 2.6, 0), (0.6, 4.4, 6), rot=(0, 0, sx * -12))
    for sz in (-1, 1):
        m.collide("Skip", (0, 2.6, sz * 2.8), (13, 4.4, 0.4))


@model
def SitePile(m):
    pile = m.part("Pile", "Sand", color=(176, 150, 110), collide="Mesh", sharp=30)
    pile.add(rock((0, 0, 0), (12.0, 4.4, 10.0), seed=301, rough=0.12, flat=0.05, subdiv=2, facets=6))
    stones = m.part("Gravel", "Rock", color=(120, 114, 106), collide="None", sharp=24)
    stones.add(rock((5.5, 0, 4.0), (4.0, 1.6, 3.4), seed=302, rough=0.2, flat=0.1, subdiv=1, facets=6))


@model
def Conveyor(m):
    frame = m.part("Frame", "SteelDark")
    for sx in (-1, 1):
        frame.add(box((sx * 3.3, BELT - 0.35, 0), (0.4, 1.1, 16.0)))
        for z in (-6.5, 6.5):
            frame.add(box((sx * 3.3, (BELT - 0.8) / 2, z), (0.5, BELT - 0.8, 0.5)))
            frame.add(box((sx * 3.3, 0.15, z), (1.0, 0.3, 1.0)))
    for z in (-6.5, 6.5):
        frame.add(box((0, 1.2, z), (6.2, 0.4, 0.4)))
    belt = m.part("Belt", "Rubber")
    belt.add(box((0, BELT - 0.25, 0), (6.4, 0.5, 15.9)))
    rollers = m.part("Rollers", "Steel", collide="None", shadow=False)
    for z in (-7.7, 7.7):
        rollers.add(cyl((0, 2.5, z), 0.45, 6.2, axis="X", seg=12))
    m.collide("Belt", (0, BELT - 0.25, 0), (6.0, 0.5, 16.0))
    for sx in (-1, 1):
        m.collide("Frame", (sx * 3.3, BELT, 0), (0.4, 1.0, 16.0))
    m.marker("Start", (0, BELT, 8.0))
    m.marker("End", (0, BELT, -8.0))


@model
def StampStation(m):
    frame = m.part("Gantry", "Yellow")
    stripes = m.part("Stripes", "Black", collide="None", shadow=False)
    gantry(frame, stripes, 12.0, 14.0)
    frame.add(cyl((0, 14.0, 0), 1.4, 3.0, seg=16))
    head = m.part("Head", "SteelDark", motion="Slide", axis=(0, -1, 0), pivot=(0, 9.5, 0), travel=5.6)
    head.add(box((0, 9.5, 0), (5.0, 1.6, 5.0), bevel=0.2))
    head.add(cyl((0, 11.7, 0), 0.6, 3.2, seg=12))
    m.collide("Gantry", (-6, 7, 0), (1.2, 14, 1.4))
    m.collide("Gantry", (6, 7, 0), (1.2, 14, 1.4))
    m.collide("Gantry", (0, 14.6, 0), (14, 1.2, 1.8))
    m.collide("Head", (0, 9.5, 0), (5, 1.6, 5))
    m.marker("Head", (0, 8.7, 0), look=(0, -1, 0), up=(0, 0, -1))
    m.marker("Bed", (0, BELT, 0))


@model
def RollerStation(m):
    frame = m.part("Gantry", "Yellow")
    stripes = m.part("Stripes", "Black", collide="None", shadow=False)
    gantry(frame, stripes, 12.0, 11.0)
    for sx in (-1, 1):
        frame.add(box((sx * 4.9, 7.4, 0), (0.6, 6.0, 1.0)))
    roller = m.part("Roller", "Steel", motion="Spin", axis=(1, 0, 0), pivot=(0, 6.4, 0))
    roller.add(cyl((0, 6.4, 0), 1.7, 9.0, axis="X", seg=20))
    roller.add(cyl((0, 6.4, 0), 0.4, 10.0, axis="X", seg=10))
    m.collide("Gantry", (-6, 5.5, 0), (1.2, 11, 1.4))
    m.collide("Gantry", (6, 5.5, 0), (1.2, 11, 1.4))
    m.collide("Gantry", (0, 11.6, 0), (14, 1.2, 1.8))
    m.collide("Roller", (0, 6.4, 0), (9.0, 3.4, 3.4))
    m.marker("Roller", (0, 6.4, 0), look=(1, 0, 0))


@model
def SawStation(m):
    frame = m.part("Gantry", "Yellow")
    stripes = m.part("Stripes", "Black", collide="None", shadow=False)
    gantry(frame, stripes, 12.0, 13.0)
    frame.add(box((0, 11.6, 0), (1.2, 1.8, 1.2)))
    guard = m.part("Guard", "Red", color=(186, 40, 36))
    guard.add(box((0, 10.4, 0), (1.6, 2.4, 8.6)))
    blade = m.part("Blade", "Chrome", collide="None", motion="Spin", axis=(1, 0, 0), pivot=(0, 7.2, 0), shadow=False, union=False)
    blade.add(cyl((0, 7.2, 0), 3.4, 0.24, axis="X", seg=32))
    for k in range(16):
        angle = math.radians(k * 22.5)
        blade.add(box((0, 7.2 + math.cos(angle) * 3.5, math.sin(angle) * 3.5), (0.16, 0.6, 0.5), rot=(-k * 22.5 - 20, 0, 0)))
    blade.add(cyl((0, 7.2, 0), 0.8, 0.6, axis="X", seg=12))
    arm = m.part("Arm", "SteelDark", shadow=False)
    arm.add(box((0, 12.4, 0), (0.8, 1.8, 0.8)))
    m.collide("Gantry", (-6, 6.5, 0), (1.2, 13, 1.4))
    m.collide("Gantry", (6, 6.5, 0), (1.2, 13, 1.4))
    m.collide("Gantry", (0, 13.6, 0), (14, 1.2, 1.8))
    m.marker("Blade", (0, 7.2, 0), look=(1, 0, 0))


@model
def PaintBooth(m):
    booth = m.part("Booth", "White", color=(214, 216, 220))
    booth.add(box((0, 7.0, 0), (14.0, 14.0, 16.0)))
    booth.cut(box((0, 6.5, 0), (12.0, 13.0, 18.0)))
    trim = m.part("Trim", "Blue", color=(40, 96, 176), shadow=False)
    for sz in (-1, 1):
        trim.add(ring((0, 7.0, sz * 7.9), 7.9, 6.9, 0.6, axis="Z", seg=4, rot=(0, 0, 45)))
    nozzles = m.part("Nozzles", "SteelDark", collide="None", shadow=False)
    for z in (-4.0, 0.0, 4.0):
        nozzles.add(cyl((0, 12.6, z), 0.5, 0.8, seg=10))
        for sx in (-1, 1):
            nozzles.add(cyl((sx * 5.6, 8.0, z), 0.5, 0.8, axis="X", seg=10))
    glow = m.part("Glow", "Neon", material="Neon", color=(255, 120, 200), collide="None", shadow=False)
    for sx in (-1, 1):
        glow.add(box((sx * 5.85, 12.4, 0), (0.5, 0.4, 14.0)))
    m.collide("Booth", (0, 13.5, 0), (14, 1, 16))
    m.collide("Booth", (-6.5, 7, 0), (1, 14, 16))
    m.collide("Booth", (6.5, 7, 0), (1, 14, 16))
    m.marker("Spray", (0, 8.0, 0))
    m.marker("In", (0, BELT, 8.0))
    m.marker("Out", (0, BELT, -8.0))


@model
def XrayArch(m):
    arch = m.part("Arch", "SteelDark", color=(60, 66, 74))
    arch.add(box((0, 6.5, 0), (14.0, 13.0, 4.0)))
    arch.cut(box((0, 5.5, 0), (9.0, 11.0, 6.0)))
    glow = m.part("Glow", "Neon", material="Neon", color=(80, 255, 140), collide="None", shadow=False)
    glow.add(box((0, 10.9, 0), (8.6, 0.3, 0.8)))
    for sx in (-1, 1):
        glow.add(box((sx * 4.4, 6.0, 0), (0.3, 8.0, 0.8)))
    screen = m.part("Screen", "Screen", collide="None", shadow=False)
    screen.add(box((9.6, 7.0, 0), (0.6, 5.0, 7.0)))
    stand = m.part("Stand", "SteelDark", shadow=False)
    stand.add(box((9.4, 2.4, 0), (0.6, 4.8, 0.8)))
    stand.add(box((9.4, 0.2, 0), (2.0, 0.4, 2.6)))
    m.collide("Arch", (-5.75, 6.5, 0), (2.5, 13, 4))
    m.collide("Arch", (5.75, 6.5, 0), (2.5, 13, 4))
    m.collide("Arch", (0, 12, 0), (14, 2, 4))
    m.collide("Stand", (9.6, 5.0, 0), (0.6, 10, 7))
    m.marker("Screen", (9.95, 7.0, 0), look=(1, 0, 0))
    m.marker("Scan", (0, 5.0, 0))


@model
def Tipper(m):
    frame = m.part("Frame", "SteelDark")
    for sx in (-1, 1):
        frame.add(box((sx * 3.3, 1.6, 0), (0.6, 3.2, 12.0)))
    frame.add(box((0, 0.3, 0), (7.4, 0.6, 12.0)))
    frame.add(cyl((0, 3.9, -5.8), 0.3, 7.0, axis="X", seg=10))
    for sx in (-1, 1):
        frame.add(box((sx * 3.3, 3.8, -5.8), (0.6, 1.6, 1.0)))
    ram = m.part("Ram", "Chrome", collide="None", shadow=False)
    ram.add(cyl((0, 1.8, 2.0), 0.5, 2.6, seg=10))
    plate = m.part("Plate", "Yellow", motion="Hinge", axis=(1, 0, 0), pivot=(0, 3.9, -5.8), travel=50)
    plate.add(box((0, BELT - 0.15, 0.4), (6.0, 0.3, 11.6)))
    plate.add(cyl((0, 3.9, -5.8), 0.6, 4.6, axis="X", seg=12))
    for sx in (-1, 1):
        plate.add(box((sx * 2.8, BELT + 0.35, 0.4), (0.3, 0.8, 11.6)))
    m.collide("Frame", (0, 1.6, 0), (7.2, 3.2, 12.0))
    m.collide("Plate", (0, BELT - 0.15, 0.2), (6.0, 0.3, 12.0))
    m.marker("Hinge", (0, 3.9, -5.8), look=(1, 0, 0))
    m.marker("Dump", (0, BELT, -7.0), look=(0, 0, -1))
