import math
import os
import random
import struct
import zlib
from pathlib import Path

import bpy
import numpy as np
from propkit import box, rock
from stunt_albedo import chunk
from wetland_art import SOURCE, closed_loft, moss_reeds, support_strip


def terrain_albedo():
    name = "QuicksandDetailAlbedo"
    cached = bpy.data.images.get(name)
    if cached:
        return cached
    size = 704
    x,z = np.meshgrid(np.linspace(-1,1,size),np.linspace(-1,1,size))
    a = np.arctan2(z,x)
    shape = np.hypot(x*1.02,z)*(.98+.061*np.sin(4*a+1.1)+.047*np.sin(7*a))
    rng = np.random.default_rng(3984)
    grit = rng.normal(0,1,size=(size,size))
    wet_edge = np.clip((shape-.51)*3.35,0,1)
    dry = wet_edge**1.82
    grain = 4.0*grit + 2.2*np.cos(x*65-z*44 + np.sin(z*10)) + 2.4*np.sin(x*147+z*114)
    erosion = (4.6*np.sin(x*19+z*12 + 3.6*np.sin(z*7)) +
               4.2*np.sin(z*21-x*17 + 2.8*np.cos(x*11)))
    disturbed = np.zeros(x.shape)
    for cx,cz,rx,rz,turn in ((-.25,-.18,.22,.152,.33),(.24,.028,.225,.142,-.68),
                             (-.045,.31,.133,.103,.20),(.40,.37,.12,.095,.93)):
        dx,dz=x-cx,z-cz
        u=(dx*np.cos(turn)-dz*np.sin(turn))/rx
        v=(dx*np.sin(turn)+dz*np.cos(turn))/rz
        around=np.arctan2(v,u)
        d=np.hypot(u,v)*(1+.075*np.sin(3*around+turn)+.045*np.cos(7*around))
        broken=np.clip(.81+.37*np.cos(around*5-.79)+.21*np.sin(around*2+turn),.08,1)
        wet_core=np.exp(-(d/.64)**4)
        rims=15*np.exp(-((d-.57)/.09)**2)+12*np.exp(-((d-.96)/.074)**2)+7*np.exp(-((d-1.24)/.12)**2)
        disturbed += broken*rims-20*wet_core
    clumps = (.35+.65*wet_edge) * 5.0*np.cos(x*31-z*47+2*np.sin(z*17))*((.6+.4*np.sin(x*36+z*24))**2)
    lift = grain+erosion+disturbed+clumps
    rgb = np.stack((72+119*dry+lift,50+103*dry+.82*lift,33+73*dry+.59*lift),axis=-1)
    pixels = rgb.clip(0,255).astype(np.uint8)
    scan = b"".join(b"\0"+row.tobytes() for row in pixels)
    header = struct.pack(">2I5B",size,size,8,2,0,0,0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR",header) + chunk(b"IDAT",zlib.compress(scan)) + chunk(b"IEND",b"")
    path = Path(__file__).resolve().parents[3]/"assets"/"images"/"Playground"/f"{name}.png"
    if not path.exists() or path.read_bytes()!=png:
        temporary = path.with_name(f".{name}.{os.getpid()}.tmp")
        temporary.write_bytes(png)
        temporary.replace(path)
    im = bpy.data.images.load(str(path))
    im.name = name
    im.pack()
    return im


def sunny_uv(mesh):
    uv = mesh.loops.layers.uv.new("Albedo")
    for face in mesh.faces:
        for loop in face.loops:
            x,_,z = loop.vert.co
            loop[uv].uv = (.5+x/49,.5-z/49)
    return mesh


def quicksand_shore(model):
    wet, inner, outer, crest, dry_step, below = [],[],[],[],[],[]
    waterline = .70
    for i,row in enumerate(SOURCE["sandProfile"]):
        angle = i*math.tau/len(SOURCE["sandProfile"])
        raw_width,deep,wake,hump,foreshore = row
        t = raw_width*24
        wx = t*math.cos(angle)
        wz = t*math.sin(angle)
        near = .778 + .20*(deep-.055) + .043*math.sin(angle*4+1.3)
        wet.append((wx*near,waterline,wz*near))
        inner.append((wx*.42,.453+deep*.75,wz*.42))
        dry_step.append((wx*(near+.071),.75+.59*wake, wz*(near+.071)))
        crest.append((wx*.93,.54+7.25*hump,wz*.93))
        outer.append((wx,-.052+foreshore*.65,wz))
        below.append((wx,-.24,wz))

    texture = terrain_albedo()
    ground = model.part("Rim", "Sand", material="Ground", texture=texture, union=False)
    ground.add(sunny_uv(closed_loft((wet,dry_step,crest,outer,below))))
    for start,end in ((wet,dry_step),(dry_step,crest),(crest,outer)):
        support_strip(model,"Rim",start[::2],end[::2],step=.22)
    inside = model.part("Sand","Sand",material="Sand",texture=texture,collide="None",shadow=False)
    middle = [(p[0]*.13,.402,p[2]*.13) for p in wet]
    bottom = [(p[0]*.71,-.234,p[2]*.71) for p in wet]
    inside.add(sunny_uv(closed_loft((bottom,wet,inner,middle),caps=True)))
    model.collide("Rim",(0,.049,0),(25.6,.13,25.6))

    stone = model.part("DryPatches","Stone",material="Sandstone",color=(173,154,113),union=False,collide="None")
    grass = model.part("CrouchedGrass","Green",color=(122,122,72),union=False,collide="None",shadow=False)
    rng = random.Random(3902)
    for i in range(0,len(crest),3):
        x,y,z = crest[i]
        grows = i%4==0 or i%7==0
        if i%9 and not grows:
            sy = .36 + rng.uniform(0,.48)
            stone.add(rock((x*.991,y-sy*.15,z*.987),(1.55+rng.random(),sy,1.28+rng.random()*.56),
                           rough=.17,flat=.12,seed=977+i,subdiv=1))
        if grows:
            moss_reeds(grass,x*1.037,y-.43,z*1.037,.61+rng.uniform(.07,.43),rng)
    for i, point in enumerate(wet,1):
        model.marker(f"SandEdge{i}",point)
    model.marker("Surface",(0,waterline,0),look=(0,1,0),up=(0,0,-1))
