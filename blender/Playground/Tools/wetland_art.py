import json
import math
import random
from pathlib import Path

import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from aquatic_art import liquid, painted_box, swim_ladder
from wetland_texture import ground_uv, wetland_texture
from propkit import beam, box, cyl, rock, rod


SOURCE = json.loads(Path(__file__).with_name("shore_geometry.json").read_text())


def closed_loft(profiles, caps=False):
    mesh = bmesh.new()
    rings = [[mesh.verts.new(point) for point in profile] for profile in profiles]
    links = list(zip(rings,rings[1:]))
    if caps:
        mesh.faces.new(list(reversed(rings[0])))
        mesh.faces.new(rings[-1])
    else:
        links.append((rings[-1],rings[0]))
    count = len(rings[0])
    for a,b in links:
        for i in range(count):
            j = (i+1)%count
            mesh.faces.new((a[i],a[j],b[j],b[i]))
    bmesh.ops.recalc_face_normals(mesh,faces=list(mesh.faces))
    return mesh


def slab(center,size,direction):
    mesh = bmesh.new()
    tilt = math.cos(direction)
    turn = math.sin(direction)
    verts = []
    for a,b,c in SOURCE["slate"]["positions"]:
        x,z = a*size[0]/2,b*size[2]/2
        verts.append(mesh.verts.new((center[0]+x*tilt-z*turn,center[1]+c*size[1]+.09*x-.07*z,center[2]+x*turn+z*tilt)))
    uv = mesh.loops.layers.uv.new("Albedo")
    pos = {vertex: source for vertex,source in zip(verts,SOURCE["slate"]["positions"])}
    for triangle in SOURCE["slate"]["triangles"]:
        face = mesh.faces.new([verts[index] for index in triangle])
        for loop in face.loops:
            x,z,y = pos[loop.vert]
            loop[uv].uv = (.75+.16*x+.065*z,.30+.41*y+.118*z)
    bmesh.ops.smooth_vert(mesh,verts=mesh.verts[:],factor=.17,use_axis_x=True,use_axis_y=True,use_axis_z=True)
    bmesh.ops.recalc_face_normals(mesh,faces=list(mesh.faces))
    return mesh


def support_strip(model, owner, near, far, step=.31):
    count = len(near)
    for i in range(count):
        j = (i+1)%count
        a,b = [tuple((p[i][k]+p[j][k])/2 for k in range(3)) for p in (near,far)]
        width = (math.hypot(near[j][0]-near[i][0],near[j][2]-near[i][2]) +
                 math.hypot(far[j][0]-far[i][0],far[j][2]-far[i][2]))*.50 + .27
        model.collide_beam(owner,(a[0],a[1]-step/2,a[2]),(b[0],b[1]-step/2,b[2]),width,step)


def wall_strip(model, owner, low, high, thickness=1.6, overlap=.4):
    count = len(low)
    for i in range(count):
        j = (i+1)%count
        a,b = [[(p[i][k]+p[j][k])/2 for k in range(3)] for p in (low,high)]
        radius = math.hypot(a[0],a[2])
        out = (a[0]/radius*thickness/2,0,a[2]/radius*thickness/2)
        rise = [b[k]-a[k] for k in range(3)]
        length = math.sqrt(sum(v*v for v in rise))
        reach = [v/length*overlap for v in rise]
        a = tuple(a[k]-reach[k]+out[k] for k in range(3))
        b = tuple(b[k]+reach[k]+out[k] for k in range(3))
        width = (math.hypot(low[j][0]-low[i][0],low[j][2]-low[i][2]) +
                 math.hypot(high[j][0]-high[i][0],high[j][2]-high[i][2]))*.50 + .27
        model.collide_beam(owner,a,b,width,thickness)


def moss_reeds(part,x,y,z,scale,rng):
    for i in range(6):
        a = i*math.tau/6 + rng.uniform(-.11,.11)
        dx,dz = math.cos(a),math.sin(a)
        h = scale*rng.uniform(.82,1.3)
        reach = rng.uniform(.40,1.08)*scale
        cx,cz = x + dx*.43,z + dz*.43
        half = .075 + rng.random()*.062
        layers = [(0,.65*half),(.46,half),(.76,.64*half),(.965,.17*half),(1,.035)]
        rings = []
        for k,w in layers:
            point = (cx+dx*reach*k*k/2.2,y+h*k,cz+dz*reach*k*k/2.2)
            rings.append([(point[0]+dz*w,point[1],point[2]-dx*w),
                          (point[0]-dz*w,point[1],point[2]+dx*w),
                          (point[0]+dx*.043,point[1],point[2]+dz*.043)])
        part.add(closed_loft(rings,caps=True))


def timber_exit(model, docks, footing, irons, side, z, index):
    height = .965
    wall = 26.63
    center = side*30.39
    for i in range(-5,6):
        docks.add(box((center,height-.196,z+i*.716),(7.52,.392,.692),bevel=.053,split=False))
    model.collide("ServiceDeck",(center,height-.196,z),(7.52,.392,7.86))

    for gap in (-3.25,3.25):
        for x,bottom in ((27.05,-2.27),(30.5,-1.41),(33.62,-.49)):
            y = (bottom+height-.58)*.5
            length = height-.58-bottom
            footing.add(box((side*x,y,z+gap),(.71,length,.73),bevel=.083,split=False))
            model.collide("SupportTimber",(side*x,y,z+gap),(.67,length,.69))
        footing.add(box((center,.426,z+gap),(6.87,.301,.56),bevel=.061,split=False))
        cross = ((side*27.06,-1.62,z+gap),(side*30.37,.44,z+gap))
        footing.add(beam(*cross,.36,.42,bevel=.046))
        model.collide_beam("SupportTimber",*cross,.33,.38)

    cross = ((side*26.94,-1.73,z-3.12),(side*26.94,.58,z+3.13))
    footing.add(beam(*cross,.34,.43,bevel=.05))
    model.collide_beam("SupportTimber",*cross,.31,.39)
    for x,y,depth in ((34.24,.672,.54),(34.72,.352,.49),(35.13,.158,.36)):
        painted_box(model,docks,(side*x,y-.165,z),(depth,.33,7.80),.049)
    swim_ladder(model,irons,(side*wall,z),(-side,0),-6.52,height,3.52,index,8.4,
                anchor_offset=.41,rail_width=5.22)
    for dz in (-2.61,2.61):
        footing.add(box((side*26.55,-2.5,z+dz),(.72,4.06,.53),bevel=.064,split=False))


def croc_wetland(model):
    profile = []
    near = []
    middle = []
    crest = []
    ground = []
    under = []
    n = 48
    exit_z = {-1:-13.,1:11.}
    for i in range(n):
        angle = 2*math.pi*i/n
        ux,uz = math.cos(angle),math.sin(angle)
        side = -1 if ux<0 else 1
        edge = 1/max(abs(ux),abs(uz))
        outer_x,outer_z = ux*edge*34.35,uz*edge*29.34
        inner_r = 1/(abs(ux)**3.05+abs(uz)**3.05)**(1/3.05)
        ox,oz = ux*inner_r*26.02,uz*inner_r*21.91
        indent = 1.04*math.sin(angle*5+.8)+.72*math.cos(angle*9-1.2)
        ox,oz = ox+ux*indent,oz+uz*indent
        bay = max(0,min(1,(8.9-abs(oz-exit_z[side]))/4.15)) if abs(ux)>.65 else 0.0
        ox = ox+(side*26.62-ox)*bay
        if bay > .49:
            oz += (exit_z[side]-oz)*.19
        peak = (.26+.26*math.sin(angle*7+.91)+.16*math.cos(angle*13))*(1-bay)
        bottom_round = .93+.07*bay
        profile.append((ox*bottom_round,-8.19,oz*bottom_round))
        near.append((ox,-2.05,oz))
        middle.append((ox*.64+outer_x*.36,-.64+peak,oz*.64+outer_z*.36))
        crest.append((ox*.27+outer_x*.73,.38+peak,oz*.27+outer_z*.73))
        ground.append((outer_x,-.027,outer_z))
        under.append((outer_x,-8.19,outer_z))

    texture = wetland_texture()
    soil = model.part("Banks","Mud",texture=texture,union=False)
    shore = closed_loft((profile,near,middle,crest,ground,under))
    grade = BVHTree.FromBMesh(shore)
    soil.add(ground_uv(shore))
    soil.add(ground_uv(box((0,-8.18,0),(68.55,.36,58.55))))
    model.collide("Banks",(0,-8.17,0),(67.9,.34,57.9))
    for start,end in ((near,middle),(middle,crest),(crest,ground)):
        support_strip(model,"Banks",start[::2],end[::2])
    wall_strip(model,"Banks",profile[::2],near[::2])

    stone = model.part("Slate", "Stone", material="Slate", texture=texture,union=False)
    green = model.part("Reeds","Green",color=(79,110,51),union=False,collide="None",shadow=False)
    details = model.part("Shingle","Rock",color=(123,109,88),union=False,collide="None",shadow=False)
    rng = random.Random(71319)
    rocks = [(-18.3,-17.38,5.5,2.59,3.60,.2),(-12.3,-18.17,5.6,1.72,2.48,1.0),
             (-1.0,-17.87,6.75,2.57,3.18,2.1),(17.44,-16.31,7.8,3.45,4.64,-.40),
             (21.1,-8.99,4.62,2.15,3.22,1.30),(20.1,14.20,6.26,2.55,4.23,.17),
             (14.42,16.26,4.35,1.96,4.30,1.18),(3.30,16.86,6.06,2.71,3.12,-.18),
             (-7.68,17.79,4.45,1.82,2.62,.35),(-17.19,16.85,6.39,3.21,4.7,-.29),
             (-21.48,7.5,5.3,1.82,3.0,.64),(-21.22,-3.08,4.91,1.93,2.89,-.91)]
    for index,(x,z,w,h,d,angle) in enumerate(rocks):
        x,z = x*1.415,z*1.446
        w,h,d = w*1.16,h*1.13,d*1.14
        base = grade.ray_cast(Vector((x,5,z)),Vector((0,-1,0)),14)[0]
        y = base.y-h*.40 if base is not None else -.65
        if index==2:
            y += .24
        stone.add(slab((x,y,z),(w,h,d),angle))
        model.collide("Slate",(x,y+h*.39,z),(w*.69,h*.78,d*.65),rot=(0,math.degrees(angle),0))
        if index%3==1:
            x2,z2=x+math.sin(angle)*w*.61,z+math.cos(angle)*d*.63
            edge = grade.ray_cast(Vector((x2,5,z2)),Vector((0,-1,0)),14)[0]
            if edge is not None and edge.y>-.99:
                stone.add(slab((x2,edge.y-.21,z2),(w*.48,h*.59,d*.56),angle+2.7))
    for px,pz in ((-15.1,-18.5),(-6.5,-18.47),(7.14,-17.18),(11.9,-19.1),(22.3,-13.1),
                  (19.9,-5.5),(18.1,-1.5),(22.9,11.2),(17.8,16.6),(7.95,17.1),(-2.2,18.6),
                  (-12.4,16.1),(-21.5,12.0),(-22.5,3.5),(-19.52,-6.1),(-22.1,-14.9)):
        x,z=px*1.411,pz*1.444
        landed = grade.ray_cast(Vector((x,5,z)),Vector((0,-1,0)),14)[0]
        if landed is not None and landed.y>-1.12:
            moss_reeds(green,x,landed.y-.15,z,rng.uniform(1.60,2.79),rng)
    deadwood_runs = (((-20.42,-1.44,-18.85),(-12.22,-1.39,-20.45)),
                     ((12.79,-1.51,18.41),(20.92,-1.34,20.57)))
    for i in range(24):
        a=(i+.42)*math.tau/24
        x,z=30.16*math.cos(a),24.31*math.sin(a)
        if abs(abs(x)-29)<4.4 and abs(z-exit_z[-1 if x<0 else 1])<4.8:
            continue
        sample = Vector((x,z))
        by_wood = False
        for a,b in deadwood_runs:
            start,end = Vector((a[0],a[2])),Vector((b[0],b[2]))
            run = end-start
            t = min(1,max(0,(sample-start).dot(run)/run.length_squared))
            by_wood = by_wood or (sample-start-t*run).length<1.14
        if by_wood:
            continue
        on_shore = grade.ray_cast(Vector((x,4,z)),Vector((0,-1,0)),10)[0]
        if on_shore is not None and on_shore.y>-1.94:
            details.add(rock((x,on_shore.y+.067,z),(.72,.43,.64),seed=886+i,flat=.24,rough=.22,subdiv=1))

    docks = model.part("ServiceDeck","Wood",material="WoodPlanks",color=(126,94,61),union=False)
    foot = model.part("SupportTimber","WoodDark",material="WoodPlanks",color=(114,89,65),union=False)
    irons = model.part("Ladders","Steel",color=(154,150,137),collide="None")
    for i,side in enumerate((-1,1),1):
        timber_exit(model,docks,foot,irons,side,exit_z[side],i)

    log = model.part("Deadwood","Bark",color=(105,78,46),union=False)
    for a,b in deadwood_runs:
        log.add(rod(a,b,.46,seg=11))
        model.collide_beam("Deadwood",a,b,.82,.82)
    liquid(model,56.0,47.0,-2.,(141,144,93))
    model.meta.update(Hole=(68.,58.),Depth=8.0)
