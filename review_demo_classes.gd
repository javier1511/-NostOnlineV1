extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
func _initialize():
	call_deferred("run")
func key(v:Node,k:int):
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=true
	v._unhandled_key_input(e)
func tick(a:Node,n:int):
	for f in range(n):
		a._physics_process(1.0/60.0)
		a.anim.advance(1.0/60.0)
func run():
	root.size=Vector2i(1280,720)
	var v=VIEW.instantiate();root.add_child(v)
	var a=v.arena
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var names:={}
	for i in range(5):
		key(v,KEY_C)
		assert(v.class_picker.visible)
		key(v,KEY_1+i)
		assert(not v.class_picker.visible and a.active_class_index==i+3)
		tick(a,1)
		v._refresh_native_interface()
		assert(v.hud_card.visible and v.hud_labels.title.text==a.active_class_name.to_upper())
		assert(v.hud_labels.energy.text.begins_with("ALMA"))
		names[a.active_class_name]=true
	assert(names.size()==5)
	var eternal:Dictionary=a.training_echoes[2]
	assert(eternal.immortal and eternal.hp==100)
	a.hero.position=eternal.node.position+Vector3(0,0,0.95)
	for iteration in range(4):
		for i in range(3):
			key(v,KEY_K)
		tick(a,200)
	assert(a.practice_hits==12 and eternal.hp==100.0 and eternal.body.visible)
	assert(eternal.total_received>100 and a.practice_resets==0)
	print("DEMO QA: five active classes via selector (stable IDs 3..7), soul HUD, eternal echo 12 contacts / ",eternal.total_received," total; never removed.")
	v.free()
	quit()
