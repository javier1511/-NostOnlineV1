extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
var a:Node
var v:Node
var rendering:=false
func _initialize(): call_deferred("run")
func key(k:int):
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=true
	v._unhandled_key_input(e)
func tick(n:int):
	for i in range(n):
		a._physics_process(1.0/60.0)
		a.anim.advance(1.0/60.0)
func capture(name:String):
	if not rendering:return
	await process_frame
	await RenderingServer.frame_post_draw
	var out=ProjectSettings.globalize_path("res://design/demo-almas/"+name+".png")
	assert(root.get_texture().get_image().save_png(out)==OK)
func run():
	rendering=OS.get_cmdline_user_args().has("--render-demo-b")
	root.size=Vector2i(1280,720)
	v=VIEW.instantiate()
	root.add_child(v)
	a=v.arena
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	assert(a.training_echoes.size()==21)
	for target in a.training_echoes:assert(target.immortal and target.hp==100.0)
	for i in range(18):
		var t:Dictionary=a.training_echoes[i+3]
		assert(t.immortal and t.hp==100.0 and t.sprite.texture!=null)
		assert(t.sprite.visible and t.body.visible)
	key(KEY_C)
	await capture("selector-b")
	root.size=Vector2i(640,360)
	await capture("selector-b-640")
	root.size=Vector2i(1280,720)
	key(KEY_4)
	a.hero.rotation.y=PI/4
	tick(1)
	key(KEY_1)
	tick(30)
	assert(a.soul_cast_remaining>0.0 and a.last_clip=="soul/communion" and a.soul_cast_fx.visible)
	var s=a.hero_skeleton
	var l:Vector3=s.get_bone_global_pose(s.find_bone("LeftHand")).origin
	var r:Vector3=s.get_bone_global_pose(s.find_bone("RightHand")).origin
	print("D POSE hands ",l," ",r," difference ",l.distance_to(r))
	await capture("pose-d-en-juego")
	tick(40)
	assert(a.soul_cast_remaining==0.0 and not a.soul_cast_fx.visible and a.effect>0.0)
	# Second actual cast, using the in-game detail camera.
	key(KEY_Z)
	tick(100)
	key(KEY_2)
	tick(30)
	assert(a.soul_cast_remaining>0.0 and a.soul_cast_fx.visible)
	await capture("pose-d-detalle")
	tick(80)
	key(KEY_Z)
	tick(75)
	for i in range(18):
		if i in [0,5,10,15]:
			key(KEY_C)
			key(KEY_5+int(i/5))
			assert(a.avatar_display.active)
		key(KEY_B)
		assert(a.selected_monster==i)
		tick(15)
		if rendering:
			await capture("bestiario-%02d" % (i+1))
		var t:Dictionary=a.training_echoes[i+3]
		var hits:int=a.practice_hits
		var total:float=t.total_received
		key(KEY_K)
		key(KEY_K)
		key(KEY_K)
		tick(200)
		assert(a.practice_hits-hits==3 and t.total_received>total and t.hp==100.0 and t.body.visible)
	print("DEMO B QA: 18 immortal monsters with art, 54 confirmed contacts, pose D and class menu pass.")
	v.free()
	quit()
