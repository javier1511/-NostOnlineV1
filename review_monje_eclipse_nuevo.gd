extends SceneTree
## End-to-end visual retarget QA for the exact user-supplied Monk appearance.
## All logical locomotion, animation and collision stay on the original rig.
const ARENA=preload("res://arena.tscn")
const PATH:="res://assets/demo-almas/class_models/monje_eclipse_nuevo.glb"
const DT:=1.0/60.0
const TEST_CLIPS:=["Idle","style/normal_original","style/sprint","style/glide","j_motion/imported","combo/guard"]
var a:Node
var display
var folder:=""
var capture:=false

func _initialize()->void:call_deferred("run")

func check_model()->Dictionary:
	display=a.avatar_display
	assert(display.active and display.current_class==3,"New user appearance not selected")
	assert(display.model.get_meta("user_supplied_appearance",false)==true)
	assert(display.target!=a.hero_skeleton and a.anim!=null)
	assert(display.target.get_bone_count()==a.hero_skeleton.get_bone_count())
	assert(display.mapping.count(-1)==0 and display.mapping.size()==display.target.get_bone_count())
	assert(display.target_toes.size()==2 and display.source_toes.size()==2)
	assert(display.target_hips>=0)
	for mesh in display.original_meshes:assert(not mesh.visible)
	for node in display.target.get_children():
		assert(not String(node.name).begins_with("VestuarioB"),"Old wardrobe added to user's complete appearance")
	var materials:Array[Dictionary]=[]
	for row in display.render_pairs:
		assert(row.user_material_fidelity and row.smooth==row.pixel)
		var material:BaseMaterial3D=row.mesh.get_active_material(row.surface)
		assert(material==row.smooth and material.albedo_texture and material.normal_texture and material.roughness_texture and material.metallic_texture)
		assert(material.normal_enabled)
		assert(material.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_GREEN and material.metallic_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_BLUE)
		materials.append({"albedo":material.albedo_texture.resource_path,"normal":material.normal_texture.resource_path,"metallic_roughness":material.roughness_texture.resource_path,"albedo_size":str(material.albedo_texture.get_size()),"normal_size":str(material.normal_texture.get_size()),"roughness_size":str(material.roughness_texture.get_size()),"native_material":material.get_class()})
	assert(materials.size()==1)
	var rest_delta:=0.0
	for i in range(display.target.get_bone_count()):
		var src:int=display.mapping[i]
		var ref:Vector3=display.source.global_basis*(display.source_rest[src].origin-display.source_rest[display.source_hips].origin)
		var tgt:Vector3=display.target.global_basis*(display.target_rest[i].origin-display.target_rest[display.target_hips].origin)
		rest_delta=maxf(rest_delta,ref.distance_to(tgt))
	assert(rest_delta<0.035,"Retained rest proportions changed by "+str(rest_delta))
	return {"source_bones":display.source.get_bone_count(),"target_bones":display.target.get_bone_count(),"mapped_bones":display.mapping.size(),"max_rest_joint_delta_m":rest_delta,"materials":materials,"old_wardrobe_hidden":true}

func pose_error()->Dictionary:
	var max_rotation:=0.0
	var max_joint_distance:=0.0
	var max_upper_rotation:=0.0
	for i in range(display.target.get_bone_count()):
		var src:int=display.mapping[i]
		var source_delta:Basis=display.source.get_bone_global_pose(src).basis.orthonormalized()*display.source_rest[src].basis.orthonormalized().inverse()
		var target_delta:Basis=display.target.get_bone_global_pose(i).basis.orthonormalized()*display.target_rest[i].basis.orthonormalized().inverse()
		var expected:Basis=display.parent_align*source_delta*display.parent_align.inverse()
		var angle:=rad_to_deg(expected.get_rotation_quaternion().angle_to(target_delta.get_rotation_quaternion()))
		assert(is_finite(angle))
		max_rotation=maxf(max_rotation,angle)
		var name:String=display.target.get_bone_name(i)
		if name in ["Head","neck","Spine","Spine01","Spine02","LeftArm","RightArm","LeftForeArm","RightForeArm","LeftHand","RightHand"]:
			max_upper_rotation=maxf(max_upper_rotation,angle)
		var source_world:Vector3=display.source.to_global(display.source.get_bone_global_pose(src).origin)
		var target_world:Vector3=display.target.to_global(display.target.get_bone_global_pose(i).origin)
		assert(source_world.is_finite() and target_world.is_finite())
		max_joint_distance=maxf(max_joint_distance,source_world.distance_to(target_world))
	return {"max_rotation_delta_deg":max_rotation,"max_upper_delta_deg":max_upper_rotation,"max_joint_position_delta_m":max_joint_distance}

func still(name:String)->void:
	if not capture:return
	for _i in range(3):await process_frame
	await RenderingServer.frame_post_draw
	var img:Image=root.get_texture().get_image()
	assert(img!=null and not img.is_empty())
	assert(img.save_png(folder.path_join(name))==OK)

func tick(direction:=Vector3.ZERO,running:=false,vertical:=0.0)->void:
	a.update_guard(false,DT)
	a.advance_combo(DT)
	a.step_mobility(DT,direction,running,vertical)
	a.anim.advance(DT)

func run()->void:
	capture=OS.get_cmdline_user_args().has("--capture")
	folder=ProjectSettings.globalize_path("res://design/animation-lab/monje-eclipse-nuevo")
	DirAccess.make_dir_recursive_absolute(folder)
	assert(ResourceLoader.exists(PATH))
	root.size=Vector2i(1280,720)
	a=ARENA.instantiate()
	root.add_child(a)
	await process_frame
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var startup_selected:bool=a.avatar_display.active and a.avatar_display.current_class==3
	assert(a.switch_demo_class(3))
	a.avatar_display.set_render_style(true)
	var report:=check_model()
	report["startup_selected"]=startup_selected
	a.hero.position=Vector3(-25,0,28)
	a.hero.rotation.y=0.0
	a.camera.position=a.hero.position+Vector3(3.8,3.2,5.4)
	a.camera.look_at(a.hero.position+Vector3.UP*0.92)
	a.camera.size=2.65
	# Same source clips trigger the actual replacement rig.
	var clip_reports:Array[Dictionary]=[]
	for clip in TEST_CLIPS:
		assert(a.anim.has_animation(clip))
		var animation:Animation=a.anim.get_animation(clip)
		var max_upper:=0.0
		var max_joint:=0.0
		var max_rot:=0.0
		a.last_clip="monje_user_qa"
		for phase in [0.0,0.18,0.40,0.63,0.84]:
			a.anim.play(clip,0.0)
			a.anim.advance(0.0)
			a.anim.seek(phase*animation.length,true)
			display.sync(false)
			var errors:=pose_error()
			max_upper=maxf(max_upper,errors.max_upper_delta_deg)
			max_joint=maxf(max_joint,errors.max_joint_position_delta_m)
			max_rot=maxf(max_rot,errors.max_rotation_delta_deg)
			if capture and is_equal_approx(phase,0.40):
				await still(clip.replace("/","-")+".png")
		assert(max_upper<0.15,"Upper body failed to follow actual animation on "+clip)
		assert(max_joint<0.12,"Pose mismatch on "+clip+": "+str(max_joint))
		clip_reports.append({"clip":clip,"duration":animation.length,"max_upper_delta_deg":max_upper,"max_rotation_delta_deg":max_rot,"max_joint_delta_m":max_joint})
	report["sampled_clips"]=clip_reports
	# Exercise actual movement controller (not just a playback catalogue).
	a.hero.position=Vector3(-25,0,28)
	a.anim.play("Idle",0.0);a.anim.advance(0.0)
	a.last_clip="Idle"
	var seen:Dictionary={}
	var max_speed:=0.0
	var max_height:=0.0
	for i in range(400):
		var direction:=Vector3.ZERO
		var sprint:=false
		if i>=15 and i<95:direction=Vector3.FORWARD
		elif i>=95 and i<200:direction=Vector3.FORWARD;sprint=true
		elif i==200:a.set_flight(true)
		elif i>200 and i<275:direction=Vector3.RIGHT
		elif i>=275 and i<330:direction=Vector3.RIGHT;sprint=true
		elif i==330:a.set_flight(false)
		tick(direction,sprint)
		seen[a.last_clip]=true
		max_speed=maxf(max_speed,a.actual_horizontal_speed)
		max_height=maxf(max_height,a.flight_height)
		assert(display.active and display.current_class==3)
		var errors:=pose_error()
		assert(errors.max_upper_delta_deg<0.25)
	for state in ["style/normal","style/sprint","style/takeoff_run","style/glide","style/boost","style/land_prepare"]:
		assert(seen.has(state),"Missing actual gameplay state "+state)
	assert(max_speed>14.5 and max_height<=a.LIFT_HEIGHT+0.01)
	report["actual_mobility"]={"states":seen.keys(),"max_speed_m_s":max_speed,"max_height_m":max_height}
	# Verify switching away and back restores the supplied avatar and no
	# source rig/controller is replaced or duplicated.
	for i in range(140):tick()
	assert(a.switch_demo_class(4))
	assert(a.avatar_display.current_class==4 and a.avatar_display.active)
	assert(a.switch_demo_class(3))
	a.avatar_display.set_render_style(true)
	check_model()
	report["class_round_trip"]=true
	var file:=FileAccess.open(folder.path_join("qa-gameplay.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "));file.close()
	print("MONJE USER MODEL PASS ",JSON.stringify(report))
	quit(0)
