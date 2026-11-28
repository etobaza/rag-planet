import json
import math
from pathlib import Path

import bmesh

from aquatic_art import painted_box
from propkit import beam, box, grid, prism
from wetland_texture import wetland_texture


def bear_den(model):
    body = model.part("Rock","Stone",material="Slate",texture=wetland_texture())
    data = json.loads(Path(__file__).with_name("bear_cave_geometry.json").read_text())
    shell = bmesh.new()
    verts = [shell.verts.new((x-.93,y,z)) for x,y,z in data["positions"]]
    for row in data["triangles"]:
        shell.faces.new([verts[i] for i in row])
    bmesh.ops.recalc_face_normals(shell,faces=list(shell.faces))
    uv = shell.loops.layers.uv.new("Albedo")
    for face in shell.faces:
        for loop in face.loops:
            x,y,z = loop.vert.co
            loop[uv].uv=(.75+.15*x/14.7+.061*z/7.5,.29+.40*y/13.5+.09*z/7.5)
    body.add(shell)
    body.cut(box((0,.026,-2.09),(11.67,1.32,13.58),bevel=.06))
    for x in (-9.46,9.16):
        model.collide("Rock",(x,3.04,-.49),(5.67,6.08,13.76))
    for x in (-7.67,7.67):
        model.collide("Rock",(x,7.67,-.10),(2.89,3.44,13.1))
    model.collide("Rock",(0,10.85,-.42),(13.2,3.2,14.08))
    model.collide("Rock",(0,4.25,5.80),(14.0,8.5,1.86))
    entry=model.part("Floor","Ground",material="Ground",color=(96,83,62))
    painted_box(model,entry,(0,-.005,-2.33),(13.82,.63,13.9),.067,split=True)
    model.marker("Entrance",(0,.31,-7.26))
    model.marker("Interior",(0,.31,2.62))


def bull_shelter(model):
    timber=(132,101,67)
    dark=(68,72,67)
    path=model.part("Foundation","Dirt",material="Ground",color=(146,124,88))
    painted_box(model,path,(0,-.011,.03),(20.40,.316,11.70),.096,split=True)
    oak=model.part("Frame","WoodDark",material="WoodPlanks",color=timber,union=False)
    plates=model.part("StandingFeet","Stone",material="Concrete",color=(118,114,103),union=False)
    for z,h in ((-4.85,11.28),(4.72,9.52)):
        for s in (-1,1):
            x=s*8.92
            painted_box(model,plates,(x,.206,z),(1.38,.42,1.44),.10)
            painted_box(model,oak,(x,(h+.19)/2,z),(.87,h-.19,.89),.079,split=True)
            short=(x,h-2.57,z)
            far=(x-s*2.70,h-.315,z)
            oak.add(beam(short,far,.61,.61,bevel=.05))
            model.collide_beam("Frame",short,far,.54,.55)
        painted_box(model,oak,(0,h-.37,z),(18.85,.64,.68),.080,split=True)
    for y in (.72,1.85,2.99,4.14,5.28,6.43,7.58,8.58):
        painted_box(model,oak,(0,y,4.70),(17.88,.82,.30),.062,split=True)
    for s in (-1,1):
        a,b=(s*8.52,11.12,-5.10),(s*8.52,9.37,4.71)
        oak.add(beam(a,b,.66,.52,bevel=.057))
        model.collide_beam("Frame",a,b,.63,.46)

    angle=10.19
    slope=math.radians(angle)
    for z in (-4.98,-.09,4.47):
        y=10.68-(z+.04)*math.tan(slope)-.242/math.cos(slope)
        oak.add(grid(box((0,y,z),(19.94,.29,.49),bevel=.044,rot=(angle,0,0),split=False)))
        model.collide("Frame",(0,y,z),(19.88,.29,.46),rot=(angle,0,0))

    roof=model.part("Roof","SteelDark",material="Metal",color=dark)
    panel=[]
    for i in range(31):
        x=-10.34+i*.671
        panel.extend(((x,.052),(x+.319,.052),(x+.405,.249),(x+.515,.249),(x+.597,.052)))
    panel.extend(((10.42,-.108),(-10.34,-.108)))
    roof.add(grid(prism(panel,-6.08,6.08,axis="Z",rot=(10.19,0,0),center=(0,10.68,-.04),split=False)))
    model.collide("Roof",(0,10.68,-.04),(20.73,.35,12.22),rot=(10.19,0,0))
    trough=model.part("Trough","WoodDark",material="WoodPlanks",color=(117,85,54))
    trough.add(box((10.56,.635,2.02),(2.1,1.12,4.85),bevel=.118))
    trough.cut(box((10.56,.94,2.02),(1.68,1.28,4.37),bevel=.066))
    painted_box(model,trough,(10.56,.14,2.02),(1.92,.27,4.31),.044)
    for t in (-1,1):
        model.collide("Trough",(10.56+t*.97,.67,2.02),(.24,.99,4.85))
        model.collide("Trough",(10.56,.67,2.02+t*2.30),(1.89,.99,.24))
    water=model.part("TroughWater","Water",material="Glass",color=(109,135,118),collide="None",transparency=.38,shadow=False)
    water.add(box((10.56,.672,2.02),(1.62,.24,4.29),split=False))
    model.marker("Entrance",(0,.147,-5.75))
    model.marker("Interior",(0,.147,1.02))


def gorilla_habitat(model):
    stone=(96,100,96)
    earth=model.part("Ground","Mud",material="Ground",color=(115,104,82))
    painted_box(model,earth,(0,.037,.05),(22.65,.18,13.0),.10,split=True)
    shelter=model.part("Stone","Rock",material="Slate",color=stone)
    silhouette=[(-10.64,.08),(-10.40,3.41),(-8.67,6.47),(-6.28,8.02),
                (-2.07,8.40),(1.33,8.55),(5.12,7.86),(8.63,6.22),(10.56,3.47),(10.81,.08)]
    shelter.add(prism(silhouette,-2.97,5.73,axis="Z"))
    mouth=[(-5.45,-.13),(-5.04,5.18),(-3.67,6.47),(-1.47,7.00),
           (2.01,6.96),(4.2,6.04),(5.08,5.1),(5.45,-.13)]
    shelter.cut(prism(mouth,-4.29,4.15,axis="Z",split=False))
    for s in (-1,1):
        model.collide("Stone",(s*7.65,2.83,1.05),(4.58,5.64,8.31))
        model.collide("Stone",(s*6.61,6.27,1.16),(2.55,2.05,8.51))
    model.collide("Stone",(0,7.71,1.16),(10.86,1.47,8.51))
    model.collide("Stone",(0,3.38,4.94),(11.0,6.77,1.53))

    timber=model.part("Timber","WoodDark",material="WoodPlanks",color=(119,90,60),union=False)
    for x in (-8.37,8.37):
        for z,h in ((-5.68,8.97),(4.26,9.09)):
            painted_box(model,timber,(x,h/2,z),(.74,h,.72),.063,split=True)
        for s in (-1,1):
            a,b=(x,7.05,-5.67),(x-s*1.31,8.71,-5.67)
            if x*s>0:
                timber.add(beam(a,b,.46,.41,bevel=.057))
                model.collide_beam("Timber",a,b,.43,.37)
    for z in (-5.67,4.23):
        painted_box(model,timber,(0,8.82,z),(18.48,.61,.51),.076,split=True)
    roof=model.part("Slats","Wood",material="WoodPlanks",color=(135,103,68),union=False)
    for i in range(15):
        painted_box(model,roof,(-8.45+i*1.205,9.258,-.59),(.89,.34,11.64),.054,split=True)

    perch=model.part("Perch","WoodDark",material="WoodPlanks",color=(147,110,65),union=False)
    painted_box(model,perch,(11.22,3.90,-2.1),(4.21,.43,4.22),.082)
    for x in (9.72,12.77):
        painted_box(model,perch,(x,1.86,-3.88),(.61,3.73,.62),.07)
    brace=((12.73,.91,-3.87),(10.98,3.64,-.94))
    perch.add(beam(*brace,.42,.42,bevel=.054))
    model.collide_beam("Perch",*brace,.40,.37)
    model.marker("Entrance",(0,.128,-4.91))
    model.marker("Interior",(0,.128,.86))
