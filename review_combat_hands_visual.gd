extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
func _initialize() -> void:
	call_deferred("capture")
func capture() -> void:
	root.size=Vector2i(1280,720)
	var view=VIEW.instantiate()
	root.add_child(view)
	var arena=view.arena
	arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	assert(not arena.combat_hand_meshes.is_empty())
	var folder:=ProjectSettings.globalize_path("res://review_combat_hands/frames")
	DirAccess.make_dir_recursive_absolute(folder)
	# An empty lane avoids props and labels overlapping the avatar comparison.
	arena.hero.position=Vector3(-13.0,0.0,9.0)
	arena.hero.rotation.y=0.65
	view.ui_panel.visible=false
	view.ui_hud.visible=false
	view.ui_help.visible=false
	arena.camera.position=arena.hero.position+Vector3(4,2.4,5)
	arena.camera.look_at(arena.hero.position+Vector3.UP*1.25)
	arena.camera.size=1.65
	for clip in ["combo/echo1","combo/burst","combo/guard"]:
		arena.anim.play(clip)
		arena.anim.seek(arena.anim.get_animation(clip).length*0.38,true)
		arena.anim.advance(0.0)
		for closed in [false,true]:
			var title: String="Manos corregidas" if closed else "Manos anteriores"
			for i in range(arena.combat_hand_meshes.size()):
				arena.combat_hand_meshes[i].set_blend_shape_value(arena.combat_hand_shapes[i],1.0 if closed else 0.0)
			arena.hud.text="NOSTONLINE | REVISION VISUAL DEL MODELO\n"+title+"\nSolo modifica la silueta de las manos"
			await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(folder.path_join(clip.replace("/","_")+("-closed" if closed else "-open")+".png"))==OK)
	print("HAND VISUAL QA: comparisons captured")
	quit()
