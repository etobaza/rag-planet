import math

import bmesh
from mathutils import Vector

from propkit import beam, box, cyl, lathe, rod, torus
from vehiclekit import PAINT, Vehicle, loft, tyre

RUBBER = (42, 40, 40)
CHARCOAL = (53, 51, 51)
BUMPER = (74, 71, 69)
IRON = (82, 79, 78)
METAL = (155, 152, 149)
SILVER = (192, 190, 182)
CLOTH = (100, 89, 82)
SEAM = (65, 60, 57)
AMBER = (239, 139, 40)
TAIL = (187, 51, 42)
PANE = (215, 226, 230)
LAMP = (255, 247, 224)


def shell(rows, closed=False):
    mesh = bmesh.new()
    rings = [[mesh.verts.new(p) for p in row] for row in rows]
    for first, second in zip(rings, rings[1:] + ([rings[0]] if closed else [])):
        for i in range(len(first)):
            j = (i + 1) % len(first)
            mesh.faces.new((first[i], first[j], second[j], second[i]))
    if not closed:
        mesh.faces.new(rings[0])
        mesh.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
    return mesh


def interp(stations, z):
    for (a, low), (b, high) in zip(stations, stations[1:]):
        if z <= b:
            return low + (high - low) * ((z - a) / (b - a))
    return stations[-1][1]


def road_profile(truck):
    if truck:
        bottom, axle = 4.92, 6.4
        curve = [(0, 7.07), (0.62, 7.06), (1.19, 6.89), (1.78, 6.59),
                 (2.25, 6.16), (2.58, 5.66), (2.77, 5.14), (2.87, bottom)]
        top = [(-10.52, 7.55), (-9.78, 8.13), (-7.24, 8.40), (-4.38, 8.48),
               (1.15, 8.36), (8.55, 8.33), (10.52, 8.13)]
    else:
        bottom, axle = 0.94, 5.80
        curve = [(0, 3.31), (0.41, 3.275), (0.80, 3.15), (1.12, 2.97),
                 (1.38, 2.70), (1.57, 2.35), (1.68, 2.00), (1.75, 1.55), (1.77, bottom)]
        top = [(-9.54, 3.18), (-8.88, 3.53), (-6.42, 3.91), (-3.51, 4.04),
               (0.70, 4.03), (4.94, 4.01), (7.18, 3.99), (9.54, 3.73)]
    lower = [(top[0][0], bottom)]
    for z in (-axle, axle):
        lower.extend((z - delta, y) for delta, y in reversed(curve[1:]))
        lower.extend((z + delta, y) for delta, y in curve)
    lower.append((top[-1][0], bottom))
    return top, lower


def side_sheet(s, start, end, profile, width, inner, kind="panel"):
    top, lower = profile
    keys = sorted({start, end, *(z for z, _ in top + lower if start < z < end)})
    rings = []
    for z in keys:
        low, high = interp(lower, z), interp(top, z)
        if kind == "flare":
            wall = [(width - .09, low + .33), (width + .08, low + .33),
                    (width + .20, low + .21), (width + .20, low + .065),
                    (width + .10, low - .035), (width - .09, low - .035)]
        else:
            edge = min(.12, (high - low) * .28)
            inside = [(inner-.28,high-.13),(inner,high-.24)] if kind == "door" else [(inner,high)]
            wall = [(inner, low), (width - .105, low), (width, low + edge),
                    (width, high - edge), (width - .15, high)] + inside
        rings.append([(s * x, y, z) for x, y in wall])
    return shell(rings)


def lid(stations, width):
    sections = []
    for z, y in stations:
        section = [(-width, y-.20), (0, y-.245), (width, y-.20), (width, y-.055),
                   (width-.13, y+.03), (width*.76, y+.065), (width*.66, y+.125),
                   (-width*.66, y+.125), (-width*.76, y+.065), (-width+.13, y+.03), (-width, y-.055)]
        sections.append([(x, height, z) for x, height in section])
    return shell(sections)


def framed_cab(vehicle, roof, glass, corners, inner, crown, doors):
    mesh = bmesh.new()
    seal = bmesh.new()
    lookup = {}

    def vertex(p):
        key = tuple(round(value, 5) for value in p)
        if key not in lookup:
            lookup[key] = mesh.verts.new(p)
        return lookup[key]

    def join(a, b):
        for index in range(len(a)):
            mesh.faces.new((a[index-1], a[index], b[index], b[index-1]))

    def loop(corners, u, v, clip_x, clip_y):
        left, right = u, 1-u
        low, high = v
        # Split long horizontal lips at thirds for clean flat bevels.
        uv = [(left, low+clip_y), (left+clip_x, low), (1/3,low), (2/3,low),
              (right-clip_x,low), (right,low+clip_y), (right,high-clip_y),
              (right-clip_x,high), (2/3,high), (1/3,high), (left+clip_x,high), (left,high-clip_y)]
        a,b,c,d = corners
        return [a.lerp(b, x).lerp(d.lerp(c, x), y) for x,y in uv]

    def rectangle(quads):
        a,b,c,d = quads
        return [vertex(p) for p in (a,a.lerp(b,1/3),a.lerp(b,2/3),b,c,c.lerp(d,1/3),c.lerp(d,2/3),d)]

    def surround(outside, opening):
        edges = [(0,1,2),(1,2,3),(2,3,4),(3,5,6),(4,7,8),(5,8,9),(6,9,10),(7,11,0)]
        for i,j,k in edges:
            mesh.faces.new((outside[i],outside[(i+1)%8],opening[k],opening[j]))
        for i,j,k in ((0,0,1),(3,4,5),(4,6,7),(7,10,11)):
            mesh.faces.new((outside[i],opening[j],opening[k]))

    def side_window(ext, ins, w, h, door, limits):
        z0, z1 = ext[0].z, ext[1].z
        low_l = max(.16/w, (limits[0]-z0)/(z1-z0))
        low_r = min(1-.16/w, (limits[1]-z0)/(z1-z0))
        rim = .17/w
        v = 1-.19/h

        def slot(plane):
            a,b,c,d = plane
            return [a.lerp(b,low_l),a.lerp(b,low_r),
                    a.lerp(b,1-rim).lerp(d.lerp(c,1-rim),v),
                    a.lerp(b,rim).lerp(d.lerp(c,rim),v)]

        outside, inside = [[vertex(p) for p in slot(plane)] for plane in (ext,ins)]
        for plane, aperture in ((ext,outside),(ins,inside)):
            a,b,c,d = plane
            low, high, top_r, top_l = aperture
            mesh.faces.new((vertex(a), low, top_l, top_r, high, vertex(b), vertex(c),
                            vertex(c.lerp(d,1/3)),vertex(c.lerp(d,2/3)),vertex(d)))
        for first,last in ((0,3),(3,2),(2,1)):
            mesh.faces.new((outside[first],outside[last],inside[last],inside[first]))
        mesh.faces.new((vertex(ext[0]),outside[0],inside[0],vertex(ins[0])))
        mesh.faces.new((outside[1],vertex(ext[1]),vertex(ins[1]),inside[1]))

        def section(inset, depth):
            a,b,c,d = slot([left.lerp(right,depth) for left,right in zip(ext,ins)])
            a = a.lerp(d,.30/h)
            b = b.lerp(c,.30/h)
            return loop((a,b,c,d),inset/w,(inset/h,1-inset/h),.070/w,.072/h)

        frame = shell([section(inset,depth) for inset,depth in
                       ((-.025,.55),(.043,.48),(.244,.58),(.277,.92),(.234,1.12),(-.020,1.02))], closed=True)
        vehicle.mesh(door+"Frame").add(RUBBER,frame)
        pane = shell([section(.242,.73),section(.242,1.03)])
        bmesh.ops.poke(pane,faces=[f for f in pane.faces if len(f.verts)>4])
        vehicle.mesh(door+"Glass").add(PANE,pane)

    outer_bottom,outer_top = corners
    inner_bottom,inner_top = inner
    for i in range(len(crown)):
        j = (i+1)%len(crown)
        ext = [outer_bottom[i],outer_bottom[j],outer_top[j],outer_top[i]]
        ins = [inner_bottom[i],inner_bottom[j],inner_top[j],inner_top[i]]
        w = (ext[0]-ext[1]).length
        h = (ext[0]-ext[3]).length
        if i in doors:
            side_window(ext,ins,w,h,*doors[i])
            continue
        u = .21/w
        v = (.61/h, 1-.14/h)
        clip_x,clip_y = .10/w,.10/h
        def opening(plane, inset=0):
            return loop(plane,u+inset/w,(v[0]+inset/h,v[1]-inset/h),clip_x,clip_y)

        outer_hole = [vertex(p) for p in opening(ext)]
        inner_hole = [vertex(p) for p in opening(ins)]
        surround(rectangle(ext),outer_hole)
        surround(rectangle(ins),inner_hole)
        # Form the rubber lip and the glass edge from the same aperture.
        def section(inset, depth):
            plane = [a.lerp(b,depth) for a,b in zip(ext,ins)]
            return opening(plane,inset)
        rings = [[seal.verts.new(p) for p in section(inset,depth)] for inset,depth in
                 ((0,0),(.052,-.12),(.116,.11),(.136,.51),(.117,.85),(0,1))]
        for a,b in zip(rings,rings[1:]):
            for k in range(len(a)):
                seal.faces.new((a[k-1],a[k],b[k],b[k-1]))
        pane = shell([section(.079,.37),section(.079,.78)])
        bmesh.ops.poke(pane,faces=[f for f in pane.faces if len(f.verts)>4])
        glass.add(PANE,pane)
        edge = [outer_bottom[i],outer_bottom[i].lerp(outer_bottom[j],1/3),
                outer_bottom[i].lerp(outer_bottom[j],2/3),outer_bottom[j]]
        other = [inner_bottom[i],inner_bottom[i].lerp(inner_bottom[j],1/3),
                 inner_bottom[i].lerp(inner_bottom[j],2/3),inner_bottom[j]]
        for a in range(3):
            mesh.faces.new([vertex(p) for p in (edge[a],edge[a+1],other[a+1],other[a])])
    def perimeter(corners):
        return [vertex(a.lerp(corners[(i+1)%len(corners)],u)) for i,a in enumerate(corners) for u in (0,1/3,2/3)]
    cap = perimeter(crown)
    join(perimeter(outer_top),cap)
    mesh.faces.new(cap)
    mesh.faces.new(perimeter(inner_top))
    bmesh.ops.recalc_face_normals(mesh,faces=mesh.faces[:])
    roof.add(PAINT,mesh)
    roof.add(RUBBER,seal)


class Panes:
    def __init__(self):
        self.pieces = []

    def add(self, _color, piece):
        self.pieces.append(piece)


def cab(v, trim, truck, profile):
    if truck:
        basefront, topfront, topback, baseback = -4.20, -2.61, 1.03, 1.68
        top_y, half, top_half = 10.40, 4.38, 4.06
    else:
        basefront, topfront, topback, baseback = -3.52, -1.60, 3.51, 5.20
        top_y, half, top_half = 6.27, 4.26, 3.80
    roof = v.mesh("Roof")
    front_y, rear_y = interp(profile[0], basefront), interp(profile[0], baseback)
    def ring(half,front,back,y0,y1):
        a,b,c,d = [Vector(p) for p in ((-half,y0,front),(half,y0,front),(half,y1,back),(-half,y1,back))]
        return [a,b,c,d] if truck else [a,b,b.lerp(c,.5),c,d,d.lerp(a,.5)]
    lower = ring(half,basefront,baseback,front_y-.36,rear_y-.36)
    upper = ring(top_half,topfront,topback,top_y,top_y)
    lower_in = ring(half-.36,basefront+.19,baseback-.19,front_y-.36,rear_y-.36)
    upper_in = ring(top_half-.18,topfront+.19,topback-.19,top_y-.16,top_y-.16)
    crown = ring(top_half-.065,topfront+.07,topback-.07,top_y+.16,top_y+.16)
    doors = {1:("DoorR",(-3.17,1.32)),3:("DoorL",(1.32,-3.17))} if truck else {
        1:("DoorR",(-3.52,.65)),2:("DoorRearR",(.98,4.04)),
        4:("DoorRearL",(4.04,.98)),5:("DoorL",(.65,-3.52)),
    }
    panes = Panes()
    framed_cab(v,roof,panes,(lower,upper),(lower_in,upper_in),crown,doors)
    for name, piece in zip(("GlassFront","GlassBack"), panes.pieces, strict=True):
        v.mesh(name).add(PANE,piece)
    for s in (-1, 1):
        mirror_z = basefront + .47
        trim.add(CHARCOAL, beam((s*(half-.05), front_y-.17, mirror_z),
                                (s*(half+.44), front_y+.16, mirror_z-.13), .22, .22, bevel=.045))
        trim.add(RUBBER, box((s*(half+.62), front_y+.29, mirror_z-.14),
                     (.80, .53 if truck else .43, .40), bevel=.08))


def rear_bench():
    profile = [(1.43,2.24),(1.55,2.10),(1.78,2.11),(1.93,2.30),(1.94,3.75),
               (2.13,3.96),(3.24,4.07),(3.51,4.30),(3.52,4.50),(3.32,4.58),
               (1.55,4.29),(1.40,4.05)]
    rows = []
    for x, scale in ((-3.27,.91),(-3.12,1),(3.12,1),(3.27,.91)):
        rows.append([(x,2.34+(y-2.34)*scale,3.34+(z-3.34)*scale) for y,z in profile])
    return shell(rows)


def interior(v, trim, truck):
    x, top, z = (2.10, 6.12, -1.22) if truck else (2.08, 1.75, -.60)
    floor = top-.87
    width = 4.30 if truck else 4.15
    end = 1.61 if truck else 5.24
    start = -3.32 if truck else -3.83
    if truck:
        trim.add((83, 75, 68),box((0,floor-.12,(start+end)/2),(2*width,.32,end-start),bevel=.06))
    else:
        trim.add((83, 75, 68),loft([(start,width,floor-.28,floor+.04,.075),
                                    (3.99,width,floor-.28,floor+.04,.075),
                                    (4.22,2.47,floor-.28,floor+.04,.075),
                                    (end,2.47,floor-.28,floor+.04,.075)],split=True))
    trim.add(CHARCOAL,
             box((0, top-.32, (z+start)/2), (.48, .91, z-start+1.45), bevel=.12))
    if truck:
        trim.add(CHARCOAL,loft([(-4.05,3.76,7.51,8.08,.16),
                               (-3.59,3.90,7.35,8.11,.16),
                               (-3.20,3.63,7.32,7.83,.12)]))
        trim.add((66,63,61),loft([(-3.72,1.01,7.91,8.17,.12),
                                  (-3.32,1.03,7.69,8.18,.13),
                                  (-3.16,.91,7.69,8.08,.12)],x=-2.1))
    else:
        trim.add((85, 79, 73), loft([(-3.64,4.16,1.00,3.13,.17),
                                     (-3.29,4.10,1.02,3.16,.17),
                                     (-2.90,3.86,2.37,3.22,.13),
                                     (-2.72,3.71,2.57,3.09,.11)]))
        trim.add((72, 68, 64), loft([(-3.13,1.04,3.10,3.59,.13),
                                    (-2.95,1.00,3.13,3.59,.12),
                                    (-2.71,.91,3.13,3.48,.10)],x=-x))
        trim.add(SEAM, box((0,1.24,3.18),(7.35,.70,2.08),bevel=.13))
        trim.add(CHARCOAL, box((0,3.53,5.00),(7.93,.20,.70),bevel=.052))
        trim.add((106, 94, 86),rear_bench())
        for s in (-1,1):
            trim.add((116, 104, 94),box((s*2.27,3.61,4.33),(1.45,.58,.52),bevel=.115,rot=(11,0,0)))
    dash_y, dash_z = (7.86,-3.22) if truck else (3.48,-2.85)
    trim.add((47, 46, 45),box((-x,dash_y+.22,dash_z-.08),(1.72,.51,.45),bevel=.095))
    for dx in (-.36,.36):
        trim.add((112, 109, 104),lathe([(.162,-.041),(.181,-.015),(.172,.043),(.123,.061),(.102,.048)],
                                       (-x+dx,dash_y+.225,dash_z+.153),axis="Z",seg=16))
    for s in (-1, 1):
        center = s*x
        trim.add(SEAM, box((center, top-.48, z+.05), (2.64,.69,1.62), bevel=.14))
        trim.add(CLOTH, box((center, top-.19, z+.13), (3.36,.38,2.08), bevel=.16),
                 box((center, top+1.02, z+.83), (3.24,2.31,.49), bevel=.19, rot=(9,0,0)),
                 box((center,top+2.34,z+1.05), (1.73,.71,.55), bevel=.14))
    center = (-x, top+2.01, z-1.59)
    cx, cy, cz = center
    trim.add(CHARCOAL, rod((cx,cy-(.51 if truck else .68),cz-(1.10 if truck else .85)), (cx,cy,cz), .13, seg=12))
    wheel = v.mesh("Steering")
    wheel.add(RUBBER, torus(center, .63, .085, axis=(0,.45,1), seg=28, sides=8))
    wheel.add(CHARCOAL,
              box(center, (.47,.33,.23), bevel=.08, rot=(-24,0,0)),
              )
    wheel.add(IRON, beam((cx-.62,cy+.01,cz), (cx+.62,cy+.01,cz), .13,.13, bevel=.03),
              )
    wheel.add(METAL, beam((cx,cy-.11,cz+.05),(cx,cy-.57,cz+.26),.14,.13,bevel=.03))


def fascia(v, trim, truck):
    end, head_y, face, span = (10.52,6.92, 4.28,2.49) if truck else (9.54,2.69,4.18,2.02)
    trim.add(CHARCOAL, box((0,head_y,-end-.025),(face*2,.0+ (1.42 if truck else 1.10),.28), bevel=.095))
    grille_h = 1.13 if truck else .68
    for i in range(4):
        y = head_y-grille_h*.42+i*grille_h*.28
        trim.add(IRON, box((0,y,-end-.19), (span*2,.13 if truck else .082,.16), bevel=.028))
    for s, side in ((-1,"L"),(1,"R")):
        glow = v.mesh("Lamp"+side)
        if truck:
            for y in (head_y-.16,head_y+.37):
                glow.add(LAMP,box((s*3.39,y,-end-.12),(1.22,.39,.44),bevel=.065))
            trim.add(AMBER,box((s*3.39,head_y-.56,-end-.20),(1.22,.20,.19),bevel=.047))
        else:
            glow.add(LAMP,box((s*2.86,head_y+.015,-end-.12),(1.58,.68,.44),bevel=.073))
            trim.add(AMBER,box((s*3.96,head_y+.015,-end-.17),(.48,.68,.27),bevel=.07))
        tail_y = 7.13 if truck else 2.95
        v.mesh("Tail"+side).add(TAIL,box((s*(4.12 if truck else 3.68),tail_y,end+.035),
                          (.44 if truck else 1.04,1.27 if truck else .65,.26),bevel=.070))
    for s, key in ((-1,"BumperF"),(1,"BumperR")):
        y = 5.64 if truck else 1.87
        z = s*(end+.03)
        bumper = v.mesh(key)
        bumper.add(BUMPER,box((0,y,z), (8.98 if truck else 8.81,.76 if truck else .63,.69 if truck else .57),bevel=.16))


def sedan_wheel(v):
    center = (-3.9,1.53,-5.8)
    x, y, z = center
    wheel = v.mesh("Wheel")
    wheel.add(RUBBER,tyre(center,1.53,1.02,seg=32,inner=.612))
    wheel.add(IRON, cyl(center, .95, .63, axis="X", seg=24))
    for side in (-1, 1):
        mesh = bmesh.new()
        count = 30
        surfaces = []
        for back in (False, True):
            rings = []
            for radius, offset in ((.23,.49),(.54,.455),(.81,.405),(.91,.46),(.965,.41)):
                depth = .325 if back else offset
                rings.append([mesh.verts.new((x+side*depth,
                    y+radius*math.cos(math.tau*i/count), z+radius*math.sin(math.tau*i/count)))
                    for i in range(count)])
            surfaces.append(rings)
            hub = mesh.verts.new((x+side*(.325 if back else .495),y,z))
            for i in range(count):
                j = (i+1)%count
                mesh.faces.new((hub, rings[0][i], rings[0][j]))
                for band in range(4):
                    if band != 1 or i%6 in (0,1):
                        mesh.faces.new((rings[band][i], rings[band+1][i], rings[band+1][j], rings[band][j]))
        outer, inner = surfaces
        for i in range(count):
            j=(i+1)%count
            mesh.faces.new((outer[-1][i], outer[-1][j], inner[-1][j], inner[-1][i]))
            if i%6 >= 2:
                for band in (1,2):
                    mesh.faces.new((outer[band][i], outer[band][j], inner[band][j], inner[band][i]))
            if i%6 in (0,2):
                mesh.faces.new((outer[1][i],outer[2][i],inner[2][i],inner[1][i]))
        bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
        wheel.add(SILVER, mesh)


def monster_wheel(v):
    center=(-4.95,2.90,-6.4)
    x,y,z=center
    wheel=v.mesh("Wheel")
    rows=[]
    for lateral,radius,phase,amplitude in [(-1.15,1.55,0,0),(-1.11,2.15,0,0),(-.99,2.57,.11,.07),
                                           (-.84,2.70,.13,.20),(-.17,2.70,0,.20),
                                           (.17,2.70,0,.20),(.84,2.70,.13,.20),
                                           (.99,2.57,.11,.07),(1.11,2.15,0,0),(1.15,1.55,0,0)]:
        row=[]
        for lug in range(16):
            for fraction,raised in ((0,1),(.39,1),(.53,0),(.84,0)):
                a=math.tau*(lug+fraction)/16+phase
                r=radius+amplitude*raised
                row.append((x+lateral,y+r*math.cos(a),z+r*math.sin(a)))
        rows.append(row)
    wheel.add(RUBBER,shell(rows,closed=True))
    wheel.add((96,92,88),cyl(center,1.44,1.39,axis="X",seg=24,bevel=.12))
    for s in (-1,1):
        rim=(x+s*.82,y,z)
        wheel.add((116,111,105),lathe([(1.49,-.16),(1.62,-.15),(1.62,.19),(1.47,.22),(1.27,.09),(1.13,-.18)],
                             rim,axis="X" if s==1 else (-1,0,0),seg=24,closed=True))
        for i in range(6):
            a=math.tau*(i+.17)/6
            wheel.add((96,92,88),cyl((x+s*.716,y+.91*math.cos(a),z+.91*math.sin(a)),.15,.21,axis="X",seg=6))
    wheel.add(IRON,cyl(center,.66,1.53,axis="X",seg=12,bevel=.10))


def cowl(profile, front, back, width):
    heights = [(z,interp(profile[0],z)+offset) for z,offset in
               ((front-.19,-.23),(front-.045,-.23),(front,-.045),(back,-.18))]
    rows = []
    for z,y in heights:
        row = []
        for fraction in (-1,-.81,-.66,-.33,0,.33,.66,.81,1):
            crown = -.03 + .135 * max(0,min(1,(.87-abs(fraction))/.23))
            row.append((fraction*width,y+crown,z))
        rows.append(row+[(x,y-.57,z) for x,_,z in reversed(row)])
    return shell(rows)


def wheel_liner(s, axle, profile, inner, outer, span, floor):
    stations = [z for z,y in profile[1] if axle-span <= z <= axle+span and (span>2 or y>1.1)]
    rows = []
    for z in stations:
        y = interp(profile[1],z)
        shallow = .075 if span<2 else .20
        low = min(y-.30,floor-.14)
        slope = -.055 if span<2 else .09
        rows.append([(s*x,h,z) for x,h in ((inner-.14,low-.25),(inner,low-.25),
                         (inner,y-.16-slope),(inner+.16,y-.06-slope),(outer,y-.06),
                         (outer,y+shallow),(inner+.08,y+shallow-slope),(inner-.14,y-.09-slope))])
    return shell(rows)


def door_fitting(door, s, a, b, profile, width):
    door.add(PAINT, side_sheet(s,a,b,profile,width,width-.21,"door"))
    center = (a+b)/2
    height = interp(profile[0],center)-.83
    bottom = 5.27 if width > 4.45 else 1.34
    inside = width-.28
    door.add((91, 82, 75),box((s*inside,(bottom+height+.24)/2,center),
                             (.27,height+.24-bottom,b-a-.25),bevel=.09))
    handle = min(b-.63,a+1.20)
    door.add(CHARCOAL,box((s*(inside-.14),height-.12,(a+b)/2),(.28,.22,b-a-.47),bevel=.075),
             box((s*(inside-.10),height+.10,handle),(.20,.16,.49),bevel=.053))


def jamb(trim, s, z, bottom, top, width):
    trim.add((76, 69, 62),box((s*(width-.51),(top+bottom)/2,z),
                              (.27,top-bottom,.32),bevel=.056))


def bed_tub(profile):
    x_profile = [(0,6.48)]
    for i in range(5):
        x = i*.52
        if i:
            x_profile.extend(((x-.15,6.32),(x-.075,6.48)))
        x_profile.extend(((x+.075,6.48),(x+.15,6.32)))
    x_profile.extend(((2.41,6.32),(2.53,6.32),(2.61,6.39),(2.655,6.49),(2.79,6.57),
                      (3.68,6.50),(3.77,6.55),(3.83,6.69),(4.27,8.0)))
    columns = [(-x,y) for x,y in reversed(x_profile[1:])] + x_profile
    rise = [(0,1.04),(.65,1.02),(1.23,.94),(1.77,.75),(2.17,.49),(2.56,.20),(2.78,.064),(2.93,0)]
    sections = [(1.58,True),(2.15,False),(2.55,False)]
    sections.extend((z,False) for z in sorted({6.40+s*d for s in (-1,1) for d,_ in rise}))
    sections.extend(((9.66,False),(10.23,True)))
    mesh = bmesh.new()
    layers = []
    for underside in (False,True):
        grid = []
        for z,end in sections:
            height = interp(profile[0],z)-(.37 if end else .115)
            arch = interp(rise,abs(z-6.4))
            row = []
            for x,base in columns:
                ax = abs(x)
                emboss = 1 if ax>2.62 else 0
                # The outer lip rolls into the bedside. The broad crown clears the tire.
                y = height if ax>4.12 or end else min(height-.21,base+emboss*arch)
                if underside:
                    p = (x*1.003,y-.17,z+(.10 if z>6 else -.10) if end else z)
                else:
                    p = (x,y,z)
                row.append(mesh.verts.new(p))
            grid.append(row)
        for a,b in zip(grid,grid[1:]):
            for j in range(len(columns)-1):
                mesh.faces.new((a[j],a[j+1],b[j+1],b[j]))
        layers.append(grid)
    def edge(grid):
        return grid[0] + [r[-1] for r in grid[1:]] + list(reversed(grid[-1][:-1])) + [r[0] for r in grid[-2:0:-1]]
    outer,inner = map(edge,layers)
    for i in range(len(outer)):
        mesh.faces.new((outer[i-1],outer[i],inner[i],inner[i-1]))
    # Straight floor ribs only change section at the end walls and middle station.
    redundant = []
    for grid in layers:
        for row,(z,_) in zip(grid,sections):
            if 2.15<z<9.66 and abs(z-6.4)>.001:
                for j in range(len(columns)-1):
                    if max(abs(columns[j][0]),abs(columns[j+1][0]))<=2.41:
                        redundant.append(mesh.edges.get((row[j],row[j+1])))
    bmesh.ops.dissolve_edges(mesh,edges=redundant,use_verts=True)
    bmesh.ops.recalc_face_normals(mesh,faces=mesh.faces[:])
    return mesh


def Car():
    v=Vehicle("Car")
    body=v.mesh("Body")
    trim=v.mesh("Trim",allow="islands")
    profile=road_profile(False)
    for s,side in ((-1,"L"),(1,"R")):
        body.add(PAINT,side_sheet(s,-9.54,-3.59,profile,4.40,3.21),
                 side_sheet(s,4.06,9.54,profile,4.40,3.38))
        for suffix,a,b in (("",-3.556,.682),("Rear",.719,4.008)):
            door=v.mesh("Door"+suffix+side,allow="gap")
            door_fitting(door,s,a,b,profile,4.40)
            handle=min(b-.58,3.68)
            door.add(CHARCOAL,box((s*4.43,3.62,handle),(.24,.205,.74),bevel=.06))
            start=a+.09
            stop=min(b-.09,4.11)
            door.add(BUMPER,box((s*4.42,2.09,(start+stop)/2),(.24,.235,stop-start),bevel=.045))
        trim.add((74, 67, 61),box((s*4.06,.97,.24),(.44,.43,8.00),bevel=.052))
        for z in (-3.58,.70):
            jamb(trim,s,z,1.05,interp(profile[0],z)-.31,4.40)
        trim.add((81, 74, 67),box((s*3.98,2.29,3.98),(.42,2.60,.35),bevel=.055))
        for axle in (-5.80,5.80):
            trim.add((48,47,46),wheel_liner(s,axle,profile,2.39,3.31,1.81,.94))
    body.add(PAINT,box((0,2.06,-9.25),(8.42,2.29,.61),bevel=.21),
             box((0,2.43,9.20),(8.45,2.60,.65),bevel=.17))
    trunk=[(z,y) for z,y in profile[0] if z>5.20]
    body.add(PAINT,lid([(5.03,4.025),(6.30,4.00)]+trunk,3.29),cowl(profile,-3.48,-2.85,3.33))
    hood=v.mesh("Hood",allow="gap")
    hood.add(PAINT,lid([(z,y-.025) for z,y in profile[0] if z <= -3.51],3.32))
    cab(v,trim,False,profile)
    interior(v,trim,False)
    trim.add(CHARCOAL,box((0,2.12,6.91),(4.66,2.05,4.38),bevel=.19),
             box((0,2.25,-6.14),(4.66,2.19,5.74),bevel=.21),
             box((0,1.25,-9.60),(4.95,.31,.31),bevel=.058))
    fascia(v,trim,False)
    sedan_wheel(v)
    return v


def chassis(trim):
    for s in (-1,1):
        trim.add(CHARCOAL,box((s*1.82,4.37,0),(.47,.58,18.85),bevel=.10))
    for z in (-6.40,6.40):
        trim.add(CHARCOAL,box((0,4.42,z),(4.36,.40,.44),bevel=.07))
        trim.add(IRON,rod((-4.35,2.90,z),(4.35,2.90,z),.27,seg=12),
                 box((0,2.90,z),(1.24,1.0,.91),bevel=.25))
        for s in (-1,1):
            x=s*2.28
            trim.add(CHARCOAL,beam((s*1.79,4.39,z),(x,5.43,z),.44,.47,bevel=.06))
            trim.add(BUMPER,beam((s*1.81,4.30,z*.40),(s*2.18,2.91,z),.30,.36,bevel=.055))
            trim.add(IRON,cyl((x,4.04,z),.22,2.49,seg=14))
            spring = [(.22,-.12)]
            for i in range(5):
                h=i*.40
                spring.extend(((.25,h-.11),(.35,h-.07),(.35,h+.07),(.25,h+.11)))
            spring.append((.22,1.72))
            trim.add((66,64,62),lathe(spring,(x,3.24,z),seg=10,closed=True))
    for z,cap in ((-.70,5.18),(3.04,6.23),(8.51,6.23)):
        trim.add(CHARCOAL,box((0,4.41,z),(3.85,.41,.43),bevel=.065))
        for s in (-1,1):
            trim.add(CHARCOAL,beam((s*1.79,4.49,z),(s*2.02,cap,z+.30),.37,.41,bevel=.055))


def Truck():
    v=Vehicle("Truck")
    body=v.mesh("Body")
    trim=v.mesh("Trim",allow="islands")
    profile=road_profile(True)
    for s,side in ((-1,"L"),(1,"R")):
        body.add(PAINT,side_sheet(s,-10.52,-3.19,profile,4.50,3.22),
                 side_sheet(s,1.67,10.52,profile,4.50,4.14))
        door=v.mesh("Door"+side,allow="gap")
        door_fitting(door,s,-3.15,1.635,profile,4.50)
        body.add(PAINT,box((s*4.31,4.84,-.75),(.31,.25,4.70),bevel=.048))
        for z in (-3.17,1.65):
            jamb(trim,s,z,5.10,interp(profile[0],z)-.43,4.44)
        door.add(CHARCOAL,box((s*4.54,7.97,1.01),(.23,.24,.75),bevel=.055))
        for axle in (-6.4,6.4):
            trim.add(BUMPER,side_sheet(s,axle-3.02,axle+3.02,profile,4.50,4.23,"flare"))
        trim.add((51,49,47),wheel_liner(s,-6.4,profile,2.42,3.39,3.41,5.03))
    head=v.mesh("Hood",allow="gap")
    head.add(PAINT,lid([(z,y) for z,y in profile[0] if z<=-4.38]+[(-4.31,8.47)],3.33))
    body.add(PAINT,box((0,6.26,-10.18),(8.72,2.63,.68),bevel=.18),
             box((0,6.53,10.251),(8.75,3.09,.47),bevel=.11),
             box((0,6.72,1.55),(8.60,3.18,.48),bevel=.11),cowl(profile,-4.28,-3.51,3.35))
    cab(v,trim,True,profile)
    interior(v,trim,True)
    chassis(trim)
    trim.add((47,46,45),box((0,6.44,-6.78),(4.15,2.70,6.6),bevel=.24))
    trim.add((75,71,66),bed_tub(profile))
    fascia(v,trim,True)
    monster_wheel(v)
    return v
