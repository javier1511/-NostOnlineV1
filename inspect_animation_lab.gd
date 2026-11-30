extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var a=load("res://arena.tscn").instantiate()
	root.add_child(a)
	a.set_physics_process(false)
	for clip in a.anim.get_animation_list():
		var anim:Animation=a.anim.get_animation(clip)
		print("CLIP|",clip,"|",anim.length,"|",anim.loop_mode)
	quit()
