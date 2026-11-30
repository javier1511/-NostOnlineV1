extends SceneTree
## Actual arcade gameplay review: continuous run, turn, one-shot launch and land.
const VIEW = preload("res://arcade_view.tscn")
const FPS := 30

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	root.size = Vector2i(1280,720)
	var view = VIEW.instantiate()
	root.add_child(view)
	var arena = view.arena
	arena.set_physics_process(false)
	arena.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	arena.hero.position = Vector3(12,0,29)
	arena.camera.position = arena.hero.position+arena.CAMERA_OFFSET
	var output := ProjectSettings.globalize_path("res://review_mobility_v12/frames")
	DirAccess.make_dir_recursive_absolute(output)
	var maximum := 0.0
	var launch_done := false
	var seen := {}
	var greatest_bank := 0.0
	var start_speed := 0.0
	var minimum_launch_speed := 100.0
	var previous_height := 0.0
	var max_launch_step := 0.0
	var prep_before_contact := false
	var natural_descent := false
	var automatic_landing := false
	var normal_glide_speed := 0.0
	var boost_speed := 0.0
	var glide_pitch := 0.0
	var boost_pitch := 0.0
	var sprint_wind := false
	var boost_wind := false
	var render := OS.get_cmdline_user_args().has("--render-mobility")
	for frame in range(330):
		var t := float(frame)/FPS
		var direction := Vector3.ZERO
		var running := false
		var vertical_input := 0.0
		var status := "REPOSO"
		if t < 0.5:
			pass
		elif t < 1.2:
			status = "CARRERA NATURAL"
			direction = Vector3.FORWARD
		elif t < 2.7:
			status = "CARRERA ASTRAL"
			direction = Vector3.FORWARD
			running = true
		elif t < 3.2:
			status = "SALTO EN CARRERA: CONSERVA EL IMPULSO"
			if not launch_done:
				start_speed = arena.actual_horizontal_speed
				arena.set_flight(true)
				launch_done = true
			direction = Vector3.FORWARD
			vertical_input = 0.0
		elif t < 4.2:
			status = "PLANEO: CAMBIO DE RUMBO"
			direction = Vector3(-0.7,0,-0.7).normalized()
			vertical_input = 0.0
		elif t < 5.25:
			status = "IMPULSO AEREO Y PROPULSION"
			direction = Vector3(-0.7,0,-0.7).normalized()
			running = true
			vertical_input = 0.0
		elif t < 6.6:
			status = "SUELTA SHIFT: RECUPERA EL PLANEO"
			direction = Vector3(0.85,0,-0.5).normalized()
			vertical_input = 0.0
		elif t < 8.8:
			status = "DESCENSO AUTOMATICO SIN CTRL"
			direction = Vector3(0.85,0,-0.5).normalized()
			vertical_input = 0.0
		elif t < 10.0:
			status = "REGRESO A LA CARRERA"
			direction = Vector3.RIGHT
			running = true
		arena.step_mobility(1.0/FPS,direction,running,vertical_input)
		arena.anim.advance(1.0/FPS)
		maximum = maxf(maximum,arena.flight_height)
		greatest_bank = maxf(greatest_bank,absf(arena.hero_visual.rotation.z))
		seen[arena.last_clip] = true
		if arena.mobility_trail.wind_mesh.get_surface_count()>0 and arena.mobility_trail.sparks_mesh.get_surface_count()>0:
			sprint_wind = sprint_wind or arena.last_clip == "style/sprint"
			boost_wind = boost_wind or arena.last_clip == "style/boost"
		if t >= 2.7 and t < 3.2:
			assert(arena.flight_height >= previous_height-0.001, "Launch should rise continuously")
			max_launch_step = maxf(max_launch_step,arena.flight_height-previous_height)
		if arena.last_clip == "style/land_prepare" and arena.flight_height-arena.ground_level > 0.05:
			prep_before_contact = true
		if arena.last_clip == "style/boost":
			boost_speed = maxf(boost_speed,arena.actual_horizontal_speed)
			boost_pitch = maxf(boost_pitch,arena.hero_visual.rotation.x)
		if arena.last_clip == "style/glide" and t < 4.2:
			glide_pitch = maxf(glide_pitch,arena.hero_visual.rotation.x)
		if t > 3.3 and t < 4.2 and previous_height > arena.flight_height+0.001:
			natural_descent = true
		if t > 3.9 and t < 4.2:
			normal_glide_speed = arena.actual_horizontal_speed
		if t > 5.9 and not arena.flying and arena.flight_height-arena.ground_level < 0.05:
			automatic_landing = true
		previous_height = arena.flight_height
		if t >= 2.7 and t < 3.05:
			minimum_launch_speed = minf(minimum_launch_speed,arena.actual_horizontal_speed)
		arena.hud.text = "NOSTONLINE | MOVILIDAD v12\n%s\nVelocidad: %.1f m/s | Altura: %.2f m\nAnimacion: %s" % [status,arena.actual_horizontal_speed,arena.flight_height,arena.last_clip.trim_prefix("style/")]
		if render:
			await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			assert(img.save_jpg(output.path_join("frame_%04d.jpg" % frame),0.90)==OK)
	for clip in ["style/normal","style/sprint","style/takeoff_run","style/glide","style/boost_entry","style/boost","style/boost_exit","style/land_prepare","style/land_run"]:
		assert(seen.has(clip),"Missing in traversal: "+clip)
	assert(maximum<=arena.LIFT_HEIGHT+0.005,"The glide exceeded its launch ceiling")
	assert(minimum_launch_speed>=start_speed-0.2,"The jump lost the running impulse")
	assert(greatest_bank>0.1,"No visible banking during the turn")
	assert(not arena.flying and arena.flight_height<0.05,"Expected return to the ground")
	assert(sprint_wind and boost_wind,"Speed streaks and sparks must appear in both fast states")
	assert(arena.mobility_trail.wind_lines.is_empty(),"Wind particles must fade at rest")
	assert(prep_before_contact,"Landing pose must begin before contact")
	assert(natural_descent and automatic_landing,"Glide must land automatically without input")
	assert(normal_glide_speed < 6.5,"Normal glide must be slower")
	print("Automatic descent and landing without Ctrl; glide speed: ",normal_glide_speed)
	assert(max_launch_step<0.17,"Launch rise frame too abrupt")
	assert(boost_speed>14.8,"Boost never reached target speed")
	assert(boost_pitch-glide_pitch>deg_to_rad(8.0),"Aerial silhouettes need a visible extra boost lean")
	print("Pitch difference: ",rad_to_deg(boost_pitch-glide_pitch)," degrees.")
	print("Smooth launch step ",max_launch_step," m; prepared landing before contact; boost ",boost_speed," m/s.")
	print("RENDER V12: 330 frames; peak ",maximum," m; run launch ",start_speed," → ",minimum_launch_speed," m/s; bank ",rad_to_deg(greatest_bank)," degrees; all transitions seen.")
	quit()
