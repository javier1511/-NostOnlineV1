extends SceneTree
## Real, visible-mesh QA: continuous motion, reversal, braking and platform
## collision. The AnimationMixer remains connected to the gameplay foot solver.
const GAME=preload("res://arcade_view.tscn")
const DT:=1.0/60.0
var arena:Node
var view:Node
func _initialize():call_deferred("run")
func tick(direction:Vector3=Vector3.ZERO,sprint:=false)->void:
	arena.update_guard(false,DT)
	arena.advance_combo(DT)
	arena.step_mobility(DT,direction,sprint,0.0)
	arena.anim.advance(DT)
func tilt()->float:
	var rig:Skeleton3D=arena.avatar_display.target
	var a:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("Hips")).origin)
	var b:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("Head")).origin)
	return rad_to_deg((b-a).normalized().angle_to(Vector3.UP))
func sole()->float:
	return arena.avatar_display.visible_outsole_height()-arena.ground_level
func stop()->void:
	for i in range(100):tick()
	assert(arena.last_clip=="Idle" and absf(sole()-0.005)<0.012,"Idle shoe clearance "+str(sole()))
	assert(arena.avatar_display.display_support==[0.0,0.0])
func run()->void:
	view=GAME.instantiate();root.add_child(view)
	arena=view.arena;arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var profile:="user://qa_meshy_runtime_ground_%d.cfg"%OS.get_process_id()
	arena.motion_assignments.storage_path=profile;arena.motion_assignments.load_assignments()
	arena.switch_demo_class(3);arena._refresh_current_class_motion();arena.combo_audio.enabled=false
	for id in ["Idle","v4_monk_run_normal","Lean_Forward_Sprint_inplace","v4_monk_run_astral","monk_astral_sprint","monk_flight_glide","v4_monk_flight_glide","monk_flight_hover","v4_monk_flight_boost"]:
		var clip:Animation=arena.anim.get_animation(id)
		var seam:=0.0
		for t in range(clip.get_track_count()):
			if clip.track_get_type(t)!=Animation.TYPE_ROTATION_3D or clip.track_get_key_count(t)<2:continue
			var first:Quaternion=clip.track_get_key_value(t,0);var last:Quaternion=clip.track_get_key_value(t,clip.track_get_key_count(t)-1)
			seam=maxf(seam,first.angle_to(last))
		assert(seam<0.037,"Visible discontinuity at loop of "+id+": "+str(seam))
		print("MESHY LOOP ",id," seam=",seam," rad; corrected tail ",clip.get_meta("meshy_loop_correction_tail",0.0))
	arena.hero.position=Vector3(-15,0,10);arena.camera.position=arena.hero.position+arena.CAMERA_OFFSET
	stop()
	for i in range(100):tick(Vector3.FORWARD)
	assert(arena.last_clip=="style/normal" and arena.anim.assigned_animation=="v4_monk_run_normal")
	var trot_tilt:=tilt();var normal_low:=INF;var normal_high:=-INF
	for dir in [Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD]:
		for i in range(45):
			tick(dir)
			assert(arena.last_clip=="style/normal","Unexpected state during continuous turn: "+arena.last_clip)
			normal_low=minf(normal_low,sole());normal_high=maxf(normal_high,sole())
	assert(normal_low> -0.020 and normal_high<0.20,"Visual shoe clearance outside ordinary gait")
	for i in range(70):tick(Vector3.FORWARD,true)
	assert(arena.last_clip=="style/sprint" and arena.anim.assigned_animation=="style/runfast")
	var sprint_tilt:=tilt();var rate:float=arena.anim.speed_scale
	assert(sprint_tilt>trot_tilt+10.0 and rate>1.50)
	stop()
	# Walk directly into the elevated deck. Its face must remain solid.
	arena.hero.position=Vector3(0,0,-12);arena.velocity=Vector3.ZERO
	for i in range(180):tick(Vector3.FORWARD)
	var d:float=Vector2(arena.hero.position.x,arena.hero.position.z+18).length()
	assert(d>=3.27 and d<3.34,"Platform side penetration "+str(d))
	assert(arena.flight_height==0.0)
	stop()
	# A true airborne approach over the rim remains possible.
	arena.set_flight(true)
	for i in range(130):tick(Vector3.FORWARD)
	assert(arena.flight_height>=0.0 and arena.hero.position.is_finite())
	print("MESHY GROUND QA: native trot ",trot_tilt,"°; sprint ",sprint_tilt,"° rate ",rate,"; visible sole during turns ",normal_low,"–",normal_high,"m; deck side ",d,"m; landed Y ",arena.flight_height)
	view.free();quit()
