extends SceneTree
## Native studio captures of the actual eight game characters. Baseline and
## final camera/pose are identical; no persisted review state is modified.
const VIEW=preload("res://arcade_view.tscn")
const CLASSES=preload("res://demo_classes.gd")
var view:Node
var lab:Control
var capture:=false
var mode:="final"
var output:=""
var movement:=false

func _initialize()->void:call_deferred("run")

func record(name:String)->void:
	if not capture:return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(lab.stage.get_texture().get_image().save_png(output.path_join(name+".png"))==OK)

func rig_info(rig:Skeleton3D)->Dictionary:
	var rows:={}
	for i in range(rig.get_bone_count()):
		var name:=rig.get_bone_name(i)
		var rest:=rig.get_bone_global_rest(i)
		var pose:=rig.get_bone_global_pose(i)
		if name in ["Hips","Spine","Spine01","Spine02","LeftArm","RightArm","LeftForeArm","RightForeArm","LeftLeg","RightLeg","Head","neck","Neck"]:
			rows[String(name)]={"origin":str(rest.origin),"basis":str(rest.basis),"world_pose":str(rig.to_global(pose.origin))}
	return {"scale":str(rig.global_basis.get_scale()),"bones":rows}

func wardrobe_info(rig:Skeleton3D,require_new:bool)->Dictionary:
	var triangles:=0
	var count:=0
	var attachments:=0
	var metal:=0
	var cloth:=0
	var box:=AABB()
	var initialized:=false
	for child in rig.get_children():
		if not child is BoneAttachment3D or not child.name.begins_with("VestuarioB"):continue
		attachments+=1
		assert(rig.find_bone(child.bone_name)>=0)
		for mesh in child.find_children("*","MeshInstance3D",true,false):
			assert(mesh.is_visible_in_tree() and is_instance_valid(mesh.mesh))
			count+=1
			assert(mesh.global_transform.is_finite())
			var bb: AABB=mesh.global_transform*mesh.mesh.get_aabb()
			assert(bb.position.is_finite() and bb.size.is_finite())
			box=bb if not initialized else box.merge(bb)
			initialized=true
			if require_new:
				assert(mesh.has_meta("wardrobe_v2") and mesh.has_meta("wardrobe_triangles"))
				triangles+=int(mesh.get_meta("wardrobe_triangles"))
				var mat:BaseMaterial3D=mesh.get_meta("visual_smooth_material")
				if mat.metallic>0.10:metal+=1;assert(mat.roughness<0.65)
				else:cloth+=1;assert(mat.roughness>0.75)
				for i in range(mesh.mesh.get_surface_count()):
					var arr:Array=mesh.mesh.surface_get_arrays(i)
					var vs:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
					for k in range(0,vs.size(),maxi(1,vs.size()/41)):assert(vs[k].is_finite())
	if require_new:
		assert(attachments>=2 and count>=2 and metal>=1 and triangles>0 and triangles<18000)
		assert(box.size.length()<2.8,"Wardrobe extent too large for the avatar")
	return {"attachments":attachments,"meshes":count,"triangles":triangles,"metal":metal,"cloth":cloth,"bounds":str(box)}

func run()->void:
	root.size=Vector2i(1280,720)
	capture=OS.get_cmdline_user_args().has("--capture")
	movement=OS.get_cmdline_user_args().has("--movement")
	mode="baseline" if OS.get_cmdline_user_args().has("--baseline") else "final"
	output=ProjectSettings.globalize_path("res://design/animation-lab/wardrobe-v2/"+mode)
	DirAccess.make_dir_recursive_absolute(output)
	view=VIEW.instantiate();root.add_child(view)
	view.arena.set_physics_process(false)
	view._open_animation_lab();await process_frame
	lab=view.animation_lab
	lab.playing=false
	lab.set_render_style(true)
	lab.stage.size=Vector2i(640,800)
	lab.zoom.select(1)
	var result:Dictionary={}
	for i in range(8):
		lab.select_class(i);lab.select_clip("Idle");lab._seek(0.20)
		var rig:Skeleton3D=lab.avatar.target if i>=4 and lab.avatar.active else lab.rig
		assert(is_instance_valid(rig))
		rig.force_update_all_bone_transforms()
		result[str(i)]={"name":CLASSES.CLASSES[i].name,"rig":rig_info(rig),"wardrobe":wardrobe_info(rig,mode!="baseline")}
		for angle in [35.0,145.0]:
			lab.set_angle(angle);lab._seek(0.20)
			await record("%02d_%03d" % [i,roundi(angle)])
		if movement:
			var motions:={}
			for sample in [{"clip":"style/normal","phase":0.25,"label":"run"},{"clip":"style/sprint","phase":0.63,"label":"sprint"},{"clip":"style/glide","phase":0.5,"label":"glide"}]:
				lab.select_clip(sample.clip);lab.set_angle(35.0)
				for _j in range(11):lab._seek(sample.phase)
				rig.force_update_all_bone_transforms()
				motions[sample.label]=wardrobe_info(rig,mode!="baseline")
				await record("%02d_%s" % [i,sample.label])
			result[str(i)]["movement"]=motions
	var file=FileAccess.open(output.path_join("rig.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"  "));file.close()
	print("WARDROBE NATIVE ",mode," | eight class portraits, 2 angles each")
	quit(0)
