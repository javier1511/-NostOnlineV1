extends SceneTree
## Isolated native lab QA for three original locomotion candidates. Nothing
## is written to the player's animation review or class assignment preferences.
## Capture mode samples the lab's own 3D viewport, not external footage.
const GAME := preload("res://arcade_view.tscn")
const BANK := preload("res://original_animation_bank.gd")
const LAB := preload("res://animation_lab.gd")
const ASSIGN := preload("res://class_motion_assignments.gd")
const GRAPHICS := preload("res://desktop_graphics.gd")
const OUT := "res://design/animation-lab/windstride-review/"
const VARIANTS := [
	["windstride_motion/run_breeze","style/normal_original"],
	["windstride_motion/glide_drift","style/glide"],
	["windstride_motion/sprint_comet","style/sprint_original"]
]
const BONES := ["Hips","Spine02","Head","LeftArm","RightArm","LeftForeArm","RightForeArm","LeftHand","RightHand","LeftUpLeg","RightUpLeg","LeftLeg","RightLeg","LeftFoot","RightFoot","LeftToeBase","RightToeBase"]
const PROFILE_PHASES := [0.0,0.125,0.25,0.375,0.5,0.625,0.75,0.875]
const THREE_QUARTER_PHASES := [0.0,0.25,0.5,0.75]

var lab: Control
var capture := false
var out := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	capture=OS.get_cmdline_user_args().has("--capture")
	root.size=Vector2i(96,96) if capture else Vector2i(1280,720)
	if capture:
		# A non-focusable tiny window supplies the real native GPU context.
		root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
		root.borderless=true
		root.set_flag(Window.FLAG_NO_FOCUS,true)
	out=ProjectSettings.globalize_path(OUT)
	assert(DirAccess.make_dir_recursive_absolute(out)==OK)
	var prefs := _preference_state()
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	game.arena.set_physics_process(false)
	game._open_animation_lab()
	await process_frame
	lab=game.animation_lab
	assert(is_instance_valid(lab) and game.arena.process_mode==Node.PROCESS_MODE_DISABLED)
	game.set_process(false)
	if capture:game.hide()
	lab.playing=false
	lab.set_process(false)
	lab.play_button.text="Reproducir"
	lab.stage.size=Vector2i(960,540)
	lab.stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	lab.quality_msaa=Viewport.MSAA_2X
	lab.set_render_style(true)
	lab.select_class(3) # the same Monje del Eclipse rig/wardrobe for every row
	lab.set_backdrop(3)
	lab.fx_toggle.button_pressed=false
	assert(lab.smooth_render and lab.view.material==null and not lab.sprite_prototype.active)
	var checks: Array[Dictionary]=[]
	var images: Array[Dictionary]=[]
	for row in VARIANTS:
		var id: String=row[0]
		var reference_id: String=row[1]
		assert(lab.clips.has(id) and lab.player.has_animation(id),"New clip not exposed by the live lab: "+id)
		assert(BANK.is_candidate(id) and not BANK.label(id).is_empty())
		assert(lab.player.has_animation(reference_id))
		lab.select_clip(id)
		assert(lab.selected_clip==id and lab.player.assigned_animation==id)
		var a: Animation=lab.player.get_animation(id)
		assert(a.loop_mode==Animation.LOOP_LINEAR and a.length>0.0 and a.get_track_count()>=20)
		var finite_tracks:=0
		for t in range(a.get_track_count()):
			for k in range(a.track_get_key_count(t)):
				var value: Variant=a.track_get_key_value(t,k)
				if value is Vector3 or value is Quaternion:
					assert(value.is_finite())
					if value is Quaternion:assert(absf(value.length()-1.0)<0.02)
					finite_tracks+=1
		lab.set_angle(90.0)
		var begin:=_pose_at(0.0)
		var end:=_pose_at(1.0)
		var seam:=_pose_delta_max(begin,end)
		assert(seam<0.018,"Visible loop-seam discontinuity: "+id)
		var poses: Array[Dictionary]=[]
		var min_toe:=INF
		var max_toe:=-INF
		var hips_min:=Vector2(INF,INF)
		var hips_max:=Vector2(-INF,-INF)
		var clipped:=0
		# Dense sampling is independent of the raster contact sheet; it sees
		# intermediate moves and verifies finite projected joint bounds.
		for sample in range(65):
			var pose:=_pose_at(float(sample)/64.0)
			poses.append(pose)
			var hip: Vector3=pose.Hips
			hips_min=Vector2(minf(hips_min.x,hip.x),minf(hips_min.y,hip.z))
			hips_max=Vector2(maxf(hips_max.x,hip.x),maxf(hips_max.y,hip.z))
			for foot in ["LeftToeBase","RightToeBase"]:
				min_toe=minf(min_toe,(pose[foot] as Vector3).y)
				max_toe=maxf(max_toe,(pose[foot] as Vector3).y)
			for joint in pose:
				var screen:Vector2=lab.camera.unproject_position(pose[joint])
				if not Rect2(Vector2.ZERO,Vector2(lab.stage.size)).has_point(screen):clipped+=1
		var amplitude:=0.0
		for p in poses:amplitude=maxf(amplitude,_pose_delta_max(begin,p))
		assert(amplitude>0.01,"No visually moving 3D pose in the candidate: "+id)
		lab.select_clip(reference_id)
		var reference_deltas: Array[float]=[]
		for angle_phase in PROFILE_PHASES:
			var existing:=_pose_at(float(angle_phase))
			var target:Dictionary=poses[roundi(float(angle_phase)*64.0)]
			reference_deltas.append(_pose_delta_max(target,existing))
		var max_reference_delta:=0.0
		for v in reference_deltas:max_reference_delta=maxf(max_reference_delta,v)
		assert(max_reference_delta>0.015,"Candidate is visually identical to the previous source: "+id)
		if capture:
			for phase in THREE_QUARTER_PHASES:
				lab.set_angle(90.0)
				images.append(await _picture(id,reference_id,"anterior","perfil",float(phase)))
		lab.select_clip(id)
		if capture:
			lab.set_angle(90.0)
			for phase in PROFILE_PHASES:images.append(await _picture(id,id,"nuevo","perfil",float(phase)))
			lab.set_angle(35.0)
			for phase in THREE_QUARTER_PHASES:images.append(await _picture(id,id,"nuevo","tres_cuartos",float(phase)))
		var record:Dictionary={"id":id,"label":BANK.label(id),"previous_local_clip":reference_id,"duration":a.length,"loop":true,"tracks":a.get_track_count(),"finite_keys":finite_tracks,"dense_phases":poses.size(),"pose_loop_seam_m":seam,"max_joint_movement_m":amplitude,"previous_pose_delta_m":max_reference_delta,"min_toe_height_m":min_toe,"max_toe_height_m":max_toe,"hip_horizontal_range_m":(hips_max-hips_min).length(),"projected_clipped_joints":clipped}
		checks.append(record)
		print("WINDSTRIDE LAB ",id," | ",JSON.stringify(record))
	assert(_preference_state()==prefs,"QA unexpectedly changed a user preference")
	var report:=FileAccess.open(out.path_join("qa-windstride-visual.json"),FileAccess.WRITE)
	assert(report!=null)
	report.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"class":"Monje del Eclipse","native_frames":images,"checks":checks,"preferences_unchanged":true,"scope":"Visual QA of the real local laboratory, in place; not measurement of feet against a moving game world. Previous clips are NostOnline's own baseline."},"  "))
	report.close()
	print("WINDSTRIDE VISUAL PASS | 3 real-lab 3D clips | 195 dense poses | ",images.size()," native frames | local preferences untouched")
	quit(0)

func _pose_at(phase:float) -> Dictionary:
	lab._seek(phase)
	var rig:Skeleton3D=lab.rig
	rig.force_update_all_bone_transforms()
	var result:Dictionary={}
	for name in BONES:
		var index:=rig.find_bone(name)
		assert(index>=0,"Expected original rig joint missing: "+name)
		var world:=rig.to_global(rig.get_bone_global_pose(index).origin)
		assert(world.is_finite())
		result[name]=world
	return result

func _pose_delta_max(a:Dictionary,b:Dictionary) -> float:
	var max_distance:=0.0
	for name in BONES:
		max_distance=maxf(max_distance,(a[name] as Vector3).distance_to(b[name]))
	return max_distance

func _picture(candidate:String,source:String,variant:String,angle:String,phase:float) -> Dictionary:
	assert(lab.selected_clip==source)
	_pose_at(phase)
	await process_frame
	await RenderingServer.frame_post_draw
	var shot:Image=lab.stage.get_texture().get_image()
	assert(not shot.is_empty() and shot.get_size()==lab.stage.size)
	var file:="%s-%s-%s-%04d.png"%[candidate.get_file(),variant,angle,roundi(phase*1000.0)]
	assert(shot.save_png(out.path_join(file))==OK)
	return {"candidate":candidate,"clip":source,"variant":variant,"angle":angle,"phase":phase,"file":file}

func _preference_state() -> Dictionary:
	var state:Dictionary={}
	for path in [LAB.SAVE_PATH,ASSIGN.DEFAULT_PATH,GRAPHICS.PATH]:
		state[String(path)]=FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
	return state
