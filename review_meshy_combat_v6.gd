extends SceneTree
## Independent integration review: supplied Meshy clips, the visible avatar,
## actual keyboard action paths and the trimmed public catalogue.
const GAME = preload("res://arcade_view.tscn")
const ASSIGN = preload("res://class_motion_assignments.gd")
const SKILLS = preload("res://class_skill_loadout.gd")
const GRAPHICS = preload("res://desktop_graphics.gd")
const DT := 1.0/60.0
const OUT := "res://design/animation-lab/meshy-combat-v6-review/"
const EXPECTED := {"light":"combo_1_2", "heavy":"pata_combo_matrix"}
var view
var a
var out := ""
var capture := false
var motion_profile := ""
var skill_profile := ""
var frames: Array[String] = []
var results: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("run")

func preferences() -> Dictionary:
	var saved := {}
	for path in [ASSIGN.DEFAULT_PATH,SKILLS.DEFAULT_PATH,GRAPHICS.PATH]:
		saved[path] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
	return saved

func tick(direction:=Vector3.ZERO, sprint:=false) -> void:
	a.update_guard(false,DT)
	a.advance_combo(DT)
	a.step_mobility(DT,direction,sprint,0.0)
	a.anim.advance(DT)
	assert(a.hero.position.is_finite())

func pose() -> Dictionary:
	var rig:Skeleton3D = a.avatar_display.target
	assert(rig != null and rig.get_bone_count()>20)
	rig.force_update_all_bone_transforms()
	var points := {}
	for bone in ["Hips","Head","LeftShoulder","RightShoulder","LeftHand","RightHand","LeftUpLeg","RightUpLeg","LeftLeg","RightLeg","LeftFoot","RightFoot","LeftToeBase","RightToeBase"]:
		var i := rig.find_bone(bone)
		if i<0: continue
		var p := rig.to_global(rig.get_bone_global_pose(i).origin)
		assert(p.is_finite(),"Non-finite visible bone: "+bone)
		points[bone] = p
	return points

func sample_pose() -> Dictionary:
	var p := pose()
	var sole_min := INF
	for side in [0,1]:
		sole_min=minf(sole_min,a.sprint_foot_plant.outsole_world(side).y-a.ground_level)
	var visible_min:=INF
	for k in ["LeftToeBase","RightToeBase"]:
		if p.has(k):visible_min=minf(visible_min,(p[k] as Vector3).y-a.ground_level)
	var visible_sole:float=a.avatar_display.visible_outsole_height()-a.ground_level if a.avatar_display.has_method("visible_outsole_height") else visible_min
	return {"source_outsole_m":sole_min,"visible_toe_m":visible_min,"visible_outsole_m":visible_sole,"pose":p}

func picture(name:String) -> void:
	if not capture:return
	view.buffer.size=Vector2i(1280,720)
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var img:Image=view.buffer.get_texture().get_image()
	assert(not img.is_empty())
	var path:=out.path_join(String(RenderingServer.get_current_rendering_method())+"_"+name+".png")
	assert(img.save_png(path)==OK)
	frames.append(path)

func inspect_clip(clip:Animation, expected:String) -> Dictionary:
	assert(clip!=null and clip.get_track_count()>=28 and clip.loop_mode==Animation.LOOP_NONE)
	var source:=String(clip.get_meta("meshy_source", ""))
	assert(source.to_lower().contains(expected.to_lower()),"Wrong Meshy source: "+source)
	assert(int(clip.get_meta("source_fps",0))==60)
	assert(clip.length>1.5 and clip.length<4.0)
	var dynamic:=0
	var keys:=0
	for t in range(clip.get_track_count()):
		var n:=clip.track_get_key_count(t)
		if n==0:continue
		var first:Variant=clip.track_get_key_value(t,0)
		var change:=0.0
		for k in range(n):
			var value:Variant=clip.track_get_key_value(t,k)
			if value is Quaternion:
				assert(value.is_finite() and absf(value.length()-1.0)<0.02)
				change=maxf(change,value.angle_to(first))
				keys+=1
			elif value is Vector3:
				assert(value.is_finite())
				keys+=1
		if change>0.15:dynamic+=1
	assert(dynamic>=10 and keys>500)
	return {"source":source,"duration":clip.length,"tracks":clip.get_track_count(),"dynamic_bones":dynamic,"finite_keys":keys}

func check_combo(kind:String, class_id:int) -> Dictionary:
	# Let previous one-shot, blend and chain window complete.
	for i in range(180):tick()
	# Exercise the genuine practice target/feedback path, rather than a miss
	# against empty ground. No real-player profile or arena data is changed.
	var practice:Dictionary={}
	for target in a.training_echoes:
		if target.get("immortal",false):
			practice=target
			break
	assert(not practice.is_empty())
	a.hero.position=practice.node.position+Vector3(1.02,0.0,0.0)
	a.hero.position.y=a.ground_level
	a.camera.position=a.hero.position+a.CAMERA_OFFSET
	var observed:Dictionary={"count":0}
	var observer:=func(_action:String,_step:int,_power:float):observed["count"]+=1
	a.combo.impact.connect(observer)
	a.energy=100.0
	assert(a.request_combo(kind),"Action rejected: "+kind)
	assert(not a.combo_target.is_empty(),"No in-range practice target selected")
	practice=a.combo_target
	var received:float=practice.get("total_received",0.0)
	var clip_id:=String(a.combo_visual_clip)
	assert(clip_id.contains("meshy_combat/"),"Combat selected a non-Meshy clip: "+clip_id)
	var clip:Animation=a.anim.get_animation(clip_id)
	var record:=inspect_clip(clip,EXPECTED[kind])
	assert(absf(a.combo.current_action_duration()-clip.length)<0.06,"Combo compressed to an unrelated clock")
	var scheduled:int=a.combo.current_contact_count()
	var furthest:=0.0
	var lowest:=INF
	var highest:=-INF
	var visible_lowest:=INF
	var show_frames:Array[int]=[]
	for phase in [0.15,0.36,0.57,0.78,0.93]: show_frames.append(roundi(clip.length*60.0*phase))
	var last_pos:Vector3=a.hero.position
	var max_step:=0.0
	for i in range(ceili(clip.length*60.0)+80):
		tick()
		var s:=sample_pose()
		lowest=minf(lowest,s.source_outsole_m)
		highest=maxf(highest,s.source_outsole_m)
		visible_lowest=minf(visible_lowest,s.visible_outsole_m)
		max_step=maxf(max_step,a.hero.position.distance_to(last_pos))
		last_pos=a.hero.position
		if a.anim.current_animation==clip_id:furthest=maxf(furthest,a.anim.current_animation_position)
		if class_id==3 and show_frames.has(i):await picture(kind+"_%03d"%i)
	assert(furthest>=clip.length*0.88,"Combo was cut off before its authored ending")
	assert(max_step<0.42,"Unreasonable character teleport during combo")
	a.combo.impact.disconnect(observer)
	assert(observed.count==scheduled and int(observed.count)>0,"Missing authored visual events")
	assert(float(practice.get("total_received",0.0))>received,"Practice target did not receive gameplay feedback")
	record["played"]=clip_id
	record["max_elapsed"]=furthest
	record["source_outsole_min_m"]=lowest
	record["source_outsole_max_m"]=highest
	record["visible_outsole_min_m"]=visible_lowest
	record["max_displacement_frame_m"]=max_step
	record["visual_events"]=observed.count
	record["practice_target_confirmed"]=true
	record["class_id"]=class_id
	return record

func check_locomotion() -> Dictionary:
	var samples:Array[Dictionary]=[]
	for i in range(60):tick()
	await picture("idle")
	for i in range(180):
		var direction:=Vector3.FORWARD if i<90 else (Vector3.RIGHT if i<135 else Vector3.ZERO)
		tick(direction,false)
		var s:=sample_pose()
		var id:=String(a.anim.assigned_animation)
		var clip:Animation=a.anim.get_animation(id) if a.anim.has_animation(id) else null
		var source:=String(clip.get_meta("motion_assignment_source",id)) if clip!=null else id
		samples.append({"frame":i,"logical":a.last_clip,"played":id,"source":source,"speed":a.actual_horizontal_speed,"outsole":s.source_outsole_m,"visible_toe":s.visible_toe_m,"visible_outsole":s.visible_outsole_m})
		if i in [60,100,141,179]:await picture("run_turn_stop_%03d"%i)
	assert(a.actual_horizontal_speed<0.05 and a.last_clip=="Idle","Idle was not restored after release")
	var stable_run:=samples.filter(func(s):return s.frame>=40 and s.frame<85)
	assert(stable_run.all(func(s):return String(s.source)=="v4_monk_run_normal"),"WASD still selects an excessive sprint pose")
	var min_ground:=INF
	var max_ground:=-INF
	for s in stable_run:
		min_ground=minf(min_ground,s.outsole)
		max_ground=maxf(max_ground,s.outsole)
	for i in range(88):tick(Vector3.FORWARD,true)
	var sprint_id:=String(a.anim.current_animation)
	var sprint_clip:Animation=a.anim.get_animation(sprint_id)
	assert(String(sprint_clip.get_meta("meshy_source","")).contains("RunFast"),"Shift does not select the user's fast Meshy run")
	await picture("sprint_RunFast")
	var sprint_speed:float=a.actual_horizontal_speed
	for i in range(100):tick()
	assert(a.last_clip=="Idle" and a.actual_horizontal_speed<0.05)
	return {"stable_run_min_outsole_m":min_ground,"stable_run_max_outsole_m":max_ground,"sprint_clip":sprint_id,"sprint_speed":sprint_speed,"trace":samples}

func run() -> void:
	capture=OS.get_cmdline_user_args().has("--capture")
	root.size=Vector2i(96,96) if capture else Vector2i(1280,720)
	if capture:
		root.borderless=true
		root.set_flag(Window.FLAG_NO_FOCUS,true)
		root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
	out=ProjectSettings.globalize_path(OUT)
	assert(DirAccess.make_dir_recursive_absolute(out)==OK)
	var before:=preferences()
	motion_profile="user://meshy_v6_motion_%d.cfg"%OS.get_process_id()
	skill_profile="user://meshy_v6_skill_%d.cfg"%OS.get_process_id()
	view=GAME.instantiate();root.add_child(view)
	await process_frame
	a=view.arena
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	a.motion_assignments.setup(a.anim,motion_profile)
	a.skill_loadout.setup(skill_profile)
	a.combo_audio.enabled=false
	if capture:
		view.buffer.size=Vector2i(1280,720)
		view.buffer.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var classes:Array=[3] if capture else [3,4,5,6,7]
	var locomotion:Dictionary={}
	for class_id in classes:
		assert(a.switch_demo_class(class_id))
		a.hero.position=Vector3(-2.2,0,-25)
		a.camera.position=a.hero.position+a.CAMERA_OFFSET
		if class_id==3:locomotion=await check_locomotion()
		if capture:a.camera_detail=true
		for kind in ["light","heavy"]:results.append(await check_combo(kind,class_id))
		print("MESHY V6 actual gameplay: class ",class_id," J/K passed")
	for i in range(180):tick()
	view._open_animation_lab();await process_frame
	var lab=view.animation_lab
	assert(lab!=null and lab.clips.has("meshy_combat/combo_1_2") and lab.clips.has("meshy_combat/pata_combo_matrix"))
	assert(lab.clips.has("style/runfast") and lab.clips.size()<40,"Legacy catalogue still exposed")
	for id in lab.clips:
		assert(not String(id).begins_with("windstride_motion/") and not String(id).begins_with("class_impact/") and not String(id).begins_with("fantasy_combat/"),"Non-Meshy clip in public catalogue: "+String(id))
	var catalogue:=Array(lab.clips)
	assert(before==preferences(),"Real player preferences changed")
	for path in [motion_profile,skill_profile]:
		if FileAccess.file_exists(path):assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK)
	var suffix:=String(RenderingServer.get_current_rendering_method()) if capture else "headless"
	var report:=FileAccess.open(out.path_join("qa-"+suffix+".json"),FileAccess.WRITE)
	assert(report!=null)
	report.store_string(JSON.stringify({"catalogue":catalogue,"combo_records":results,"locomotion":locomotion,"native_frames":frames,"preferences_unchanged":true},"  "))
	report.close()
	print("MESHY COMBAT V6 PASS | ",classes.size()," classes | ",catalogue.size()," public Meshy clips | ",frames.size()," images")
	quit(0)
