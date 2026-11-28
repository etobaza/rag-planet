import math
import random

import bmesh

from cement_mixer import build_cement_mixer
from propkit import beam, box, cyl, extrude_path, ladder, lathe, model, prism, railing, ring, rock, rod, sphere, sweep, torus, wheel
from conveyor_tread import albedo as conveyor_albedo, wrap as conveyor_uv

BELT = 3.6


def solid_panel(faces, place):
    panel = bmesh.new()
    verts, boundary = {}, {}

    def vertex(point, layer):
        key = (*point, layer)
        if key not in verts:
            verts[key] = panel.verts.new(place(*point, layer))
        return verts[key]

    def face(points):
        panel.faces.new([vertex(point, -1) for point in points])
        panel.faces.new([vertex(point, 1) for point in reversed(points)])
        for a, b in zip(points, points[1:] + points[:1]):
            if (b, a) in boundary:
                del boundary[b, a]
            else:
                boundary[a, b] = True

    for points in faces:
        face(points)
    for a, b in boundary:
        panel.faces.new((vertex(b, -1), vertex(a, -1), vertex(a, 1), vertex(b, 1)))
    bmesh.ops.recalc_face_normals(panel, faces=panel.faces[:])
    return panel


def truss_panel(width, length, count, place, side_wall):
    faces = []
    span = length / count
    outer = width / 2
    inner = outer - side_wall
    for index in range(count):
        bottom = index * span
        top = (index + 1) * span
        lo, hi = bottom + .25, top - .25
        h = hi - lo
        shift = .28 * math.hypot(2 * inner, h) / h
        rise = shift * h / (2 * inner)
        a, b, c, d = (-outer, bottom), (outer, bottom), (outer, top), (-outer, top)
        p, q, r, s = (-inner, lo), (inner, lo), (inner, hi), (-inner, hi)
        u, v, w, k = (-inner + shift, lo), (inner, hi - rise), (inner - shift, hi), (-inner, lo + rise)
        cuts, corners = {}, []
        for hole in ((k, w, s), (u, q, v)):
            for i, center in enumerate(hole):
                prev, following = hole[(i - 1) % 3], hole[(i + 1) % 3]
                def chamfer(point):
                    dx, dy = point[0] - center[0], point[1] - center[1]
                    t = .16 / math.hypot(dx, dy)
                    return center[0] + dx * t, center[1] + dy * t
                left, right = chamfer(prev), chamfer(following)
                cuts.setdefault((prev, center), []).append(left)
                cuts.setdefault((center, following), []).insert(0, right)
                corners.append((left, center, right))
        sections = ((a, b, q, u, p), (b, c, r, v, q), (c, d, s, w, r), (d, a, p, k, s), (p, u, v, r, w, k))
        for section in sections:
            points = []
            for a1, b1 in zip(section, section[1:] + section[:1]):
                points.append(a1)
                points.extend(reversed(cuts.get((b1, a1), [])))
            faces.append(tuple(points))
        faces.extend(corners)
        if index % 2:
            for i in range(len(faces) - len(sections) - len(corners), len(faces)):
                faces[i] = tuple((-x, y) for x, y in reversed(faces[i]))
    return solid_panel(faces, place)


def crane_ladder(height, rung, z):
    faces = []
    xs = (-1.505, -1.285, 1.285, 1.505)
    for i in range(math.floor(height / rung)):
        base = i * rung
        end = min(height, (i + 1) * rung)
        for row, lo, hi in ((0, base, base + .22), (1, base + .22, end)):
            for slot in ((0, 1, 2) if row == 0 else (0, 2)):
                left, right = xs[slot:slot + 2]
                faces.append(((left, lo), (right, lo), (right, hi), (left, hi)))
    return solid_panel(faces, lambda x, y, layer: (x, 2.03 + y, z + .106 * layer))


def crane_column(side, z):
    mesh = bmesh.new()
    section = [(-.36, -.29), (-.29, -.36), (.29, -.36), (.36, -.29),
               (.36, .29), (.29, .36), (-.29, .36), (-.36, .29)]
    rings = []
    log = [(float(y), 3.0) for y in range(2, 120, 4)] + [
        (120.65, 3.0), (122.10, 3.46), (125.36, 3.46), (128.68, 3.46),
    ]
    for height, distance in log:
        rings.append([mesh.verts.new((side * distance + x, height, z + depth))
                      for x, depth in section])
    mesh.faces.new(rings[0])
    mesh.faces.new(tuple(reversed(rings[-1])))
    for lower, upper in zip(rings, rings[1:]):
        for i, a in enumerate(lower):
            j = (i + 1) % len(section)
            mesh.faces.new((a, lower[j], upper[j], upper[i]))
    bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
    return mesh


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
    footing = m.part("Base", "Concrete", color=(125, 133, 145), union=False)
    footing.add(box((0, 1.0, 0), (16.0, 2.0, 16.0), bevel=.22))
    m.collide("Base", (0, 1.0, 0), (15.92, 2, 15.92))
    for i in range(3):
        height, z = 1.49 - .49 * i, 8.52 + i * .94
        width = 5.72 - .075 * i
        footing.add(box((0, height / 2 + .014 * i, z), (width, height, .98), bevel=.044))
        m.collide("Base", (0, height/2, z), (width - .04, height, .96))
    for sx in (-1, 1):
        footing.add(box((sx * 5.0, 2.88, 0), (3.05, 1.79, 10.0), bevel=.14))
        m.collide("Base", (sx * 5.0, 2.89, 0), (3.0, 1.77, 9.95))
    mast = m.part("Mast", "Yellow", color=(215, 165, 72), union=False)
    web = m.part("Lattice", "Yellow", color=(190, 140, 53), collide="None", union=False)
    for side in (-1, 1):
        for z in (-3, 3):
            lower, upper = (side * 3, 120.65, z), (side * 3.46, 122.10, z)
            mast.add(crane_column(side, z))
            m.collide("Mast", (side * 3, 61.35, z), (.70, 118.70, .70))
            m.collide_beam("Mast", lower, upper, .70, .71)
            m.collide("Mast", (side * 3.46, 125.18, z), (.70, 6.97, .72))
        web.add(truss_panel(6.10, 119.08, 20, lambda u, v, layer: (u, 2.05 + v, side * 2.99 + layer * .165), .58))
        web.add(truss_panel(5.97, 119.02, 20, lambda u, v, layer: (side * 3.02 + layer * .16, 2.11 + v, u), .55))
    mast.add(box((0, 129.22, 0), (8.82, 1.90, 8.82), bevel=.17))
    m.collide("Mast", (0, 129.23, 0), (8.73, 1.86, 8.73))
    turntable = m.part("Turntable", "SteelDark", color=(47, 51, 57), union=False)
    turntable.add(lathe([(3.54, 130.144), (3.65, 130.193), (3.65, 130.37),
                        (3.46, 130.48), (3.60, 130.69), (3.55, 130.96)], seg=24))
    m.collide("Turntable", (0, 130.55, 0), (6.35, .82, 6.35))
    service = m.part("Ladder", "SteelDark", color=(77, 83, 92), collide="None", union=False, shadow=False)
    mounts = m.part("LadderMounts", "SteelDark", color=(61, 66, 74), collide="None", union=False, shadow=False)
    service.add(crane_ladder(122.86, 119.08 / 80, 3.97))
    for index in range(1, 20, 2):
        y = 2.05 + 119.08 * index / 20
        mounts.add(box((0, y + .02, 3.43), (2.99, .88, .97), bevel=.072))
    service_deck = m.part("ServiceDeck", "SteelDark", color=(77, 83, 92), union=False)
    service_rails = m.part("ServiceRails", "SteelDark", color=(61, 66, 74), union=False)
    landing = 122.07
    deck_tiles = []
    cross = (-10.83, -3.14, 3.14, 10.83)
    for near, far in ((-3.90, 3.29), (3.29, 6.97), (6.97, 13.48)):
        subdivisions = [near, *(near + (far - near) * i / 4 for i in range(1, 4)), far]
        for index in ((0, 2) if near == 3.29 else (0, 1, 2)):
            left, right = cross[index:index + 2]
            for z0, z1 in zip(subdivisions, subdivisions[1:]):
                deck_tiles.append(((left, z0), (right, z0), (right, z1), (left, z1)))
    service_deck.add(solid_panel(deck_tiles, lambda x, z, layer: (x, landing - .19 + .19 * layer, z)))
    m.collide("ServiceDeck", (0, landing - .19, -.30), (6.31, .38, 7.17))
    m.collide("ServiceDeck", (0, landing - .19, 10.21), (6.31, .38, 6.49))
    service_deck.add(box((0, landing - .55, -2.48), (21.31, .47, .47), bevel=.057))
    service_deck.add(box((0, landing - .56, 12.78), (21.31, .47, .58), bevel=.057))
    for sx in (-1, 1):
        x = sx * 6.99
        m.collide("ServiceDeck", (x, landing - .19, 4.79), (7.66, .38, 17.36))
        for start, end in (((sx * 3.18, landing - 4.37, 2.99), (sx * 10.20, landing - .27, 5.50)),
                           ((sx * 2.93, landing - 4.81, 3.06), (sx * 8.53, landing - .41, 12.78)),
                           ((sx * 3.12, landing - 3.95, -3.06), (sx * 9.13, landing - .40, -2.63))):
            service_deck.add(beam(start, end, .57, .55, bevel=.058))
            m.collide_beam("ServiceDeck", start, end, .55, .53)
        m.collide("ServiceRails", (sx * 10.69, landing + 1.36, 4.80), (.18, 2.70, 17.15))
    rail = [(-.09, -3.78), (-10.69, -3.78), (-10.69, 13.37), (10.69, 13.37),
            (10.69, -3.78), (.09, -3.78)]
    rail_path = []
    for start, end in zip(rail, rail[1:]):
        span = math.ceil(math.dist(start, end) / 2.65)
        rail_path.extend((a + (c - a) * i / span, b + (d - b) * i / span)
                         for i in range(span) for (a, b), (c, d) in [(start, end)])
    rail_path.append(rail[-1])
    for y, radius in ((landing + 1.39, .10), (landing + 2.76, .12)):
        profile = [(radius * math.cos(i * math.tau / 8), radius * math.sin(i * math.tau / 8)) for i in range(8)]
        service_rails.add(extrude_path([(x, y, z) for x, z in rail_path], profile))
    posts = [*rail[1:-1], (-10.69, 2.17), (-10.69, 7.83), (10.69, 2.17),
             (10.69, 7.83), (-5.35, 13.37), (0, 13.37), (5.35, 13.37),
             (-5.35, -3.78), (0, -3.78), (5.35, -3.78)]
    for rx, rz in posts:
        service_rails.add(lathe([(.215, landing - .10), (.215, landing + .154),
                                (.139, landing + .24), (.139, landing + 2.83)],
                                center=(rx, 0, rz), seg=8))
    m.collide("ServiceRails", (0, landing + 1.36, 13.37), (21.38, 2.70, .18))
    m.collide("ServiceRails", (0, landing + 1.36, -3.78), (21.38, 2.70, .18))
    spin = {"motion": "Spin", "axis": (0, 1, 0), "pivot": slew, "travel": 0}
    jib = m.part("Jib", "Yellow", color=(215, 165, 72), union=False, **spin)
    hub = m.part("SlewHub", "SteelDark", color=(61, 66, 74), collide="None", **spin)
    hub.add(lathe([(2.35, 130.938), (2.48, 130.988), (2.48, 131.113),
                   (2.24, 131.178), (2.24, 131.425)], seg=24))
    for sx in (-1, 1):
        jib.add(box((sx * 1.2, 132.0, -15.95), (0.6, 0.6, 68.06)))
    jib.add(box((0, 134.6, -24.0), (0.6, 0.6, 52.0)))
    jib.add(box((0, 131.94, 0), (4.63, 1.15, 4.62), bevel=.10))
    for side in (-1, 1):
        web_name = "JibLattice" if side == -1 else "JibLatticeBack"
        web = m.part(web_name, "Yellow", color=(190, 140, 53), collide="None", union=False, **spin)
        web.add(truss_panel(2.56, 49.56, 12, lambda u, v, layer: (
            side * (.616 - u * .453) + layer * .10, 133.30 + u, -.31 - v), .50))
    cross = m.part("JibLatticeDeck", "Yellow", color=(190, 140, 53), collide="None", union=False, **spin)
    cross.add(truss_panel(2.4, 48.65, 12, lambda u, v, layer: (u, 131.99 + layer * .12, -.62 - v), .51))
    jib.add(box((0, 132.03, 17.55), (2.94, .46, .54), split=False))
    apex = m.part("Apex", "Yellow", color=(215, 165, 72), union=False, **spin)
    for sx in (-1, 1):
        for sz in (-1, 1):
            apex.add(beam((sx * 1.4, 132.4, sz * 1.4), (sx * 0.3, 141.0, sz * 0.3), 0.6, 0.6, up=(1, 0, 0)))
    apex.add(box((0, 141.2, 0), (1.6, 1.0, 1.6)))
    ties = m.part("Ties", "SteelDark", collide="None", union=False, shadow=False, **spin)
    ties.add(rod((0, 141.0, -0.4), (0, 134.8, -34.0), 0.16, seg=6))
    ties.add(rod((0, 141.0, 0.4), (0, 132.4, 16.0), 0.16, seg=6))
    counterweight = m.part("Counterweight", "Concrete", color=(77, 83, 92), **spin)
    for i in range(3):
        counterweight.add(box((0, 130.6, 13.0 + i * 1.6), (3.6, 2.6, 1.5), bevel=0.1))
    cab = m.part("Cab", "SteelDark", color=(77, 83, 92), union=False, **spin)
    cab.add(box((5.10, 131.55, -3.25), (6.35, .43, 7.42), bevel=.116))
    cab.add(box((5.10, 138.04, -3.20), (6.55, .43, 7.61), bevel=.154))
    for z in (-6.13, -1.00):
        cab.add(beam((1.73, 131.83, z + .93), (7.86, 131.09, z), .49, .66, bevel=.061))
    for x in (2.12, 8.08):
        cab.add(box((x, 132.49, -3.21), (.45, 1.79, 6.57), bevel=.084))
        cab.add(box((x, 137.72, -3.25), (.43, .29, 6.97), bevel=.057))
        for z in (-6.65, .12):
            cab.add(box((x, 135.39, z), (.43, 4.90, .51), bevel=.067))
        m.collide("Cab", (x + .34, 132.49, -3.21), (.44, 1.75, 6.52))
    cab.add(box((5.09, 132.50, -6.69), (5.75, 1.77, .45), bevel=.086))
    cab.add(box((5.09, 137.75, -6.69), (5.78, .32, .43), bevel=.061))
    cab.add(box((5.09, 134.80, .18), (5.78, 6.16, .49), bevel=.105))
    cab.add(box((5.12, 135.56, -6.68), (.40, 4.87, .47), bevel=.061))
    cab.add(box((5.06, 132.10, -3.58), (1.86, .66, 2.06), bevel=.12))
    cab.add(box((5.06, 132.73, -3.58), (2.72, .69, 2.32), bevel=.16))
    cab.add(box((5.06, 133.72, -2.62), (2.61, 2.05, .66), bevel=.16, rot=(9, 0, 0)))
    cab.add(box((5.10, 133.44, -6.01), (5.27, .52, .96), bevel=.108))
    cab_glass = m.part("CabGlass", "Glass", color=(83, 135, 159), collide="None", transparency=.37,
                       shadow=False, union=False, **spin)
    for x in (3.58, 6.63):
        cab_glass.add(box((x, 135.48, -6.71), (2.75, 4.19, .16), bevel=.055))
    for x in (2.14, 8.07):
        cab_glass.add(box((x, 135.47, -3.27), (.16, 4.19, 6.26), bevel=.054))
    for piece in cab_glass.pieces:
        for axis in range(3):
            low, high = min(v.co[axis] for v in piece.verts), max(v.co[axis] for v in piece.verts)
            count = math.ceil((high - low) / 1.43)
            normal = [int(i == axis) for i in range(3)]
            for division in range(1, count):
                point = [value * (low + (high - low) * division / count) for value in normal]
                bmesh.ops.bisect_plane(piece, geom=piece.verts[:] + piece.edges[:] + piece.faces[:],
                                      dist=1e-5, plane_co=point, plane_no=normal)
    for piece in [*cab.pieces, *cab_glass.pieces]:
        for vertex in piece.verts:
            vertex.co.x += .34
    m.collide("Cab", (5.44, 131.55, -3.25), (6.30, .42, 7.37))
    m.collide("Cab", (5.44, 138.04, -3.20), (6.50, .40, 7.55))
    m.collide("Cab", (5.43, 132.50, -6.69), (5.68, 1.73, .43))
    m.collide("Cab", (5.43, 134.80, .18), (5.74, 6.13, .46))
    trolley = m.part("Trolley", "SteelDark", motion="Slide", axis=(0, 0, -1), pivot=(0, 131.4, -10.0), travel=38)
    trolley.add(box((0, 131.19, -10.0), (2.0, 0.54, 2.4)))
    for sx in (-1, 1):
        trolley.add(cyl((sx * 1.2, 131.38, -10.0), 0.32, 0.3, axis="X", seg=10))
    lift = {"motion": "Slide", "axis": (0, -1, 0), "pivot": (0, 126.0, -10.0), "travel": 100}
    hook = m.part("Hook", "Red", color=(154, 38, 37), union=False, **lift)
    hook.add(box((0, 126.00, -10.0), (1.76, 1.76, 1.39), bevel=.18))
    steel_hook = m.part("HookSteel", "SteelDark", color=(61, 66, 74), union=False, collide="None", **lift)
    steel_hook.add(lathe([(.34, 124.83), (.51, 124.96), (.56, 125.16),
                          (.54, 125.31), (.48, 125.39)], center=(0, 0, -10), seg=18))
    forging = [(0, 125.27, -10), (0, 124.89, -10), (-.30, 124.64, -10), (-.59, 124.40, -10),
               (-.71, 124.06, -10), (-.61, 123.71, -10), (-.36, 123.48, -10), (0, 123.39, -10),
               (.36, 123.48, -10), (.60, 123.72, -10), (.69, 124.01, -10), (.57, 124.29, -10),
               (.36, 124.47, -10)]
    forged_mesh = sweep(forging, .192, sides=10)
    forged_mesh.verts.ensure_lookup_table()
    for index, taper in ((10, .88), (11, .72), (12, .56)):
        for side in range(10):
            vertex = forged_mesh.verts[index * 10 + side]
            vertex.co = [base + (current - base) * taper for current, base in zip(vertex.co, forging[index])]
    steel_hook.add(forged_mesh)
    cable = m.part("Cable", "Black", collide="None", shadow=False, motion="Slide", axis=(0, -1, 0), pivot=(0, 126.0, -10.0), travel=100)
    cable.add(rod((0, 126.8, -10.0), (0, 131.1, -10.0), 0.1, seg=6))
    m.collide("Jib", (0, 133.2, -20.0), (3.0, 3.2, 60.0))
    m.collide("Counterweight", (0, 130.6, 14.6), (3.6, 2.6, 4.8))
    m.collide("Hook", (0, 126.0, -10.0), (1.70, 1.69, 1.34))
    m.collide("Hook", (0, 125.06, -10.0), (1.03, .47, 1.02))
    m.collide("Hook", (-.55, 124.04, -10.0), (.42, 1.18, .36))
    m.collide("Hook", (-.03, 123.46, -10.0), (1.18, .40, .36))
    m.collide("Hook", (.57, 123.97, -10.0), (.40, .85, .33))
    m.marker("Slew", slew)
    m.marker("Hook", (0, 124.0, -10.0))
    m.marker("Drop", (0, 130.0, -30.0), look=(0, -1, 0), up=(0, 0, -1))
    m.marker("TrolleyEnd", (0, 131.4, -48.0))
    m.marker("LadderBottom", (0, 2.0, 3.98))
    m.marker("LadderTop", (0, 124.0, 3.98))
    m.marker("ServiceLanding", (0, landing, 9.90), look=(0, 0, -1))
    m.marker("LadderExit", (0, landing, .92), look=(0, 0, -1))
    m.marker("HookLoad", (0, 123.22, -10))
    m.marker("Control", (9.3, 0, -9.9))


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
    frame = m.part("Rack", "Blue", color=(39, 89, 159), union=False)
    runners = m.part("Runners", "SteelDark", color=(77, 83, 92), union=False)
    sockets = m.part("Sockets", "SteelDark", color=(61, 66, 74), union=False)
    pivot = (0, 4.833, -6.0)
    for x in (-9.75, 0, 9.75):
        frame.add(box((x, 4.25, 5.59), (.8, 8.06, .78), bevel=.085))
        frame.add(box((x, 2.56, -5.54), (.86, 4.68, .89), bevel=.077))
        frame.add(box((x, .24, 0), (1.72, .48, 12.56), bevel=.085))
        low, high = (x, 4.87, -6.03), (x, 8.28, 6.10)
        runners.add(beam(low, high, .87, .44, bevel=.066))
        frame.add(beam((x + .07, 1.45, -5.13), (x + .07, 6.45, .20), .41, .37, bevel=.049))
        sockets.add(ring((x, pivot[1], pivot[2]), .45, .267, .80, axis="X", seg=16))
        m.collide_beam("Runners", low, high, .8, .44)
        m.collide("Rack", (x, 4.23, 5.63), (.78, 8.46, .78))
        m.collide("Rack", (x, 2.43, -5.54), (.82, 4.86, .86))
        m.collide("Rack", (x, .23, 0), (1.68, .46, 12.52))
    frame.add(box((0, 7.63, 5.67), (20.4, .62, .60), bevel=.066))
    frame.add(box((0, 1.27, -5.51), (20.4, .58, .55), bevel=.065))
    m.collide("Rack", (0, 7.63, 5.63), (20.37, .60, .63))
    m.collide("Rack", (0, 1.27, -5.54), (20.37, .57, .62))
    stops = m.part("Stops", "Yellow", color=(215, 165, 72), motion="Hinge", axis=(1, 0, 0),
                   pivot=pivot, travel=110, union=False)
    for x in (-8.8, 0.9, 10.6):
        stops.add(box((x, 5.86, -6.0), (.7, 2.26, .39), bevel=.076))
        m.collide("Stops", (x, 5.86, -6.0), (.66, 2.13, .36))
    stops.add(cyl(pivot, .248, 22.05, axis="X", seg=16, bevel=.046))
    slope = (8.28 - 4.87) / (6.10 + 6.03)
    center_clearance = (1.405 + .22 + .024) * math.hypot(1, slope)
    for index in range(4):
        z = -4.17 + index * 3.10
        y = 4.87 + (z + 6.03) * slope + center_clearance
        m.marker(f"Pipe{index + 1}", (0, y, z), look=(1, 0, 0))
    m.marker("Release", (12.2, 0, 3.4), look=(0, 0, -1))
    m.marker("TestLane", (0, 0, -11.8), look=(0, 0, 1))


@model
def Pipe(m):
    radial = [(1.32, -11.0), (1.405, -10.86), (1.405, -10.27), (1.33, -10.05),
              (1.30, -9.56), (1.30, 9.56), (1.33, 10.05), (1.405, 10.27),
              (1.405, 10.86), (1.32, 11.0), (1.01, 11.0), (.95, 10.89),
              (.95, -10.89), (1.01, -11.0)]

    def tube_paint(point, face, normal):
        radial_facing = face.x * normal.x + (face.y - 1.405) * normal.y
        if radial_facing < -.24:
            return (77, 83, 92)
        return (125, 133, 145) if abs(normal.z) > .65 else (174, 181, 190)

    pipe = m.part("Pipe", "Concrete", collide="None", paint=tube_paint)
    pipe.add(lathe(radial, center=(0, 1.405, 0), axis="Z", seg=24, closed=True))
    m.marker("Center", (0, 1.405, 0))


@model
def CementMixer(m):
    build_cement_mixer(m)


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
    def frame_paint(point, face, normal):
        if abs(normal.x) > .65 and point.y > 3.63 and abs(face.z) < 6.8:
            return (215, 165, 72) if int((face.z + 9) / 2.2) % 3 == 0 else (77, 83, 92)
        return (77, 83, 92) if face.y > 1.8 else (61, 66, 74)

    frame = m.part("Frame", "SteelDark", paint=frame_paint)
    braces = m.part("Braces", "SteelDark", color=(61, 66, 74), collide="None", union=False)
    ends = m.part("Bearings", "Yellow", color=(215, 165, 72), collide="None")
    gearbox = m.part("Gearbox", "SteelDark", color=(47, 51, 57), collide="None")
    for side in (-1, 1):
        x = side * 4.10
        frame.add(box((x, 3.18, 0), (.48, 1.30, 14.02), bevel=.10))
        frame.add(box((x, 3.68, 0), (.55, .34, 15.54), bevel=.07))
        frame.add(box((x, 1.03, 0), (.33, .29, 13.02), bevel=.035))
        m.collide("Frame", (x, 3.24, 0), (.54, 1.22, 15.55))
        for z in (-6.25, 0, 6.25):
            frame.add(box((x, 1.46, z), (.56, 2.65, .61), bevel=.066))
            frame.add(box((x, .13, z), (1.12, .26, 1.16), bevel=.07))
            m.collide("Frame", (x, 1.39, z), (.6, 2.78, .64))
            if z:
                bx = side * 4.41
                bottom = (bx, 1.51, z)
                top = (bx, 2.96, z - math.copysign(1.28, z))
                braces.add(beam(bottom, top, .31, .35, bevel=.037))
                m.collide_beam("Frame", bottom, top, .31, .35)
        for z in (-7.52, 7.52):
            ends.add(ring((x, 2.99, z), .63, .31, .60, axis="X", seg=18))
    for z in (-6.25, 6.25):
        frame.add(box((0, 1.17, z), (8.27, .33, .36), bevel=.04))
        m.collide("Frame", (0, 1.17, z), (8.26, .35, .37))
    gearbox.add(box((-4.49, 2.84, -6.40), (.74, .86, 1.26), bevel=.13))
    for index in range(4):
        gearbox.add(box((-4.80, 2.84, -6.75 + index * .21), (.18, .63, .085), bevel=.021))
    m.collide("Frame", (-4.53, 2.84, -6.40), (.83, .86, 1.18))

    belt = m.part("Belt", "Rubber", collide="Boxes", texture=conveyor_albedo())
    section = []
    for z, start in ((7.52, -90), (-7.52, 90)):
        for degree in range(start, start + 181, 18):
            angle = math.radians(degree)
            section.append((z + .61 * math.cos(angle), 2.97 + .61 * math.sin(angle)))
    belt.add(conveyor_uv(prism(section, -3.81, 3.81, axis="X", split=False), 7.62))
    for name, z in (("DriveRoller", -7.52), ("TailRoller", 7.52)):
        pivot = (0, 2.99, z)
        roller = m.part(name, "Steel", color=(149, 156, 165), collide="None", shadow=False,
                        motion="Spin", axis=(1, 0, 0), pivot=pivot)
        roller.add(cyl(pivot, .315, 8.93, axis="X", seg=18, bevel=.055))
        for side in (-1, 1):
            roller.add(cyl((side * 4.45, 2.99, z), .198, .13, axis="X", seg=8, bevel=.028))
    m.collide("Belt", (0, BELT - .25, 0), (7.62, .5, 16.30))
    m.marker("Start", (0, BELT, 8.15))
    m.marker("End", (0, BELT, -8.15))


@model
def ConveyorAccess(m):
    tread, rise = 1.25, .605
    deck = m.part("Steps", "SteelDark", color=(61, 66, 74), union=False)
    stairs = [(0, 0), (6 * tread, 0)]
    for index in range(6, 0, -1):
        high = (7 - index) * rise
        stairs.extend(((index * tread, high), ((index - 1) * tread, high)))
        m.collide("Steps", (0, high / 2, (index - .5) * tread), (7.62, high, tread))
    step_mesh = prism(stairs, -3.81, 3.81, axis="X", split=False)
    bmesh.ops.bevel(step_mesh, geom=step_mesh.edges[:] + step_mesh.verts[:], offset=.046, segments=1,
                    affect="EDGES", profile=.5, clamp_overlap=True)
    deck.add(step_mesh)
    rails = m.part("Rails", "Yellow", color=(215, 165, 72), union=False)
    for x in (-3.81, 3.81):
        low, high = (x, 2.65, 7.16), (x, 5.76, .31)
        rails.add(rod(low, high, .123, seg=10))
        rails.add(rod((x, 1.69, 7.16), (x, 4.80, .31), .081, seg=8))
        m.collide_beam("Rails", (x, 1.71, 7.16), (x, 4.82, .31), .22, 2.11)
        for index, z in ((6, 7.16), (4, 4.39), (2, 1.84), (1, .31)):
            at = 2.65 + (7.16 - z) * 3.11 / 6.85
            floor = (7 - index) * rise
            rails.add(box((x, floor + .058, z), (.46, .19, .36), bevel=.043))
            rails.add(rod((x, floor, z), (x, at + .036, z), .135, seg=8))
    m.marker("Entry", (0, 0, 7.51))
    m.marker("Exit", (0, 3.63, 0))


@model
def StampStation(m):
    frame = m.part("Gantry", "Yellow", color=(215, 165, 72), union=False)
    for x in (-6.01, 6.01):
        frame.add(box((x, 6.78, 0), (1.34, 12.95, 1.79), bevel=.11))
        frame.add(box((x, .24, 0), (2.18, .48, 2.37), bevel=.105))
        frame.add(box((x, 13.47, 0), (1.78, 2.61, 2.05), bevel=.13))
        m.collide("Gantry", (x, .23, 0), (2.14, .46, 2.32))
    cuts = (-6.20, -4.88, -3.56, -2.24, -.92, .4, 1.72, 3.04, 4.36, 5.68)

    def hazard_paint(point, face, normal):
        interval = sum(face.x + .57 * (face.y - 13.88) > cut for cut in cuts)
        if abs(normal.z) > .86 and interval % 2:
            return (47, 51, 57)
        return (215, 165, 72)

    lintel = m.part("Header", "Yellow", paint=hazard_paint, union=False)
    header = box((0, 13.88, 0), (14.10, 1.88, 2.55), bevel=.09, split=False)
    for cut in cuts:
        bmesh.ops.bisect_plane(header, geom=header.verts[:] + header.edges[:] + header.faces[:], dist=1e-5,
                              plane_co=(cut, 13.88, 0), plane_no=(1, .57, 0))
    lintel.add(header)
    frame.add(lathe([(.81, 12.18), (1.06, 12.28), (1.19, 12.60), (1.19, 15.16),
                     (1.06, 15.30)], seg=18))
    head = m.part("Head", "SteelDark", motion="Slide", axis=(0, -1, 0), pivot=(0, 9.5, 0), travel=5.6)
    head.add(box((0, 9.5, 0), (5.0, 1.6, 5.0), bevel=0.2))
    head.add(cyl((0, 10.30, 0), .72, .34, seg=12, bevel=.084))
    ram = m.part("Ram", "Steel", color=(149, 156, 165), collide="None", shadow=False)
    ram.add(cyl((0, 11.30, 0), .46, 2.18, seg=14, bevel=.084))
    m.collide("Gantry", (-6, 6.79, 0), (1.31, 13.53, 1.74))
    m.collide("Gantry", (6, 6.79, 0), (1.31, 13.53, 1.74))
    m.collide("Header", (0, 13.88, 0), (14.05, 1.83, 2.49))
    m.collide("Head", (0, 9.5, 0), (5, 1.6, 5))
    m.marker("Head", (0, 8.7, 0), look=(0, -1, 0), up=(0, 0, -1))
    m.marker("RamFoot", (0, 12.38, 0))
    m.marker("RamMount", (0, 10.22, 0))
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
    arch = m.part("Arch", "SteelDark", color=(61, 66, 74), union=False)
    profile = [(-7.10, .16), (-7.10, 11.34), (-6.12, 13.43), (6.12, 13.43),
               (7.10, 11.34), (7.10, .16), (4.65, .16), (4.65, 10.67),
               (4.15, 11.42), (-4.15, 11.42), (-4.65, 10.67), (-4.65, .16)]
    arch.add(prism(profile, -2.06, 2.06, axis="Z"))
    skins = m.part("Covers", "Steel", color=(125, 133, 145), union=False, collide="None")
    skins.add(box((0, 12.44, -2.16), (11.41, 1.23, .32), bevel=.12))
    glow = m.part("Glow", "Neon", material="Neon", color=(106, 241, 189), collide="None",
                  shadow=False, union=False)
    for sx in (-1, 1):
        skins.add(box((sx * 5.63, 6.81, -2.12), (1.34, 6.76, .32), bevel=.118))
        arch.add(box((sx * 6.02, .26, 0), (2.56, .52, 4.66), bevel=.13))
        glow.add(box((sx * 4.575, 6.81, -.12), (.186, 6.58, .41), bevel=.049))
        m.collide("Arch", (sx * 5.87, 5.48, 0), (2.38, 10.64, 4.08))
        m.collide("Arch", (sx * 6.02, .25, 0), (2.51, .50, 4.60))
    glow.add(box((0, 11.37, -.12), (8.13, .15, .44), bevel=.049))
    m.collide("Arch", (0, 12.39, 0), (12.27, 1.94, 4.09))
    screen = m.part("Screen", "Screen", color=(37, 39, 46), collide="None", shadow=False)
    screen.add(box((10.06, 7.17, 0), (.36, 4.65, 6.56), bevel=.162))
    stand = m.part("Stand", "SteelDark", color=(61, 66, 74), union=False)
    stand.add(box((9.64, 7.15, 0), (.79, 5.33, 7.2), bevel=.243))
    stand.add(box((9.33, 2.47, 0), (.66, 4.69, 1.32), bevel=.097))
    stand.add(box((9.33, .22, 0), (2.43, .44, 3.03), bevel=.11))
    m.collide("Stand", (9.33, 2.47, 0), (.63, 4.67, 1.28))
    m.collide("Stand", (9.33, .22, 0), (2.39, .43, 2.97))
    m.collide("Stand", (9.69, 7.15, 0), (1.02, 5.25, 7.11))
    m.marker("Screen", (10.265, 7.17, 0), look=(1, 0, 0))
    m.marker("Scan", (0, 5.0, 0))


@model
def Tipper(m):
    frame = m.part("Frame", "SteelDark", color=(61, 66, 74))
    for sx in (-1, 1):
        frame.add(box((sx * 4.15, 1.6, 0), (0.6, 3.2, 12.0)))
    frame.add(box((0, 0.3, 0), (9.1, 0.6, 12.0)))
    frame.add(cyl((0, 3.9, -5.8), 0.3, 8.9, axis="X", seg=10))
    for sx in (-1, 1):
        frame.add(box((sx * 4.15, 3.8, -5.8), (0.6, 1.6, 1.0)))
    ram = m.part("Ram", "Chrome", color=(149, 156, 165), collide="None", shadow=False)
    ram.add(cyl((0, 1.965, 2.0), 0.5, 2.77, seg=14, bevel=.04))
    def plate_paint(point, face, normal):
        if normal.y > .67 and abs(point.x) < 3.56 and face.y < 3.69:
            return (61, 66, 74)
        return (215, 165, 72) if abs(point.x) >= 3.56 else (93, 98, 106)

    plate = m.part("Plate", "Yellow", motion="Hinge", axis=(1, 0, 0), pivot=(0, 3.9, -5.8), travel=50,
                   union=False, paint=plate_paint)
    plate.add(box((0, 3.47, .18), (7.68, .32, 12.22), bevel=.065))
    plate.add(cyl((0, 3.9, -5.8), 0.6, 6.1, axis="X", seg=12))
    for sx in (-1, 1):
        plate.add(box((sx * 3.70, 3.92, .18), (.25, .72, 12.17), bevel=.04))
        m.collide("Plate", (sx * 3.70, 3.94, .18), (.25, .67, 12.1))
    m.collide("Frame", (0, 0.3, 0), (9.05, 0.6, 12.0))
    for sx in (-1, 1):
        m.collide("Frame", (sx * 4.15, 1.6, 0), (.58, 3.2, 12.0))
    m.collide("Plate", (0, 3.47, .18), (7.68, .32, 12.24))
    m.marker("Hinge", (0, 3.9, -5.8), look=(1, 0, 0))
    m.marker("Dump", (0, BELT, -7.0), look=(0, 0, -1))
    m.marker("RamFoot", (0, .58, 2.0))
    m.marker("RamMount", (0, 3.35, 2.0))
