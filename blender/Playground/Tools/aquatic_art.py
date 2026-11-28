import math
import random

import bmesh
from mathutils import Vector

from aquatic_detail import liner_mesh, tiled_water_detail
from propkit import beam, box, cyl, grid, lathe, prism, railing, rock, rod, sweep


def painted_box(model, part, center, size, bevel=.06, split=False):
    part.add(box(center, size, bevel=bevel, split=split))
    model.collide(part.name, center, size)


def liquid(model, width, depth, y, color):
    water = model.part("Water", "Water", material="Glass", color=color, collide="None",
                       transparency=.38, shadow=False)
    water.add(box((0, y-.2, 0), (width-.3, .4, depth-.3), split=False))
    model.marker("Water", (0, y, 0), look=(0, 1, 0), up=(0, 0, -1))


def guard(model, part, points, height=3.1, spacing=4.8):
    part.add(railing(points, height=height, radius=.10, spacing=spacing))
    for a, b in zip(points, points[1:]):
        for raise_by in (height, height*.52):
            start = (a[0], a[1]+raise_by, a[2])
            end = (b[0], b[1]+raise_by, b[2])
            model.collide_beam(part.name, start, end, .22)


def swim_ladder(model, part, wall, inward, lower, deck, landing, index, truss_height, anchor_offset=.116, divided_rails=False, rail_width=2.8):
    width, setback = rail_width, .88
    x, z = wall
    ix, iz = inward
    side = (iz, -ix)

    def point(distance, lift, offset=0):
        return (x + ix*distance + side[0]*offset, lift, z + iz*distance + side[1]*offset)

    for sign in (-1, 1):
        offset = sign*width/2
        rail = sweep([point(setback, lower, offset), point(setback, deck+1.93, offset),
                        point(.64, deck+2.37, offset), point(.10, deck+2.58, offset),
                        point(-.68, deck+2.58, offset), point(-1.19, deck+2.35, offset),
                        point(-1.41, deck+1.94, offset), point(-1.41, deck-.045, offset)], .105, sides=8)
        part.add(grid(rail) if divided_rails else rail)
        for y in (lower+.25, deck-2.13):
            part.add(rod(point(-.07, y, offset), point(setback, y, offset), .105))
            anchor_size = (.33, .53, .45) if ix else (.45, .53, .33)
            part.add(box(point(anchor_offset, y, offset), anchor_size, bevel=.045, split=False))
    count = math.ceil((deck-lower)/.96)
    for n in range(count):
        y = deck-.21-n*.96
        if y > lower+.06:
            part.add(rod(point(setback, y, -.49*width), point(setback, y, .49*width), .09, seg=8))
    model.marker(f"Climb{index}", point(setback+.40, deck+.9-truss_height/2), look=(ix,0,iz))
    model.marker(f"Exit{index}", point(-landing, deck, 0), look=(-ix,0,-iz))


def deep_pool(model):
    width, depth, deep = 56., 80., 26.
    deck = (186, 181, 170)
    shell = model.part("Shell", "White", material="CeramicTiles", texture=tiled_water_detail())
    shell.add(liner_mesh())
    model.collide("Shell", (0,-26.25,0), (60.1,.5,84.1))
    for s in (-1,1):
        model.collide("Shell", (s*29.02,-13,0), (2.04,26,84.1))
        model.collide("Shell", (0,-13,s*41.02), (56,26,2.04))

    def coping_paint(point, _face, normal):
        p = max(abs(point.x)-28,abs(point.z)-40)
        if normal.y > .65 and .47 < p < .75:
            return (39, 89, 159)
        return deck if normal.y > -.15 else (117,120,117)

    edge = model.part("Coping", "Granite", color=deck, paint=coping_paint)
    edge.add(box((0,-.12,0), (67.20,.91,91.20), bevel=.10))
    edge.cut(box((0,-.12,0), (55.54,2.4,79.54), bevel=.10))
    for side in (-1,1):
        model.collide("Coping", (side*30.69,-.12,0), (5.82,.91,91.14))
        model.collide("Coping", (0,-.12,side*42.69), (55.73,.91,5.82))

    ladders = model.part("Ladders", "Chrome", color=(156,170,177), union=True, collide="None")
    for index,(s,z) in enumerate(((-1,-21),(-1,21),(1,-21),(1,21)),1):
        swim_ladder(model,ladders,(s*28,z),(-s,0),-10.20,.335,2.90,index,12,rail_width=4.45)

    drains = model.part("Drains", "SteelDark", color=(41,68,77), union=False, collide="None")
    for z in (-29,29):
        for x in (-23.5,23.5):
            drains.add(box((x,-25.900,z),(1.78,.25,1.36),bevel=.073,split=False))
            for k in (-2,-1,0,1,2):
                drains.add(box((x+k*.26,-25.735,z),(.104,.10,.94),bevel=.022,split=False))

    liquid(model,width,depth,-1.20,(122,198,221))
    model.meta.update(Hole=(60.1,84.1),Depth=deep)


def horizontal_tube(path, radius):
    points = [Vector(point) for point in path]
    up = Vector((0,1,0))
    bm = bmesh.new()
    rings = []
    sides = 8
    for i,point in enumerate(points):
        before = (point-points[i-1]).normalized() if i>0 else (points[1]-point).normalized()
        after = (points[i+1]-point).normalized() if i+1<len(points) else before
        tangent = (before+after).normalized()
        side = tangent.cross(up).normalized()
        top = side.cross(tangent).normalized()
        miter = 1/max(.61,before.dot(tangent))
        ring = []
        for j in range(sides):
            phase = 2*math.pi*j/sides
            ring.append(bm.verts.new(point + radius*(side*(miter*math.cos(phase)) + top*math.sin(phase))))
        rings.append(ring)
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    for a,b in zip(rings,rings[1:]):
        for j in range(sides):
            k=(j+1)%sides
            bm.faces.new((a[j],a[k],b[k],b[j]))
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    return bm


def tank_guard(model, part, uprights, points, tread_height=None, spacing=4.15):
    rail_height = 3.06
    for y,radius in ((rail_height,.123),(1.56,.098)):
        path = [(points[0][0],points[0][1]+y,points[0][2])]
        for a,b in zip(points,points[1:]):
            pieces = max(1,math.ceil(math.dist(a,b)/4.55))
            path.extend((a[0]+(b[0]-a[0])*i/pieces,a[1]+y+(b[1]-a[1])*i/pieces,
                         a[2]+(b[2]-a[2])*i/pieces) for i in range(1,pieces+1))
        part.add(horizontal_tube(path,radius))
        for a,b in zip(points,points[1:]):
            model.collide_beam(part.name,(a[0],a[1]+y,a[2]),(b[0],b[1]+y,b[2]),2*radius)

    posts = [points[0]]
    for a,b in zip(points,points[1:]):
        count = max(1, math.ceil(math.dist(a,b)/spacing))
        posts.extend(tuple(v+(w-v)*i/count for v,w in zip(a,b)) for i in range(1,count+1))
    for x,y,z in posts:
        floor = tread_height(x,z) if tread_height and y<16.96 else y
        h = y+rail_height-floor-.065
        profile = [(0,-.102),(.28,-.102),(.30,-.054),(.30,.127),(.25,.178),
                   (.166,.218),(.166,h-.054),(.126,h),(0,h)]
        uprights.add(lathe(profile,center=(x,floor,z),seg=8))
        model.collide(uprights.name,(x,floor+h/2,z),(.30,h,.30))


def shark_tank(model):
    deck_top = 17.1
    wall = 30.
    girder = (60,75,78)
    graphite = (90,108,110)
    zinc = (129,145,148)
    base = model.part("Base", "Concrete", color=(102,115,114))
    painted_box(model,base,(0,.4,0),(67.5,.8,66.62),.14,split=True)
    glass = model.part("Glass", "Glass", material="Glass", color=(139,190,194), union=False,
                       collide="None", transparency=.66, shadow=False)

    def framing(_point, face, normal):
        outer = abs(face.x)>31.02 or abs(face.z)>31.02
        if outer and (abs(normal.x)>.45 or abs(normal.z)>.45):
            return (89,103,107) if face.y>2.3 else (105,111,111)
        return girder

    frame = model.part("Frame", "SteelDark", color=girder, paint=framing)
    walk = model.part("Walkway", "Plate", material="DiamondPlate", color=graphite)
    girders = model.part("Braces", "SteelDark", color=girder, union=False)
    guardrails = model.part("Rails", "Steel", color=zinc, union=False)
    rail_posts = model.part("RailPosts", "Steel", color=zinc, union=False)
    columns = (-30.,-15.,0.,15.,30.)
    for s in (-1,1):
        for axis in (0,2):
            def local(run,y,normal):
                return (run,y,s*normal) if axis==2 else (s*normal,y,run)

            def shape(run,y,normal):
                return (run,y,normal) if axis==2 else (normal,y,run)

            def column_width(position):
                return 5.35 if axis==2 and position==s*15 else 1.55

            for first,second in zip(columns,columns[1:]):
                a = first+.5*column_width(first)-.29
                b = second-.5*column_width(second)+.29
                glass.add(box(local((a+b)/2,8.89,30.15),
                              shape(b-a,14.80,.31),bevel=.057,split=False))
            model.collide("Frame", local(0,8.95,wall), shape(60.55,16.3,.78))

            for p in columns if axis==2 else columns[1:-1]:
                width = column_width(p)
                frame.add(box(local(p,8.91,30.33),shape(width,15.83,1.62),bevel=.10,split=False))
                painted_box(model,frame,local(p,1.13,30.37),shape(width+.48,.66,2.07),.10)

            for y,thick in ((1.42,1.16),(16.16,1.02)):
                for first,second in zip(columns,columns[1:]):
                    frame.add(box(local((first+second)/2,y,30.4),
                                  shape(second-first-1.12,thick,1.52),bevel=.078,split=False))
            if s<0 and axis==2:
                for start,end,edge in ((-36.85,-32.01,36.85),(-32.01,-2.6,35.45),(-2.6,36.85,36.85)):
                    model.collide("Walkway",local((start+end)/2,16.855,(edge+29.85)/2),
                                  shape(end-start,.49,edge-29.85))
            else:
                deck_run = 73.70 if axis==2 else 59.69
                model.collide("Walkway",local(0,16.855,33.35),shape(deck_run,.49,7.0))
            for p in (-24,-8,8,24):
                a,b = local(p,13.45,30.4),local(p,16.42,35.92)
                girders.add(beam(a,b,.46,.44,bevel=.055))
                model.collide_beam("Braces",a,b,.44,.44)

    x0,x1,count = -31.2,-2.6,30
    run = (x1-x0)/count
    step_top = 16.80
    z = -38.38
    outer,inner = -40.83,-35.91

    def tread_height(x,_z):
        return step_top*max(1,min(count,math.floor((x-x0)/run)+1))/count

    steps = model.part("Steps", "Plate", material="DiamondPlate", color=graphite, union=False)
    for i in range(count):
        x = x0+run*(i+.5)
        y = tread_height(x,z)
        painted_box(model,steps,(x,y-.175,z),(run-.023,.350,5.31),.045)
    model.collide("Steps",(x1-.045,16.62,z),(.10,.36,5.31))

    stringers = model.part("Stringers", "SteelDark", color=girder, union=False)
    for edge in (outer+.12,inner-.12):
        profile = []
        for i in range(count):
            start = x0+run*i+.038
            end = x0+run*(i+1)+.038
            top = tread_height((start+end)/2,z)-.235
            profile.extend(((start,top),(end,top)))
        profile.extend(((x1+.038,15.67),(x0+1.45,-.072),(x0+.038,-.073)))
        stringers.add(prism(profile,edge-.235,edge+.235,axis="Z"))
        a,b = (x0+.10,.03,edge),(x1+.01,16.13,edge)
        model.collide_beam("Stringers",a,b,.45,.48)

    footings = model.part("Footings", "Concrete", color=(117,122,113), union=False)
    painted_box(model,footings,(-31.65,-.018,z),(2.55,.58,5.23),.064)
    paints = model.part("StairSupports", "SteelDark", color=girder, union=False)
    for ratio in (.22,.49,.76,.95):
        x = x0+ratio*(x1-x0)
        y = .19+ratio*(16.48-.19)-.37
        for zz in (outer+.12,inner-.12):
            paints.add(box((x,y/2+.15,zz),(.42,y,.76),bevel=.057))
            model.collide("StairSupports",(x,y/2+.15,zz),(.41,y,.73))
            painted_box(model,footings,(x,.08,zz),(.99,.26,.82),.046)
        brace = ((x,.41,outer+.21),(x,max(1,y-.73),inner-.21))
        paints.add(beam(*brace,.27,.26,bevel=.046))
        model.collide_beam("StairSupports",*brace,.25,.25)

    walk.add(prism([(-36.85,-36.85),(-32.01,-36.85),(-32.01,-35.45),(-2.6,-35.45),
                    (-2.6,-41.10),(5.84,-41.10),(5.84,-36.85),(36.85,-36.85),
                    (36.85,36.85),(-36.85,36.85)],16.61,17.10))
    walk.cut(box((0,16.855,0),(59.69,1.6,59.69),bevel=.075))
    model.collide("Walkway",(1.62,16.855,-38.275),(8.44,.49,5.65))

    tank_guard(model,guardrails,rail_posts,[(-2.80,deck_top,-35.20),(-32.24,deck_top,-35.20),
                                 (-32.24,deck_top,-36.61),(-36.61,deck_top,-36.61),(-36.61,deck_top,36.61),
                                 (36.61,deck_top,36.61),(36.61,deck_top,-36.61),(5.59,deck_top,-36.61),
                                 (5.59,deck_top,outer),(-2.58,deck_top,outer),
                                 (x0+.22,tread_height(x0+.22,z),outer)],tread_height)
    tank_guard(model,guardrails,rail_posts,[(x0+.22,tread_height(x0+.22,z),inner),
                                 (x1-1.90,tread_height(x1-1.90,z),inner)],tread_height,spacing=3.85)

    lifts = model.part("Ladders", "Chrome", color=zinc, collide="None")
    swim_ladder(model,lifts,(15.,29.83),(0,-1),3.58,deck_top,3.78,1,14.4,anchor_offset=.34,rail_width=4.45)
    swim_ladder(model,lifts,(-15.,-29.83),(0,1),3.58,deck_top,3.18,2,14.4,anchor_offset=.34,rail_width=4.45)
    liquid(model,59.28,59.28,14.8,(114,183,190))


def bank_loop(profiles):
    bm = bmesh.new()
    rings = []
    for x,z,y,corner in profiles:
        rings.append([bm.verts.new((a,y,b)) for a,b in ((-x+corner,-z),(x-corner,-z),
                     (x,-z+corner),(x,z-corner),(x-corner,z),(-x+corner,z),(-x,z-corner),(-x,-z+corner))])
    for a,b in zip(rings,rings[1:]+rings[:1]):
        for i in range(8):
            k=(i+1)%8
            bm.faces.new((a[i],a[k],b[k],b[i]))
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    return grid(bm)
