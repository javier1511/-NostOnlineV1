extends SceneTree
## Integrated game test and real arcade capture of original astral chains.
const VIEW=preload("res://arcade_view.tscn")
const FPS := 30
func _initialize() -> void:
	call_deferred("capture")
func press_key(view: Node, code: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	view._unhandled_key_input(e)
func capture() -> void:
	root.size = Vector2i(1280,720)
	var view = VIEW.instantiate()
	root.add_child(view)
	var arena = view.arena
	arena.set_physics_process(false)
	arena.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var folder := ProjectSettings.globalize_path("res://review_combo/frames")
	var render := OS.get_cmdline_user_args().has("--render-combo")
	if render:
		DirAccess.make_dir_recursive_absolute(folder)
	assert(arena.training_echoes.size()==21)
	var target: Dictionary = arena.training_echoes[0]
	# Exercise the legacy recharge branch explicitly; public demo targets are immortal.
	target.immortal=false
	var frozen_at := Vector3.ZERO
	var sentinel_at := Vector3.ZERO
	var freeze_observed := false
	var frozen_hits_before := 0
	var frozen_hits_after := 0
	var hitstop_seen := false
	var seen_first_chain := false
	var seen_freeze_end := false
	var phases := {}
	for frame in range(225):
		match frame:
			12,19,33,94,102,170:
				press_key(view,KEY_J)
			116:
				press_key(view,KEY_K)
			76:
				assert(arena.practice_hits==3 and target.hp==58.0,"First full chain must land three contact hits")
				seen_first_chain = true
				frozen_at = target.node.position
				sentinel_at = arena.sentinel.position
				frozen_hits_before = arena.practice_hits
				press_key(view,KEY_T)
				assert(arena.combo.time_stop_remaining > 2.0)
		arena._physics_process(1.0/FPS)
		arena.anim.advance(1.0/FPS)
		phases[arena.last_clip] = true
		hitstop_seen = hitstop_seen or arena.combo.hitstop_remaining>0.0
		if arena.combo.time_stop_remaining > 0.0:
			freeze_observed = true
			assert(target.node.position.distance_to(frozen_at)<0.0001,"World echo moved during time stop")
			assert(arena.sentinel.position.distance_to(sentinel_at)<0.0001,"Sentinel moved during time stop")
			frozen_hits_after = arena.practice_hits
		elif freeze_observed and not seen_freeze_end:
			seen_freeze_end = true
			assert(frozen_hits_after>=frozen_hits_before+2,"Player must be able to chain actions with world frozen")
		if render:
			await process_frame
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			assert(image.save_jpg(folder.path_join("frame_%04d.jpg" % frame),0.90)==OK)
	assert(seen_first_chain and freeze_observed and seen_freeze_end and hitstop_seen)
	assert(arena.practice_hits==7 and arena.practice_resets==1,"Two chains and a final contact must deactivate a practice automaton")
	assert(target.hp == 100.0 and target.body.visible,"Training echo must reappear after temporal effect ends")
	assert(arena.combo.time_stop_remaining <= 0.0 and arena.combo.time_stop_cooldown>0.0)
	for clip in ["combo/echo1","combo/echo2","combo/echo3","combo/burst","combo/time_stop"]:
		assert(phases.has(clip),"Missing gameplay gesture: "+clip)
	# An out-of-range action must not connect, recharge Ritmo or trigger hitstop.
	arena.hero.position = Vector3(20,0,20)
	arena.velocity = Vector3.ZERO
	var meter_before: float = arena.combo.meter
	press_key(view,KEY_J)
	for i in range(30):
		arena._physics_process(1.0/FPS)
		arena.anim.advance(1.0/FPS)
		assert(arena.combo.hitstop_remaining==0.0)
	assert(arena.practice_hits==7 and is_equal_approx(arena.combo.meter,meter_before),"Miss must not grant contact or charge")
	print("COMBO QA: JJJ and JJK, 7 contact hits, 1 reset; target held during 2.4s stop; out-of-range action grants no charge or hitstop.")
	quit()
