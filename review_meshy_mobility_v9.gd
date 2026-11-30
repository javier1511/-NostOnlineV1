extends SceneTree
## Actual gameplay motion clocks and visible shoe contact, independent of user profile.
const GAME=preload("res://arcade_view.tscn")
const CLASSES=preload("res://demo_classes.gd")
const DT:=1.0/60.0
var arena:Node

func _initialize()->void:call_deferred("run")

func tick(direction:Vector3=Vector3.ZERO,sprint:=false,walk:=false,fast:=false,vertical:=0.0)->void:
	arena.update_guard(false,DT)
	arena.advance_combo(DT)
	arena.step_mobility(DT,direction,sprint,vertical,walk,fast)
	arena.anim.advance(DT)

func settle()->void:
	for i in range(100):tick()
	assert(arena.last_clip=="Idle")
	assert(arena.actual_horizontal_speed<0.001)

func reposition()->void:
	arena.hero.position=Vector3(-12,0,7)
	arena.velocity=Vector3.ZERO
	arena.flight_height=0.0
	arena.ground_level=0.0
	arena.camera.position=arena.hero.position+arena.CAMERA_OFFSET

func sample_ground(clip:String,logical:String,speed:float,sprint:=false,walk:=false,fast:=false)->Dictionary:
	var low:=INF;var high:=-INF;var supported:=0
	for i in range(65):tick(Vector3.FORWARD,sprint,walk,fast)
	for i in range(55):
		tick(Vector3.FORWARD,sprint,walk,fast)
		assert(arena.last_clip==logical and arena.anim.assigned_animation==clip)
		assert(absf(arena.actual_horizontal_speed-speed)<0.03)
		var sole:float=arena.avatar_display.visible_outsole_height()-arena.ground_level
		if is_finite(sole):
			low=minf(low,sole);high=maxf(high,sole)
			if sole<0.045:supported+=1
	if is_finite(low):assert(low> -0.035 and high<0.30,"Outsole clearance "+clip+" "+str([low,high]))
	return {"logical":logical,"clip":clip,"speed":speed,"outsole_min":low if is_finite(low) else null,"outsole_max":high if is_finite(high) else null,"supported_frames":supported,"rate":arena.anim.speed_scale}

func run()->void:
	var game:=GAME.instantiate();root.add_child(game)
	await process_frame
	arena=game.arena;arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	arena.combo_audio.enabled=false
	var profile:="user://qa_locomotion_v9_%d.cfg"%OS.get_process_id()
	arena.motion_assignments.setup(arena.anim,profile)
	var result:Array=[]
	for class_id in CLASSES.ACTIVE_IDS:
		arena.switch_demo_class(class_id);settle();reposition()
		var walk:=sample_ground("meshy_mobility/walk","style/walk",1.3,false,true)
		settle();reposition()
		var run_motion:=sample_ground("meshy_mobility/run","style/normal",3.2)
		settle();reposition()
		var fast:=sample_ground("style/runfast","style/fast_run",6.8,false,false,true)
		settle();reposition()
		var sprint:=sample_ground("meshy_mobility/sprint","style/sprint",12.0,true)
		var brake_samples:Array=[]
		var source_clock:=0.0
		var previous_speed:float=arena.actual_horizontal_speed+0.01
		var brake_started:=false
		for frame in range(60):
			tick()
			assert(arena.actual_horizontal_speed<=previous_speed+0.03)
			previous_speed=arena.actual_horizontal_speed
			if arena.mobility_state=="braking":
				brake_started=true
				var source:Animation=arena.anim.get_animation(arena.anim.assigned_animation)
				assert(source.get_meta("motion_assignment_source")=="meshy_mobility/stop")
				var phase:float=arena.anim.current_animation_position/source.length
				assert(phase+0.03>=source_clock)
				source_clock=phase
			if frame in [0,8,30,38,53,59]:brake_samples.append({"frame":frame,"speed":arena.actual_horizontal_speed,"state":arena.last_clip,"phase":source_clock})
		assert(brake_started and source_clock>0.9 and arena.last_clip=="Idle")
		# Braking must yield immediately to renewed directional input.
		reposition()
		for i in range(65):tick(Vector3.FORWARD)
		for i in range(8):tick()
		assert(arena.mobility_state=="braking")
		tick(Vector3.FORWARD)
		assert(arena.mobility_state!="braking")
		settle();reposition();arena.set_flight(true)
		for i in range(80):tick(Vector3.FORWARD)
		assert(arena.last_clip=="style/glide" and arena.anim.assigned_animation=="meshy_mobility/glide" and arena.flight_height>0.05)
		for i in range(55):tick(Vector3.FORWARD,true)
		assert(arena.last_clip=="style/boost" and arena.anim.assigned_animation=="v4_monk_flight_boost")
		arena.set_flight(false);settle()
		result.append({"class":class_id,"walk":walk,"run":run_motion,"fast_run":fast,"sprint":sprint,"brake":brake_samples,"glide":true,"boost":true,"interrupt_brake":true})
		print("RUNNING GAMEPLAY PASS class ",class_id," | walk/run/runfast/sprint/stop/glide/boost")
	var file:=FileAccess.open("res://design/animation-lab/meshy-mobility-v9/qa-locomotion-ground.json",FileAccess.WRITE)
	assert(file!=null);file.store_string(JSON.stringify(result,"  "));file.close()
	game.queue_free();await process_frame
	print("RUNNING GAMEPLAY PASS | 5 playable classes | independent QA profile")
	quit(0)
