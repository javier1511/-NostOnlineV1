"""Original stylized mobility meshes for NostOnline, authored in Blender.
Generate: blender --background --python build-tools/create_mobility_fx.py
Mesh UVs encode cross-section and progression; Godot shades these as moving light.
All inputs below are in Godot's +Y-up/+Z-forward coordinate convention.
"""
from pathlib import Path
import bpy
import math

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "design/animation-lab/mobility-effects"
OUT = ROOT / "assets/vfx/mobility"
SOURCE.mkdir(parents=True, exist_ok=True)
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
bpy.context.scene.unit_settings.system = 'METRIC'

def point(v):
    x, y, z = v
    return (x, -z, y)

def mesh_object(name, verts, faces, uv):
    data = bpy.data.meshes.new(name + "_Geometry")
    data.from_pydata([point(v) for v in verts], [], faces)
    data.update()
    layer = data.uv_layers.new(name="EffectUV")
    for poly in data.polygons:
        for li in poly.loop_indices:
            layer.data[li].uv = uv[data.loops[li].vertex_index]
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    mat = bpy.data.materials.new(name + "_Preview")
    mat.diffuse_color = (0.16, 0.64, 0.95, 1)
    obj.data.materials.append(mat)
    return obj

def strips(name, pieces, steps=48):
    verts, faces, uv = [], [], []
    for center, width, angle in pieces:
        offset = len(verts)
        for i in range(steps + 1):
            t = i/steps
            x, y, z = center(t)
            r = max(0.003, width(t))
            a = angle(t)
            for j in range(5):
                s = j/4
                w = (2*s - 1)*r
                verts.append((x+w*math.cos(a), y+w*math.sin(a), z))
                uv.append((s, t))
        for i in range(steps):
            for j in range(4):
                v = offset + i*5 + j
                faces.append((v, v+1, v+6, v+5))
    return mesh_object(name, verts, faces, uv)

def envelope(t):
    return math.sin(math.pi * (0.035 + .93*t))**0.7

# The three families of streamers deliberately avoid parallel rails. Their
# paths turn, split, narrow and drift differently on either flank. Each strip
# has its own width envelope; the runtime shader further erodes its edges.
def meander(t, phase, frequency=4.4):
    return math.sin(math.pi*t)**0.8 * (0.69*math.sin(t*frequency+phase)+0.31*math.sin(t*frequency*2.41+phase*1.37))

def ens(t, phase):
    return envelope(t)*(0.80+0.20*math.sin(6.7*t+phase)+0.08*math.cos(15.2*t+phase*0.7))

pieces = []
for side in (-1, 1):
    phase = 1.6 if side == 1 else 4.1
    pieces.append((lambda t,s=side,p=phase:(s*(.30+.57*t+.15*math.sin(math.pi*t))+.13*meander(t,p),.055+.070*math.sin(t*math.pi)+.029*meander(t,p+2),.28-(2.42 if s==1 else 2.18)*t), lambda t,p=phase:.26*ens(t,p), lambda t,p=phase:.23+.48*meander(t,p)))
    pieces.append((lambda t,s=side,p=phase:(s*(.49+.67*t)+.20*meander(t,p+2),.13+.12*math.sin(t*math.pi*1.15)+.09*meander(t,p),.12-2.03*t),lambda t,p=phase:.13*ens(t,p+1.8),lambda t,p=phase:.61+.58*meander(t,p+2)))
    pieces.append((lambda t,s=side,p=phase:(s*(.56+.41*t)+.12*meander(t,p+3),.035+.12*t,.02-1.54*t),lambda t,p=phase:.072*ens(t,p+2),lambda t,p=phase:.11+.45*meander(t,p)))
strips("RunSlipstream", pieces)

pieces = []
for side in (-1, 1):
    phase = 2.7 if side == 1 else 5.3
    pieces.append((lambda t,s=side,p=phase:(s*(.52+.65*math.sin(t*math.pi*.66)+.28*t)+.30*meander(t,p),-.02+.20*math.sin(t*math.pi*1.3)+.16*meander(t,p+1),.14-(3.44 if s==1 else 3.01)*t),lambda t,p=phase:.28*ens(t,p),lambda t,p=phase:.44+.63*meander(t,p)))
    pieces.append((lambda t,s=side,p=phase:(s*(.55+.56*t)+.23*meander(t,p+2),-.29+.24*math.sin(math.pi*t)+.09*meander(t,p),-.02-2.7*t),lambda t,p=phase:.13*ens(t,p+3),lambda t,p=phase:1.18+.55*meander(t,p)))
    pieces.append((lambda t,s=side,p=phase:(s*(.72+.86*t)+.17*meander(t,p+1),.10+.18*math.sin(t*math.pi)+.17*meander(t,p+2),-.32-3.04*t),lambda t,p=phase:.082*ens(t,p+1),lambda t,p=phase:.55+.74*meander(t,p)))
strips("GlideStreamers", pieces)

pieces = []
for side in (-1, 1):
    phase = 0.8 if side == 1 else 3.4
    pieces.append((lambda t,s=side,p=phase:(s*(.60+.83*math.sin(t*math.pi*.54)+.43*t)+.26*meander(t,p),.01+.42*math.sin(t*math.pi*.85)+.29*meander(t,p+1),.13-(4.54 if s==1 else 4.86)*t),lambda t,p=phase:.34*ens(t,p),lambda t,p=phase:.71+.75*meander(t,p)))
    pieces.append((lambda t,s=side,p=phase:(s*(.73+.98*t)+.31*meander(t,p+3),-.24-.15*math.sin(t*math.pi)+.17*meander(t,p),-.08-4.27*t),lambda t,p=phase:.19*ens(t,p+2),lambda t,p=phase:.71+.68*meander(t,p+1)))
    pieces.append((lambda t,s=side,p=phase:(s*(.99+1.06*t)+.19*meander(t,p+2),.33+.20*math.sin(t*math.pi)+.23*meander(t,p),-.31-4.03*t),lambda t,p=phase:.083*ens(t,p+1),lambda t,p=phase:.8+.89*meander(t,p+1)))
    pieces.append((lambda t,s=side,p=phase:(s*(.47+.23*t)+.17*meander(t,p+4),-.43+.16*math.sin(t*math.pi),-.38-4.54*t),lambda t,p=phase:.09*ens(t,p),lambda t,p=phase:.29+.62*meander(t,p+1)))
strips("CometMantle", pieces, 56)

def swept_lobes(name, sections, radius, width, vertical=False, segments=40):
    # Broken wake lobes instead of a perfect circle. Each arc has a displaced
    # center, changing radius/width, uneven bow, and wedge-shaped end fades.
    vertices, faces, uvs = [], [], []
    for k, (start, end) in enumerate(sections):
        offset = len(vertices)
        phase=1.71*k+0.9
        for i in range(segments+1):
            t=i/segments
            a=start+(end-start)*t+.09*math.sin(math.pi*t)*math.sin(5*t+phase)
            wobble=1+.10*math.sin(a*3+phase)+.09*math.cos(t*5.3+phase)
            envelope_width=width*(.04+.96*math.sin(math.pi*t)**0.77)*(1+.22*math.sin(t*9+phase))
            for j in range(5):
                u=j/4
                r=radius*wobble+envelope_width*(2*u-1)
                shift=.09*math.sin(phase)
                skew=.13*math.sin(t*math.pi)*math.sin(phase+t*3)
                p=(math.cos(a)*r+shift, math.sin(a)*r*.78+skew,-.15-t*.23+.09*math.sin(a*2+phase)) if vertical else (math.cos(a)*r+shift,.009+.039*math.sin(t*math.pi),math.sin(a)*r*.91+skew)
                vertices.append(p)
                uvs.append((u,t))
        for i in range(segments):
            for j in range(4):
                v=offset+5*i+j
                faces.append((v,v+1,v+6,v+5))
    return mesh_object(name, vertices, faces, uvs)

# Compatibility names retained for existing pools; there is no closed ring.
swept_lobes("FootCrescent",[(3.27,4.36),(4.70,5.32),(5.61,6.15)],.67,.225)
swept_lobes("ShockRing",[(.11,1.19),(1.70,2.53),(3.37,4.29),(4.80,5.92)],1.0,.26,True)
swept_lobes("ShockArcHalo",[(.35,1.38),(2.15,2.87),(3.50,4.61),(5.30,5.83)],1.18,.185,True,32)
# One soft tapered dart with two crossing fins, pointing toward +Z.
strips("AetherMote",[
    (lambda t:(0,0,.38-1.15*t),lambda t:.075*envelope(t),lambda t:0),
    (lambda t:(0,0,.38-1.15*t),lambda t:.075*envelope(t),lambda t:math.pi/2)
],12)

# A radial, irregular billow silhouette. The runtime shades its fractal
# density and billboards it in the camera's plane instead of simulating fluid.
dust_verts = [(0, 0, 0)]
dust_uvs = [(.5, .5)]
for j in range(32):
    a = math.tau*j/32
    r = .5*(.95+.05*math.sin(5*a)+.035*math.cos(7*a))
    x,y = r*math.cos(a),r*math.sin(a)
    dust_verts.append((x,y,0))
    dust_uvs.append((.5+x,.5+y))
mesh_object("DustBillow", dust_verts, [(0,j+1,1+(j+1)%32) for j in range(32)], dust_uvs)

bpy.ops.object.select_all(action='SELECT')
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / "astral_mobility.blend"))
bpy.ops.export_scene.gltf(filepath=str(OUT / "astral_mobility.glb"), export_format="GLB", export_materials="EXPORT", export_apply=True)
print("BLENDER MOBILITY FX COMPLETE:", [(obj.name,len(obj.data.polygons)) for obj in bpy.context.scene.objects if obj.type=='MESH'])
