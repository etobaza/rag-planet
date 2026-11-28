import json
from pathlib import Path

import bmesh

from propkit import beam, box, cyl, lathe, prism, rod


def donor_mesh(source, part):
    data = source[part]
    mesh = bmesh.new()
    verts = [mesh.verts.new(point) for point in data["vertices"]]
    for face in data["faces"]:
        mesh.faces.new([verts[index] for index in face])
    if part == "Cab":
        for vert in verts:
            x, y, z = vert.co
            if abs(x) > 3.99 and 9.18 < y < 9.32 and -5.30 < z < -5.13:
                vert.co.x *= .966
    if part == "Coupler":
        notch = [edge for edge in mesh.edges if all(
            abs(v.co.x - .0065) < .003 and abs(v.co.z + 16.5846) < .004 and 2.45 < v.co.y < 2.80
            for v in edge.verts)]
        if notch:
            bmesh.ops.bevel(mesh, geom=notch, offset=.069, segments=1, affect="EDGES",
                            profile=.5, clamp_overlap=True)
    return mesh


def radiator_case():
    mesh = bmesh.new()
    hoops = []
    for z, width, height in ((-16.53, 2.82, 9.33), (-16.19, 3.23, 9.72),
                             (-14.99, 3.36, 10.24), (-12.36, 3.34, 10.33),
                             (-11.98, 3.16, 10.32)):
        profile = [(-width + .23, 4.52), (width - .23, 4.52), (width, 4.80),
                   (width, height - .59), (width - .54, height), (-width + .54, height),
                   (-width, height - .59), (-width, 4.80)]
        hoops.append([mesh.verts.new((x, y, z)) for x, y in profile])
    mesh.faces.new(tuple(reversed(hoops[0])))
    mesh.faces.new(hoops[-1])
    for front, rear in zip(hoops, hoops[1:]):
        for i in range(len(front)):
            j = (i + 1) % len(front)
            mesh.faces.new((front[i], front[j], rear[j], rear[i]))
    return mesh


def build_train(m):
    file = Path(__file__).resolve().parents[1] / "Source" / "TrainP2Mesh.json"
    donor = json.loads(file.read_text())["meshes"]
    body = m.part("Body", "Blue", color=(39, 89, 159), union=False)
    body.add(donor_mesh(donor, "Hood"))
    body.add(radiator_case())
    m.collide("Body", (0, 7.54, 5.59), (6.62, 5.97, 18.20))
    m.collide("Body", (0, 6.84, -14.07), (6.19, 4.69, 4.69))

    cab = m.part("Cab", "SteelDark", color=(77, 83, 92), union=False)
    cab.add(donor_mesh(donor, "Cab"))
    m.collide("Cab", (0, 4.66, -8.21), (7.63, .40, 8.66))
    m.collide("Cab", (0, 7.53, -3.92), (7.53, 5.84, .44))
    roof = m.part("Roof", "SteelDark", color=(61, 66, 74))
    roof.add(donor_mesh(donor, "Roof"))
    m.collide("Roof", (0, 14.18, -7.39), (7.17, .61, 8.60))
    glass = m.part("Glass", "Glass", color=(104, 147, 171), collide="None",
                   transparency=.37, shadow=False, union=False)
    glass.add(prism([(-12.23, 10.59), (-10.28, 13.86), (-10.13, 13.80), (-12.08, 10.54)],
                    -2.86, 2.86, axis="X"))

    console = m.part("CabControl", "SteelDark", color=(47, 51, 57), collide="None", shadow=False, union=False)
    console.add(donor_mesh(donor, "Console"))
    console.add(box((0, 5.39, -5.48), (1.49, 1.87, 1.84), bevel=.14))
    console.add(box((0, 6.51, -5.67), (2.72, .73, 2.51), bevel=.22))
    console.add(box((0, 7.67, -4.72), (2.72, 2.25, .64), bevel=.21, rot=(9, 0, 0)))
    console.add(box((0, 8.84, -4.55), (1.36, .48, .45), bevel=.105, rot=(9, 0, 0)))
    console.add(cyl((1.82, 10.37, -9.27), .32, .39, seg=10, bevel=.04))
    console.add(rod((1.82, 10.38, -9.27), (1.81, 10.93, -8.94), .135, seg=10))

    frame = m.part("Chassis", "SteelDark", color=(47, 51, 57), union=False)
    frame.add(box((0, 3.85, .08), (8.95, 1.42, 31.89), bevel=.14))
    frame.add(box((0, 2.38, .95), (3.81, 1.44, 11.30), bevel=.16))
    for z in (-8.43, 9.15):
        frame.add(box((0, 2.54, z), (3.87, .70, 9.6), bevel=.105))
        for x in (-3.62, 3.62):
            frame.add(box((x, 2.47, z), (.76, .89, 9.39), bevel=.113))
    m.collide("Chassis", (0, 3.52, .08), (8.86, 1.92, 31.83))

    rail = m.part("Steps", "Yellow", color=(215, 165, 72), collide="None", union=False)
    steps = m.part("Fittings", "SteelDark", color=(61, 66, 74), collide="None", union=False)
    for x in (-4.73, 4.73):
        side = 1 if x > 0 else -1
        rail.add(box((side * 4.40, 4.58, .07), (1.40, .35, 31.77), bevel=.087))
        rail.add(rod((x, 7.17, -15.41), (x, 7.17, -10.59), .117, seg=8, step=2.5))
        rail.add(rod((x, 7.17, -6.36), (x, 7.17, 15.35), .117, seg=8, step=2.5))
        for z in (-15.41, -10.59, -6.36, -.82, 4.79, 10.32, 15.35):
            rail.add(lathe([(.178, 4.64), (.178, 4.91), (.125, 4.99), (.125, 7.23)],
                           center=(x, 0, z), seg=8))
        for i in range(3):
            steps.add(box((side * 4.41, 2.19 + i * .70, -8.54), (.96, .21, 2.9), bevel=.054))
        for z in (-9.62, -7.42):
            steps.add(beam((side * 4.55, 2.14, z), (side * 4.47, 4.40, z), .27, .29, bevel=.04))
        steps.add(box((side * 3.45, 7.92, 8.75), (.30, 2.45, 5.61), bevel=.075))
        for i in range(6):
            steps.add(box((side * 3.60, 6.98 + i * .36, 8.75), (.25, .18, 5.38), bevel=.042))
    for z in (-15.41, 15.35):
        rail.add(rod((-4.73, 7.11, z), (4.73, 7.11, z), .124, seg=8, step=2.5))
        m.collide("Chassis", (0, 4.55, z), (9.39, .32, 1.42))
    m.collide("Chassis", (-4.40, 4.58, .07), (1.33, .33, 31.72))
    m.collide("Chassis", (4.40, 4.58, .07), (1.33, .33, 31.72))

    apron = m.part("Plow", "Yellow", color=(215, 165, 72), union=False)
    apron.add(prism([(-17.18, .58), (-15.38, .73), (-15.36, 3.36), (-16.23, 3.50)],
                    -4.10, 4.10, axis="X"))
    apron.add(prism([(15.16, .70), (17.08, .51), (16.28, 3.45), (15.26, 3.33)],
                    -4.01, 4.01, axis="X"))
    m.collide("Plow", (0, 1.99, -16.23), (8.13, 2.86, 1.69))
    m.collide("Plow", (0, 1.98, 16.17), (7.94, 2.85, 1.68))
    bumper = m.part("Bumpers", "SteelDark", color=(61, 66, 74), union=False, collide="None")
    bumper.add(donor_mesh(donor, "Coupler"))
    for z in (-16.08, 16.15):
        bumper.add(box((0, 3.68, z), (9.62, .51, .62), bevel=.12))
    bumper.add(box((0, 7.23, -16.56), (3.31, 3.89, .34), bevel=.13))
    for i in range(8):
        bumper.add(box((0, 5.81 + i * .415, -16.76), (3.06, .19, .24), bevel=.047))
    lamps = m.part("Lamps", "Neon", material="Neon", color=(255, 242, 211), collide="None", shadow=False)
    for x in (-2.94, 2.94):
        bumper.add(box((x, 5.66, -16.55), (1.48, 1.27, .49), bevel=.11))
        lamps.add(box((x, 5.68, -16.83), (1.07, .85, .22), bevel=.085))
        bumper.add(box((x, 5.39, 15.03), (1.12, .96, .38), bevel=.085))
        lamps.add(box((x, 5.41, 15.27), (.79, .66, .17), bevel=.062))

    profile = [(0, -.42), (1.53, -.42), (1.56, -.37), (1.56, -.28), (1.40, -.25),
               (1.40, .29), (1.32, .35), (.61, .35), (.54, .46), (0, .46)]
    for index, z in enumerate((-11.72, -5.14, 5.86, 12.45), 1):
        wheel = m.part(f"Wheel{index}", "SteelDark", color=(77, 83, 92), collide="None", shadow=False,
                       motion="Spin", axis=(1, 0, 0), pivot=(0, 1.40, z), union=False)
        for side in (-1, 1):
            wheel.add(lathe([(radius, length * side) for radius, length in profile],
                            center=(side * 2.56, 1.40, z), axis="X", seg=24))
        wheel.add(cyl((0, 1.40, z), .29, 4.54, axis="X", seg=12, bevel=.036))

    m.marker("Front", (0, 3.05, -17.33))
    m.marker("Horn", (0, 14.27, -9.65))
    m.marker("Seat", (0, 6.88, -5.65))
