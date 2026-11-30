extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
func _initialize():
	call_deferred("run_check")
func step(a: Node,n: int):
	for i in range(n):
		a._physics_process(1.0/60.0)
		a.anim.advance(1.0/60.0)
func key(view: Node, code: int):
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	view._unhandled_key_input(event)
func run_check():
	root.size=Vector2i(640,360)
	var v=VIEW.instantiate(); root.add_child(v)
	var a=v.arena
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	key(v,KEY_J); key(v,KEY_K); key(v,KEY_J)
	v._refresh_chain_widget()
	assert(v.chain_glyphs[0].text=="J" and v.chain_glyphs[1].text=="K" and v.chain_glyphs[2].text=="J")
	assert(a.combo_ui_state().states==["active","queued","queued"])
	step(a,12); v._refresh_chain_widget()
	assert(v.chain_glyphs[0].text=="J+")
	assert(a.combo_ui_state().states[0]=="confirmed")
	for f in range(160):
		if a.combo.phase=="idle":
			break
		step(a,1)
	v._refresh_chain_widget()
	assert(a.combo_ui_state().result and a.combo_ui_state().states==["confirmed","confirmed","confirmed"])
	assert(v.chain_glyphs[0].text=="J+" and v.chain_glyphs[1].text=="K+" and v.chain_glyphs[2].text=="J+")
	step(a,75); v._refresh_chain_widget()
	assert(v.chain_glyphs[0].text=="-" and v.chain_progress.value==0)
	a.hero.position=Vector3(16,0,16)
	key(v,KEY_K)
	step(a,21); v._refresh_chain_widget()
	assert(v.chain_glyphs[0].text=="K-" and a.combo_ui_state().states[0]=="miss")
	print("COMBO HUD QA: 3 queued slots, confirmed/missed states, completion and expiry; 640 layout.")
	v.free()
	quit()
