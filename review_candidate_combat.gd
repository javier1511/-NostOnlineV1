extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
const FPS:=30
func _initialize() -> void:
	call_deferred("capture")
func press_key(view: Node,code: int) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	view._unhandled_key_input(event)
func capture() -> void:
	root.size=Vector2i(1280,720)
	var view=VIEW.instantiate()
	root.add_child(view)
	var arena=view.arena
	var candidate: AnimationLibrary = load("res://assets/characters/eclipse-monk/combat/catalog_stage_actions.res")
	var current: AnimationLibrary = arena.anim.get_animation_library("combo")
	for name in candidate.get_animation_list():
		if current.has_animation(name): current.remove_animation(name)
		current.add_animation(name,candidate.get_animation(name).duplicate(true))
	arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var render:=OS.get_cmdline_user_args().has("--render-candidate")
	var folder:=ProjectSettings.globalize_path("res://review_candidate_combat/frames")
	if render:
		DirAccess.make_dir_recursive_absolute(folder)
	var target=arena.training_echoes[0]
	# Exercise the legacy recharge branch explicitly; public demo targets are immortal.
	target.immortal=false
	var start_clock: float=target.clock
	var frozen_at:=Vector3.ZERO
	var clips:={}
	var slow_tested:=false
	var stop_tested:=false
	for frame in range(260):
		match frame:
			3: press_key(view,KEY_Q)
			35,36,37: press_key(view,KEY_K)
			34:
				var elapsed:float=target.clock-start_clock
				assert(elapsed>0.40 and elapsed<0.58,"World advancement should be near 28 percent")
				slow_tested=true
			120:
				assert(arena.practice_hits==3 and target.hp==31.0,"KKK must connect three distinct heavy stages")
			150:
				assert(arena.combo.slow_remaining<=0)
				frozen_at=target.node.position
				press_key(view,KEY_T)
				assert(arena.combo.time_stop_remaining>2.0)
			168,169,170: press_key(view,KEY_J)
		arena._physics_process(1.0/FPS)
		arena.anim.advance(1.0/FPS)
		clips[arena.last_clip]=true
		if arena.combo.time_stop_remaining>0:
			assert(target.node.position.distance_to(frozen_at)<0.0001)
			stop_tested=true
		if render:
			await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(folder.path_join("frame_%04d.jpg"%frame),0.90)==OK)
	assert(slow_tested and stop_tested and arena.practice_hits==6)
	for clip in ["combo/heavy1","combo/heavy2","combo/burst","combo/echo1","combo/echo2","combo/echo3"]:
		assert(clips.has(clip),"Missing combo clip "+clip)
	assert(arena.combo.slow_remaining<=0 and arena.combo.time_stop_remaining<=0)
	print("CANDIDATE QA: KKK then JJJ; six contacts, distinct heavy stages, 28% time rate, full stop and restoration.")
	quit()

