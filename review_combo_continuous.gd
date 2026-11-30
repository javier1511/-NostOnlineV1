extends SceneTree
## A single-scene presentation review using the regular keyboard and game clock.
## Optional rendered evidence preserves all movement, HUD changes and recovery.
const VIEW = preload("res://arcade_view.tscn")
const FPS := 30
const DELTA := 1.0/FPS
const TOTAL_FRAMES := 450

var render := false
var folder := ""
var frame_index := 0
var previous_audio_count := 0
var events: Array[Dictionary] = []
var milestones: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("review")

func key(view: Node, code: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	view._unhandled_key_input(event)

func set_movement_key(code: int, held: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = held
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func mark(label: String) -> void:
	milestones.append({"frame":frame_index,"label":label})

func tick(arena: Node) -> void:
	arena._physics_process(DELTA)
	arena.anim.advance(DELTA)
	var audio_count: int = arena.combo_audio.contact_events
	if audio_count > previous_audio_count:
		assert(audio_count==previous_audio_count+1,"Expected one audiovisual event at this frame")
		assert(audio_count==arena.practice_hits,"Audio and confirmed game event differ")
		events.append({"frame":frame_index,"key":arena.combo_audio.last_contact.key})
		previous_audio_count=audio_count
	if render:
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("frame_%04d.jpg"%frame_index),0.89)==OK)
	frame_index+=1

func wait_frames(arena: Node, count: int) -> void:
	for i in range(count):
		await tick(arena)

func play_sequence(view: Node, arena: Node, pattern: String, expected_count: int) -> void:
	mark("Cadena "+pattern)
	for code in pattern:
		key(view,KEY_K if code=="K" else KEY_J)
	assert(arena.combo.planned_pattern()==pattern)
	var completed := false
	for i in range(100):
		await tick(arena)
		if arena.practice_hits==expected_count and arena.combo.phase=="idle":
			completed=true
			break
	assert(completed,"The sequence did not reach idle with the expected confirmed events")
	assert(arena.combo.last_chain_pattern==pattern)
	mark("Vuelta a reposo "+pattern)

func review() -> void:
	root.size=Vector2i(1280,720)
	render=OS.get_cmdline_user_args().has("--render-combo-continuous")
	folder=ProjectSettings.globalize_path("res://review_combo_continuous/frames")
	if render:
		DirAccess.make_dir_recursive_absolute(folder)
	var view := VIEW.instantiate()
	root.add_child(view)
	var arena: Node=view.arena
	arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var scene_id: int=arena.get_instance_id()
	mark("Escena en reposo")
	await wait_frames(arena,18)
	await play_sequence(view,arena,"JJJ",3)
	await wait_frames(arena,20)
	var start_position: Vector3=arena.hero.position
	var second_target: Node3D=arena.training_echoes[1].node
	mark("Desplazamiento continuo")
	set_movement_key(KEY_W,true)
	for i in range(100):
		await tick(arena)
		if arena.hero.position.distance_to(second_target.position)<1.15:
			break
	set_movement_key(KEY_W,false)
	await wait_frames(arena,10)
	assert(arena.hero.position.distance_to(start_position)>3.0,"No displacement from normal movement input")
	assert(arena.hero.position.distance_to(second_target.position)<1.35,"Second training prop not in view range")
	mark("Foco temporal Q")
	key(view,KEY_Q)
	await wait_frames(arena,15)
	assert(arena.combo.slow_remaining>2.5,"Temporal presentation was not activated")
	await play_sequence(view,arena,"JKK",6)
	await wait_frames(arena,28)
	assert(arena.combo_audio.contact_events==6 and events.size()==6)
	assert(arena.get_instance_id()==scene_id,"Continuous review changed scene instance")
	assert(arena.combo.phase=="idle")
	mark("Retorno a desplazamiento")
	set_movement_key(KEY_S,true)
	await wait_frames(arena,46)
	set_movement_key(KEY_S,false)
	mark("Reposo final")
	while frame_index<TOTAL_FRAMES:
		await tick(arena)
	assert(frame_index==TOTAL_FRAMES)
	assert(arena.combo.slow_remaining<=0.0,"Temporal mode failed to recover")
	assert(arena.actual_horizontal_speed<0.05,"Final pose did not settle")
	assert(arena.practice_hits==6)
	assert(arena.health>0.0)
	if render:
		var file:=FileAccess.open(folder.path_join("../events.json").simplify_path(),FileAccess.WRITE)
		file.store_string(JSON.stringify({"fps":FPS,"frames":frame_index,"events":events,"milestones":milestones,"single_scene":true}))
		file.close()
	print("CONTINUOUS PRESENTATION QA: ",frame_index," frames, single scene, 2 chains / 6 events, 2 travel segments, Q recovered, final idle.")
	view.free()
	quit()
