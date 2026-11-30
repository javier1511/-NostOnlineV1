"""Native Blender A/B of the original and refined visual-only echo assets."""
from pathlib import Path
import bpy
from mathutils import Vector

ROOT=Path(__file__).resolve().parents[1]
SOURCE=ROOT/"assets/art/astral-sanctuary-v2/source"
OUT=ROOT/"design/animation-lab/isometric-pilot/echo-refinement-v3"
OUT.mkdir(parents=True,exist_ok=True)

def light(name,pos,energy,size,color):
    data=bpy.data.lights.new(name,"AREA");data.energy=energy;data.size=size;data.color=color
    obj=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(obj)
    obj.location=pos;obj.rotation_euler=(Vector((0,0,.95))-obj.location).to_track_quat('-Z','Y').to_euler()

for name,source in [("a","eco_astral.blend"),("b","eco_astral_refined_v3.blend")]:
    bpy.ops.wm.open_mainfile(filepath=str(SOURCE/source))
    sc=bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.003))
    mat=bpy.data.materials.new("Review ground");mat.use_nodes=True
    bsdf=mat.node_tree.nodes.get("Principled BSDF");bsdf.inputs["Base Color"].default_value=(.06,.085,.105,1)
    bsdf.inputs["Roughness"].default_value=.90;bpy.context.object.data.materials.append(mat)
    light("Warm key",(2.4,-3.1,4),300,3.0,(1,.92,.80))
    light("Cool fill",(-3.1,-2.5,2.0),155,2.8,(.75,.87,1))
    light("Back edge",(1,2,3.5),260,2.4,(.75,.88,1))
    bpy.ops.object.camera_add(location=(2.65,-4.4,3.0))
    camera=bpy.context.object
    camera.rotation_euler=(Vector((0,0,.88))-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.type="ORTHO";camera.data.ortho_scale=2.55
    sc.camera=camera
    sc.render.engine="BLENDER_EEVEE"
    sc.render.resolution_x=900;sc.render.resolution_y=900;sc.render.resolution_percentage=100
    sc.render.image_settings.file_format="PNG";sc.render.filepath=str(OUT/f"echo-{name}.png")
    sc.view_settings.view_transform="AgX"
    bpy.ops.render.render(write_still=True)
