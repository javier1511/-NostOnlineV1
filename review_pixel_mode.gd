extends SceneTree
func _initialize():call_deferred("check")
func key(v:Node,code:Key):
	var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=true
	v._unhandled_key_input(e)
func check():
	root.size=Vector2i(1280,720)
	var v=load("res://arcade_view.tscn").instantiate()
	root.add_child(v);await process_frame
	assert(v.isometric_mode and v.buffer.size==Vector2i(1280,720))
	key(v,KEY_F4);key(v,KEY_P)
	assert(v.isometric_mode and v.display.material.shader==preload("res://isometric_present.gdshader"))
	# Private legacy comparison remains reproducible, not exposed to players.
	v.set_presentation_style(1,false)
	assert(v.stable_pixels and v.buffer.size==Vector2i(1280,720))
	v.set_presentation_style(2,false)
	assert(not v.stable_pixels and v.buffer.size==Vector2i(640,360))
	v.set_presentation_style(0,false)
	assert(v.isometric_mode and v.buffer.size==Vector2i(1280,720))
	print("3D PRESENTATION QA: native-only controls; private archival render comparison works.")
	v.free()
	quit()
