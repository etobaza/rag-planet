import math
import os
import random
import struct
import zlib
from pathlib import Path

import bmesh
import bpy
import numpy as np
from aquatic_art import bank_loop
from propkit import beam, box, rock
from stunt_albedo import chunk


def surface_sheet(size, y, sag, tile):
    divisions = 20
    bm = bmesh.new()
    top = []
    for i in range(divisions + 1):
        x = 2*i/divisions - 1
        top.append([])
        for j in range(divisions + 1):
            z = 2*j/divisions - 1
            shape = max(0, 1 - (max(abs(x), abs(z)))**2)
            top[-1].append(bm.verts.new((size*x/2, y-sag*shape, size*z/2)))
    for i in range(divisions):
        for j in range(divisions):
            bm.faces.new((top[i][j],top[i+1][j],top[i+1][j+1],top[i][j+1]))
    border = top[0] + [top[i][-1] for i in range(1,divisions+1)] + list(reversed(top[-1][:-1]))
    border += [top[i][0] for i in range(divisions-1,0,-1)]
    lower = [bm.verts.new((v.co.x,y-.29,v.co.z)) for v in border]
    for i in range(len(border)):
        j = (i+1)%len(border)
        bm.faces.new((border[i],border[j],lower[j],lower[i]))
    bm.faces.new(lower)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    uv = bm.loops.layers.uv.new("Albedo")
    for face in bm.faces:
        for loop in face.loops:
            x, _, z = loop.vert.co
            loop[uv].uv = ((tile + .009 + .982*(x/size + .5))/2, .009 + .982*(z/size + .5))
    return bm


def surface_albedo():
    name = "ViscousHazardAlbedo"
    cached = bpy.data.images.get(name)
    if cached:
        return cached

    size = 512
    axis = np.linspace(-1, 1, size)
    x, z = np.meshgrid(axis, axis)
    rng = np.random.default_rng(2324)
    grain = rng.normal(0, 1, (size,size))
    radius = np.sqrt((.91*x)**2+(1.06*z)**2)
    theta = np.arctan2(z,x) + .25*np.sin(x*3-z*2)
    edge = np.maximum(abs(x),abs(z))
    waves = .5 + .5*np.sin(31*radius + 3*theta + 2*np.sin(5*radius+theta))
    crossed = .5 + .5*np.cos(19*np.hypot(x+.4,z-.21)-5*z + 1.25*np.sin(theta*2))
    honey_lift = 31*radius**.58 + 13*waves + 10*crossed - 17*edge**11 + 1.3*grain
    honey_glints = 19*(.5+.5*np.cos(30*radius + 4*theta))**9*crossed
    honey = np.stack((151+1.52*honey_lift+honey_glints,
                      72+1.34*honey_lift+honey_glints*.76,
                      12+.54*honey_lift+honey_glints*.44),axis=-1)

    sand_ripples = 5*waves + 5*np.sin(17*x+11*z + 2*np.sin(9*z)) + 3*crossed
    shore = 41*(1-np.exp(-3.4*edge**4))
    mineral = 3*np.cos(x*31+z*37)+2.5*np.sin(x*72-z*44)+4.1*grain
    sand_lift = shore+sand_ripples+mineral
    sand = np.stack((109+1.38*sand_lift, 82+1.24*sand_lift, 57+.93*sand_lift),axis=-1)

    rgba = np.concatenate((honey,sand),axis=1).clip(0,255).astype(np.uint8)
    scanlines = b"".join(b"\0"+row.tobytes() for row in rgba)
    header = struct.pack(">2I5B",size*2,size,8,2,0,0,0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR",header) + chunk(b"IDAT",zlib.compress(scanlines)) + chunk(b"IEND",b"")
    path = Path(__file__).resolve().parents[3]/"assets"/"images"/"Playground"/f"{name}.png"
    if not path.exists() or path.read_bytes()!=png:
        temp = path.with_name(f".{name}.{os.getpid()}.tmp")
        temp.write_bytes(png)
        temp.replace(path)
    image = bpy.data.images.load(str(path))
    image.name = name
    image.pack()
    return image


def edges(model, name, half, rim, underside=.13):
    model.collide(name,(0,underside*.5,0),(2*half,underside,2*half))
    for s in (-1,1):
        model.collide(name,(s*(22+half)*.5,rim*.5,0),(half-22,rim,2*half))
        model.collide(name,(0,rim*.5,s*(22+half)*.5),(44,rim,half-22))


def honey_bed(model):
    top, half = 1.23, 23.95
    timber = (161,110,40)
    zinc = (77,83,92)
    wood_grain = ((130,82,37),(161,110,40),(190,140,53),(153,118,84))

    def oak(point,face,normal):
        if normal.y > .68:
            return wood_grain[2]
        level = (math.sin(point.y*43 + math.sin((point.x+point.z)*.39)*3) + 1)*.49
        return wood_grain[min(3,int(level*4))] if face.y>.42 else wood_grain[0]

    frame = model.part("Frame","Wood",material="WoodPlanks",color=timber,paint=oak,union=False)
    for sign in (-1,1):
        for axis in (0,2):
            for y,h,w,offset in ((.30,.59,1.85,22.96),(.771,.34,1.91,22.98),(1.10,.28,1.80,22.965)):
                center = (0,y,sign*offset) if axis==2 else (sign*offset,y,0)
                size = (47.64,h,w) if axis==2 else (w,h,44.10)
                frame.add(box(center,size,bevel=.082))
    frame.add(box((0,.108,0),(43.92,.196,43.92),bevel=.049))
    edges(model,"Frame",half,top,.20)

    plates = model.part("Bands","SteelDark",color=zinc,union=False)
    mounts = model.part("Feet","WoodDark",color=(114,89,65),union=False)
    for x in (-1,1):
        for z in (-1,1):
            corner=(x*23.13,.70,z*23.13)
            mounts.add(box(corner,(2.22,1.78,2.22),bevel=.147))
            model.collide("Feet",corner,(2.14,1.72,2.14))
        for p in (-14.2,-4.8,4.8,14.2):
            for axis in (0,2):
                center = (p,.68,x*23.96) if axis==2 else (x*23.96,.68,p)
                size = (.72,1.36,.33) if axis==2 else (.33,1.36,.72)
                plates.add(box(center,size,bevel=.075,split=False))
    honey = model.part("Honey","Yellow", material="SmoothPlastic",color=(214,140,22),
                       collide="None",transparency=.13,shadow=False,
                       texture=surface_albedo())
    honey.add(surface_sheet(43.84,.75,.018,0))
    model.marker("Surface",(0,.75,0),look=(0,1,0),up=(0,0,-1))


def quicksand_bed(model):
    outer = 23.96
    soil = (153,118,84)
    rim_color = (130,82,37)
    frame = model.part("Rim","Sand",material="Sandstone",color=soil,union=False,
                       paint=lambda point,_face,normal:
                           (184,160,132) if normal.y>.58 else (soil if point.y>.41 else (114,89,65)))
    frame.add(bank_loop([(21.98,21.98,.15,.27),(21.98,21.98,.80,.27),
                         (22.68,22.68,1.07,.55),(23.20,23.20,.88,.74),
                         (outer,outer,.04,.68),(outer,outer,.01,.66),(21.98,21.98,.01,.27)]))
    edges(model,"Rim",outer,1.032,.135)

    scarps = model.part("Scarps","Sand",material="Sandstone",color=rim_color,union=False)
    timber = model.part("Retainers","WoodDark",color=soil,union=False)
    marks = model.part("SurveyStakes","WoodDark",color=(114,89,65),union=False)
    rng=random.Random(2324)
    for s in (-1,1):
        for corner in (-1,1):
            center=(s*22.92,.99,corner*22.92)
            marks.add(box(center,(1.12,1.31,1.12),bevel=.15))
            model.collide("SurveyStakes",center,(1.02,1.24,1.02))
        for i in range(7):
            a=-20.5+i*6.8
            d=rng.uniform(.40,.62)
            slab = rng.uniform(.40,.68)
            scarps.add(rock((s*23.81,slab*.56,a),(.59,slab,4.60),seed=690+i+7*s,flat=.32,subdiv=1))
            scarps.add(rock((a,.48,s*23.93),(4.65,.63,d),seed=890+i+9*s,flat=.32,subdiv=1))
        for a in (-1,1):
            p = 14.00*a
            timber.add(beam((p-6.8,.99,s*23.04),(p+6.8,.99,s*23.04),.45,.45,bevel=.05))
            timber.add(beam((s*23.04,.99,p-6.8),(s*23.04,.99,p+6.8),.45,.45,bevel=.05))

    sand = model.part("Sand","Sand",material="Sand",color=(153,118,84),collide="None",shadow=False,
                      texture=surface_albedo())
    sand.add(surface_sheet(43.92,.70,.090,1))
    model.marker("Surface",(0,.70,0),look=(0,1,0),up=(0,0,-1))

