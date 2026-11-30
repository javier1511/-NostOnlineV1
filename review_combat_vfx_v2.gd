extends SceneTree
const VIEW = preload("res://arcade_view.tscn")
const CLOCK = preload("res://eclipse_combo.gd")
const FPS := 30
var render := false
var folder := ""
func _initialize() -> void:
	call_deferred("check_vfx")
func make_view() -> Node:
	var view = VIEW.instantiate()
	root.add_child(view)
	view.arena.set_physics_process(false)
	view.arena.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return view
func press(view: Node, key: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	view._unhandled_key_input(event)
func tick(arena: Node) -> void:
	arena._physics_process(1.0/FPS)
	arena.anim.advance(1.0/FPS)
func sequence_frames(arena: Node, pattern: String) -> int:
	# Account for the runtime clip override, not the old short J clip. Leave
	# the original minimum window and additional time for visual echoes to fade.
	var seconds := 0.0
	for stage in range(pattern.length()):
		var heavy := pattern[stage]=="K"
		seconds += CLOCK.HEAVY_TOTAL if heavy else (arena.combo.light_duration_override if arena.combo.light_duration_override>0.0 else float(CLOCK.LIGHT_TOTALS[stage]))
		seconds += CLOCK.HITSTOP_ACCENT if heavy or stage==pattern.length()-1 else CLOCK.HITSTOP_LIGHT
	return maxi(105,ceili((seconds+0.35)*FPS)+2)
func capture(name: String) -> void:
	if not render:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join(name+".png"))==OK)
func check_vfx() -> void:
	root.size = Vector2i(1280,720)
	render = OS.get_cmdline_user_args().has("--render-vfx")
	folder = ProjectSettings.globalize_path("res://review_combat_vfx_v2/captures")
	if render:
		DirAccess.make_dir_recursive_absolute(folder)
	for pattern in ["JJJ","JJK","JKJ","JKK","KJJ","KJK","KKJ","KKK"]:
		var view = make_view()
		var arena = view.arena
		for key in pattern:
			press(view,KEY_K if key=="K" else KEY_J)
		var hits := 0
		for f in range(sequence_frames(arena,pattern)):
			tick(arena)
			if arena.practice_hits>hits:
				hits = arena.practice_hits
				var event: Dictionary = arena.combo_fx.last_visual_event
				assert(event.kind=="combat" and event.stage==hits)
				assert(event.heavy==(pattern[hits-1]=="K"))
				assert(event.pattern==pattern.substr(0,hits) or event.pattern==pattern)
				if hits==3:
					assert(event.pattern==pattern)
					if pattern=="JJJ" or pattern=="KKJ":
						assert(arena.combat_echo.echoes.size()>0)
					for t in range(3):
						tick(arena)
					await capture(pattern)
		assert(hits==3)
		assert(arena.combo.phase=="idle")
		assert(arena.combat_echo.echoes.is_empty())
		print("VFX ",pattern," OK")
		view.free()
	var view = make_view()
	var arena = view.arena
	var fx = arena.combo_fx
	var target = arena.training_echoes[0].node.position
	arena.update_guard(true,1.0/FPS)
	assert(fx.guard_active and fx.guard_charges==2)
	for i in range(7):
		arena.update_guard(true,1.0/FPS)
		arena.advance_combo(1.0/FPS)
		arena.step_mobility(1.0/FPS,Vector3.ZERO,false,0.0)
		arena.anim.advance(1.0/FPS)
	await capture("guard_2")
	arena.receive_practice_pulse(target)
	assert(fx.last_visual_event.kind=="guard_block" and fx.guard_charges==1)
	for i in range(3):
		arena.advance_combo(1.0/FPS)
		arena.step_mobility(1.0/FPS,Vector3.ZERO,false,0.0)
		arena.anim.advance(1.0/FPS)
	await capture("guard_1")
	arena.receive_practice_pulse(target)
	assert(fx.last_visual_event.kind=="guard_break" and not fx.guard_active)
	for i in range(4):
		arena.advance_combo(1.0/FPS)
		arena.step_mobility(1.0/FPS,Vector3.ZERO,false,0.0)
		arena.anim.advance(1.0/FPS)
	await capture("guard_break")
	for i in range(61):
		arena.update_guard(false,1.0/FPS)
		arena.advance_combo(1.0/FPS)
		arena.step_mobility(1.0/FPS,Vector3.ZERO,false,0.0)
		arena.anim.advance(1.0/FPS)
	assert(arena.guard_charges==2 and fx.last_visual_event.kind=="guard_recharge")
	for i in range(4):
		arena.advance_combo(1.0/FPS)
	await capture("guard_recharge")
	view.free()
	for key in [KEY_Q,KEY_T]:
		view=make_view()
		arena=view.arena
		press(view,key)
		assert(arena.combo_fx.last_visual_event.kind==("time_slow" if key==KEY_Q else "time_stop"))
		for i in range(5):
			tick(arena)
		await capture("Q" if key==KEY_Q else "T")
		view.free()
	print("VFX QA: 24 contact events, eight signatures, echoes, guard stages and temporal seals verified.")
	quit()
