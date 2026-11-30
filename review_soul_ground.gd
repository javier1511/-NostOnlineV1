extends SceneTree
func _initialize():call_deferred("run")
func run():
	var v=load("res://arcade_view.tscn").instantiate()
	root.add_child(v)
	var a=v.arena
	a.set_physics_process(false)
	var key:=InputEventKey.new();key.physical_keycode=KEY_1;key.pressed=true
	a._unhandled_key_input(key)
	for i in range(20):a._physics_process(1.0/60.0)
	v._process(1.0/60.0)
	assert(a.soul_cast_remaining>0 and v.sanctuary_floor_mat.get_shader_parameter("soul_ground_active"))
	for n in a.soul_cast_fx.floor_fx_nodes:assert(not n.visible)
	for i in range(90):a._physics_process(1.0/60.0)
	v._process(1.0/60.0)
	assert(not v.sanctuary_floor_mat.get_shader_parameter("soul_ground_active"))
	print("D GROUND QA: mandala rendered directly by terrain shader; no overlapping floor meshes.")
	quit()
