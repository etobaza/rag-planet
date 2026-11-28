import math

from mathutils import Matrix, Vector
from propkit import beam, box, cyl, lathe, prism, railing, ring, wheel


def build_cement_mixer(model):
    tilt = math.radians(24)
    axis = Vector((0, math.sin(tilt), math.cos(tilt)))
    radial_up = Vector((0, axis.z, -axis.y))
    radial_right = Vector((1, 0, 0))
    centre = Vector((0, 7.25, -1.95))
    steel = (75, 80, 88)
    graphite = (45, 49, 55)
    zinc = (128, 135, 144)
    orange = (215, 114, 48)
    cream = (215, 200, 162)

    frame = model.part("Frame", "SteelDark", color=steel, union=False)
    for side in (-1, 1):
        x = side * 4.64
        frame.add(box((x, 1.74, -2.52), (.70, .86, 12.42), bevel=.09))
        model.collide("Frame", (x, 1.74, -2.52), (.70, .86, 12.42))
        base = (x, 1.96, -2.20)
        crown = (side * 4.86, 5.82, -2.20)
        frame.add(beam(base, crown, .72, .85, bevel=.09))
        model.collide_beam("Frame", base, crown, .70, .82)
        for z in (-5.62, .53):
            low = (x, 1.93, z)
            socket = (side * (4.79 if z < 0 else 4.82), 5.55 if z < 0 else 5.90, -2.20)
            frame.add(beam(low, socket, .61, .63, bevel=.075))
            model.collide_beam("Frame", low, socket, .60, .61)
        frame.add(box((side * 4.86, 5.84, -2.20), (1.00, 1.23, 1.40), bevel=.15))
        model.collide("Frame", (side * 4.86, 5.84, -2.20), (.96, 1.15, 1.34))
        for z in (-5.38, 2.24):
            frame.add(box((x, .91, z), (.60, 1.58, .62), bevel=.06),
                      box((x, .17, z), (1.25, .34, 1.06), bevel=.08))
            model.collide("Frame", (x, .82, z), (.62, 1.65, .64))
        frame.add(prism([(-6.03, 2.30), (-5.47, 3.10), (-1.31, 3.10), (-.61, 2.31),
                         (-.86, 2.09), (-1.62, 2.84), (-5.36, 2.84), (-5.84, 2.08)],
                        min(x, x + side * 1.57), max(x, x + side * 1.57), axis="X"))
    for z in (-7.93, -4.88, .53, 3.31):
        frame.add(box((0, 1.74, z), (9.30, .71, .56), bevel=.08))
        model.collide("Frame", (0, 1.74, z), (9.30, .71, .56))
    for side in (-1, 1):
        frame.add(beam((side * 1.53, 1.70, -8.10), (0, 1.16, -10.73), .43, .53, bevel=.07))
    frame.add(ring((0, 1.15, -11.02), .55, .29, .29, seg=20))
    model.collide("Frame", (0, 1.30, -9.66), (1.27, .55, 3.30))

    tyres = model.part("Wheels", "Rubber", color=graphite, union=False)
    hubs = model.part("Hubs", "Steel", color=zinc, collide="None", union=False)
    for z in (-4.75, -2.01):
        hubs.add(cyl((0, 1.22, z), .22, 10.65, axis="X", seg=12))
        for side in (-1, 1):
            x = side * 5.47
            tire, rim = wheel((x, 1.22, z), 1.22, .96, axis="X", seg=24)
            tyres.add(tire)
            hubs.add(rim, cyl((x + side * .43, 1.22, z), .28, .22, axis="X", seg=14, bevel=.04))
            model.collide("Wheels", (x, 1.22, z), (.94, 2.28, 2.29))

    engine = model.part("Drive", "SteelDark", color=graphite, union=False)
    housing = (0, 3.14, -7.90)
    engine.add(box(housing, (3.55, 2.65, 2.03), bevel=.21))
    engine.add(box((0, 3.18, -8.94), (2.76, 1.73, .13), bevel=.05))
    for index in range(5):
        engine.add(box((0, 2.48 + index * .29, -9.02), (2.48, .12, .13), bevel=.035))
    engine.add(cyl(centre + axis * -6.08, .70, .63, axis=axis, seg=20, bevel=.08),
               cyl(centre + axis * -6.38, .45, .39, axis=axis, seg=16, bevel=.05))
    model.collide("Drive", housing, (3.51, 2.60, 2.03))

    def drum_color(_point, face, normal):
        d = face - centre
        axial = d.dot(axis)
        radial = d - axial * axis
        if axial > 4.89:
            return graphite
        if normal.dot(radial) < -.07 or (axial < -5.10 and normal.dot(axis) > .5):
            return graphite
        if -1.66 < axial < -.86:
            return cream
        if (-3.88 < axial < -3.65) or (.82 < axial < 1.10) or (3.19 < axial < 3.46):
            return (179, 85, 35)
        return orange

    drum = model.part("Drum", "Orange", color=orange, motion="Spin", axis=axis, pivot=centre,
                      paint=drum_color, union=False)
    profile = [
        (0, -5.59), (2.02, -5.59), (2.20, -5.43), (2.27, -5.16), (3.47, -3.88),
        (3.65, -3.80), (3.60, -3.65), (4.09, -2.27), (4.21, -1.66), (4.23, -.86),
        (4.24, .82), (4.33, .94), (4.15, 1.10), (3.37, 3.19), (3.39, 3.30),
        (3.25, 3.46), (2.96, 4.89), (3.05, 5.10), (3.04, 5.23), (2.93, 5.33),
        (2.68, 5.33), (2.56, 5.20), (2.57, 4.99), (2.76, 4.10), (3.08, 3.26),
        (3.86, 1.10), (3.94, .25), (3.91, -1.66), (3.81, -2.27), (3.29, -3.72),
        (2.03, -5.02), (1.88, -5.16), (0, -5.16),
    ]
    drum.add(lathe(profile, centre, axis=axis, seg=40))
    sectors = 12
    sections = [(-5.13, -3.68, 2.01, 3.28), (-3.68, -2.26, 3.28, 3.82),
                (-2.26, 1.10, 3.82, 3.89), (1.10, 3.26, 3.89, 3.09),
                (3.26, 5.30, 3.09, 2.61)]
    for index in range(sectors):
        phase = 2 * math.pi * index / sectors
        radial = radial_right * math.cos(phase) + radial_up * math.sin(phase)
        tangent = axis.cross(radial)
        for start, end, inner_start, inner_end in sections:
            inset = math.cos(math.pi / sectors)
            a = centre + axis * start + radial * (inner_start * inset + .14)
            b = centre + axis * end + radial * (inner_end * inset + .14)
            forward = (b - a).normalized()
            rotate = Matrix((tangent, forward, tangent.cross(forward))).transposed()
            width = 2 * (max(inner_start, inner_end) + .17) * math.sin(math.pi / sectors)
            model.collide("Drum", (a + b) / 2, (width, (b - a).length + .11, .40), rot=rotate)
    rear = centre + axis * -5.22
    rear_frame = Matrix((radial_right, radial_up, axis)).transposed()
    for x, width, high in ((0, 1.54, 3.78), (-1.30, 1.11, 2.76), (1.30, 1.11, 2.76)):
        model.collide("Drum", rear + radial_right * x, (width, high, .33), rot=rear_frame)
    vanes = model.part("Vanes", "SteelDark", color=steel, union=False)
    for index in range(3):
        phase = 2 * math.pi * index / 3 + .16
        radial = radial_right * math.cos(phase) + radial_up * math.sin(phase)
        tangent = radial.cross(axis)
        rotate = Matrix((tangent, radial, axis)).transposed()
        at = centre + radial * 3.74 + axis * -.41
        vanes.add(box(at, (.38, .60, 3.07), rot=rotate, bevel=.09))
        model.collide("Vanes", at, (.37, .55, 3.0), rot=rotate)

    access = model.part("Access", "Steel", color=steel, union=False)
    landing_top = 6.30
    stairs_top = 6.91
    pitch = .48
    for step in range(10):
        z = stairs_top + pitch * (step + .5)
        y = landing_top - step * .60
        access.add(box((0, y - .10, z), (4.56, .20, .47), bevel=.035))
        model.collide("Access", (0, y - .14, z), (4.56, .28, .483))
    landing_center = (1.19, landing_top - .16, 5.59)
    access.add(box(landing_center, (6.98, .32, 2.66), bevel=.075))
    model.collide("Access", landing_center, (6.95, .32, 2.65))
    for side in (-1, 1):
        x = side * 2.22
        a, b = (x, 5.96, 6.61), (x, .61, 11.78)
        access.add(beam(a, b, .37, .47, bevel=.07))
        model.collide_beam("Access", a, b, .35, .44)
        access.add(railing([(x, 6.23, 6.81), (x, .89, 11.65)], height=2.70, radius=.09, spacing=1.82))
        model.collide_beam("Access", (x, 8.85, 6.81), (x, 3.51, 11.65), .20, .30)
        model.collide_beam("Access", (x, 7.52, 6.81), (x, 2.18, 11.65), .16, .23)
    for x in (-2.05, 4.38):
        access.add(box((x, 3.15, 5.61), (.43, 6.04, .47), bevel=.055),
                   box((x, .13, 5.61), (.86, .27, .87), bevel=.065))
        model.collide("Access", (x, 3.10, 5.61), (.43, 6.20, .47))
    access.add(railing([(2.29, 6.26, 4.37), (4.58, 6.26, 4.37), (4.58, 6.26, 6.80),
                        (2.29, 6.26, 6.80)], height=2.71, radius=.09, spacing=1.79))
    for a, b in (((2.29, 8.88, 4.37), (4.58, 8.88, 4.37)),
                 ((4.58, 8.88, 4.37), (4.58, 8.88, 6.80)),
                 ((4.58, 8.88, 6.80), (2.29, 8.88, 6.80))):
        model.collide_beam("Access", a, b, .18, .25)

    model.marker("Mouth", centre + axis * 5.35, look=axis, up=radial_up)
    model.marker("Bowl", centre + axis * .91 - radial_up * .38, look=axis, up=radial_up)
    model.marker("Load", (3.31, 7.18, 5.67))
    model.marker("Approach", (0, 0, 11.85))
    model.marker("Control", (-8.12, 0, -5.17))
