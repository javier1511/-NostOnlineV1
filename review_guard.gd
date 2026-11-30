extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
const FPS:=30
func _initialize() -> void:
	call_deferred("capture")
func capture() -> void:
	root.size=Vector2i(1280,720)
	var view=VIEW.instantiate()
	root.add_child(view)
	var arena=view.arena
	arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var render:=OS.get_cmdline_user_args().has("--render-guard")
	var folder:=ProjectSettings.globalize_path("res://review_guard/frames")
	if render:
		DirAccess.make_dir_recursive_absolute(folder)
	var target=arena.training_echoes[0]
	assert(arena.guard_charges==2)
	for frame in range(300):
		var held:=frame<165 or frame>=231
		arena.update_guard(held,1.0/FPS)
		arena.advance_combo(1.0/FPS)
		arena.step_mobility(1.0/FPS,Vector3.ZERO,false,0.0)
		arena.anim.advance(1.0/FPS)
		if frame==60:
			assert(arena.practice_blocks==1 and arena.health==100 and arena.guard_charges==1)
			assert(arena.last_clip=="combo/guard1")
		if frame==114:
			assert(arena.practice_blocks==2 and arena.health==100 and arena.guard_charges==0)
			assert(arena.last_clip=="combo/guard2")
		if frame==160:
			assert(arena.practice_blocks==2 and arena.health==92 and arena.practice_received==1)
		if frame==227:
			assert(arena.guard_charges==2,"Both charges must regenerate after release")
		if render:
			arena.hud.text="NOSTONLINE | GUARDIA DE PRUEBA\nVida: %d/100 | Bloqueos: %d | Impactos: %d\n%s\n%s\n%s" % [arena.health,arena.practice_blocks,arena.practice_received,arena.combo_status_text(),"G mantenida" if held else "G liberada",arena.message]
			await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(folder.path_join("frame_%04d.jpg"%frame),0.90)==OK)
	assert(arena.practice_blocks>=3,"Guard must block again after release and refill")
	assert(arena.guard_charges<2)
	print("GUARD QA: exactly two blocks while held, third hits, 2s release refills, renewed block works.")
	quit()
