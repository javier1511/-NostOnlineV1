extends SceneTree
## Playback and QA of original fantasy combo presentation. Optional 30fps frame
## capture; only in-game visuals and generated astral cue audio are collected.
const VIEW = preload("res://arcade_view.tscn")
const FPS := 30
var render := false
var frame_index := 0
var events: Array[Dictionary] = []
var chapters: Array[Dictionary] = []
var folder := ""

func _initialize() -> void:
	call_deferred("review")

func press(view: Node, key: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.pressed = true
	view._unhandled_key_input(e)

func display_frame() -> void:
	if not render:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(folder.path_join("frame_%04d.jpg"%frame_index),0.91)==OK)
	frame_index += 1

func review() -> void:
	root.size=Vector2i(1280,720)
	render=OS.get_cmdline_user_args().has("--render-quality-v4")
	folder=ProjectSettings.globalize_path("res://review_combo_quality_v4/frames")
	if render:
		DirAccess.make_dir_recursive_absolute(folder)
	var all_variants := {}
	var chapter_index := 0
	var count := 0
	for pattern in ["JJJ","JJK","JKJ","JKK","KJJ","KJK","KKJ","KKK"]:
		chapter_index+=1
		chapters.append({"pattern":pattern,"start_frame":frame_index})
		var view := VIEW.instantiate()
		root.add_child(view)
		var a = view.arena
		a.set_physics_process(false)
		a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var card := Label.new()
		card.position=Vector2(1000,20)
		card.text="Muestra %d/8 - %s" % [chapter_index,pattern]
		card.add_theme_font_size_override("font_size",18)
		card.add_theme_constant_override("outline_size",10)
		card.add_theme_color_override("font_outline_color",Color("151f2a"))
		view.add_child(card)
		for f in range(6):
			a._physics_process(1.0/FPS)
			a.anim.advance(1.0/FPS)
			await display_frame()
		for key in pattern:
			press(view,KEY_K if key=="K" else KEY_J)
		assert(a.combo.planned_pattern()==pattern)
		var hits := 0
		var saw_variant := false
		var expected_variant: String = "combo/finish_"+pattern
		for f in range(100):
			a._physics_process(1.0/FPS)
			a.anim.advance(1.0/FPS)
			if a.combo_visual_clip==expected_variant and a.anim.assigned_animation==expected_variant:
				saw_variant=true
				all_variants[expected_variant]=true
			if a.practice_hits>hits:
				hits=a.practice_hits
				count+=1
				assert(a.combo_audio.contact_events==hits)
				assert(a.combo_audio.last_contact.stage==hits)
				assert(a.anim.assigned_animation==a.combo_visual_clip)
				if a.combo.hitstop_remaining>0.0:
					assert(absf(a.anim.current_animation_position-a.combo.current_contact_time())<0.035,"Visual contact clock mismatch: "+pattern)
				if hits==3:
					assert(a.combo_audio.last_contact.key=="fin_"+pattern.to_lower())
					assert(a.combo_visual_clip==expected_variant)
				if render:
					events.append({"frame":frame_index,"key":a.combo_audio.last_contact.key})
			await display_frame()
			if hits==3 and not a.combo.is_executing() and a.combo.phase=="idle" and f>10:
				for i in range(9):
					a._physics_process(1.0/FPS)
					a.anim.advance(1.0/FPS)
					await display_frame()
				break
		assert(hits==3 and saw_variant,pattern)
		view.free()
		print("PRESENTATION ",pattern," OK")
	assert(count==24 and all_variants.size()==8)
	# Late but valid keyboard continuation must retain the presentation pose
	# without moving or locking locomotion; a miss never triggers audio.
	var view := VIEW.instantiate()
	root.add_child(view)
	var a = view.arena
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	press(view,KEY_J)
	for i in range(40):
		a._physics_process(1.0/60.0)
		a.anim.advance(1.0/60.0)
	assert(a.combo.phase=="chain_window" and a.combo_hold_pose)
	assert(a.combo_audio.contact_events==1 and a.combat_hand_weight>0.99)
	press(view,KEY_K)
	for i in range(67):
		a._physics_process(1.0/60.0)
		a.anim.advance(1.0/60.0)
	assert(a.practice_hits==2 and a.combo_audio.contact_events==2)
	a.hero.position=Vector3(15,0,15)
	press(view,KEY_J)
	for i in range(100):
		a._physics_process(1.0/60.0)
		a.anim.advance(1.0/60.0)
	assert(a.practice_hits==2 and a.combo_audio.contact_events==2)
	press(view,KEY_M)
	assert(not a.combo_audio.enabled)
	view.free()
	if render:
		var file:=FileAccess.open(folder.path_join("../events.json").simplify_path(),FileAccess.WRITE)
		file.store_string(JSON.stringify({"fps":FPS,"frames":frame_index,"events":events,"chapters":chapters}))
		file.close()
	print("COMBO QUALITY V4 QA: 8 visible variants, 24 audiovisual events, accurate hold, late continuation, miss/mute.")
	quit()

