extends SceneTree
const VIEW = preload("res://arcade_view.tscn")
func _initialize() -> void:
	call_deferred("capture")
func capture() -> void:
	root.size = Vector2i(1280,720)
	var v=VIEW.instantiate()
	root.add_child(v)
	v.arena.set_physics_process(false)
	v.arena.camera.size = 5.3
	v.arena.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in ["style/normal","style/sprint","style/takeoff","style/takeoff_run","style/glide","style/boost_entry","style/boost","style/boost_exit","style/land","style/land_run"]:
		v.arena.hero.position.y=2.0 if clip in ["style/glide","style/boost","style/takeoff","style/takeoff_run","style/boost_entry","style/boost_exit"] else 0.0
		v.arena.camera.position=v.arena.hero.position+v.arena.CAMERA_OFFSET
		v.arena.anim.play(clip)
		v.arena.anim.advance(0.0)
		v.arena.anim.seek(v.arena.anim.get_animation(clip).length*0.43,true)
		v.arena.hud.text="NOSTONLINE | PIXEL ARCADE\n"+clip
		for i in range(4):
			await process_frame
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://arcade_"+clip.replace("/","_")+".png"))
	quit()
