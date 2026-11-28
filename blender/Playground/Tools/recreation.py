import math
import random

from propkit import box, cyl, ladder, lathe, prism, ring, rod, sweep, torus


def trampoline(m):
    pad_top = 3.39
    frame = m.part("Frame", "Steel", color=(140, 149, 158), union=False)
    frame.add(torus((0, 2.84, 0), 8.47, .22, seg=40, sides=7))
    for index in range(8):
        angle = index * math.tau / 8 + math.pi / 12
        x, z = math.sin(angle), math.cos(angle)
        at = (8.48 * x, 0, 8.48 * z)
        frame.add(cyl((at[0], 1.49, at[2]), .25, 2.58, seg=9))
        frame.add(cyl((at[0], .16, at[2]), .57, .32, seg=10, radius2=.34))
        brace_angle = angle + .26
        frame.add(rod((at[0], .55, at[2]), (8.44 * math.sin(brace_angle), 2.90, 8.44 * math.cos(brace_angle)), .14, seg=7))
    pad = m.part("Pad", "Blue", color=(48, 95, 159))
    pad.add(lathe([(7.78, 2.28), (7.72, 3.05), (7.73, 3.29), (7.89, pad_top),
                   (8.90, pad_top), (9.14, 3.23), (9.18, 2.98), (8.97, 2.83),
                   (8.04, 2.73), (7.97, 2.28)], seg=40, closed=True))
    for index in range(12):
        angle = 30 * index
        x, z = math.sin(math.radians(angle)) * 8.47, math.cos(math.radians(angle)) * 8.47
        m.collide("Pad", (x, 3.10, z), (4.18, .48, 1.33), (0, angle, 0))
    mat = m.part("Mat", "Rubber", color=(44, 47, 52), motion="Slide", axis=(0, -1, 0), pivot=(0, 3.14, 0), travel=.76)
    mat.add(cyl((0, 3.14, 0), 7.85, .15, seg=40))
    for turn in (0, 45, 90, 135):
        m.collide("Mat", (0, 3.10, 0), (14.65, .18, 5.48), (0, turn, 0))
    stair = m.part("Step", "Plate", color=(134, 148, 158), union=False)
    for height, center, depth in ((.88, -11.23, 1.40), (1.72, -10.34, 1.36), (2.54, -9.42, 1.28)):
        stair.add(box((0, height - .16, center), (5.18, .32, depth), bevel=.08))
        m.collide("Step", (0, height - .16, center), (5.08, .32, depth - .10))
    for x in (-2.34, 2.34):
        stair.add(rod((x, .18, -11.57), (x, 2.72, -8.90), .20, seg=8))
        stair.add(box((x, .11, -11.64), (.65, .22, .70), bevel=.07))
    m.marker("Bed", (0, 3.24, 0))


def seesaw(m):
    pivot = (0, 6.4, 0)
    steel = m.part("Base", "SteelDark", color=(88, 94, 104), union=False)
    for x in (-2.9, 2.9):
        steel.add(box((x, .19, 0), (1.82, .38, 5.38), bevel=.10))
        steel.add(prism([(-1.88, .35), (-1.26, 5.45), (-.70, 6.94), (.70, 6.94),
                        (1.26, 5.45), (1.88, .35)], x - .40, x + .40, axis="X"))
        steel.add(cyl((x, pivot[1], 0), .81, 1.02, axis="X", seg=14, bevel=.09))
        steel.add(cyl((math.copysign(3.53, x), pivot[1], 0), .37, .35, axis="X", seg=10, bevel=.05))
        m.collide("Base", (x, 3.15, 0), (.73, 5.88, 2.42))
    steel.add(cyl(pivot, .21, 5.74, axis="X", seg=14))
    beam = m.part("Beam", "Yellow", color=(224, 158, 42), motion="Hinge", axis=(1, 0, 0), pivot=pivot, travel=14, union=False)
    beam.add(box((0, 6.48, 0), (4.17, .65, 37.4), bevel=.14))
    beam.add(ring(pivot, .72, .49, 4.58, axis="X", seg=16))
    m.collide("Beam", (0, 6.61, 0), (4.08, .53, 37.22))
    grips = m.part("Grips", "SteelDark", color=(58, 62, 71), collide="None", motion="Hinge", axis=(1, 0, 0), pivot=pivot, travel=14, union=False)
    for sign in (-1, 1):
        z = sign * 15.9
        grips.add(box((0, 6.92, z), (4.28, .28, 5.12), bevel=.095))
        for at in (z - 1.13, z + 1.13):
            grips.add(sweep([(-1.64, 6.93, at), (-1.64, 8.00, at), (-1.33, 8.24, at),
                             (1.33, 8.24, at), (1.64, 8.00, at), (1.64, 6.93, at)], .18, sides=7))
        grips.add(box((0, 6.53, sign * 18.70), (4.05, .48, .58), bevel=.16))
        m.collide("Beam", (0, 6.94, z), (4.17, .25, 4.94))
        m.marker("EndA" if sign < 0 else "EndB", (0, 7.05, z))
    m.marker("Hinge", pivot, look=(1, 0, 0))


def bounce_castle(m):
    blue = (48, 103, 172)
    seam = (37, 66, 103)
    floor = m.part("Floor", "Blue", material="Plastic", color=blue, union=False)
    floor.add(box((0, 1, 0), (22.7, 2.0, 22.7), bevel=.62))
    for x in (-6, -2, 2, 6):
        floor.add(box((x, 1.95, -.6), (3.92, .44, 17.12), bevel=.21))
    m.collide("Floor", (0, 1.06, 0), (22.4, 2.12, 22.4))
    walls = m.part("Walls", "Blue", material="Plastic", color=blue, union=False)
    posts = m.part("Towers", "Red", material="Plastic", color=(160, 53, 52), union=False)
    roofs = m.part("Roofs", "Blue", material="Plastic", color=seam, collide="None", union=False)
    net = m.part("Net", "Screen", color=(62, 72, 86), collide="None", shadow=False, union=False)
    for x, z in ((-9.72, -9.72), (-9.72, 9.72), (9.72, -9.72), (9.72, 9.72)):
        posts.add(lathe([(0, 1.83), (1.16, 1.83), (1.37, 2.10), (1.37, 10.16),
                        (1.25, 10.49), (0, 10.49)], center=(x, 0, z), seg=16))
        roofs.add(lathe([(0, 10.17), (1.37, 10.17), (1.48, 10.36), (1.48, 10.89),
                        (1.27, 11.18), (0, 11.24)], center=(x, 0, z), seg=16))
        m.collide("Towers", (x, 6.47, z), (2.48, 9.25, 2.48))
    for x, z, across in ((-9.72, 0, False), (9.72, 0, False), (0, 9.72, True)):
        def span(width, height):
            return (width, height, 1.90) if across else (1.90, height, width)
        walls.add(box((x, 3.1, z), span(18.66, 2.31), bevel=.48))
        walls.add(box((x, 9.02, z), span(18.46, 1.0), bevel=.26))
        m.collide("Walls", (x, 5.72, z), span(18.0, 7.26))
        mesh_x, mesh_z, mesh_width, mesh_depth = (x, z, 17.25, .16) if across else (x, z, .16, 17.25)
        net.add(box((mesh_x, 6.32, mesh_z), (mesh_width, 4.92, mesh_depth), split=False))
    for side in (-1, 1):
        walls.add(box((side * 7.14, 3.0, -9.72), (5.5, 1.96, 1.86), bevel=.42))
        m.collide("Walls", (side * 7.25, 2.88, -9.72), (5.26, 1.86, 1.78))
    net.transparency = .65
    ramp = m.part("Ramp", "Blue", material="Plastic", color=blue, union=False)
    ramp.add(prism([(-15.01, .08), (-14.78, .30), (-11.27, 1.81), (-10.86, 1.81), (-10.86, .10)], -4.36, 4.36, axis="X"))
    for x in (-3.88, 3.88):
        ramp.add(sweep([(x, .28, -14.9), (x, .60, -14.52), (x, 2.10, -11.28)], .22, sides=9))
    m.collide_beam("Ramp", (0, .15, -14.85), (0, 1.95, -10.54), 8.38, .30)
    roofs.add(cyl((0, .94, 11.52), .32, .72, axis="Z", seg=12, bevel=.12))
    m.marker("Bounce", (0, 2.19, 0))
    m.marker("Entry", (0, 0, -16.24), look=(0, 0, 1))


def foam_pit(m):
    shell = m.part("Shell", "Concrete", color=(113, 124, 133), union=False)
    rim = m.part("Rim", "Blue", color=(46, 74, 119), union=False)
    escape = m.part("Ladder", "Steel", color=(163, 170, 179), collide="None", union=False)
    shell.add(box((0, -6.72, 0), (22.45, .55, 22.45), bevel=.13))
    for side in (-1, 1):
        shell.add(box((side * 11.42, -3.61, 0), (1.04, 6.48, 23.6), bevel=.11))
        shell.add(box((0, -3.61, side * 11.42), (22.1, 6.48, 1.04), bevel=.11))
        rim.add(box((side * 11.42, -.115, 0), (1.07, .48, 23.92), bevel=.15))
        rim.add(box((0, -.115, side * 11.42), (21.61, .48, 1.07), bevel=.15))
        m.collide("Shell", (side * 11.42, -3.32, 0), (1.01, 6.87, 23.6))
        m.collide("Shell", (0, -3.32, side * 11.42), (21.80, 6.87, 1.01))
        exit_index = 1 if side < 0 else 2
        escape.add(ladder((0, -6.01, side * 10.48), 7.34, width=2.65, rung=.81, facing=(0, 0, side), stile=.24))
        for x in (-1.325, 1.325):
            for y in (-5.62, -2.35, -.22):
                escape.add(rod((x, y, side * 10.48), (x, y, side * 10.97), .118, seg=9))
        m.marker(f"Climb{exit_index}", (0, -2.59, side * 10.31), look=(0, 0, side))
        m.marker(f"Exit{exit_index}", (0, .12, side * 12.61), look=(0, 0, side))

    support = m.part("FoamBase", "Fabric", color=(52, 76, 115), union=False)
    support.add(box((0, -5.61, 0), (21.75, 2.02, 21.75), bevel=.24))
    m.collide("FoamBase", (0, -5.23, 0), (21.75, 2.67, 21.75))
    source = random.Random(43)
    colors = (("BlueFoam", (56, 104, 166)), ("PaleFoam", (105, 147, 179)), ("AmberFoam", (202, 137, 53)))
    shades = [m.part(name, "Fabric", color=color, collide="None", union=False) for name, color in colors]
    for row in range(8):
        for column in range(8):
            x = max(-9.21, min(9.21, (column - 3.5) * 2.68 + source.uniform(-.17, .17)))
            z = max(-9.21, min(9.21, (row - 3.5) * 2.68 + source.uniform(-.17, .17)))
            y = source.uniform(-4.21, -3.91)
            shade = shades[0 if source.random() < .57 else source.choice((1, 1, 2))]
            size = (source.uniform(2.22, 2.54), source.uniform(1.55, 1.98), source.uniform(2.20, 2.53))
            shade.add(box((x, y, z), size, bevel=.22, rot=(source.uniform(-8, 8), source.uniform(-16, 16), source.uniform(-8, 8))))
    m.marker("Foam", (0, -2.97, 0))
