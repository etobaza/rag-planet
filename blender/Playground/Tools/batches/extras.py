import math

from mathutils import Matrix
from propkit import beam, box, cyl, extrude_path, lathe, model, prism, ring, rod, sphere, sweep, torus, wheel

CAR_Z = -10.4


def mast_section(chords, web, height, step=6.0, half=4.6):
    for sx in (-1, 1):
        for sz in (-1, 1):
            chords.add(box((sx * half, height / 2, sz * half), (0.8, height, 0.8)))
    count = int(height / step)
    for i in range(count + 1):
        y = min(max(i * step, 0.3), height - 0.3)
        for sz in (-1, 1):
            chords.add(box((0, y, sz * half), (half * 2, 0.5, 0.5)))
        for sx in (-1, 1):
            chords.add(box((sx * half, y, 0), (0.5, 0.5, half * 2)))
    for i in range(count):
        ya, yb = i * step + 0.6, (i + 1) * step - 0.6
        flip = 1 if i % 2 == 0 else -1
        for sz in (1,):
            web.add(rod((-flip * (half - 0.4), ya, sz * half), (flip * (half - 0.4), yb, sz * half), 0.18, seg=6))
        for sx in (-1, 1):
            web.add(rod((sx * half, ya, flip * (half - 0.4)), (sx * half, yb, -flip * (half - 0.4)), 0.18, seg=6))


@model
def ElevatorMast(m):
    chords = m.part("Mast", "Steel", material="Metal", color=(150, 156, 164))
    web = m.part("Lattice", "Steel", material="Metal", color=(150, 156, 164), collide="None", union=False, shadow=False)
    mast_section(chords, web, 48.0)
    rails = m.part("Rails", "SteelDark", shadow=False)
    for sx in (-1, 1):
        rails.add(box((sx * 3.0, 24.0, -5.05), (0.6, 48.0, 0.6)))
    m.collide("Mast", (0, 24, 0), (10, 48, 10))
    m.marker("Bottom", (0, 0, 0))
    m.marker("Top", (0, 48, 0))


@model
def ElevatorBase(m):
    plinth = m.part("Plinth", "Concrete")
    plinth.add(box((0, 0.5, -4.0), (18.0, 1.0, 26.0)))
    plinth.cut(box((0, 1.0, CAR_Z), (11.0, 1.2, 11.0)))
    buffers = m.part("Buffers", "Yellow")
    for sx in (-1, 1):
        for sz in (-1, 1):
            buffers.add(cyl((sx * 3.0, 0.75, CAR_Z + sz * 3.0), 0.6, 0.9, seg=12))
    stripes = m.part("Stripes", "Black", collide="None", shadow=False)
    for i in range(7):
        stripes.add(box((-7.2 + i * 2.4, 1.05, CAR_Z - 6.3), (1.0, 0.2, 1.1), rot=(0, 35, 0)))
    housing = m.part("Housing", "Yellow")
    housing.add(box((7.2, 2.6, CAR_Z - 7.2), (2.4, 3.2, 1.8), bevel=0.12))
    lever = m.part("Lever", "Red", collide="None", motion="Hinge", axis=(1, 0, 0), pivot=(7.2, 4.3, CAR_Z - 7.2), travel=40, shadow=False)
    lever.add(rod((7.2, 4.2, CAR_Z - 7.2), (7.2, 5.9, CAR_Z - 7.8), 0.12, seg=8))
    lever.add(sphere((7.2, 6.0, CAR_Z - 7.85), 0.3, subdiv=2))
    m.collide("Plinth", (0, 0.5, -4.0), (18, 1.0, 26))
    m.collide("Housing", (7.2, 2.6, CAR_Z - 7.2), (2.4, 3.2, 1.8))
    m.marker("Car", (0, 0.5, CAR_Z))
    m.marker("Control", (7.2, 1.0, CAR_Z - 8.6))


@model
def ElevatorHead(m):
    head = m.part("Head", "Steel", material="Metal", color=(150, 156, 164))
    head.add(box((0, 1.5, 0), (10.6, 3.0, 10.6), bevel=0.15))
    head.add(box((0, 3.4, -5.6), (2.6, 0.8, 9.2)))
    machine = m.part("Machine", "SteelDark")
    machine.add(box((0, 4.2, 1.6), (5.0, 2.4, 4.0), bevel=0.15))
    machine.add(cyl((2.8, 4.2, 1.6), 0.9, 1.2, axis="X", seg=14))
    for sz in (-1, 1):
        machine.add(box((sz * 0.9, 5.4, CAR_Z), (0.4, 3.6, 1.2)))
    sheave = m.part("Sheave", "Yellow", collide="None", motion="Spin", axis=(1, 0, 0), pivot=(0, 6.0, CAR_Z), shadow=False)
    sheave.add(lathe([(0, -0.5), (1.9, -0.5), (2.1, -0.35), (1.8, 0.0), (2.1, 0.35), (1.9, 0.5), (0, 0.5)], center=(0, 6.0, CAR_Z), axis="X", seg=20))
    sheave.add(cyl((0, 6.0, CAR_Z), 0.3, 2.0, axis="X", seg=10))
    m.collide("Head", (0, 1.5, 0), (10.6, 3.0, 10.6))
    m.collide("Machine", (0, 4.2, 1.6), (5, 2.4, 4))
    m.marker("Cable", (0, 4.0, CAR_Z), look=(0, -1, 0), up=(0, 0, -1))


@model
def ElevatorCar(m):
    floor = m.part("Floor", "Plate")
    floor.add(box((0, 0.3, 0), (10.0, 0.6, 10.0), bevel=0.1))
    frame = m.part("Frame", "SteelDark")
    for sx in (-1, 1):
        for sz in (-1, 1):
            frame.add(box((sx * 4.8, 5.6, sz * 4.8), (0.6, 10.4, 0.6)))
    frame.add(box((0, 10.9, 0), (10.0, 0.6, 10.0), bevel=0.1))
    frame.add(box((0, 11.6, 0), (2.4, 0.8, 2.4)))
    frame.add(cyl((0, 12.2, 0), 0.5, 0.6, seg=10))
    for sx in (-1, 1):
        frame.add(box((sx * 5.3, 5.6, 4.8), (0.5, 3.0, 0.5)))
    glass = m.part("Glass", "Glass", collide="None", transparency=0.45, shadow=False)
    for sx in (-1, 1):
        glass.add(box((sx * 4.8, 5.6, 0), (0.24, 10.0, 9.0)))
    glass.add(box((0, 5.6, 4.8), (9.0, 10.0, 0.24)))
    glass.add(box((-2.6, 5.6, -4.8), (4.0, 10.0, 0.24)))
    rail = m.part("Handrail", "Chrome", collide="None", shadow=False)
    for sx in (-1, 1):
        rail.add(rod((sx * 4.66, 3.6, -3.8), (sx * 4.66, 3.6, 4.78), 0.12, seg=8))
    rail.add(rod((-4.78, 3.6, 4.66), (4.78, 3.6, 4.66), 0.12, seg=8))
    door = m.part("Door", "Glass", collide="Boxes", motion="Slide", axis=(-1, 0, 0), pivot=(2.2, 5.6, -4.45), travel=4.2, transparency=0.4, shadow=False)
    door.add(box((2.2, 5.6, -4.45), (4.4, 10.2, 0.2)))
    m.collide("Floor", (0, 0.3, 0), (10, 0.6, 10))
    m.collide("Frame", (0, 10.9, 0), (10, 0.6, 10))
    for sx in (-1, 1):
        m.collide("Frame", (sx * 4.8, 5.6, 0), (0.6, 10.0, 10.0))
    m.collide("Frame", (0, 5.6, 4.8), (10.0, 10.0, 0.6))
    m.collide("Frame", (-2.6, 5.6, -4.8), (4.8, 10.0, 0.6))
    m.collide("Door", (2.2, 5.6, -4.45), (4.4, 9.8, 0.3))
    for index, (x, z) in enumerate(((-2.2, -2.0), (2.2, -2.0), (-2.2, 2.2), (2.2, 2.2))):
        m.marker(f"Seat{index + 1}", (x, 0.6, z))
    m.marker("Cable", (0, 12.5, 0), look=(0, 1, 0), up=(0, 0, -1))


@model
def PyramidStage(m):
    stage = m.part("Stage", "Wood", material="WoodPlanks", color=(150, 110, 70))
    stage.add(box((0, 1.2, 0), (30.0, 2.4, 18.0)))
    skirt = m.part("Skirt", "Fabric", color=(176, 36, 48), collide="None")
    for sz in (-1, 1):
        skirt.add(box((0, 1.1, sz * 9.15), (30.4, 2.0, 0.3)))
    for sx in (-1, 1):
        skirt.add(box((sx * 15.15, 1.1, 0), (0.3, 2.0, 18.0)))
    steps = m.part("Steps", "Wood", material="WoodPlanks", color=(130, 96, 62))
    for i in range(3):
        top = 0.8 * (i + 1)
        steps.add(box((0, top / 2, -9.3 - 1.0 * (2 - i) - 0.5), (6.0, top, 1.1)))
    post = m.part("BellPost", "SteelDark")
    post.add(cyl((13.5, 5.8, -7.5), 0.3, 7.0, seg=10))
    post.add(beam((13.5, 9.1, -7.5), (12.0, 9.1, -7.5), 0.35, 0.35))
    bell = m.part("Bell", "Yellow", material="Metal", color=(214, 170, 60), collide="None", motion="Hinge", axis=(1, 0, 0), pivot=(12.0, 8.9, -7.5), travel=25, shadow=False)
    bell.add(lathe([(0.25, 8.95), (0.55, 8.7), (0.7, 8.2), (0.9, 7.8), (0.85, 7.65), (0, 7.65)], center=(12.0, 0, -7.5), seg=16))
    m.collide("Stage", (0, 1.2, 0), (30, 2.4, 18))
    m.collide_beam("Steps", (0, 0.4, -12.8), (0, 2.4, -9.5), 6.0, 0.8)
    m.collide("BellPost", (13.5, 5.8, -7.5), (0.6, 7, 0.6))
    rows = [(0, [-2.6, 0.0, 2.6]), (1, [-1.3, 1.3]), (2, [0.0])]
    index = 0
    for level, xs in rows:
        for x in xs:
            index += 1
            m.marker(f"Slot{index}", (x, 2.4 + level * 3.4, 0), look=(0, 0, -1))
    m.marker("Bell", (12.0, 7.6, -7.5))


@model
def RevolvingDoor(m):
    drum = m.part("Drum", "Glass", collide="None", transparency=0.45, shadow=False)
    for centre in (90.0, 270.0):
        arc = [(math.sin(math.radians(a)) * 5.9, 0.2, math.cos(math.radians(a)) * 5.9) for a in [centre - 44.0 + k * 8.8 for k in range(11)]]
        drum.add(extrude_path(arc, [(-0.1, 0.0), (0.1, 0.0), (0.1, 9.4), (-0.1, 9.4)]))
    frame = m.part("Frame", "SteelDark")
    frame.add(cyl((0, 0.15, 0), 6.2, 0.3, seg=32))
    frame.add(cyl((0, 9.9, 0), 6.4, 1.0, seg=32))
    for sx in (-1, 1):
        for sz in (-1, 1):
            frame.add(box((sx * 4.2, 4.9, sz * 4.25), (0.4, 9.6, 0.4)))
    canopy = m.part("Canopy", "Copper", color=(150, 110, 70))
    canopy.add(lathe([(0, 10.4), (6.6, 10.4), (6.6, 10.8), (5.0, 11.4), (0, 11.6)], seg=32))
    wings = m.part("Wings", "Glass", collide="Boxes", motion="Spin", axis=(0, 1, 0), pivot=(0, 0, 0), transparency=0.35, shadow=False)
    for angle in (0, 90):
        wings.add(box((0, 4.9, 0), (11.2, 9.0, 0.2), rot=(0, angle, 0)))
    post = m.part("Post", "Chrome", collide="None", motion="Spin", axis=(0, 1, 0), pivot=(0, 0, 0), shadow=False)
    post.add(cyl((0, 4.9, 0), 0.5, 9.4, seg=12, split=True))
    for angle in (0, 90):
        rad = math.radians(angle)
        for sign in (-1, 1):
            post.add(box((math.cos(rad) * sign * 2.9, 1.2, -math.sin(rad) * sign * 2.9), (5.0, 0.3, 0.6), rot=(0, angle, 0)))
    m.collide("Frame", (0, 9.9, 0), (12.8, 1.0, 12.8))
    for sx in (-1, 1):
        m.collide("Drum", (sx * 5.0, 4.9, 0), (2.0, 9.4, 8.0))
    m.collide("Wings", (0, 4.9, 0), (11.2, 9.0, 0.3))
    m.collide("Wings", (0, 4.9, 0), (0.3, 9.0, 11.2))
    m.marker("In", (0, 0, -7.0), look=(0, 0, 1))
    m.marker("Out", (0, 0, 7.0), look=(0, 0, 1))


@model
def Pavilion(m):
    base = m.part("Base", "Granite", color=(176, 170, 160))
    base.add(box((0, 0.5, 0), (40.0, 1.0, 28.0)))
    piers = m.part("Piers", "Stone", material="Limestone", color=(212, 204, 188))
    for x in (-19.0, -7.0, 7.0, 19.0):
        for z in (-13.0, 13.0):
            piers.add(box((x, 7.5, z), (2.0, 13.0, 2.0)))
    for z in (-6.5, 0.0, 6.5):
        for x in (-19.0, 19.0):
            piers.add(box((x, 7.5, z), (2.0, 13.0, 1.6)))
    roof = m.part("Roof", "White", color=(230, 228, 222))
    roof.add(box((0, 14.6, 0), (44.0, 1.4, 32.0)))
    roof.add(box((0, 15.7, 0), (36.0, 0.8, 24.0)))
    glass = m.part("Glass", "Glass", collide="None", transparency=0.45, shadow=False)
    glass.add(box((-13.0, 7.5, -13.0), (10.4, 13.0, 0.3)))
    glass.add(box((13.0, 7.5, -13.0), (10.4, 13.0, 0.3)))
    glass.add(box((0, 12.7, -13.0), (12.4, 3.2, 0.3)))
    glass.add(box((0, 7.5, 13.0), (36.4, 13.0, 0.3)))
    for x in (-19.0, 19.0):
        glass.add(box((x, 7.5, 0), (0.3, 13.0, 24.4)))
    counter = m.part("Counter", "Wood", material="WoodPlanks", color=(140, 98, 60))
    counter.add(box((0, 2.6, 8.0), (20.0, 3.2, 2.4)))
    top = m.part("CounterTop", "Stone", material="Marble", color=(226, 222, 214), collide="None", shadow=False)
    top.add(box((0, 4.35, 8.0), (20.6, 0.3, 2.8)))
    m.collide("Base", (0, 0.5, 0), (40, 1, 28))
    m.collide("Roof", (0, 14.8, 0), (44, 1.8, 32))
    m.collide("Piers", (-13.0, 7.5, -13.0), (14.0, 13.0, 1.0))
    m.collide("Piers", (13.0, 7.5, -13.0), (14.0, 13.0, 1.0))
    m.collide("Piers", (0, 7.5, 13.0), (40.0, 13.0, 1.0))
    m.collide("Piers", (-19.0, 7.5, 0), (1.0, 13.0, 28.0))
    m.collide("Piers", (19.0, 7.5, 0), (1.0, 13.0, 28.0))
    m.collide("Counter", (0, 2.6, 8.0), (20, 3.2, 2.4))
    m.marker("Door", (0, 1.0, -13.0), look=(0, 0, -1))
    m.marker("Roof", (14.0, 16.1, -12.0))


@model
def GrandPiano(m):
    outline = [(-2.6, -3.4), (2.6, -3.4), (2.6, -1.2), (2.2, 0.4), (1.4, 1.6), (0.8, 2.6), (0.4, 3.6), (-0.4, 4.4), (-1.6, 4.7), (-2.6, 4.6)]
    body = m.part("Body", "Black", color=(22, 22, 24))
    body.add(prism(outline, 2.4, 3.8, axis="Y"))
    body.add(box((0, 2.95, -4.0), (5.6, 1.1, 1.4)))
    lid = m.part("Lid", "Black", color=(30, 30, 32), collide="Boxes", motion="Hinge", axis=(0, 0, -1), pivot=(-2.6, 3.9, 0.5), travel=45)
    lid.add(prism(outline, 3.75, 3.95, axis="Y"))
    legs = m.part("Legs", "Black", color=(22, 22, 24), shadow=False)
    for x, z in ((-2.2, -3.0), (2.2, -3.0), (-1.8, 4.0)):
        legs.add(lathe([(0.35, 0.0), (0.25, 0.3), (0.3, 1.6), (0.42, 2.5)], center=(x, 0, z), seg=10))
    keys = m.part("Keys", "White", collide="None", shadow=False)
    keys.add(box((0, 3.55, -4.3), (5.0, 0.15, 0.9)))
    blacks = m.part("BlackKeys", "Black", color=(10, 10, 12), collide="None", shadow=False)
    for i in range(14):
        x = -2.3 + i * 0.35
        if i % 7 in (2, 6):
            continue
        blacks.add(box((x, 3.71, -4.15), (0.16, 0.2, 0.5)))
    m.collide("Body", (0, 3.1, 0.6), (5.2, 1.4, 8.2))
    m.collide("Legs", (0, 1.2, 0), (4.8, 2.4, 7.2))
    m.collide("Lid", (0, 3.85, 0.6), (5.2, 0.2, 8.2))
    m.marker("Hook", (0, 5.2, 0.6), look=(0, 1, 0), up=(0, 0, -1))


@model
def PianoHoist(m):
    davit = m.part("Davit", "Yellow")
    davit.add(box((0, 0.3, 4.0), (3.0, 0.6, 3.0)))
    davit.add(box((0, 3.3, 4.0), (0.8, 6.0, 0.8)))
    davit.add(box((0, 6.3, -2.6), (0.8, 0.8, 14.0)))
    brace = m.part("Brace", "Yellow", collide="None", shadow=False)
    brace.add(beam((0, 1.8, 4.0), (0, 6.2, 0.6), 0.5, 0.5))
    pulley = m.part("Pulley", "SteelDark", collide="None", shadow=False)
    pulley.add(box((0, 5.6, -9.2), (1.0, 1.0, 0.8)))
    pulley.add(cyl((0, 5.2, -9.2), 0.5, 0.6, axis="X", seg=12))
    block = m.part("Block", "Red", collide="None", motion="Slide", axis=(0, -1, 0), pivot=(0, 3.6, -9.2), travel=40)
    block.add(box((0, 3.6, -9.2), (0.9, 1.4, 0.7), bevel=0.12))
    block.add(torus((0, 2.55, -9.2), 0.45, 0.14, axis="Z", seg=12, sides=6, arc=270, rot=(0, 0, 135)))
    rope = m.part("Rope", "Fabric", color=(150, 124, 86), collide="None", motion="Slide", axis=(0, -1, 0), pivot=(0, 3.6, -9.2), travel=40, shadow=False)
    rope.add(rod((0, 4.2, -9.2), (0, 5.0, -9.2), 0.08, seg=5))
    m.collide("Davit", (0, 3.3, 4.0), (3, 6.6, 3))
    m.collide("Davit", (0, 6.3, -2.6), (0.8, 0.8, 14))
    m.marker("Hook", (0, 2.3, -9.2), look=(0, -1, 0), up=(0, 0, -1))


@model
def Slingshot(m):
    posts = m.part("Posts", "SteelDark", material="Metal", color=(46, 50, 56))
    for sx in (-1, 1):
        posts.add(lathe([(0, 0.0), (1.0, 0.0), (1.0, 0.6), (0.6, 0.9), (0.45, 12.0), (0.55, 12.4), (0, 12.6)], center=(sx * 13.0, 0, 0), seg=12))
        posts.add(beam((sx * 13.0, 12.6, 0), (sx * 11.8, 16.6, 0), 0.6, 0.6))
        posts.add(beam((sx * 13.0, 12.6, 0), (sx * 14.2, 16.6, 0), 0.6, 0.6))
        posts.add(box((sx * 13.0, 13.2, 0), (1.8, 2.0, 0.9), bevel=0.1))
    tips = m.part("Tips", "Yellow", collide="None", shadow=False)
    for sx in (-1, 1):
        for dx in (-1.2, 1.2):
            tips.add(sphere((sx * 13.0 + dx, 16.8, 0), 0.5, subdiv=2))
    pouch = m.part("Pouch", "Rubber", color=(70, 46, 30), material="Leather", collide="None", motion="Slide", axis=(0, 0, 1), pivot=(0, 12.0, 0), travel=40)
    pouch.add(sphere((0, 12.0, 0), 1.0, subdiv=2, scale=(1.8, 1.1, 0.6)))
    m.collide("Posts", (-13.0, 8.0, 0), (2.0, 16, 2.0))
    m.collide("Posts", (13.0, 8.0, 0), (2.0, 16, 2.0))
    m.marker("Pouch", (0, 12.0, 0), look=(0, 0, -1))
    m.marker("BandL", (-13.0, 16.8, 0))
    m.marker("BandR", (13.0, 16.8, 0))


@model
def BounceCastle(m):
    floor = m.part("Floor", "Blue", material="Plastic", color=(40, 110, 200), collide="Boxes")
    floor.add(box((0, 1.0, 0), (22.0, 2.0, 22.0), bevel=0.8))
    walls = m.part("Walls", "Red", material="Plastic", color=(210, 50, 50))
    corners = [(-10.0, -10.0), (10.0, -10.0), (10.0, 10.0), (-10.0, 10.0)]
    for (ax, az), (bx, bz) in zip(corners, corners[1:] + corners[:1]):
        if az == bz == -10.0:
            walls.add(sweep([(ax, 3.2, az), (-4.5, 3.2, az)], 1.2, sides=10))
            walls.add(sweep([(4.5, 3.2, az), (bx, 3.2, bz)], 1.2, sides=10))
            continue
        walls.add(sweep([(ax, 3.2, az), (bx, 3.2, bz)], 1.2, sides=10))
        walls.add(sweep([(ax, 5.6, az), (bx, 5.6, bz)], 1.2, sides=10))
    towers = m.part("Towers", "Yellow", material="Plastic", color=(240, 196, 40))
    for x, z in corners:
        towers.add(cyl((x, 5.0, z), 1.9, 8.0, seg=14))
        towers.add(sphere((x, 9.2, z), 2.1, subdiv=2))
    roofs = m.part("Roofs", "Green", material="Plastic", color=(60, 160, 80), collide="None")
    for x, z in corners:
        roofs.add(lathe([(0, 10.6), (1.6, 10.6), (0, 14.4)], center=(x, 0, z), seg=12))
    ramp = m.part("Ramp", "Blue", material="Plastic", color=(40, 110, 200))
    ramp.add(prism([(-13.0, 0.0), (-10.4, 0.0), (-10.4, 1.9)], -4.0, 4.0, axis="X"))
    m.collide("Floor", (0, 1.0, 0), (22, 2, 22))
    for (ax, az), (bx, bz) in zip(corners, corners[1:] + corners[:1]):
        if az == bz == -10.0:
            continue
        m.collide("Walls", ((ax + bx) / 2, 4.4, (az + bz) / 2), (abs(bx - ax) + 2.4, 4.8, abs(bz - az) + 2.4))
    m.collide("Walls", (-7.2, 3.2, -10.0), (6.0, 2.4, 2.4))
    m.collide("Walls", (7.2, 3.2, -10.0), (6.0, 2.4, 2.4))
    for x, z in corners:
        m.collide("Towers", (x, 5.6, z), (3.8, 11.2, 3.8))
    m.marker("Bounce", (0, 2.0, 0), look=(0, 1, 0), up=(0, 0, -1))
    m.marker("Entry", (0, 0, -13.0), look=(0, 0, 1))


TILT = math.radians(8)


def tilt(x, h, z, base=2.0):
    return (x, base + h * math.cos(TILT) + z * math.sin(TILT), -h * math.sin(TILT) + z * math.cos(TILT))


@model
def PinballTable(m):
    angle = (-8, 0, 0)
    normal = (0, math.cos(TILT), -math.sin(TILT))
    field = m.part("Field", "Blue", color=(28, 60, 130))
    field.add(box(tilt(0, -0.5, 0), (60.0, 1.0, 120.0), rot=angle))
    rails = m.part("Rails", "Wood", material="WoodPlanks", color=(130, 92, 58))
    for sx in (-1, 1):
        rails.add(box(tilt(sx * 30.6, 1.1, 0), (1.6, 3.8, 121.6), rot=angle))
    rails.add(box(tilt(0, 1.1, 60.6), (59.6, 3.8, 1.6), rot=angle))
    for sx in (-1, 1):
        rails.add(box(tilt(sx * 18.0, 1.1, -60.6), (25.6, 3.8, 1.6), rot=angle))
    rails.add(box(tilt(24.0, 1.1, 10.0), (1.0, 3.8, 98.0), rot=angle))
    legs = m.part("Legs", "SteelDark")
    for sx in (-1, 1):
        for z in (-55.0, 0.0, 55.0):
            top = tilt(sx * 28.0, -0.5, z)
            legs.add(box((top[0], top[1] / 2, top[2]), (1.2, top[1], 1.2)))
    bumpers = m.part("Bumpers", "White", collide="Boxes")
    caps = m.part("BumperCaps", "Neon", material="Neon", color=(255, 80, 160), collide="None", shadow=False)
    spots = [(-10.0, 30.0), (10.0, 30.0), (0.0, 42.0), (-14.0, 10.0), (14.0, 10.0)]
    for index, (x, z) in enumerate(spots):
        centre = tilt(x, 1.5, z)
        bumpers.add(cyl(centre, 2.6, 3.0, axis=normal, seg=16))
        caps.add(cyl(tilt(x, 3.1, z), 2.2, 0.4, axis=normal, seg=16))
        m.collide("Bumpers", centre, (5.2, 3.0, 5.2), rot=angle)
        m.marker(f"Bumper{index + 1}", tilt(x, 3.4, z), look=normal, up=(0, 0, -1))
    slings = m.part("Slings", "Red", color=(200, 40, 40))
    for sx in (-1, 1):
        points = [(sx * 20.0, -38.0), (sx * 20.0, -28.0), (sx * 14.0, -40.0)]
        flat = prism([(p[0], p[1]) for p in points], 0.0, 2.6, axis="Y", split=False, rot=None)
        flat.transform(Matrix.Rotation(-TILT, 4, "X"))
        flat.transform(Matrix.Translation((0, 2.0, 0)))
        slings.add(flat)
        m.collide("Slings", tilt(sx * 18.0, 1.3, -35.0), (6.0, 2.6, 10.0), rot=angle)
    for name, sx in (("FlipperL", -1), ("FlipperR", 1)):
        hinge = tilt(sx * 11.0, 1.2, -48.0)
        flipper = m.part(name, "Yellow", color=(240, 196, 40), collide="Boxes", motion="Hinge", axis=normal if sx < 0 else (0, -normal[1], -normal[2]), pivot=hinge, travel=40)
        flipper.add(box(tilt(sx * 7.4, 1.2, -50.0), (8.0, 2.2, 2.0), rot=(-8, sx * 18, 0)))
        flipper.add(cyl(hinge, 1.3, 2.2, axis=normal, seg=14))
        m.collide(name, tilt(sx * 7.4, 1.2, -50.0), (8.0, 2.2, 2.0), rot=(-8, sx * 18, 0))
        m.marker(name, hinge, look=normal, up=(0, 0, -1))
    m.collide("Field", tilt(0, -0.5, 0), (60, 1.0, 120), rot=angle)
    for sx in (-1, 1):
        m.collide("Rails", tilt(sx * 30.6, 1.0, 0), (1.6, 4.0, 121.6), rot=angle)
    m.collide("Rails", tilt(0, 1.0, 60.6), (59.6, 4.0, 1.6), rot=angle)
    m.marker("Launch", tilt(27.0, 1.0, -56.0), look=(0, math.sin(TILT), math.cos(TILT)))
    m.marker("Drain", tilt(0, 0.0, -61.0), look=(0, 0, -1))


@model
def CarWash(m):
    walls = m.part("Walls", "Concrete", color=(196, 200, 206))
    for sx in (-1, 1):
        walls.add(box((sx * 7.6, 6.0, 0), (1.2, 12.0, 40.0)))
    roof = m.part("Roof", "Blue", color=(34, 100, 190))
    roof.add(box((0, 12.6, 0), (17.6, 1.2, 41.0)))
    for z in (-19.4, 19.4):
        roof.add(box((0, 11.4, z), (16.0, 1.4, 1.4)))
    belt = m.part("Belt", "Rubber")
    belt.add(box((0, 0.3, 0), (5.0, 0.6, 40.0)))
    for name, x, z in (("Brush1", -4.2, -10.0), ("Brush2", 4.2, 0.0), ("Brush3", -4.2, 10.0)):
        brush = m.part(name, "Teal", color=(40, 170, 200) if name != "Brush2" else (220, 60, 140), collide="Boxes", motion="Spin", axis=(0, 1, 0), pivot=(x, 0, z))
        brush.add(cyl((x, 5.6, z), 0.3, 10.6, seg=8))
        for k in range(8):
            brush.add(cyl((x, 1.6 + k * 1.15, z), 1.9, 0.8, seg=14))
        m.collide(name, (x, 5.6, z), (3.8, 9.4, 3.8))
    dryer = m.part("Dryer", "SteelDark")
    dryer.add(box((0, 10.6, 15.0), (12.0, 1.6, 3.0), bevel=0.15))
    for x in (-4.0, 0.0, 4.0):
        dryer.add(lathe([(0.6, 9.9), (1.0, 9.0), (0.9, 8.8), (0.4, 9.7)], center=(x, 0, 15.0), seg=12, closed=True))
    lights = m.part("Lights", "Neon", material="Neon", color=(120, 200, 255), collide="None", shadow=False)
    for sx in (-1, 1):
        lights.add(box((sx * 6.95, 11.2, 0), (0.2, 0.4, 36.0)))
    for sx in (-1, 1):
        m.collide("Walls", (sx * 7.6, 6.0, 0), (1.2, 12.0, 40.0))
    m.collide("Roof", (0, 12.6, 0), (17.6, 1.2, 41))
    m.collide("Belt", (0, 0.3, 0), (5, 0.6, 40))
    m.marker("In", (0, 0.6, 20.0), look=(0, 0, -1))
    m.marker("Out", (0, 0.6, -20.0), look=(0, 0, -1))


@model
def IceCreamTruck(m):
    body = m.part("Body", "White", color=(240, 238, 232))
    body.add(box((0, 6.4, 2.0), (7.6, 6.8, 12.0)))
    body.cut(box((3.8, 6.6, 2.0), (1.2, 3.2, 6.0)))
    body.add(box((0, 4.6, -6.4), (7.2, 3.2, 4.8)))
    body.add(prism([(-8.8, 3.0), (-4.0, 3.0), (-4.0, 6.2), (-6.8, 6.2)], -3.6, 3.6, axis="X"))
    trim = m.part("Trim", "Pink", material="SmoothPlastic", color=(236, 120, 170))
    trim.add(box((0, 3.7, 2.0), (8.2, 0.8, 12.4)))
    trim.add(box((0, 9.9, 2.0), (8.2, 0.6, 12.4)))
    trim.add(box((4.55, 8.45, 2.0), (1.4, 0.2, 6.6), rot=(0, 0, -18)))
    glass = m.part("Glass", "Glass", collide="None", transparency=0.35, shadow=False)
    glass.add(prism([(-6.85, 4.4), (-5.4, 4.4), (-5.4, 6.0), (-6.65, 6.0)], -3.4, 3.4, axis="X", split=False))
    counter = m.part("Counter", "Stone", material="Marble", color=(220, 216, 210), collide="None", shadow=False)
    counter.add(box((4.05, 5.05, 2.0), (0.9, 0.3, 6.0)))
    wheels = m.part("Wheels", "Rubber", shadow=False)
    for x in (-3.4, 3.4):
        for z in (-5.6, 5.0):
            tire, rim = wheel((x, 1.4, z), 1.4, 0.9, axis="X", seg=16)
            wheels.add(tire, rim)
    cone = m.part("Cone", "Wood", color=(214, 168, 96), collide="None")
    cone.add(lathe([(0.0, 10.0), (0.4, 10.0), (1.2, 12.8), (0, 12.8)], center=(0, 0, 4.0), seg=12))
    scoop = m.part("Scoop", "Pink", material="SmoothPlastic", color=(250, 170, 200), collide="None")
    scoop.add(sphere((0, 13.4, 4.0), 1.5, subdiv=2))
    m.collide("Body", (0, 6.4, 2.0), (7.8, 7.0, 12.2))
    m.collide("Body", (0, 4.6, -6.0), (7.2, 3.2, 5.6))
    m.collide("Wheels", (0, 1.4, 0), (7.6, 2.8, 12.4))
    m.marker("Serve", (5.2, 0, 2.0), look=(-1, 0, 0))
    for index in range(10):
        m.marker(f"Queue{index + 1}", (6.5 + index * 2.4, 0, 2.0), look=(-1, 0, 0))
