extends SceneTree
## Continuous original-game route used for paired A/B review. Physics is
## stepped at 60 Hz, and optional native captures are sampled at 30 fps.
const VIEW = preload("res://arcade_view.tscn")
const FPS := 60
const FRAMES := 13 * FPS + 30
const BONES := ["Hips","Spine01","Spine02","neck","Head","LeftArm","RightArm","LeftForeArm","RightForeArm","LeftUpLeg","RightUpLeg","LeftLeg","RightLeg","LeftFoot","RightFoot"]

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var render := args.has("--render")
	if args.has("--paired"):
		await capture_variant(true,render)
		await capture_variant(false,render)
	else:
		await capture_variant(args.has("--baseline"),render)
	quit()

func capture_variant(baseline: bool,render: bool) -> void:
	var label := "baseline" if baseline else "pilot"
	var folder := ProjectSettings.globalize_path("res://design/animation-lab/matrix-gameplay-capture/pilot-final/mobility/"+label)
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(1280,720)
	var view = VIEW.instantiate()
	root.add_child(view)
	var arena = view.arena
	arena.set_physics_process(false)
	if "use_mobility_pilot" in arena:
		arena.use_mobility_pilot = not baseline
	arena.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	arena.hero.position = Vector3(-28,0,25)
	arena.hero.rotation.y = PI/2.0
	arena.camera.position = arena.hero.position+arena.CAMERA_OFFSET
	var skeleton:Skeleton3D=arena.hero_skeleton
	var joints:Array[int]=[]
	for name in BONES:
		joints.append(skeleton.find_bone(name))
	var previous_pose:Array[Quaternion]=[]
	var previous_toes := [Vector3.ZERO,Vector3.ZERO]
	var previous_grounded := false
	var previous_clip := ""
	var switch_frame := -100
	var seen := {}
	var timeline:Array[Dictionary]=[]
	var transitions:Array[Dictionary]=[]
	var maximum_height := 0.0
	var launch_speed := 0.0
	var contact_distance := 0.0
	var contact_samples := 0
	var max_jump := 0.0
	var transition_angular_sum := 0.0
	var transition_angle_peak := 0.0
	var transition_samples := 0
	var upper_near_transition_sum := 0.0
	var upper_near_transition_peak := 0.0
	var upper_jump_peak := 0.0
	var lower_jump_peak := 0.0
	var max_ground_speed := 0.0
	var max_air_speed := 0.0
	var max_normal_speed := 0.0
	var launched:=false
	var landing:=false
	for frame in range(FRAMES):
		var t := float(frame)/FPS
		var direction := Vector3.ZERO
		var running := false
		var down := 0.0
		var status := "REPOSO"
		if t>=0.6 and t<2.2:
			direction=Vector3.RIGHT;status="RITMO MODERADO"
		elif t>=2.2 and t<3.05:
			direction=Vector3(0.6,0,-0.8);status="GIRO EN MARCHA"
		elif t>=3.05 and t<3.70:
			status="FRENADO A REPOSO"
		elif t>=3.70 and t<4.40:
			direction=Vector3.FORWARD;status="NUEVA SALIDA"
		elif t>=4.40 and t<5.70:
			direction=Vector3.FORWARD;running=true;status="IMPULSO TERRESTRE"
		elif t>=5.70 and t<6.55:
			direction=Vector3(0.707,0,-0.707).normalized();running=true;status="GIRO A VELOCIDAD"
		elif t>=6.55 and t<7.25:
			direction=Vector3(0.707,0,-0.707).normalized();status="VUELTA A RITMO MODERADO"
		elif t>=7.25 and t<7.95:
			status="FRENADO"
		elif t>=7.95 and t<9.15:
			direction=Vector3.LEFT;running=true;status="CARRERA"
		elif t>=9.15 and t<9.95:
			if not launched:
				launched=true;launch_speed=arena.actual_horizontal_speed;arena.set_flight(true)
			direction=Vector3.LEFT;status="DESPEGUE Y PLANEO"
		elif t>=9.95 and t<10.45:
			direction=Vector3(-0.6,0,0.8);running=true;status="IMPULSO AEREO"
		elif t>=10.45 and t<10.85:
			direction=Vector3(0.6,0,0.8);status="GIRO AEREO"
		elif t>=10.85 and t<11.40:
			direction=Vector3.RIGHT;down=-1.0;status="DESCENSO Y PREPARACION"
		elif t>=11.40 and t<12.50:
			direction=Vector3.RIGHT;down=-1.0;status="REGRESO AL SUELO"
		arena.step_mobility(1.0/FPS,direction,running,down)
		arena.anim.advance(1.0/FPS)
		skeleton.force_update_all_bone_transforms()
		var clip:String = arena.last_clip
		if clip!=previous_clip:
			transitions.append({"frame":frame,"from":previous_clip,"to":clip,"t":t})
			switch_frame=frame
		seen[clip]=true
		var grounded:bool=not arena.flying and arena.flight_height-arena.ground_level<0.05
		var current_pose:Array[Quaternion]=[]
		var frame_angle:=0.0
		var upper_angle:=0.0
		var lower_angle:=0.0
		var largest_joint:=""
		for index in joints:
			var q:Quaternion=skeleton.get_bone_pose_rotation(index)
			if previous_pose.size()==joints.size():
				var angle:=rad_to_deg(previous_pose[current_pose.size()].angle_to(q))
				if angle>frame_angle:
					frame_angle=angle
					largest_joint=BONES[current_pose.size()]
				if current_pose.size()>=1 and current_pose.size()<=8:upper_angle=maxf(upper_angle,angle)
				else:lower_angle=maxf(lower_angle,angle)
			current_pose.append(q)
		if frame>1:
			max_jump=maxf(max_jump,frame_angle)
			upper_jump_peak=maxf(upper_jump_peak,upper_angle)
			lower_jump_peak=maxf(lower_jump_peak,lower_angle)
			if frame-switch_frame<=5:
				transition_angular_sum+=frame_angle
				transition_angle_peak=maxf(transition_angle_peak,frame_angle)
				transition_samples+=1
				upper_near_transition_sum+=upper_angle
				upper_near_transition_peak=maxf(upper_near_transition_peak,upper_angle)
		previous_pose=current_pose
		for foot in range(2):
			var toe:Vector3=arena.sprint_foot_plant.toe_world(foot)
			var prior:Vector3=previous_toes[foot]
			if frame>1 and grounded and previous_grounded and toe.y-arena.ground_level<0.08 and prior.y-arena.ground_level<0.08 and arena.sprint_foot_plant.weights[foot]>0.8:
				contact_distance+=Vector2(toe.x-prior.x,toe.z-prior.z).length()
				contact_samples+=1
			previous_toes[foot]=toe
		previous_grounded=grounded
		maximum_height=maxf(maximum_height,arena.flight_height)
		if grounded:
			max_ground_speed=maxf(max_ground_speed,arena.actual_horizontal_speed)
			if clip=="style/normal" and t<3.05:max_normal_speed=maxf(max_normal_speed,arena.actual_horizontal_speed)
		else:
			max_air_speed=maxf(max_air_speed,arena.actual_horizontal_speed)
		landing=landing or (launched and clip.begins_with("style/land"))
		var point:Vector3=arena.hero.position
		timeline.append({"frame":frame,"t":t,"status":status,"clip":clip,"position":[point.x,point.y,point.z],"speed":arena.actual_horizontal_speed,"angle_delta_deg":frame_angle,"upper_angle_delta_deg":upper_angle,"lower_angle_delta_deg":lower_angle,"largest_joint":largest_joint,"support_weights":arena.sprint_foot_plant.weights.duplicate(),"toe_height":[previous_toes[0].y-arena.ground_level,previous_toes[1].y-arena.ground_level],"phase":arena.anim.current_animation_position/maxf(0.001,arena.anim.current_animation_length)})
		arena.message=status
		previous_clip=clip
		if render and frame%2==0:
			await process_frame
			await RenderingServer.frame_post_draw
			var frame_path:=folder.path_join("frame_%04d.jpg"%(frame/2))
			assert(root.get_texture().get_image().save_jpg(frame_path,0.92)==OK)
	var summary:Dictionary={"label":label,"physics_hz":FPS,"duration_s":float(FRAMES)/FPS,"seen_states":seen.keys(),"transitions":transitions,"max_ground_speed":max_ground_speed,"max_air_speed":max_air_speed,"max_normal_speed":max_normal_speed,"max_height":maximum_height,"launch_speed":launch_speed,"landed":landing and not arena.flying,"final_state":arena.last_clip,"final_speed":arena.actual_horizontal_speed,"pose_jump_peak_degrees":max_jump,"mean_near_transition_degrees":transition_angular_sum/maxi(transition_samples,1),"peak_near_transition_degrees":transition_angle_peak,"upper_peak_degrees":upper_jump_peak,"lower_peak_degrees":lower_jump_peak,"upper_mean_near_transition_degrees":upper_near_transition_sum/maxi(transition_samples,1),"upper_peak_near_transition_degrees":upper_near_transition_peak,"contact_samples":contact_samples,"mean_low_toe_speed_m_s":contact_distance*FPS/maxi(contact_samples,1)}
	for filename in ["summary.json","timeline.json"]:
		var file:=FileAccess.open(folder.path_join(filename),FileAccess.WRITE)
		file.store_string(JSON.stringify(summary if filename=="summary.json" else timeline,"\t"))
	assert(max_ground_speed>11.9 and max_ground_speed<12.1)
	assert(maximum_height<=arena.LIFT_HEIGHT+0.005 and maximum_height>=arena.LIFT_HEIGHT-0.005)
	assert(landing and not arena.flying and arena.last_clip=="Idle")
	assert(seen.has("style/step_start") and seen.has("style/normal") and seen.has("style/sprint") and seen.has("style/takeoff_run") and seen.has("style/land_prepare"))
	print("MOBILITY PILOT:", JSON.stringify(summary))
	view.queue_free()
	await process_frame
