import math
import random

from aquatic_art import guard, painted_box, swim_ladder
from propkit import beam, box, cyl, prism, rock, rod, torus


def ground_shell(model, name, width, depth, height, edge, paint):
    lining = model.part(name, "ConcreteDark", material="Concrete", paint=paint)
    full = (width+2*edge, depth+2*edge)
    lining.add(box((0,-height*.5-.225,0),(full[0],height+.45,full[1])))
    lining.cut(box((0,-height*.5+1,0),(width,height+2,depth),bevel=.13))
    model.collide(name,(0,-height-.225,0),(full[0],.45,full[1]))
    for side in (-1,1):
        model.collide(name,(side*(width+edge)/2,-height/2,0),(edge,height,full[1]))
        model.collide(name,(0,-height/2,side*(depth+edge)/2),(width,height,edge))
    model.meta.update(Hole=full,Depth=height)
    return lining


def spider_pit(model):
    w,d,depth=82.,40.,16.
    mud=(87,73,62)
    rockface=(96,100,99)
    coping=(178,170,151)

    def shell_color(_point,face,normal):
        if normal.y>.64:
            return mud if face.y < -15.5 else coping
        return rockface if normal.y>-.2 else (68,68,65)

    ground_shell(model,"Shell",w,d,depth,3,shell_color)
    pylons = model.part("WebPosts", "SteelDark", color=(64,77,78))
    caps = model.part("Hooks", "Steel", color=(137,144,133), union=False, collide="None")
    terrain = model.part("RockShelves", "Rock", color=(104,99,92), union=False)

    for i,(s,t) in enumerate(((-1,-1),(1,-1),(1,1),(-1,1)),1):
        x,z=s*39.64,t*21.58
        painted_box(model,pylons,(x,.225,z),(2.22,.45,1.99),.085)
        painted_box(model,pylons,(x,3.58,z),(1.64,6.8,1.55),.095)
        pylons.add(box((x,6.95,z),(1.91,.47,1.84),bevel=.088,split=False))
        pylons.add(box((x-s*.46,5.83,z-t*.29),(1.65,1.20,1.11),bevel=.08,split=False))
        hook=(x-s*1.02,5.86,z-t*.37)
        caps.add(torus(hook,.34,.106,axis="Z",seg=13,sides=6))
        model.marker(f"Post{i}",hook)
        a=(x-s*.47,.30,z+t*.64)
        b=(x-s*.43,3.50,z+t*.14)
        pylons.add(beam(a,b,.47,.58,bevel=.07))
        model.collide_beam("WebPosts",a,b,.46,.55)

    rng=random.Random(7009)
    for s in (-1,1):
        for i,x in enumerate((-34,-24,-14,13,24,34)):
            zz=s*rng.uniform(16.9,17.65)
            width=rng.uniform(2.6,4.0)
            h=rng.uniform(.85,2.7)
            dd=rng.uniform(2.26,3.20)
            terrain.add(rock((x,-15.96+h*.34,zz),(width,h,dd),seed=193+i+7*s,flat=.25,subdiv=1))
            model.collide("RockShelves",(x,-15.92+h*.36,zz),(width*.77,h*.72,dd*.72))

    rails=model.part("Guards","Steel",color=(113,118,113),union=False)
    for s in (-1,1):
        guard(model,rails,[(s*42.72,.035,-19.05),(s*42.72,.035,19.05)],height=2.91,spacing=4.7)
        guard(model,rails,[(s*42.67,.035,-21.90),(s*10.8,.035,-21.90)],height=2.91,spacing=4.9)
        guard(model,rails,[(s*42.67,.035,21.90),(s*10.8,.035,21.90)],height=2.91,spacing=4.9)

    ladders=model.part("Ladders","Chrome",color=(128,146,151),collide="None")
    platforms = model.part("ExitLandings","Plate",material="DiamondPlate",color=(102,108,104),union=False)
    for i,s in enumerate((-1,1),1):
        painted_box(model,platforms,(0,-.06,s*22.42),(7.81,.48,4.71),.075)
        swim_ladder(model,ladders,(0,s*20),(0,-s),-15.95,.18,2.64,i,16.8,divided_rails=True,rail_width=4.45)
    model.marker("Web",(0,-4.0,0),look=(0,1,0),up=(0,0,-1))


def snake_trench(model):
    depth=8.
    clay=(107,83,63)
    dark=(77,65,52)
    timber=(129,97,66)

    def soil(point,_face,normal):
        if normal.y>.67 and point.y>-.15:
            return (153,118,84)
        if normal.y>.67:
            return dark
        return clay if math.sin(point.y*1.08+math.sin(point.x*.18)*.78)>.15 else dark

    ground_shell(model,"Earth",56.,10.,8.,2.,soil)
    shoring=model.part("Shoring","WoodDark",material="WoodPlanks",color=timber,union=False)
    steel=model.part("Tiebacks","SteelDark",color=(77,83,92),union=False)
    for s in (-1,1):
        for n in range(7):
            y=-7.24+n*1.015
            painted_box(model,shoring,(0,y,s*4.88),(55.18,.94,.49),.076,split=True)
        for x in (-24,-17,-10,-3,4,11,18,25):
            support=(x,-4.05,s*4.50)
            painted_box(model,steel,support,(.56,7.56,.53),.065)
            for yy in (-6.85,-4.04,-1.05):
                steel.add(box((x,yy,s*4.20),(.84,.58,.29),bevel=.055,split=False))

    ramp=model.part("Ramp","Dirt",material="Ground",color=(139,107,71))
    width=7.55
    low,high=(10.94,-7.96),(28.034,-.107)
    ramp.add(prism([(10.94,-8.18),(28.034,-8.18),high,low],-width/2,width/2,axis="Z"))
    slope=math.atan2(high[1]-low[1],high[0]-low[0])
    half=.38
    a=(low[0]+math.sin(slope)*half,low[1]-math.cos(slope)*half,0)
    b=(high[0]+math.sin(slope)*half,high[1]-math.cos(slope)*half,0)
    model.collide_beam("Ramp",a,b,width,.76)
    landing=model.part("Landing","WoodDark",material="WoodPlanks",color=(161,110,60),union=False)
    for dz in (-2.86,-2.05,-1.23,-.41,.41,1.23,2.05,2.86):
        landing.add(box((29.43,.04,dz),(1.06,.29,.785),bevel=.04,split=False))
    model.collide("Landing",(29.43,.04,0),(1.06,.29,6.52))

    rim=model.part("Retainment", "Rock", material="Slate",color=(111,105,91),union=False)
    for s in (-1,1):
        for i,x in enumerate((-26,-21,-15,-10,-4,2,8,14,19,25,28)):
            if i%3==0:
                rim.add(rock((x,.215,s*6.25),(2.27,.72,.98),seed=178+i+5*s,flat=.15,subdiv=1))
                model.collide("Retainment",(x,.24,s*6.25),(1.83,.49,.67))

    access=model.part("Ladders","Chrome",color=(129,148,151),collide="None")
    painted_box(model,landing,(-29.82,.02,0),(3.62,.31,6.73),.075)
    swim_ladder(model,access,(-28.0,0),(1,0),-7.96,.175,2.12,1,8.75,divided_rails=True,rail_width=4.45)
    den=model.part("DenShelter","WoodDark",color=(114,89,65),union=False)
    for x in (-24.4,-19.6):
        painted_box(model,den,(x,-7.05,-2.96),(.51,1.92,.54),.064)
    painted_box(model,den,(-22,-6.12,-3.36),(5.38,.34,2.25),.069)
    model.marker("Den",(-22.0,-8.0,-2.8))
    model.marker("Exit",(29.80,.185,0),look=(1,0,0))
