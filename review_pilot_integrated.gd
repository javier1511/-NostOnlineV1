extends SceneTree
## Final local evidence from NostOnline's actual arena and original assets.
## Simulation is stepped at 60 Hz; optional native captures preserve a 30 Hz timeline.
## All action events are existing fictional game states; no reference choreography is imported.

const VIEW = preload("res://arcade_view.tscn")
const FPS := 30.0
const DT := 1.0 / 60.0
var capture := false
var out := ""
var frame_index := 0
var timeline: Array[Dictionary] = []
var view: Node
var arena: Node
var test_store := ""

func _initialize() -> void:
	call_deferred("run")

func new_view() -> void:
	if is_instance_valid(view):
		view.free()
	view = VIEW.instantiate()
	root.add_child(view)
	await process_frame
	arena = view.arena
	arena.set_physics_process(false)
	arena.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	arena.motion_assignments.storage_path = test_store
	arena.motion_assignments.load_assignments()
	arena._refresh_current_class_motion()

func refresh_interface() -> void:
	arena.hud.text = "%s  |  Base %d / Job %d\nVida: %d/100  Alma: %d/100 | XP: %d\nEsencias: %d/3   |  SP: %d  | Altura: %.1f m\n%s\n%s" % [arena.active_class_name.to_upper(), arena.base_level, arena.job_level, arena.health, arena.energy, arena.xp, arena.scores, arena.skill_points, arena.flight_height, arena.combo_status_text(), arena.message]
	view._refresh_native_interface()

func tick(direction: Vector3, running: bool, descent: float, held: bool = false) -> void:
	for i in range(2):
		arena.update_guard(held, DT)
		arena.advance_combo(DT)
		arena.step_mobility(DT, direction, running, descent)
		arena.anim.advance(DT)
	refresh_interface()

func record(phase: String) -> void:
	var actual := String(arena.anim.assigned_animation)
	var source := String(arena.anim.get_animation(actual).get_meta("motion_assignment_source", "")) if arena.anim.has_animation(actual) else ""
	timeline.append({
		"frame": frame_index, "seconds": float(frame_index) / FPS, "phase": phase,
		"clip": String(arena.last_clip), "speed": snappedf(arena.actual_horizontal_speed, 0.001),
		"height": snappedf(arena.flight_height - arena.ground_level, 0.001), "flying": arena.flying,
		"guard": arena.guard_charges, "world_rate": float(arena.combo.world_rate()),
		"visual_state": String(arena.fantasy_visual_state), "class": arena.active_class_index, "assigned_source": source,
	})
	if capture:
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		assert(img.save_jpg(out.path_join("frames").path_join("frame_%04d.jpg" % frame_index), 0.93) == OK)
	frame_index += 1

func span(frames: int, label: String, held: bool = false) -> void:
	for i in range(frames):
		tick(Vector3.ZERO, false, 0.0, held)
		await record(label)

func action_until_idle(label: String) -> void:
	for i in range(300):
		tick(Vector3.ZERO, false, 0.0)
		await record(label)
		if arena.combo.phase == "idle" and not arena.combo_pose_locked(): return
	assert(false,"Expected action to settle on original gameplay clock")

func run() -> void:
	root.size = Vector2i(1280, 720)
	capture = OS.get_cmdline_user_args().has("--capture")
	out = ProjectSettings.globalize_path("res://design/animation-lab/matrix-gameplay-capture/pilot-final/integrated")
	DirAccess.make_dir_recursive_absolute(out)
	if capture:
		DirAccess.make_dir_recursive_absolute(out.path_join("frames"))
	test_store = "user://integrated_qa_%d.cfg" % OS.get_process_id()
	await new_view()
	arena.hero.position = Vector3(12, 0, 29)
	arena.camera.position = arena.hero.position + arena.CAMERA_OFFSET
	# Establish the actual renderer, animation state and camera before the take.
	for i in range(35):
		tick(Vector3.ZERO, false, 0.0)
	var peak_height := 0.0
	var did_launch := false
	var landed := false
	var clips_seen := {}
	for frame in range(390):
		var t := float(frame) / FPS
		var direction := Vector3.ZERO
		var running := false
		var phase := "Reposo"
		if t >= 0.65 and t < 1.65:
			phase = "Inicio y carrera natural"
			direction = Vector3.FORWARD
		elif t >= 1.65 and t < 3.10:
			phase = "Carrera astral"
			direction = Vector3.FORWARD
			running = true
		elif t >= 3.10 and t < 3.62:
			phase = "Despegue con continuidad"
			if not did_launch:
				arena.set_flight(true)
				did_launch = true
			direction = Vector3.FORWARD
		elif t >= 3.62 and t < 4.62:
			phase = "Planeo y giro"
			direction = Vector3(-0.7, 0.0, -0.7).normalized()
		elif t >= 4.62 and t < 5.68:
			phase = "Impulso astral"
			direction = Vector3(-0.7, 0.0, -0.7).normalized()
			running = true
		elif t >= 5.68 and t < 9.20:
			phase = "Descenso y regreso al suelo"
			direction = Vector3(0.85, 0.0, -0.5).normalized()
		elif t >= 9.20 and t < 10.75:
			phase = "Cambio de rumbo en suelo"
			var heading := lerpf(1.5, 0.4, (t - 9.20) / 1.55)
			direction = Vector3(sin(heading), 0.0, cos(heading))
		elif t >= 10.75:
			phase = "Frenado y reposo"
		tick(direction, running, 0.0)
		peak_height = maxf(peak_height, arena.flight_height - arena.ground_level)
		landed = landed or (did_launch and t > 4.0 and not arena.flying and arena.flight_height - arena.ground_level < 0.05)
		clips_seen[String(arena.last_clip)] = true
		await record(phase)
	assert(did_launch and landed, "Expected automatic landing on the original route")
	assert(peak_height <= arena.LIFT_HEIGHT + 0.005, "Launch height regression")
	assert(arena.actual_horizontal_speed < 0.1 and not arena.flying, "Mobility did not return to rest")
	assert(arena.hero.position.is_finite())
	var movement_frames := frame_index
	var movement_clips := clips_seen.keys()
	# Fresh arena: live original game cues, followed by protection and time states.
	await new_view()
	arena.camera_detail = true
	arena.camera.position = arena.hero.position + arena.CAMERA_OFFSET
	for i in range(30):
		tick(Vector3.ZERO, false, 0.0)
	await span(15, "Presentación neutra")
	# The game's own two action classes; verify confirmed feedback as software events.
	var hits_before: int = arena.practice_hits
	assert(arena.request_combo("light"))
	await span(54, "Confirmación astral original")
	assert(arena.practice_hits > hits_before, "Expected confirmed event on the original demo target")
	var after_light: int = arena.practice_hits
	assert(arena.request_combo("heavy"))
	await span(60, "Confirmación astral de mayor intensidad")
	assert(arena.practice_hits > after_light, "Expected second confirmed event")
	var confirmed_events: int = arena.practice_hits - hits_before
	await span(24, "Recuperación visual")
	# Separate, explicitly isolated previews of the original fantasy feedback states.
	arena.hero.position = Vector3(-13,0,-12)
	arena.camera.position = arena.hero.position + arena.CAMERA_OFFSET
	arena.message = "VISTA DE EFECTO | ECO DORADO"
	arena._presentation_event("soul_release", 0.95)
	await span(32, "Vista de efecto: pulso compacto")
	arena.message = "VISTA DE EFECTO | SELLO ALTO"
	arena._presentation_event("seal_bloom", 0.95)
	await span(35, "Vista de efecto: sello fantástico")
	# Actual two-charge protection states; unchanged gameplay rules.
	arena.guard_charges = 2
	arena.update_guard(true, 0.0)
	await span(24, "Protección activa 2/2", true)
	arena.receive_practice_pulse(arena.hero.position + Vector3.UP)
	await span(30, "Protección 1/2", true)
	assert(arena.guard_charges == 1)
	arena.receive_practice_pulse(arena.hero.position + Vector3.UP)
	await span(15, "Protección agotada", true)
	assert(arena.guard_charges == 0)
	await span(100, "Restauración de protección")
	assert(arena.guard_charges == 2)
	arena.combo.meter = 100.0
	assert(arena.request_combo("slow"))
	await span(134, "Foco temporal: entrada, activo y salida")
	assert(arena.combo.slow_remaining <= 0.0)
	arena.combo.meter = 100.0
	assert(arena.request_combo("time_stop"))
	await span(112, "Instante astral y retorno")
	assert(arena.combo.time_stop_remaining <= 0.0)
	await span(20, "Retorno neutro verificado")
	assert(arena.fantasy_visual_state.is_empty() and arena.fantasy_presentation._mesh.get_surface_count() == 0)
	assert(not view.temporal_badge.visible and arena.combo_fx.freeze_amount <= 0.003 and arena.combo_fx.slow_amount <= 0.003)
	var default_frames := frame_index
	await new_view()
	assert(arena.motion_assignments.assign(3,"idle","class_style_motion/idle_serene"))
	assert(arena.motion_assignments.assign(3,"ground","class_style_motion/ground_flow"))
	assert(arena.motion_assignments.assign(3,"light","class_style_fantasy/pulse_orbit"))
	assert(arena.motion_assignments.assign(4,"idle","class_style_motion/idle_weighted"))
	assert(arena.motion_assignments.assign(4,"ground","class_style_motion/ground_weighted"))
	assert(arena.motion_assignments.assign(4,"heavy","class_style_fantasy/seal_radiance"))
	arena.camera_detail = true
	arena.message = "ESTILO PERSONALIZADO | MONJE"
	await span(28, "Clase 3: reposo asignado")
	for i in range(44):
		tick(Vector3.FORWARD,false,0.0)
		await record("Clase 3: desplazamiento asignado")
	await span(20,"Clase 3: regreso a reposo")
	assert(arena.switch_demo_class(4))
	arena.message = "ESTILO PERSONALIZADO | SEGUNDA CLASE"
	await span(28,"Clase 4: reposo asignado")
	for i in range(44):
		tick(Vector3.BACK,false,0.0)
		await record("Clase 4: desplazamiento asignado")
	await span(20,"Clase 4: regreso a reposo")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_store))
	var assigned_sources := {}
	for row in timeline.slice(default_frames):
		if not row.assigned_source.is_empty(): assigned_sources[row.assigned_source] = true
	assert(assigned_sources.has("class_style_motion/idle_serene") and assigned_sources.has("class_style_motion/idle_weighted") and assigned_sources.has("class_style_motion/ground_flow") and assigned_sources.has("class_style_motion/ground_weighted"))
	var report := {"fps_captura": FPS, "simulacion_hz": 60, "frames_totales": frame_index, "captura": capture, "frames_locomocion": movement_frames, "pico_altura_m": peak_height, "aterrizaje": landed, "clips_locomocion": movement_clips, "eventos_confirmados": confirmed_events, "guardia_final": arena.guard_charges, "retorno_neutro": true, "timeline": timeline, "frames_estilos_clase":frame_index-default_frames, "fuentes_asignadas":assigned_sources.keys()}
	var file := FileAccess.open(out.path_join("timeline.json"), FileAccess.WRITE)
	assert(file != null)
	file.store_string(JSON.stringify(report, "  ")); file.close()
	print("PILOT INTEGRATED PASS | ", frame_index, " frames | locomotion ", movement_frames, " | height ", peak_height, " | confirmed cues ", confirmed_events, " | guard 2/1/0/2 | temporal and neutral recovered")
	quit(0)
