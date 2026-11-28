import math
import random

import bmesh
from propkit import beam, box, cyl, prism, rock, sweep


def acid_vat(model):
    width, depth = 44.0, 28.0
    steel = (77, 87, 88)
    charcoal = (43, 50, 54)
    yellow = (193, 151, 39)

    def basin_paint(_point, face, _normal):
        inner = abs(face.x) < 22.14 and abs(face.z) < 14.14
        if inner and face.y < .50:
            return (101, 119, 58)
        if inner:
            return (114, 126, 82)
        if face.y > 1.06:
            return (116, 122, 110)
        return steel

    vat = model.part("Vat", "Steel", color=steel, paint=basin_paint)
    vat.add(box((0, .67, 0), (46.92, 1.34, 31.04), bevel=.13))
    vat.cut(box((0, 1.32, 0), (width, 2.03, depth), bevel=.055))
    model.collide("Vat", (0, .168, 0), (46.62, .336, 30.76))
    for side in (-1, 1):
        model.collide("Vat", (side*22.69, .75, 0), (1.40, 1.15, 30.79))
        model.collide("Vat", (0, .75, side*14.69), (44.0, 1.15, 1.40))

    acid = model.part("Acid", "Green", material="Glass", color=(201, 221, 118), collide="None",
                      transparency=.22, shadow=False)
    acid.add(box((0, .54, 0), (43.94, .32, 27.94), split=False))

    panels = (-19.9, -14.4, -8.7, -2.9, 2.9, 8.7, 14.4, 19.9)

    def armor_paint(_point, face, _normal):
        slot = min(range(len(panels)), key=lambda index: abs(face.x-panels[index]))
        return yellow if abs(face.z) > 14.95 and slot % 2 == 0 else charcoal

    armor = model.part("Armor", "SteelDark", color=charcoal, paint=armor_paint, union=False)
    for side in (-1, 1):
        for x in panels:
            armor.add(box((x, .71, side*15.48), (3.67, .82, .45), bevel=.065))
            model.collide("Armor", (x, .71, side*15.48), (3.60, .76, .42))
        for z in (-12.55, 12.55):
            armor.add(box((side*22.81, .56, z), (2.07, .82, 1.35), bevel=.10))
            model.collide("Armor", (side*22.81, .56, z), (1.98, .79, 1.28))

    walk_x, walk_width, walk_end = -27.42, 8.05, 14.85
    guard_x, deck = -31.15, 1.19
    access = model.part("Walk", "Steel", color=(109, 119, 120), material="DiamondPlate", union=False)
    access.add(box((walk_x, 1.02, 0), (walk_width, .34, walk_end * 2), bevel=.10))
    model.collide("Walk", (walk_x, 1.02, 0), (walk_width - .12, .34, walk_end * 2 - .07))
    supports = model.part("WalkSupports", "SteelDark", color=(62, 71, 78), union=False)
    for x in (-30.89, -24.18):
        supports.add(box((x, .73, 0), (.29, .42, 29.29), bevel=.048))
        for z in (-12.84, -5.2, 5.2, 12.84):
            supports.add(box((x, .51, z), (.38, .72, .45), bevel=.045))
            supports.add(box((x, .105, z), (.81, .21, .68), bevel=.06))
            model.collide("WalkSupports", (x, .43, z), (.36, .86, .42))
    for side in (-1, 1):
        for index, top in enumerate((.98, .65, .32)):
            z = side * (walk_end + .92 * (index + .5))
            access.add(box((walk_x, (top - .14) / 2, z), (walk_width - .03, top + .14, .927), bevel=.047))
            model.collide("Walk", (walk_x, top / 2, z), (walk_width - .14, top, .923))

    rail = model.part("Guard", "Yellow", color=yellow, union=False, shadow=False)
    rail_top = .19
    anchors = (-17.30, -14.28, -10.71, -7.14, -3.57, 0, 3.57, 7.14, 10.71, 14.28, 17.30)
    def deck_at(z):
        return deck - max(0, abs(z) - 14.28) * .31
    for z in anchors:
        y = deck_at(z)
        rail.add(box((guard_x, y + 1.40, z), (.25, 2.84, .25), bevel=.028))
        model.collide("Guard", (guard_x, y + 1.42, z), (.24, 2.93, .24))
    for z, next_z in ((-17.30, -14.28), (-14.28, 14.28), (14.28, 17.30)):
        for lift in (1.47, 2.82):
            a, b = (guard_x, deck_at(z) + lift, z), (guard_x, deck_at(next_z) + lift, next_z)
            rail.add(beam(a, b, rail_top, rail_top, bevel=.024))
            model.collide_beam("Guard", a, b, .20, .22)

    def equipment_paint(_point, face, _normal):
        return (76, 86, 88) if face.x > 26.21 else charcoal

    equipment = model.part("Equipment", "SteelDark", color=charcoal, paint=equipment_paint, union=False)
    valve = model.part("Pipes", "Steel", color=(103, 108, 91), union=False)
    for index, (z, height) in enumerate(((-4.6, 2.55), (.06, 2.17), (4.76, 2.66))):
        equipment.add(box((24.98, .21, z), (2.77, .42, 2.22), bevel=.12),
                      box((24.91, height/2+.15, z), (2.35, height, 1.73), bevel=.16),
                      box((26.07, height*.59, z), (.33, height*.53, 1.39), bevel=.10))
        for fraction in (.42, .54, .66, .78):
            equipment.add(box((26.26, height*fraction, z), (.19, .12, 1.07), bevel=.037))
        model.collide("Equipment", (25.01, height/2+.14, z), (2.55, height+.22, 1.70))
        y = height+.22
        points = [(24.72, y-.02, z), (24.60, y+.72, z), (24.27, y+.97, z),
                  (23.25, y+.97, z), (22.94, y+.62, z), (22.94, 1.23, z)]
        valve.add(sweep(points, .22 + index*.018, sides=10))
        valve.add(cyl((22.94, 1.53, z), .34, .22, seg=14, bevel=.045))
        model.collide_beam("Pipes", points[2], points[3], .44 + index*.036)
    model.marker("Surface", (0, .70, 0), look=(0, 1, 0), up=(0, 0, -1))
    for index, point in enumerate(((walk_x, deck, -9.0), (25.1, 0.0, -9.2),
                                   (-12.0, 0.0, -17.8), (12.0, 0.0, -17.8)), 1):
        model.marker(f"Rescue{index}", point)


def lava_bed(model):
    basalt = (61, 53, 50)
    profile = [(11.91, .34), (11.92, .70), (12.60, 1.21), (13.34, 1.36), (14.26, 1.13),
               (15.49, .62), (16.69, .24), (16.73, .015), (12.00, .015)]

    rim = model.part("Rim", "Stone", material="Basalt", color=basalt, union=False)
    rim.add(box((0, .206, 0), (25.60, .208, 111.22), bevel=.045))
    model.collide("Rim", (0, .165, 0), (24.24, .33, 109.10))
    for side in (-1, 1):
        rim.add(prism([(side*x, y) for x, y in profile], -54.25, 54.25, axis="Z"))
        for (x0, y0), (x1, y1) in zip(profile[1:6], profile[2:7]):
            end = side * (x1-x0)
            rise = y1-y0
            run = math.hypot(end, rise)
            angle = math.degrees(math.atan2(rise*side, x1-x0))
            thickness = .36
            offset_x = math.sin(math.radians(angle)) * thickness / 2
            offset_y = math.cos(math.radians(angle)) * thickness / 2
            model.collide("Rim", (side*(x0+x1)/2 + offset_x, (y0+y1)/2-offset_y, 0),
                          (run+.04, thickness, 108.56), rot=(0, 0, angle))

        end_profile = [(side*53.90,.32), (side*54.09,.81), (side*54.73,1.26),
                       (side*55.62,1.12), (side*56.34,.64), (side*57.38,.21),
                       (side*57.40,.074), (side*54.02,.074)]
        rim.add(prism(end_profile, -16.47, 16.47, axis="X"))
        for step, (z, top, length) in enumerate(((54.25, .93, .72), (55.00, 1.15, .96),
                                                 (55.91, .90, .86), (56.85, .44, 1.02))):
            model.collide("Rim", (0, top/2, side*z), (32.82-step*.10, top, length))

    liquid = model.part("Lava", "Neon", material="Neon", color=(255, 125, 43), collide="None", shadow=False)
    liquid.add(box((0, .53, 0), (23.90, .34, 107.79)))
    def crust_paint(_point, face, normal):
        if normal.y < .43 and face.y < .91:
            return (128, 81, 43)
        grain = math.sin(face.x*.62+face.z*.31)
        return (57+int(8*grain), 53+int(6*grain), 48+int(3*grain))

    crust = model.part("Crust", "Stone", material="CrackedLava", color=(74, 65, 59), paint=crust_paint,
                       collide="None", shadow=False, union=False)
    rng = random.Random(719)
    crust_plan = [(-7.7, -44.0, 3.2, 5.6), (5.45, -36.4, 4.8, 5.7),
                  (-4.9, -24.6, 4.7, 7.6), (7.0, -16.4, 3.6, 6.3),
                  (1.9, .8, 5.7, 9.8), (-6.2, 15.4, 3.8, 5.3),
                  (6.6, 24.3, 3.95, 7.7), (-5.5, 36.4, 4.8, 8.1), (4.6, 45.1, 4.5, 5.0)]
    for index, (x, z, ax, az) in enumerate(crust_plan):
        n = 7+(index % 4)
        points = [(x + math.cos(a*math.tau/n)*ax*rng.uniform(.83, 1.0),
                   z + math.sin(a*math.tau/n)*az*rng.uniform(.83, 1.0)) for a in range(n)]
        plate = prism(points, .58, .87+rng.uniform(.08,.25), axis="Y", split=False)
        bmesh.ops.bevel(plate, geom=list(plate.edges), offset=.12, segments=1, affect="EDGES")
        for vertex in plate.verts:
            u, y, v = vertex.co
            vertex.co.y = y + (math.sin(u*.77+v*.69)*.07 if y > .80 else 0)
        crust.add(plate)

    stones = model.part("Escarpments", "Stone", material="Basalt", color=(60, 48, 45), union=False)
    for side in (-1, 1):
        for index, z in enumerate((-43., -29.7, -14.2, 9.0, 24.7, 42.3)):
            x = side*(13.31 + rng.uniform(-.31,.43))
            high = .92+rng.uniform(.20,.74)
            wide = 1.7+rng.uniform(.18,.65)
            length = 2.55+rng.uniform(.22,1.13)
            stones.add(rock((x, 1.18, z+side*.53), (wide, high, length), seed=579+index+int((side+1)*25),
                            rough=.13, flat=.2, subdiv=2))
            model.collide("Escarpments", (x, 1.19, z+side*.53), (.74*wide, .78*high, .75*length))

    grates = model.part("Grates", "SteelDark", color=(43, 46, 50), collide="None", union=False)
    slots = model.part("Slots", "Neon", material="Neon", color=(231, 130, 47), collide="None",
                       shadow=False, union=False)
    for side in (-1, 1):
        for z in (-47.7, -7.2, 33.0):
            grates.add(box((side*14.54, 1.07, z), (1.11, .61, 3.32), bevel=.087))
            for offset in (-1.05, -.35, .35, 1.05):
                slots.add(box((side*15.13, 1.13, z+offset), (.21, .23, .26), split=False))
    model.marker("Surface", (0, .70, 0), look=(0, 1, 0), up=(0, 0, -1))
