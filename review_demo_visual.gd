extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
func _initialize():
	call_deferred("capture")
func snap(folder:String,name:String):
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join(name+".png"))==OK)
func capture():
	root.size=Vector2i(1280,720)
	var view=VIEW.instantiate();root.add_child(view)
	var a=view.arena
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var folder=ProjectSettings.globalize_path("res://design/demo-almas")
	DirAccess.make_dir_recursive_absolute(folder)
	a._physics_process(1.0/60.0)
	view._open_class_picker()
	await snap(folder,"selector-1280")
	root.size=Vector2i(640,360)
	await process_frame
	await snap(folder,"selector-640")
	root.size=Vector2i(1280,720)
	view._select_class(7)
	a.hero.position=a.training_echoes[2].node.position+Vector3(0,0,1.0)
	a.camera.position=a.hero.position+a.CAMERA_OFFSET
	for i in range(35):
		a._physics_process(1.0/60.0)
		a.anim.advance(1.0/60.0)
	await snap(folder,"centinela-eco-eterno")
	view.free()
	quit()
