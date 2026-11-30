extends SceneTree
## Gameplay recording of the final arcade viewport and single-impulse glide.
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
	arena.camera.size = 6.8
	arena.hero.position = Vector3(0,0,30)
	arena.camera.position = arena.hero.position+Vector3(10,13.85,10)
	var output := ProjectSettings.globalize_path("res://review_mobility_v5/frames")
	DirAccess.make_dir_recursive_absolute(output)
	var direction := Vector3.ZERO
	var running := false
	var vertical_input := 0.0
	var status := ""
	var maximum := 0.0
	var boost_seen := false
	var glide_seen := false
	var launch_done := false
	for frame in range(300):
		var t := float(frame)/FPS
		direction = Vector3.ZERO
		running = false
		vertical_input = 0.0
		if t < 0.6:
			status = "REPOSO"
		elif t < 1.3:
			status = "CARRERA NORMAL"
			direction = Vector3.FORWARD
		elif t < 2.8:
			status = "CARRERA ASTRAL"
			direction = Vector3.FORWARD
			running = true
		elif t < 6.5:
			if not launch_done:
				arena.set_flight(true)
				launch_done = true
			status = "UN SOLO IMPULSO" if t < 3.3 else ("PROPULSION HORIZONTAL" if t >= 5.0 else "PLANEO HORIZONTAL")
			running = t >= 5.0
			# Simulate held Space during the entire flight: the controller ignores it in air.
			vertical_input = 1.0
			var target: Vector3 = Vector3(0,0,-18)-arena.hero.position
			target.y = 0.0
			var stop_distance: float = arena.actual_horizontal_speed*arena.actual_horizontal_speed/60.0+0.45
			if target.length() > stop_distance:
				direction = target.normalized()
		elif t < 7.7:
			status = "LEVITACION A LA MISMA ALTURA"
			vertical_input = 1.0
		elif t < 9.0:
			status = "CTRL: DESCENSO Y CONTACTO"
			vertical_input = -1.0
		else:
			status = "ATERRIZAJE SOBRE PLATAFORMA"
		arena.step_mobility(1.0/FPS,direction,running,vertical_input)
		arena.anim.advance(1.0/FPS)
		maximum = maxf(maximum,arena.flight_height)
		boost_seen = boost_seen or arena.last_clip == "style/boost"
		glide_seen = glide_seen or arena.last_clip == "style/glide"
		arena.hud.text = "NOSTONLINE | MOVILIDAD ARCADE\n%s\nVelocidad: %.1f m/s | Altura: %.2f m\nAltura maxima del impulso: %.2f m" % [status,arena.actual_horizontal_speed,arena.flight_height,arena.LIFT_HEIGHT]
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		assert(img.save_jpg(output.path_join("frame_%04d.jpg" % frame),0.9)==OK)
	assert(maximum <= arena.LIFT_HEIGHT+0.005,"The glide rose beyond its launch ceiling")
	assert(boost_seen and glide_seen,"Both air modes must be shown")
	assert(not arena.flying and absf(arena.flight_height-0.75)<0.025,"Expected landing on 0.75m platform")
	print("RENDER V5: 300 frames; peak ",maximum," m; landed at ",arena.flight_height," m; both air modes shown.")
	quit()
