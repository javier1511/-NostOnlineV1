extends SceneTree

const VIEW = preload("res://arcade_view.tscn")
const FPS := 60

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var args := OS.get_cmdline_user_args()
	var render := args.has("--frames")
	var output := args[args.find("--frames")+1] if render else ""
	if render:
		DirAccess.make_dir_recursive_absolute(output)
	var profile := args.has("--profile")
	var opposite := args.has("--opposite")
	var world_lock := args.has("--world-lock")
	var chase := args.has("--chase")
	var turn_profile := args.has("--turn-profile")
	var release_frame := 360
	if args.has("--release-offset"):
		release_frame += clampi(args[args.find("--release-offset")+1].to_int(),-12,12)
	var jog_end_frame := release_frame+60
	root.size = Vector2i(1280,720)
	var view = VIEW.instantiate()
	root.add_child(view)
	var arena = view.arena
	arena.set_physics_process(false)
	arena.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if args.has("--sample-cycle"):
		var skeleton: Skeleton3D = arena.hero_skeleton
		var samples := 240 if args.has("--dense") else 24
		for clip in ["style/normal","style/sprint"]:
			var duration: float = arena.anim.get_animation(clip).length
			arena.anim.play(clip)
			arena.anim.advance(0.0)
			print(clip," ",duration," ",skeleton.global_transform)
			for sample in range(samples):
				arena.anim.seek(duration*sample/float(samples),true)
				skeleton.force_update_all_bone_transforms()
				var points: Array[Vector3] = []
				for name in ["LeftFoot","RightFoot","LeftToeBase","RightToeBase","Hips"]:
					var bone := skeleton.find_bone(name)
					if bone >= 0:
						points.append(skeleton.to_global(skeleton.get_bone_global_pose(bone).origin))
				print("%02d " % sample,points)
		quit()
		return
	arena.hero.position = Vector3(-23,0,26)
	arena.hero.rotation.y = PI/2.0
	arena.camera.position = arena.hero.position+arena.CAMERA_OFFSET
	var peak := 0.0
	var sprint_seen := false
	var jog_seen := false
	var brake_seen := false
	var sprint_brake_seen := false
	var settled := false
	var trace := args.has("--trace-contact")
	var trace_body := args.has("--trace-body")
	var skeleton: Skeleton3D = arena.hero_skeleton
	var toes := [skeleton.find_bone("LeftToeBase"),skeleton.find_bone("RightToeBase")]
	var previous_toes := [Vector3.ZERO,Vector3.ZERO]
	var left_movement := 0.0
	var right_movement := 0.0
	var left_samples := 0
	var right_samples := 0
	var capture_index := 0
	var fixed_center := Vector3.ZERO
	var jog_movement := 0.0
	var jog_samples := 0
	var brake_movement := 0.0
	var brake_samples := 0
	var jog_brake_movement := 0.0
	var jog_brake_samples := 0
	var rest_snap := 0.0
	var rest_samples := 0
	var turn_movement := 0.0
	var turn_samples := 0
	var turn_angle_sum := 0.0
	var turn_angle_peak := 0.0
	var turn_heading_samples := 0
	var coast_movement := 0.0
	var coast_samples := 0
	var acceleration_movement := 0.0
	var acceleration_samples := 0
	var minimum_outsole := INF
	var outsole_samples := 0
	for frame in range(720):
		var direction := Vector3.ZERO
		var running := false
		if frame >= 30 and frame < 240:
			direction = Vector3.RIGHT
			running = frame >= 75
		elif frame >= 240 and frame < 303:
			direction = Vector3(0.5,0,-0.866)
			running = true
		elif frame >= 303 and frame < release_frame:
			direction = Vector3(-0.85,0,-0.53)
			running = true
		elif frame >= release_frame and frame < jog_end_frame:
			direction = Vector3.FORWARD
			jog_seen = jog_seen or arena.last_clip == "style/normal"
		elif frame >= 480 and frame < 600:
			direction = Vector3.LEFT
			running = true
		arena.step_mobility(1.0/FPS,direction,running,0.0)
		arena.anim.advance(1.0/FPS)
		if frame >= 240 and frame < release_frame and arena.actual_horizontal_speed > 5.0:
			var heading: float = atan2(arena.velocity.x,arena.velocity.z)
			var heading_error := rad_to_deg(absf(angle_difference(arena.hero.rotation.y,heading)))
			turn_angle_sum += heading_error
			turn_angle_peak = maxf(turn_angle_peak,heading_error)
			turn_heading_samples += 1
		skeleton.force_update_all_bone_transforms()
		if trace_body and ((frame >= jog_end_frame and frame <= jog_end_frame+32) or (frame >= 610 and frame <= 655)):
			var hips := skeleton.find_bone("Hips")
			var pelvis := skeleton.to_global(skeleton.get_bone_global_pose(hips).origin)
			print("Pelvis %d %.5f %.3f %s" % [frame,pelvis.y,arena.actual_horizontal_speed,arena.last_clip])
		for foot in range(2):
			var toe := skeleton.to_global(skeleton.get_bone_global_pose(toes[foot]).origin)
			var prior: Vector3 = previous_toes[foot]
			var low_contact := toe.y < 0.080 and prior.y < 0.080
			if low_contact and arena.last_clip == "Idle" and arena.keep_brake_support:
				rest_snap = maxf(rest_snap,Vector2(toe.x-prior.x,toe.z-prior.z).length())
				rest_samples += 1
			if frame >= 45 and low_contact and arena.last_clip.begins_with("style/"):
				minimum_outsole = minf(minimum_outsole,arena.sprint_foot_plant.outsole_world(foot).y)
				outsole_samples += 1
			if trace and low_contact:
				print(frame," ",foot," ",arena.last_clip," ",arena.anim.current_animation_position," ",toe," speed=",Vector2(toe.x-prior.x,toe.z-prior.z).length()*FPS," pin=",arena.sprint_foot_plant.anchors[foot])
			if frame >= 123 and frame < 240 and low_contact:
				var slip := Vector2(toe.x-prior.x,toe.z-prior.z).length()*FPS
				if foot == 0:
					left_movement += slip
					left_samples += 1
				else:
					right_movement += slip
					right_samples += 1
			elif frame >= 45 and frame < 75 and low_contact:
				jog_movement += Vector2(toe.x-prior.x,toe.z-prior.z).length()*FPS
				jog_samples += 1
			elif frame >= 75 and frame < 123 and low_contact:
				acceleration_movement += Vector2(toe.x-prior.x,toe.z-prior.z).length()*FPS
				acceleration_samples += 1
			elif frame >= 600 and arena.last_clip.begins_with("style/brake_sprint_") and low_contact:
				brake_movement += Vector2(toe.x-prior.x,toe.z-prior.z).length()*FPS
				brake_samples += 1
			elif frame >= jog_end_frame and frame < 480 and arena.last_clip.begins_with("style/brake_") and low_contact:
				jog_brake_movement += Vector2(toe.x-prior.x,toe.z-prior.z).length()*FPS
				jog_brake_samples += 1
			elif frame >= 240 and frame < release_frame and low_contact:
				turn_movement += Vector2(toe.x-prior.x,toe.z-prior.z).length()*FPS
				turn_samples += 1
			elif frame >= release_frame and frame < jog_end_frame and low_contact:
				coast_movement += Vector2(toe.x-prior.x,toe.z-prior.z).length()*FPS
				coast_samples += 1
			previous_toes[foot] = toe
		peak = maxf(peak,arena.actual_horizontal_speed)
		sprint_seen = sprint_seen or arena.last_clip == "style/sprint"
		if arena.last_clip.begins_with("style/brake_"):
			brake_seen = brake_seen or frame < 480
			sprint_brake_seen = sprint_brake_seen or frame >= 600
		settled = settled or (frame == 475 and arena.last_clip == "Idle")
		var acceleration_detail := frame >= 75 and frame < 130
		var turn_detail := frame >= 240 and frame < 288
		var jog_detail := frame >= 420 and frame < 456
		var front_detail := frame >= 480 and frame < 536
		var brake_detail := frame >= 600 and frame < 676
		var detail_segment := acceleration_detail or turn_detail or jog_detail or front_detail or brake_detail
		var chase_segment := frame >= 90 and frame < 240
		var turn_segment := frame >= 240 and frame < 330
		var render_frame := detail_segment if world_lock else frame % 2 == 0 and (not chase or chase_segment) and (not turn_profile or turn_segment)
		if render and render_frame:
			if world_lock:
				if frame in [75,240,420,480,600]:
					var lead: Vector3 = Vector3(3.4,0.0,-3.6) if turn_detail else arena.travel_direction()*(4.65 if acceleration_detail else 1.2)
					if front_detail:
						lead = Vector3.LEFT*2.6
					elif jog_detail:
						lead = Vector3.FORWARD*0.30
					fixed_center = arena.hero.position+lead
				var offset := Vector3(0.0,9.0,0.015) if turn_detail else Vector3(0.0,2.65,9.0)
				if front_detail:
					offset = Vector3(-8.5,2.2,0.72)
				elif jog_detail:
					offset = Vector3(8.5,2.45,0.0)
				arena.camera.position = fixed_center+offset
				arena.camera.look_at(fixed_center+Vector3.UP*1.05)
				arena.camera.size = 10.5 if turn_detail else (4.8 if front_detail or jog_detail else 6.2)
				view.ui_panel.hide()
				view.help_card.hide()
				view.ui_help.hide()
			elif chase:
				var heading: Vector3 = arena.travel_direction()
				var side := Vector3.UP.cross(heading)
				arena.camera.position = arena.hero.position-heading*6.8+side*0.65+Vector3.UP*1.82
				arena.camera.look_at(arena.hero.position+Vector3.UP*1.12)
				arena.camera.size = 4.2
				view.ui_panel.hide()
				view.help_card.hide()
				view.ui_help.hide()
			elif turn_profile:
				var heading: Vector3 = arena.travel_direction()
				var side := Vector3.UP.cross(heading)
				arena.camera.position = arena.hero.position+side*8.5+Vector3.UP*2.45
				arena.camera.look_at(arena.hero.position+Vector3.UP*1.12)
				arena.camera.size = 4.65
				view.ui_panel.hide()
				view.help_card.hide()
				view.ui_help.hide()
			elif profile:
				var offset := Vector3(1.2,3.25,9.0) if frame < 480 else Vector3(-8.0,3.4,4.2)
				arena.camera.position = arena.hero.position+offset
				arena.camera.look_at(arena.hero.position+Vector3.UP*1.05)
				arena.camera.size = 4.6
				view.ui_panel.hide()
			elif opposite:
				arena.camera.position = arena.hero.position+Vector3(-6.5,3.85,-6.5)
				arena.camera.look_at(arena.hero.position+Vector3.UP*1.05)
				arena.camera.size = 5.6
				view.ui_panel.hide()
			await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(output.path_join("frame_%04d.jpg" % capture_index),0.94) == OK)
			capture_index += 1
	print("Low-toe world motion, left %.2f m/s (%d samples), right %.2f m/s (%d samples)." % [left_movement/maxi(1,left_samples),left_samples,right_movement/maxi(1,right_samples),right_samples])
	print("Low-toe world motion in jog: %.2f m/s (%d samples)." % [jog_movement/maxi(1,jog_samples),jog_samples])
	print("Low-toe world motion in the sprint brake clip: %.2f m/s (%d samples)." % [brake_movement/maxi(1,brake_samples),brake_samples])
	print("Low-toe world motion in the jog brake clip: %.2f m/s (%d samples)." % [jog_brake_movement/maxi(1,jog_brake_samples),jog_brake_samples])
	print("Largest foot movement per tick after returning to idle: %.4f m (%d samples)." % [rest_snap,rest_samples])
	print("Low-toe world motion in turns: %.2f m/s (%d samples), sprint to jog: %.2f m/s (%d samples)." % [turn_movement/maxi(1,turn_samples),turn_samples,coast_movement/maxi(1,coast_samples),coast_samples])
	print("Low-toe world motion late in acceleration: %.2f m/s (%d samples)." % [acceleration_movement/maxi(1,acceleration_samples),acceleration_samples])
	print("Lowest calibrated outsole probe during low stance: %.3f m (%d samples)." % [minimum_outsole,outsole_samples])
	print("Turn heading lag, mean %.1f degrees and peak %.1f degrees (%d samples)." % [turn_angle_sum/maxi(1,turn_heading_samples),turn_angle_peak,turn_heading_samples])
	var gait_ok := sprint_seen and jog_seen and peak > 11.9 and peak < 12.1
	var brake_ok: bool = brake_seen and sprint_brake_seen and settled and arena.last_clip == "Idle" and arena.actual_horizontal_speed < 0.01
	var support_ok := left_samples >= 8 and right_samples >= 8 and jog_samples >= 8
	support_ok = support_ok and left_movement/left_samples < 0.15 and right_movement/right_samples < 0.15 and jog_movement/jog_samples < 0.15
	support_ok = support_ok and brake_samples >= 15 and brake_movement/brake_samples < 0.15
	support_ok = support_ok and turn_samples >= 16 and coast_samples >= 6 and turn_movement/turn_samples < 0.17 and coast_movement/coast_samples < 0.15
	support_ok = support_ok and acceleration_samples >= 10 and acceleration_movement/acceleration_samples < 0.15
	support_ok = support_ok and outsole_samples >= 70 and minimum_outsole > -0.008
	support_ok = support_ok and rest_samples >= 30 and rest_snap < 0.025
	gait_ok = gait_ok and turn_heading_samples >= 100 and turn_angle_peak < 12.0
	if not (gait_ok and brake_ok and support_ok):
		push_error("Sprint review failed: gait=%s, brake=%s, support=%s" % [gait_ok,brake_ok,support_ok])
		quit(1)
		return
	print("Sprint review passed: peak %.2f m/s, turned, returned to jog and idle." % peak)
	quit()
