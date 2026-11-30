extends SceneTree
## Native gameplay capture: uses the real controller and the actual class rig.
const GAME = preload("res://arcade_view.tscn")
const ASSIGNMENTS = preload("res://class_motion_assignments.gd")
const SKILLS = preload("res://class_skill_loadout.gd")
const GRAPHICS = preload("res://desktop_graphics.gd")
const OUT = "res://design/animation-lab/meshy-mobility-v9/"
const DT = 1.0 / 60.0
var view: Node
var arena: Node
var frames: Array[Dictionary] = []
var transitions: Array[Dictionary] = []
var last_state := ""
var capture := false
var recording := false
var video_index := 0
var video_steps := 0
var frame_records: Array[Dictionary] = []
var profile := ""
var direction := Vector3(0.10, 0.0, 0.995).normalized()

func _initialize() -> void:
	call_deferred("run")

func prefs() -> Dictionary:
	var hashes := {}
	for path in [ASSIGNMENTS.DEFAULT_PATH, SKILLS.DEFAULT_PATH, GRAPHICS.PATH]:
		hashes[path] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
	return hashes

func record() -> Dictionary:
	var clip: Animation = arena.anim.get_animation(arena.anim.assigned_animation)
	var fx: Dictionary = arena.mobility_trail.cinematic_fx.debug_state()
	var source := String(clip.get_meta("motion_assignment_source", arena.anim.assigned_animation)) if clip else ""
	return {"state": String(arena.last_clip), "animation": String(arena.anim.assigned_animation), "source": source, "meshy_source": String(clip.get_meta("meshy_source", "")) if clip else "", "phase": arena.anim.current_animation_position, "duration": clip.length if clip else 0.0, "speed": arena.actual_horizontal_speed, "height": arena.flight_height - arena.ground_level, "fx": fx}

func tick(move: Vector3, sprint: bool, walk := false, vertical := 0.0, fast_run := false) -> void:
	arena.update_guard(false, DT)
	arena.advance_combo(DT)
	arena.step_mobility(DT, move, sprint, vertical, walk, fast_run)
	arena.anim.advance(DT)
	assert(arena.hero.position.is_finite())
	if arena.last_clip != last_state:
		last_state = arena.last_clip
		transitions.append(record())

func video_frame() -> void:
	if not recording: return
	video_steps += 1
	if video_steps % 3 != 0: return
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = view.buffer.get_texture().get_image()
	image.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	assert(image.save_png(OUT + "frames/frame-%04d.png" % video_index) == OK)
	frame_records.append({"index": video_index, "state": String(arena.last_clip), "speed": arena.actual_horizontal_speed, "height": arena.flight_height - arena.ground_level})
	video_index += 1

func ticks(n: int, move: Vector3, sprint: bool, walk := false, vertical := 0.0, fast_run := false) -> void:
	for i in n:
		tick(move, sprint, walk, vertical, fast_run)
		if recording: await video_frame()

func still(name: String, expected: String) -> void:
	var data := record()
	assert(data.state == expected, "Expected %s, got %s" % [expected, data])
	data["name"] = name
	frames.append(data)
	print("V9 | ", name, " | ", data.state, " | ", data.source, " | ", data.speed, " m/s")
	if not capture: return
	for detail in [false, true]:
		var original_size: float = arena.camera.size
		var original_position: Vector3 = arena.camera.position
		if detail:
			arena.camera.position = arena.hero.position + arena.CAMERA_OFFSET
			arena.camera.size = 4.6
		await process_frame
		await RenderingServer.frame_post_draw
		await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = view.buffer.get_texture().get_image()
		assert(not image.is_empty() and image.get_width() == 1280)
		var file := OUT + name + ("_detalle" if detail else "") + ".png"
		assert(image.save_png(file) == OK)
		arena.camera.size = original_size
		arena.camera.position = original_position

func run() -> void:
	capture = OS.get_cmdline_user_args().has("--capture")
	recording = OS.get_cmdline_user_args().has("--record")
	assert(not recording or capture)
	if recording: assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "frames/")) == OK)
	root.size = Vector2i(96, 96) if capture else Vector2i(1280, 720)
	if capture:
		root.borderless = true
		root.set_flag(Window.FLAG_NO_FOCUS, true)
		root.position = DisplayServer.screen_get_usable_rect().end - Vector2i(112, 112)
	var before := prefs()
	profile = "user://mobility_v9_capture_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	view = GAME.instantiate()
	root.add_child(view)
	arena = view.arena
	arena.set_physics_process(false)
	arena.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	arena.motion_assignments.setup(arena.anim, profile)
	assert(arena.switch_demo_class(3))
	arena._refresh_current_class_motion()
	arena.combo_audio.enabled = false
	arena.hero.position = Vector3(-2.2, 0, -29)
	arena.camera.position = arena.hero.position + arena.CAMERA_OFFSET
	if capture:
		view.buffer.size = Vector2i(1280, 720)
		view.buffer.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if view.desktop_graphics != null:
			view.desktop_graphics.choose(1, false)
			view._apply_desktop_graphics()
		view.buffer.size = Vector2i(1280, 720)
	await ticks(35, Vector3.ZERO, false)
	await ticks(90, direction, false, true)
	await still("01_caminar", "style/walk")
	await ticks(75, direction, false)
	await still("02_correr", "style/normal")
	await ticks(75, direction, false, false, 0.0, true)
	await still("03_runfast", "style/fast_run")
	await ticks(65, direction, true)
	await still("04_sprint", "style/sprint")
	var stop := false
	for i in 90:
		tick(Vector3.ZERO, false)
		if recording: await video_frame()
		if arena.last_clip.begins_with("style/brake_"):
			await ticks(7, Vector3.ZERO, false)
			if arena.last_clip.begins_with("style/brake_"):
				await still("05_frenar", arena.last_clip)
				stop = true
				break
	assert(stop, "No braking take reached")
	await ticks(110, Vector3.ZERO, false)
	assert(arena.last_clip == "Idle")
	assert(arena.actual_horizontal_speed < 0.05)
	arena.set_flight(true)
	await ticks(85, direction, false)
	await still("06_planear", "style/glide")
	await ticks(55, direction, true)
	await still("07_sprint_aereo", "style/boost")
	arena.set_flight(false)
	await ticks(235, Vector3.ZERO, false, false, -1.0)
	assert(not arena.flying and absf(arena.flight_height - arena.ground_level) < 0.05)
	assert(arena.last_clip == "Idle")
	assert(prefs() == before, "User settings changed during review")
	if FileAccess.file_exists(profile): DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	var suffix := String(RenderingServer.get_current_rendering_method()) if capture else "headless"
	var f := FileAccess.open(OUT + "gameplay-" + suffix + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"frames": frames, "transitions": transitions, "video_frames": frame_records, "preferences_unchanged": true}, "  "))
	f.close()
	print("MOBILITY V9 GAMEPLAY PASS | ", frames.size(), " movement stages; real native capture=", capture)
	quit(0)
