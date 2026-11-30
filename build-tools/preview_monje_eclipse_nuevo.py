"""Studio portrait and source/LOD fidelity evidence for the supplied avatar."""
from pathlib import Path
import bpy
from mathutils import Vector
import json

ROOT=Path(__file__).resolve().parent.parent
MODELS=ROOT/"assets/demo-almas/class_models"
REVIEW=ROOT/"design/animation-lab/monje-eclipse-nuevo"
REVIEW.mkdir(parents=True,exist_ok=True)

def light(name,pos,energy,size,tint,target=(0,0,1.25)):
    data=bpy.data.lights.new(name,'AREA')
    data.energy=energy;data.size=size;data.color=tint
    obj=bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj);obj.location=pos
    obj.rotation_euler=(Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()

def setup_studio():
    scene=bpy.context.scene
    world=bpy.data.worlds.new("Dark studio")
    world.use_nodes=True
    node=world.node_tree.nodes.get("Background")
    node.inputs[0].default_value=(.025,.035,.052,1)
    node.inputs[1].default_value=.40
    scene.world=world
    light("Warm silk key",(-2.1,-3.4,4.1),345,2.75,(1,.92,.80))
    light("Soft face fill",(2.3,-2.8,2.75),230,2.55,(.84,.93,1))
    light("Cool rim",(1.7,2.3,3.6),260,2.1,(.72,.86,1))
    bpy.ops.object.camera_add(location=(.5,-5,2.15))
    cam=bpy.context.object
    cam.data.type="ORTHO"
    scene.camera=cam
    scene.render.engine="BLENDER_EEVEE"
    scene.view_settings.view_transform="AgX"
    scene.view_settings.exposure=.05
    scene.render.image_settings.file_format="PNG"
    return scene,cam

def render(scene,cam,path,size,focus,position,scale):
    cam.location=position
    cam.rotation_euler=(Vector(focus)-cam.location).to_track_quat('-Z','Y').to_euler()
    cam.data.ortho_scale=scale
    scene.render.resolution_x=size;scene.render.resolution_y=size
    scene.render.resolution_percentage=100
    scene.render.filepath=str(path)
    bpy.ops.render.render(write_still=True)

# Actual optimized, skinned model with original source maps.
bpy.ops.wm.open_mainfile(filepath=str(MODELS/"source/monje_eclipse_nuevo_rig.blend"))
scene,cam=setup_studio()
render(scene,cam,MODELS/"monje_eclipse_nuevo_portrait.png",512,(0,0,1.49),(.42,-5,1.79),1.04)
render(scene,cam,REVIEW/"lod-rest.png",1000,(0,0,.98),(1.25,-5,2.4),2.25)

# Unmodified high-poly supplied geometry, only the same rest alignment used
# in the runtime conversion, rendered under identical light/camera.
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(MODELS/"source/monje_eclipse_original.glb"),import_pack_images=True,merge_vertices=False)
obj=max((o for o in bpy.context.scene.objects if o.type=="MESH"),key=lambda o:len(o.data.vertices))
obj.scale*=float(json.loads((REVIEW/"rig-qa.json").read_text())["uniform_scale"])
bpy.context.view_layer.update()
pts=[obj.matrix_world@Vector(v) for v in obj.bound_box]
lo=Vector((min(p[0]for p in pts),min(p[1]for p in pts),min(p[2]for p in pts)))
hi=Vector((max(p[0]for p in pts),max(p[1]for p in pts),max(p[2]for p in pts)))
obj.location+=Vector((-(lo.x+hi.x)*.5,-(lo.y+hi.y)*.5,-lo.z))
scene,cam=setup_studio()
render(scene,cam,REVIEW/"original-rest.png",1000,(0,0,.98),(1.25,-5,2.4),2.25)
