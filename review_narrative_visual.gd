extends SceneTree
## Render original narrative pose previews in the existing pixel-art laboratory.
const VIEW = preload("res://arcade_view.tscn")
const NARRATIVE = preload("res://narrative_movement_library.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280,720)
	var view = VIEW.instantiate()
	root.add_child(view)
	NARRATIVE.install(view.arena.anim)
	view._open_animation_lab()
	await process_frame
	var lab = view.animation_lab
	lab.playing = false
	if OS.get_cmdline_user_args().has("--listen-centinela"):
		lab.select_class(7)
		lab.select_clip("narrative/listen")
		lab.set_angle(27.0)
		var listen_folder := ProjectSettings.globalize_path("res://design/animation-lab/listen-centinela")
		DirAccess.make_dir_recursive_absolute(listen_folder)
		var version := "after" if OS.get_cmdline_user_args().has("--after") else "before"
		for i in range(13):
			lab._seek(float(i)/12.0)
			await process_frame
			await RenderingServer.frame_post_draw
			var listen_image := root.get_texture().get_image().get_region(Rect2i(520,140,550,380))
			var listen_result := listen_image.save_png(listen_folder.path_join("%s_%02d.png" % [version,i]))
			assert(listen_result == OK)
		view._close_animation_lab()
		print("LISTEN VISUAL PASS: ",version," 13 phases")
		quit(0)
		return
	lab.select_class(3)
	lab.set_angle(27.0)
	var folder := ProjectSettings.globalize_path("res://design/animation-lab/narrative-previews")
	DirAccess.make_dir_recursive_absolute(folder)
	for id in NARRATIVE.LABELS:
		lab.select_clip("narrative/"+id)
		for phase in [0.25,0.5,0.75]:
			lab._seek(phase)
			await process_frame
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var cropped := image.get_region(Rect2i(470,135,660,392))
			var result := cropped.save_png(folder.path_join(id+"_"+str(int(phase*100))+".png"))
			assert(result == OK)
	view._close_animation_lab()
	print("NARRATIVE VISUAL PASS: ",NARRATIVE.LABELS.size()," clips x 3 phases")
	quit(0)
