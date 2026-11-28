import math

import bmesh

from propkit import beam, box, cyl, grid, lathe, model, prism, ring, rod, span, sphere, sweep, torus, wheel
from park_stations import tesla_coil
from recreation import trampoline, seesaw
from press_albedo import atlas as press_atlas, uv as press_uv


def polar(radius, angle, y=0.0):
    return (radius * math.sin(math.radians(angle)), y, radius * math.cos(math.radians(angle)))


def stripes_on_band(part, centre, width, height, depth, count, normal="Z"):
    step = width / count
    for i in range(count):
        if i % 2:
            continue
        x = centre[0] - width / 2 + step * (i + 0.5)
        if normal == "Z":
            part.add(box((x, centre[1], centre[2]), (step * 0.92, height, depth), rot=(0, 0, 35)))


@model
def Fan(m):
    hub_y = 17
    hub = (0, hub_y, 0)
    mounting = 10.8
    ochre = (214, 166, 55)
    graphite = (53, 58, 66)
    steel = (122, 129, 140)

    def in_plane(radius, angle, depth):
        return (math.sin(angle) * radius, hub_y + math.cos(angle) * radius, depth)

    def shroud_paint(_point, face, _normal):
        radius = math.hypot(face.x, face.y - hub_y)
        if radius < 12.55:
            return graphite if abs(face.z) < 2.88 else steel
        return (190, 140, 53) if abs(face.z) < .21 else ochre

    base = m.part("Base", "SteelDark", color=graphite, union=False)
    base.add(box((0, .72, .95), (27, 1.44, 13.1), bevel=.36))
    m.collide("Base", (0, .72, .95), (26.8, 1.44, 12.9))
    housing = m.part("Housing", "Yellow", paint=shroud_paint)
    section = [
        (12.46, -3.69), (13.25, -3.69), (13.64, -3.33), (13.64, -2.87),
        (13.35, -2.59), (13.35, -.20), (13.52, -.17), (13.52, .17),
        (13.35, .20), (13.35, 2.59), (13.64, 2.87), (13.64, 3.33),
        (13.25, 3.69), (12.46, 3.69), (12.23, 3.48), (12.18, 2.75),
        (12.18, -2.75), (12.23, -3.48),
    ]
    housing.add(lathe(section, center=hub, axis="Z", seg=48, closed=True))
    def support_paint(_point, face, _normal):
        return steel if face.y > 7.35 and abs(face.z) > 2.40 else ochre

    support = m.part("Support", "Yellow", paint=support_paint)
    for side in (-1, 1):
        points = [(side*8.5, 1.40), (side*13.0, 1.40), (side*12.40, 3.0),
                  (side*10.87, 9.20), (side*9.68, 9.20), (side*8.01, 6.95)]
        foot = prism(points, -2.40, 2.40, axis="Z", split=False)
        bmesh.ops.bevel(foot, geom=list(foot.edges), offset=.16, segments=1, affect="EDGES")
        support.add(foot, box((side*mounting, 1.64, 0), (4.7, .45, 5.45), bevel=.12))
        for depth in (-2.52, 2.52):
            support.add(cyl((side*10.09, 8.12, depth), 1.02, .68, axis="Z", seg=14, bevel=.11))
        m.collide("Support", (side*10.73, 3.27, 0), (4.23, 3.65, 4.72))
        m.collide("Support", (side*9.76, 6.82, 0), (2.86, 3.82, 4.62))

    motor = m.part("Motor", "SteelDark", color=graphite, union=False)
    motor.add(lathe([(2.30, 3.94), (2.75, 4.08), (2.75, 4.37), (2.36, 4.52),
                     (2.36, 6.62), (2.51, 6.78), (2.27, 7.28), (1.79, 7.54)],
                    center=hub, axis="Z", seg=24))
    motor.add(ring((0, hub_y, 3.29), 1.04, .78, 1.66, axis="Z", seg=24))
    for angle in range(0, 360, 30):
        theta = math.radians(angle)
        motor.add(box(in_plane(2.38, theta, 5.54), (.42, .34, 1.92),
                      rot=(0, 0, -angle), bevel=.045, split=False))
    for side in (-1, 1):
        low, high = (side*3.5, 1.71, 4.76), (side*1.22, 15.42, 5.67)
        motor.add(beam(low, high, .74, .88, up=(0, 0, 1), bevel=.11),
                  box((side*3.5, 1.69, 4.68), (1.35, .54, 1.7), bevel=.13))
        m.collide_beam("Motor", low, high, .72, .86)
    motor.add(box((0, 15.31, 5.69), (4.32, .74, 1.86), bevel=.12))
    m.collide("Motor", (0, hub_y, 5.42), (4.65, 4.65, 4.20))

    guard = m.part("Guard", "Steel", color=(100, 107, 118), union=False, shadow=False)
    for depth in (-3.42, 3.42):
        for radius, segments in ((4.10, 32), (6.75, 36), (9.48, 40), (12.04, 48)):
            guard.add(torus((0, hub_y, depth), radius, .153, axis="Z", seg=segments, sides=6))
        for angle in range(0, 360, 60):
            theta = math.radians(angle + 10)
            guard.add(rod(in_plane(1.55, theta, depth), in_plane(12.41, theta, depth), .205, seg=8))
        guard.add(lathe([(1.86, -.31), (2.02, -.16), (2.02, .19), (1.79, .31)],
                        center=(0, hub_y, depth), axis="Z", seg=20))
        for index in range(-7, 7):
            height = (index + .5) * 1.72
            inner_edge = abs(height) - .86
            width = 2 * math.sqrt(12.04**2 - inner_edge**2)
            m.collide("Guard", (0, hub_y + height, depth), (width, 1.73, .42))

    def rotor_paint(_point, face, _normal):
        radius = math.hypot(face.x, face.y - hub_y)
        return steel if radius < 2.3 else (78, 85, 95)

    rotor = m.part("Rotor", "Steel", paint=rotor_paint, collide="None", motion="Spin",
                   axis=(0, 0, -1), pivot=hub, union=False)
    rotor.add(lathe([(1.13, -2.21), (1.68, -1.92), (2.35, -1.39), (2.45, -.96),
                     (2.45, 1.02), (2.22, 1.57), (.62, 1.57), (.62, 2.68)],
                    center=hub, axis="Z", seg=24))
    blade_profile = [(-.68, 1.93), (-1.55, 5.55), (-2.12, 9.42), (-2.02, 11.53),
                     (-.73, 11.88), (1.53, 11.58), (1.75, 10.91), (1.45, 8.44),
                     (.70, 4.74), (.41, 1.89)]
    for index in range(6):
        blade = prism(blade_profile, -.18, .18, axis="Z", split=False)
        bmesh.ops.bevel(blade, geom=list(blade.edges), offset=.072, segments=1, affect="EDGES")
        theta = math.radians(60 * index + 9)
        cosine, sine = math.cos(theta), math.sin(theta)
        for vertex in blade.verts:
            x, y, z = vertex.co
            pitch = .24 - (y - 1.9) * .018
            vertex.co = (x*cosine - y*sine, hub_y + x*sine + y*cosine, z + x*pitch + (y - 1.9)*.032)
        rotor.add(blade)
    for index in range(16):
        angle = index * 22.5
        center = in_plane(12.93, math.radians(angle), 0)
        m.collide("Housing", center, (5.10, 1.28, 6.83), rot=(0, 0, -angle))
    m.marker("Hub", hub)
    m.marker("Wind", (0, hub_y, -4.24))
    m.marker("Intake", (0, hub_y, 3.73), look=(0, 0, 1))
    m.marker("BladePlane", (0, hub_y, .14))
    m.marker("BladeLimit", (11.90, hub_y, .61))
    m.marker("Control", (11.8, 0, -9.1))


@model
def Trampoline(m):
    trampoline(m)


@model
def Seesaw(m):
    seesaw(m)


def side_panel(profile, x, thickness, bevel):
    mesh = prism(profile, x - thickness / 2, x + thickness / 2, axis="X", split=False)
    bmesh.ops.bevel(mesh, geom=list(mesh.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    return mesh


@model
def Cannon(m):
    pitch = math.radians(38)
    dy, dz = math.sin(pitch), -math.cos(pitch)
    direction = (0, dy, dz)
    rear = (0, -dy, -dz)
    trunnion = (0, 5.65, 1.6)
    travel = 0.85 / 1.35

    def along(distance, x=0, normal=0):
        return (x, trunnion[1] + dy * distance - dz * normal, trunnion[2] + dz * distance + dy * normal)

    def guide_outline():
        points = []
        for distance, angles in ((1.1, range(-90, 91, 30)), (-3.55, range(90, 271, 30))):
            for angle in angles:
                angle = math.radians(angle)
                _, y, z = along(distance + 0.68 * math.cos(angle), normal=0.68 * math.sin(angle))
                points.append((z, y))
        return points

    base = m.part("Underframe", "SteelDark", color=(51, 56, 63), collide="Boxes")
    base.add(box((0, 0.47, 0.45), (7.42, 0.94, 12.18), bevel=0.15))
    base.add(box((0, 0.88, -4.61), (5.54, 0.67, 1.40), bevel=0.11))
    m.collide("Underframe", (0, 0.45, 0.45), (7.38, 0.9, 12.08))

    cheek_profile = [
        (-5.49, 0.68), (-5.27, 1.76), (-4.62, 3.62), (-3.67, 5.14),
        (-2.32, 6.15), (-1.31, 6.54), (-0.47, 6.67), (0.44, 6.51),
        (1.32, 5.99), (2.23, 4.99), (3.39, 3.68), (4.5, 3.06),
        (5.63, 2.74), (6.16, 2.24), (6.38, 1.43), (6.32, 0.68),
    ]
    arch = []
    for radius, angles in ((2.86, range(16, 165, 12)), (2.63, range(160, 15, -12))):
        arch.extend((-0.86 + radius * math.cos(math.radians(deg)), 2.4 + radius * math.sin(math.radians(deg))) for deg in angles)
    carriage = m.part("Carriage", "Red", color=(157, 39, 37), material="SmoothPlastic")
    fenders = m.part("Fenders", "Red", color=(144, 34, 32), material="SmoothPlastic", collide="None")
    guides = m.part("Guides", "SteelDark", color=(64, 69, 76), collide="None")
    trim = m.part("Trim", "Brass", color=(188, 137, 55), material="Metal", collide="None")
    lamp = m.part("Lamp", "Orange", color=(244, 130, 31), material="Neon", collide="None", shadow=False)
    tires = m.part("Wheels", "Rubber", color=(38, 39, 44), collide="None")
    rims = m.part("Rims", "Steel", color=(136, 143, 151), material="Metal", collide="None")
    for side in (-1, 1):
        carriage.add(side_panel(cheek_profile, side * 3.21, 0.94, 0.12))
        fenders.add(side_panel(arch, side * 3.69, 0.42, 0.045))
        m.collide("Carriage", (side * 3.22, 2.85, 0.34), (0.85, 3.75, 8.3))
        guides.add(side_panel(guide_outline(), side * 3.74, 0.32, 0.075))
        guides.add(beam(along(-3.03, side * 2.72, -0.83), along(0.54, side * 2.72, -0.83), 0.52, 0.50, up=(1, 0, 0), bevel=0.07))
        for distance in (-3.52, 1.1):
            trim.add(cyl(along(distance, side * 3.96), 0.46, 0.22, axis="X", seg=16, bevel=0.048))
        trim.add(lathe([
            (0.21, -0.15), (0.32, -0.15), (0.35, -0.09), (0.35, 0.05),
            (0.31, 0.15), (0.21, 0.15),
        ], center=(side * 3.72, 5.69, -2.22), axis=(side, 0, 0), seg=16, closed=True))
        lamp.add(lathe([
            (0.25, -0.20), (0.25, -0.16), (0.236, 0.07), (0.205, 0.16), (0.15, 0.20),
        ], center=(side * 4.03, 5.69, -2.22), axis=(side, 0, 0), seg=16))
        tire, hub = wheel((side * 4.39, 2.4, -0.86), 2.4, 1.06, axis="X", seg=24)
        tires.add(tire)
        rims.add(hub)
        rims.add(rod((side * 3.45, 2.4, -0.86), (side * 4.37, 2.4, -0.86), 0.42, seg=16))
        rims.add(cyl((side * 4.78, 2.4, -0.86), 0.42, 0.29, axis="X", seg=16, bevel=0.065))

    saddle = []
    for radius, angles in ((3.17, range(15, 166, 15)), (2.45, range(165, 14, -15))):
        for angle in angles:
            angle = math.radians(angle)
            saddle.append((radius * math.cos(angle), -radius * math.sin(angle)))
    guides.add(prism(saddle, -0.54, 0.54, axis="Z", rot=(38, 0, 0), center=along(-0.79), split=False))

    motion = dict(motion="Slide", axis=rear, pivot=trunnion, travel=travel)
    barrel = m.part("Barrel", "SteelDark", color=(67, 73, 84), collide="Boxes", **motion)
    barrel.add(lathe([
        (0.42, -5.21), (1.26, -4.92), (1.94, -4.22), (2.21, -3.43),
        (2.30, -2.3), (2.29, 0.5), (2.27, 3.2), (2.24, 6.0), (2.24, 8.5),
        (2.24, 10.56), (2.0, 10.56), (1.98, 9.75), (1.98, 7.7), (1.96, 5.35),
        (1.85, 4.25), (1.68, 3.91),
    ], center=trunnion, axis=direction, seg=24))
    bands = m.part("Bands", "Brass", color=(193, 144, 59), material="Metal", collide="None", shadow=False, **motion)
    for distance in (8.4, 9.06):
        bands.add(lathe([
            (2.16, distance - 0.15), (2.34, distance - 0.15), (2.43, distance - 0.075),
            (2.43, distance + 0.075), (2.34, distance + 0.15), (2.16, distance + 0.15),
        ], center=trunnion, axis=direction, seg=24, closed=True))
    muzzle = m.part("MuzzleRing", "Steel", color=(134, 144, 156), material="Metal", collide="None", **motion)
    muzzle.add(lathe([
        (2.16, 10.29), (2.42, 10.29), (2.53, 10.44), (2.55, 10.94),
        (2.43, 11.1), (2.14, 11.1), (2.03, 10.98), (2.01, 10.68), (2.12, 10.51),
    ], center=trunnion, axis=direction, seg=24, closed=True))

    m.collide_beam("Barrel", along(-4.55), along(4), 2.94, 2.86)
    for side in (-1, 1):
        m.collide("Barrel", along(7.54, x=side * 1.97), (0.38, 3.5, 6.9), rot=(38, 0, 0))
        m.collide("Barrel", along(7.54, normal=side * 1.97), (3.58, 0.38, 6.9), rot=(38, 0, 0))
    m.marker("Muzzle", along(11.22), look=direction)
    m.marker("Bore", along(4.1), look=direction)
    m.marker("Load", along(10.2, normal=1.1), look=direction)
    m.marker("Control", (6, 0, 4))
    m.marker("Board", (-5.75, 1.85, 3.6))
    m.marker("Fuse", (4.25, 5.69, -2.22), look=(1, 0, 0))


@model
def SpinArm(m):
    axis, pivot = (0, 1, 0), (0, 4.63, 0)
    ochre, graphite, steel = (214, 166, 55), (49, 54, 61), (124, 131, 141)

    def hub_paint(_point, face, _normal):
        radial = math.hypot(face.x, face.z)
        if face.y < .82 and radial > 3.56:
            return (153, 145, 129)
        return graphite if face.y < 1.50 or face.y > 4.17 else ochre

    hub = m.part("Hub", "SteelDark", paint=hub_paint, union=False)
    hub.add(lathe([(4.37, 0), (4.69, .22), (4.69, .64), (4.48, .84),
                   (3.45, .84), (3.54, .94), (3.54, 1.23), (3.20, 1.48),
                   (2.68, 1.55), (2.49, 1.92), (2.49, 3.95), (2.57, 4.16),
                   (2.15, 4.23), (2.09, 4.85)], seg=28))
    hardware = m.part("HubHardware", "Steel", color=steel, collide="None", union=False)
    for side in (-1, 1):
        panel = box((0, 2.61, side*2.515), (1.66, 1.04, .26), bevel=.075, split=False)
        geo = panel.verts[:] + panel.edges[:] + panel.faces[:]
        bmesh.ops.bisect_plane(panel, geom=geo, dist=.0001, plane_co=(0, 0, 0), plane_no=(1, 0, 0))
        for vertex in panel.verts:
            vertex.co.z -= side * (2.49 - math.sqrt(2.49**2 - vertex.co.x**2))
        hardware.add(panel)
    m.collide("Hub", (0, .40, 0), (8.60, .8, 8.60))
    m.collide("Hub", (0, 2.47, 0), (4.72, 3.62, 4.72))

    def arm_paint(_point, face, _normal):
        distance = math.hypot(face.x, face.z)
        if distance < 3.43 and (face.y > 6.44 or face.y < 4.59):
            return graphite
        return ochre

    rotor = m.part("Rotor", "Yellow", paint=arm_paint, motion="Spin", axis=axis, pivot=pivot,
                   union=False)
    rotor.add(lathe([(2.38, 4.48), (3.08, 4.51), (3.31, 4.82), (3.31, 6.05),
                     (3.04, 6.34), (2.64, 6.42), (2.68, 6.54), (2.61, 6.68),
                     (2.17, 6.70), (1.91, 7.05), (.61, 7.21)], seg=28))
    rotor_hardware = m.part("RotorHardware", "SteelDark", color=graphite, collide="None",
                             motion="Spin", axis=axis, pivot=pivot, union=False)

    def pads_paint(_point, face, normal):
        return ochre if abs(face.y - 4.59) < .44 and abs(normal.y) < .65 else graphite

    pads = m.part("Pads", "Rubber", paint=pads_paint, motion="Spin", axis=axis, pivot=pivot,
                  union=False)
    for side in (-1, 1):
        beam_points = [(side*2.64, 4.45), (side*36.22, 3.89),
                       (side*36.22, 5.38), (side*2.64, 5.97)]
        radial = prism(beam_points, -1.16, 1.16, axis="Z", split=False)
        bmesh.ops.bevel(radial, geom=list(radial.edges), offset=.16, segments=1, affect="EDGES")
        rotor.add(grid(radial))
        rotor_hardware.add(box((side*3.05, 5.14, 0), (.58, 2.03, 2.69), bevel=.23))
        rotor_hardware.add(box((side*34.72, 4.62, 0), (.89, 1.9, 2.69), bevel=.16))
        cap = box((side*37.03, 4.59, 0), (4.53, 3.66, 4.04), bevel=.56, split=False)
        for edge_y in (4.14, 5.04):
            geo = cap.verts[:] + cap.edges[:] + cap.faces[:]
            bmesh.ops.bisect_plane(cap, geom=geo, dist=.0001, plane_co=(0, edge_y, 0),
                                  plane_no=(0, 1, 0))
        pads.add(cap)
        m.collide("Rotor", (side*19.18, 4.91, 0), (31.45, 1.56, 2.22), rot=(0, 0, -side))
        m.collide("Pads", (side*37.03, 4.59, 0), (4.37, 3.44, 3.89))
    m.collide("Rotor", (0, 5.43, 0), (6.4, 1.83, 6.4))
    m.marker("Center", (0, 0, 0))
    m.marker("Control", (0, 0, -47))


@model
def ArmArena(m):
    radius = 44.5
    half_angle = math.degrees(math.asin(6 / radius))
    first, last = -180 + half_angle, 180 - half_angle
    segments = 112

    def curb_paint(_point, face, normal):
        radial = math.hypot(face.x, face.z)
        height = face.y
        angle = math.degrees(math.atan2(face.x, face.z))
        panel = math.floor((angle - first) / (last - first) * segments)
        if radial < radius - .78 and .76 < height < 2.66:
            return (154, 38, 37)
        if radial > radius + .55 and normal.y < .42 and (panel % 19 == 0 or panel == segments - 1):
            return (190, 140, 53)
        if normal.y > .51 or height > 3.13:
            return (174, 181, 190)
        return (140, 142, 147) if (panel // 5) % 3 else (126, 132, 140)

    wall = m.part("Wall", "Concrete", paint=curb_paint)
    profile = [(-.76, 0), (.90, 0), (1.09, .24), (1.09, 2.84),
               (.97, 3.18), (.72, 3.37), (-.69, 3.37), (-.98, 3.17),
               (-1.12, 2.71), (-1.12, .70), (-.91, .51), (-.84, .24)]
    arena = bmesh.new()
    sections = [
        [arena.verts.new(polar(radius + r, first + (last - first) * i / segments, y)) for r, y in profile]
        for i in range(segments + 1)
    ]
    for left, right in zip(sections, sections[1:]):
        for i in range(len(profile)):
            j = (i + 1) % len(profile)
            arena.faces.new((left[i], right[i], right[j], left[j]))
    arena.faces.new(sections[0])
    arena.faces.new(sections[-1])
    bmesh.ops.recalc_face_normals(arena, faces=list(arena.faces))
    wall.add(arena)
    sectors = 24
    angle_step = (last - first) / sectors
    for index in range(sectors):
        angle = first + (index + .5) * angle_step
        x, _, z = polar(radius - .20, angle)
        width = 2 * (radius + .77) * math.tan(math.radians(angle_step) / 2)
        m.collide("Wall", (x, 1.675, z), (width, 3.35, 2.04), rot=(0, angle, 0))
    m.marker("Gate", (0, 0, -radius), look=(0, 0, 1))
    for index, angle in enumerate((90, 180, 270, 0)):
        x, _, z = polar(radius + 1.6, angle)
        m.marker(f"Climb{index + 1}", (x, 0, z), look=(-x / (radius + 1.6), 0, -z / (radius + 1.6)))


@model
def CrusherPress(m):
    atlas = press_atlas()
    bed = m.part("Bed", "Plate", texture=atlas)
    bed.add(press_uv(box((0, .62, 0), (46.4, 1.24, 46.4), bevel=.28), "Deck", (0, 1.24)))
    m.collide("Bed", (0, .62, 0), (46.15, 1.24, 46.15))

    frame = m.part("Frame", "Yellow", texture=atlas, union=False)
    def coated(piece, bounds, width=46.4):
        frame.add(press_uv(piece, "Ochre", bounds, width))

    def cast(piece, bounds, width=46.4):
        frame.add(press_uv(piece, "Graphite", bounds, width))

    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * 20.55, sz * 20.50
            coated(box((x, 16.65, z), (3.25, 30.5, 3.25), bevel=.18), (1.4, 31.9))
            shoe = box((x, 2.05, z), (4.58, 1.8, 4.58), bevel=.31)
            frame.add(press_uv(shoe, "Shoe", (1.15, 2.95), 4.58, (x, z)))
            coated(box((x, 32.95, z), (4.72, 5.65, 4.69), bevel=.30), (30.1, 35.9))
            cast(box((x, 36.11, z), (4.98, .86, 4.96), bevel=.16), (35.6, 36.6))
            m.collide("Frame", (x, 16.66, z), (3.25, 30.5, 3.25))
            m.collide("Frame", (x, 2.05, z), (4.58, 1.8, 4.58))

    coated(box((0, 33.12, 0), (45.15, 5.05, 45.15), bevel=.32), (30.5, 35.7))
    housings = m.part("Hydraulics", "SteelDark", texture=atlas, union=False, collide="None")
    def sleeve(piece, bounds):
        housings.add(press_uv(piece, "Graphite", bounds))

    sleeve(box((0, 35.89, 0), (15.1, 1.12, 14.2), bevel=.28), (35.2, 36.5))
    sleeve(cyl((0, 39.44, 0), 5.2, 6.65, seg=28, bevel=.28), (36.1, 43))
    sleeve(cyl((0, 42.76, 0), 4.81, .52, seg=28, bevel=.13), (42.5, 43.1))
    for x, radius in ((0, 3.35), (-10.3, 1.48), (10.3, 1.48)):
        sleeve(cyl((x, 30.57, 0), radius, 1.12, seg=20, bevel=.13), (29.95, 31.2))
    for side in (-1, 1):
        cast(box((0, 33.08, side*22.5), (6.25, 4.72, .85), bevel=.19), (30.7, 35.5))
        for x in (-11.7, 11.7):
            panel = box((x, 33.02, side*22.58), (12.2, 3.28, .61), bevel=.19)
            frame.add(press_uv(panel, "Panel", (31.38, 34.66), 12.2, (x, side*22.58)))
    cast(box((22.21, 12.5, 20.5), (1.0, 5.6, 3.12), bevel=.3), (9.6, 15.4))
    m.collide("Frame", (0, 33.12, 0), (45.15, 5.05, 45.15))

    raised, lowered = 18.8, 1.48
    slide = dict(motion="Slide", axis=(0, -1, 0), pivot=(0, raised, 0), travel=raised-lowered)
    ram = m.part("Ram", "SteelDark", texture=atlas, union=False, **slide)
    ram.add(press_uv(box((0, 20.7, 0), (37, 3.8, 36), bevel=.73), "Hazard", (raised, 22.6)))
    for x, radius in ((0, 3.25), (-10.3, 1.41), (10.3, 1.41)):
        ram.add(press_uv(cyl((x, 22.61, 0), radius, .85, seg=20, bevel=.12), "Graphite", (22.1, 23.1)))
    m.collide("Ram", (0, 20.7, 0), (36.7, 3.8, 35.7))

    rod_part = m.part("Rod", "Chrome", texture=atlas, collide="None", union=False, shadow=False)
    for x, radius in ((0, 2.68), (-10.3, .87), (10.3, .87)):
        rod_part.add(press_uv(cyl((x, 27.45, 0), radius, 9.12, seg=20, bevel=.11), "Steel", (22.85, 32.05)))
    m.marker("Bed", (0, 1.24, 0))
    m.marker("RamTop", (0, raised, 0))
    m.marker("RamBottom", (0, lowered, 0))
    m.marker("Control", (13.8, 1.24, -21.15))


@model
def Shredder(m):
    ochre = (190, 140, 53)
    warm_edge = (215, 165, 72)
    gunmetal = (61, 66, 74)
    steel = (93, 98, 106)

    def cabinet_color(_, face, normal):
        if abs(face.x) < 2.71 and -5.53 < face.z < -2.31 and .34 < face.y < 2.82:
            return gunmetal
        if abs(face.x) < 5.87 and abs(face.z) < 4.0 and .56 < face.y < 5.69:
            return gunmetal
        if face.y < .56:
            return (130, 82, 37)
        if normal.y > .35:
            return warm_edge
        if abs(face.x) < 2.7 and abs(face.z) < 4.6:
            return gunmetal
        return ochre

    housing = m.part("Housing", "Yellow", material="Metal", paint=cabinet_color)
    housing.add(box((0, 2.96, 0), (14.65, 5.49, 10.72), bevel=.25))
    housing.add(box((0, .29, 0), (15.12, .58, 11.15), bevel=.16))
    for side in (-1, 1):
        for z in (-4.88, 4.91):
            housing.add(box((side * 7.10, .49, z), (1.30, .89, .99), bevel=.14))
    housing.cut(box((.01, 3.74, .03), (11.68, 5.98, 7.86)))
    housing.cut(box((0, 1.57, -4.30), (5.32, 2.40, 3.83), bevel=.16))
    m.collide("Housing", (0, .29, 0), (15.06, .58, 11.03))
    m.collide("Housing", (0, 3.14, 4.64), (14.18, 4.98, 1.29))
    m.collide("Housing", (0, 4.23, -4.65), (14.24, 2.86, 1.34))
    for side in (-1, 1):
        m.collide("Housing", (side * 6.53, 3.12, 0), (1.34, 5.01, 10.61))
        m.collide("Housing", (side * 4.75, 1.68, -4.68), (4.18, 2.21, 1.30))

    def hopper_color(_, face, normal):
        if face.y > 10.035:
            if abs(face.z + 6.78) < .07 and 10.10 < face.y < 10.54 and normal.z < -.8:
                stripe = int((face.x + 8.67) / 1.445)
                return warm_edge if stripe % 2 == 0 else gunmetal
            return (77, 83, 92) if normal.y > .25 else gunmetal
        inward = (face.x * normal.x + face.z * normal.z) < 0
        return steel if inward else ochre

    hopper = m.part("Hopper", "Plate", material="Metal", paint=hopper_color, union=False)
    shell = bmesh.new()
    wraps = []
    for x, z, y, diagonal in (
        (6.24, 4.29, 5.51, 0),
        (8.48, 6.62, 10.03, 0),
        (8.67, 6.78, 10.09, 0),
        (8.67, 6.78, 10.56, .27),
        (8.51, 6.62, 10.69, .29),
        (8.02, 6.13, 10.69, .28),
        (7.93, 6.04, 10.54, .26),
        (5.97, 4.05, 5.52, 0),
    ):
        front = [(-x + i * x / 6 + (diagonal if 0 < i < 12 else 0), y, -z) for i in range(13)]
        outline = front + [(x, y, z), (-x, y, z)]
        wraps.append([shell.verts.new(vertex) for vertex in outline])
    for low, high in zip(wraps, wraps[1:] + wraps[:1]):
        for index in range(len(low)):
            following = (index + 1) % len(low)
            shell.faces.new((low[index], low[following], high[following], high[index]))
    bmesh.ops.recalc_face_normals(shell, faces=list(shell.faces))
    hopper.add(shell)

    lower, upper = 5.53, 10.64
    for index in range(3):
        fraction = (index + .5) / 3
        y = lower + (upper - lower) * fraction
        inner_x = 5.97 + (7.99 - 5.97) * fraction
        inner_z = 4.05 + (6.10 - 4.05) * fraction
        tilt = math.degrees(math.atan2(2.04, upper - lower))
        slope_length = math.hypot(upper - lower, 2.04) / 3 + .06
        for side in (-1, 1):
            m.collide("Hopper", (side * (inner_x + .19), y, 0), (.36, slope_length, (inner_z + .35) * 2), rot=(0, 0, -side * tilt))
            m.collide("Hopper", (0, y, side * (inner_z + .19)), ((inner_x + .37) * 2, slope_length, .36), rot=(side * tilt, 0, 0))

    braces = m.part("Braces", "Yellow", material="Metal", color=warm_edge, collide="None", union=False)
    for side in (-1, 1):
        for x in (-4.75, 4.75):
            braces.add(beam((x, 5.48, side * 4.30), (x, 10.07, side * 6.69), .47, .38, bevel=.076))
        for z in (-2.7, 2.7):
            braces.add(beam((side * 6.28, 5.48, z), (side * 8.60, 10.08, z), .45, .40, bevel=.078))

    vents = m.part("Motor", "SteelDark", color=gunmetal, collide="None", union=False)
    hardware = m.part("Hardware", "Steel", color=(77, 83, 92), collide="None", union=False)
    for side in (-1, 1):
        x = side * 7.38
        vents.add(box((x, 2.76, .10), (.31, 3.04, 6.44), bevel=.12))
        vents.add(box((side * 4.75, 2.52, -5.42), (2.74, 3.21, .31), bevel=.125))
        for y in (2.18, 2.57, 2.96):
            for z in (-1.34, 1.49):
                hardware.add(box((x + side * .24, y, z), (.22, .14, 1.43), bevel=.037))
            hardware.add(box((side * 4.75, y, -5.66), (1.27, .15, .22), bevel=.044))
        for z in (-2.58, 2.72):
            for y in (1.59, 3.95):
                hardware.add(cyl((x + side * .211, y, z), .135, .18, axis="X", seg=8, bevel=.024))
        for z in (-1.90, 1.90):
            hardware.add(cyl((side * 5.81, 5.82, z), .90, .37, axis="X", seg=16, bevel=.055))
    vents.add(box((0, 2.69, 5.42), (6.18, 2.8, .31), bevel=.125))
    for y in (2.15, 2.55, 2.95):
        for x in (-1.46, 1.45):
            hardware.add(box((x, y, 5.66), (1.63, .14, .22), bevel=.038))

    discharge = m.part("Discharge", "SteelDark", color=gunmetal, union=False)
    discharge.add(box((0, 3.84, 0), (12.03, .31, 8.08), bevel=.09))
    m.collide("Discharge", (0, 3.83, 0), (11.95, .32, 8.02))
    discharge.add(prism([(-8.70, .40), (-8.70, .71), (-5.14, 1.23), (-4.52, 1.20), (-4.52, .81)], -2.44, 2.44, axis="X"))
    guide = [(-8.63, .55), (-8.58, 1.25), (-5.16, 2.42), (-4.69, 2.40), (-4.70, 1.07)]
    for side in (-1, 1):
        rims = sorted((side * 2.26, side * 2.52))
        discharge.add(prism(guide, *rims, axis="X"))
        m.collide_beam("Discharge", (side * 2.38, .91, -8.53), (side * 2.38, 1.73, -4.84), .27, .75)
    m.collide_beam("Discharge", (0, .56, -8.55), (0, 1.06, -4.76), 4.81, .31)

    for side, name in ((-1, "RollerA"), (1, "RollerB")):
        pivot = (0, 5.82, side * 1.90)
        roller = m.part(name, "Steel", color=(77, 83, 92), motion="Spin",
                        axis=(1, 0, 0), pivot=pivot, shadow=False)
        drum = bmesh.new()
        drum_rings = []
        profile = [(-5.83, .72, 0, 0), (-5.57, .88, 0, 0)]
        for index in range(7):
            x = -4.72 + 1.57 * index
            phase = .45 * (index % 2) + (.26 if side > 0 else 0)
            profile.extend([(x - .68, .94, 0, phase), (x - .26, 1.46, .19, phase),
                            (x + .25, 1.46, .19, phase), (x + .66, .94, 0, phase)])
        profile += [(5.57, .88, 0, 0), (5.83, .72, 0, 0)]
        segments = 20
        for x, radius, tooth, phase in profile:
            vertices = []
            for index in range(segments):
                angle = math.tau * index / segments
                crest = .5 + .5 * math.cos((angle + phase) * 5)
                reach = radius + tooth * crest
                vertices.append(drum.verts.new((x, pivot[1] + reach * math.cos(angle), pivot[2] + reach * math.sin(angle))))
            drum_rings.append(vertices)
        drum.faces.new(drum_rings[0][::-1])
        drum.faces.new(drum_rings[-1])
        for start, finish in zip(drum_rings, drum_rings[1:]):
            for index in range(segments):
                next_index = (index + 1) % segments
                drum.faces.new((start[index], start[next_index], finish[next_index], finish[index]))
        bmesh.ops.recalc_face_normals(drum, faces=list(drum.faces))
        roller.add(drum)
        for angle in (0, 60, 120):
            m.collide(name, pivot, (11.21, 2.18, .82), rot=(angle, 0, 0))
        m.marker(name, pivot, look=(1, 0, 0))

    m.marker("Mouth", (0, 10.60, 0))
    m.marker("Throat", (0, 7.11, 0))
    m.marker("Out", (0, 1.22, -8.48))
    m.marker("Control", (8.91, 0, -6.69))


@model
def TeslaCoil(m):
    tesla_coil(m)


@model
def SpikeWall(m):
    frame = m.part("Frame", "Yellow", color=(226, 159, 29))
    trim = m.part("FrameTrim", "Red", color=(156, 40, 38), collide="None", shadow=False)
    footing = m.part("Footing", "SteelDark", color=(54, 59, 67), collide="None")
    housing = m.part("Housing", "SteelDark", color=(67, 72, 80))
    m.collide("Frame", (0, 0.45, 2.85), (25, 0.9, 11.9))
    m.collide("Frame", (0, 14.18, 0.75), (24.7, 1.4, 3.6))
    outline = [
        (-12.66, 0.78), (-12.47, 2.10), (-12.47, 14.76), (-12.22, 15),
        (12.22, 15), (12.47, 14.76), (12.47, 2.10), (12.66, 0.78),
        (10.5, 0.78), (10.5, 13.39), (-10.5, 13.39), (-10.5, 0.78),
    ]
    gantry = prism(outline, -1.02, 2.48, axis="Z")
    corners = [edge for edge in gantry.edges if edge.calc_face_angle(0.0) > 0.25]
    bmesh.ops.bevel(gantry, geom=corners, offset=0.107, segments=1, affect="EDGES", clamp_overlap=True)
    frame.add(gantry)
    footing.add(box((0, 0.45, 2.85), (25.5, 0.9, 12.35), bevel=0.19))
    for side in (-1, 1):
        x = side * 11.55
        trim.add(box((x, 9.65, -1.04), (1.8, 2.5, 0.36), bevel=0.095))
        m.collide("Frame", (x, 7.48, 0.7), (2.06, 13.7, 3.35))
    trim.add(box((0, 14.23, -1.03), (4.2, 1.2, 0.36), bevel=0.17))
    trim.add(box((0, 1.29, 9.02), (19.3, 1.02, 0.54), bevel=0.11))
    housing.add(box((0, 6.48, 5.76), (21.18, 11.25, 6.46), bevel=0.33))
    m.collide("Housing", (0, 6.4, 7.7), (20.88, 11.0, 2.4))

    motion = dict(motion="Slide", axis=(0, 0, -1), pivot=(0, 7.4, 0), travel=5)
    plate = m.part("Plate", "Steel", color=(148, 155, 164), collide="Boxes", **motion)
    plate.add(box((0, 7.42, 0.16), (20.5, 11.5, 1.36), bevel=0.19))
    for x in (-6.1, 6.1):
        for y in (4.55, 10.3):
            housing.add(cyl((x, y, 2.56), 0.98, 0.84, axis="Z", seg=16, bevel=0.075))
            housing.cut(cyl((x, y, 5.27), 0.63, 6.54, axis="Z", seg=16))
            plate.add(cyl((x, y, 4.41), 0.42, 7.84, axis="Z", seg=16))
    spikes = m.part("Spikes", "Chrome", color=(174, 182, 192), collide="None", shadow=False, **motion)
    for column in range(7):
        for row in range(4):
            x = (column - 3) * 2.90
            y = 3.43 + row * 2.6 + (0.38 if column % 2 else 0)
            spikes.add(lathe([
                (0.66, 0.0), (0.71, 0.21), (0.64, 0.49), (0.37, 1.42), (0.0, 2.86),
            ], center=(x, y, -0.44), axis=(0, 0, -1), seg=12))
    m.collide("Plate", (0, 7.42, 0.16), (20.25, 11.26, 1.27))
    m.marker("Front", (0, 7.4, -3.30))
    m.marker("Control", (15, 0, -6))


@model
def GyroCage(m):
    centre = (0, 14.5, 0)

    def hoop(part, radius, bore, depth, axis, segments):
        edge = depth / 2
        chamfer = 0.13
        part.add(lathe([
            (bore + chamfer, -edge), (radius - chamfer, -edge),
            (radius, -edge + chamfer), (radius, edge - chamfer),
            (radius - chamfer, edge), (bore + chamfer, edge),
            (bore, edge - chamfer), (bore, -edge + chamfer),
        ], center=centre, axis=axis, seg=segments, closed=True))

    base = m.part("Base", "SteelDark", color=(64, 70, 79))
    base.add(box((0, 0.39, 0), (30, 0.78, 11.8), bevel=0.21))
    m.collide("Base", (0, 0.39, 0), (29.8, 0.78, 11.6))
    stand = m.part("Stand", "Yellow", color=(223, 158, 32))
    collars = m.part("StandTrim", "Brass", color=(178, 128, 51), collide="None", shadow=False)
    for side in (-1, 1):
        x = side * 13.45
        stand.add(box((x, 1.01, 0), (2.75, 0.73, 10.8), bevel=0.13))
        for depth in (-1, 1):
            a = (x, 1.03, depth * 4.56)
            b = (x, 13.99, depth * 0.90)
            stand.add(beam(a, b, 1.45, 1.45, up=(1, 0, 0), bevel=0.14))
            m.collide_beam("Stand", a, b, 1.4)
        stand.add(box((x, 5.15, 0), (1.08, 0.81, 6.9), bevel=0.12))
        stand.add(box((x, 14.3, 0), (2.64, 2.59, 3.26), bevel=0.22))
        stand.cut(cyl((x, 14.5, 0), 0.59, 2.93, axis="X", seg=20))
        collars.add(ring((side * 12.10, 14.5, 0), 0.93, 0.75, 0.4, axis="X", seg=20))
        collars.add(cyl((side * 14.81, 14.5, 0), 0.96, 0.36, axis="X", seg=20, bevel=0.075))

    outer = m.part("Outer", "SteelDark", color=(70, 76, 85), collide="None", motion="Spin",
                   axis=(1, 0, 0), pivot=centre)
    hoop(outer, 11.4, 10.3, 1.58, "Z", 56)
    for side in (-1, 1):
        outer.add(cyl((side * 12.12, 14.5, 0), 0.43, 2.23, axis="X", seg=20, bevel=0.075))
        outer.add(ring((0, 14.5 + side * 10.21, 0), 0.73, 0.56, 0.93, axis="Y", seg=20))

    middle = m.part("Middle", "Red", color=(168, 44, 40), collide="None", motion="Spin",
                    axis=(0, 1, 0), pivot=centre)
    hoop(middle, 9.33, 8.19, 1.46, "X", 48)
    for side in (-1, 1):
        middle.add(cyl((0, 14.5 + side * 9.6, 0), 0.31, 0.94, axis="Y", seg=18, bevel=0.05))
        middle.add(ring((0, 14.5, side * 8.12), 0.71, 0.51, 0.88, axis="Z", seg=20))

    inner = m.part("Inner", "Blue", color=(50, 108, 187), collide="None", motion="Spin",
                   axis=(0, 0, 1), pivot=centre)
    hoop(inner, 7.12, 6.04, 0.94, "Y", 44)
    for side in (-1, 1):
        inner.add(cyl((0, 14.5, side * 7.47), 0.30, 1.11, axis="Z", seg=16, bevel=0.06))

    seat_motion = dict(collide="None", motion="Spin", axis=(0, 0, 1), pivot=centre)
    harness = m.part("Harness", "SteelDark", color=(61, 65, 74), **seat_motion)
    pads = m.part("HarnessPad", "Red", color=(164, 44, 41), **seat_motion)
    restraint = m.part("HarnessTrim", "Steel", color=(145, 154, 165), **seat_motion)
    harness.add(beam((-6.6, 14.5, 1.04), (6.6, 14.5, 1.04), 0.49, 0.55, bevel=0.075))
    harness.add(box((0, 14.46, 1.05), (6.15, 4.38, 0.68), bevel=0.23))
    harness.add(box((0, 12.35, -0.10), (6.52, 0.70, 3.02), bevel=0.21))
    pads.add(box((0, 14.8, 0.59), (5.82, 3.23, 0.55), bevel=0.22))
    pads.add(box((0, 12.75, -0.33), (6.0, 0.5, 2.46), bevel=0.17))
    for side in (-1, 1):
        x = side * 3.04
        restraint.add(sweep([(x, 15.94, 0.95), (x, 16.33, 0.39), (x, 16.22, -0.33),
                             (x, 14.2, -1.52), (x, 13.13, -1.4), (x, 12.53, -0.76)], 0.19, sides=10))
        harness.add(rod((side * 0.89, 12.4, -0.66), (side * 1.03, 10.64, -2.02), 0.19, seg=12))
    harness.add(box((0, 10.62, -2.11), (2.89, 0.45, 0.92), bevel=0.11))
    m.marker("Center", centre)
    m.marker("Seat", (0, 14.48, -0.52))
    m.marker("Control", (17, 0, -7))
