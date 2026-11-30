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

pieces = []
for side in (-1, 1):
    pieces.append((lambda t,s=side:(s*(.33+.50*t+.16*math.sin(math.pi*t)),.055+.025*math.sin(math.pi*t),.35-2.5*t), lambda t:.235*envelope(t), lambda t:0.08))
    pieces.append((lambda t,s=side:(s*(.54+.58*t),.19+.09*math.sin(math.pi*t),.20-2.12*t),lambda t:.095*envelope(t),lambda t:0.46))
strips("RunSlipstream", pieces)

pieces = []
for side in (-1, 1):
    pieces.append((lambda t,s=side:(s*(.40+.66*math.sin(t*math.pi*.66)+.25*t),.09+.22*math.sin(t*math.pi*1.3),.25-3.2*t),lambda t:.24*envelope(t),lambda t:0.40))
    pieces.append((lambda t,s=side:(s*(.51+.52*t),-.19+.21*math.sin(math.pi*t),.14-2.7*t),lambda t:.085*envelope(t),lambda t:1.18))
    pieces.append((lambda t,s=side:(s*(.68+.92*t),.16+.13*math.sin(t*math.pi),-.25-2.9*t),lambda t:.046*envelope(t),lambda t:0.55))
strips("GlideStreamers", pieces)

pieces = []
for side in (-1, 1):
    pieces.append((lambda t,s=side:(s*(.53+.95*math.sin(t*math.pi*.54)+.36*t),.17+.55*math.sin(t*math.pi*.85),.25-4.65*t),lambda t:.31*envelope(t),lambda t:0.64))
    pieces.append((lambda t,s=side:(s*(.70+1.02*t),-.21-.25*math.sin(t*math.pi),.2-4.25*t),lambda t:.16*envelope(t),lambda t:0.71))
    pieces.append((lambda t,s=side:(s*(.91+1.08*t),.45+.29*math.sin(t*math.pi),-.2-4.6*t),lambda t:.067*envelope(t),lambda t:0.8))
    pieces.append((lambda t,s=side:(s*(.41+.20*t),-.34+.10*math.sin(t*math.pi),-.35-4.8*t),lambda t:.08*envelope(t),lambda t:0.29))
strips("CometMantle", pieces, 56)

def ring(name, sections, radius, width, vertical=False, segments=64):
    vertices, faces, uvs = [], [], []
    for start, end in sections:
        offset = len(vertices)
        for i in range(segments+1):
            t=i/segments
            a=start+(end-start)*t
            for j in range(5):
                u=j/4
                r=radius+width*(2*u-1)
                p=(math.cos(a)*r, math.sin(a)*r,0) if vertical else (math.cos(a)*r,.012,math.sin(a)*r)
                vertices.append(p)
                uvs.append((u,t))
        for i in range(segments):
            for j in range(4):
                v=offset+5*i+j
                faces.append((v,v+1,v+6,v+5))
    return mesh_object(name, vertices, faces, uvs)

ring("FootCrescent",[(math.pi*1.02,math.pi*1.98)],.62,.16)
ring("ShockRing",[(0,2*math.pi)],1.0,.18,True)
ring("ShockArcHalo",[(.14,math.pi*.82),(math.pi*1.12,math.pi*1.90)],1.28,.12,True,40)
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
