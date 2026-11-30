extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
var a:Node
var v:Node
var render:=false
func _initialize():call_deferred("run")
func key(k:int):
	var e:=InputEventKey.new();e.physical_keycode=k;e.pressed=true
	v._unhandled_key_input(e)
func tick():
	a._physics_process(1.0/60.0)
	a.anim.advance(1.0/60.0)
func snap(folder:String,index:int):
	if not render:return
	await process_frame
	await RenderingServer.frame_post_draw
	var path:=ProjectSettings.globalize_path("res://design/demo-almas/"+folder)
	DirAccess.make_dir_recursive_absolute(path)
	assert(root.get_texture().get_image().save_png(path.path_join("%04d.png" % index))==OK)
func run():
	render=OS.get_cmdline_user_args().has("--render-proof")
	root.size=Vector2i(1280,720)
	v=VIEW.instantiate();root.add_child(v)
	a=v.arena
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	# Show a complete cast in the actual detail view.
	a.hero.position=Vector3(-7,0,-9)
	a.camera.position=a.hero.position+a.CAMERA_OFFSET
	a.hero.rotation.y=PI/4
	key(KEY_Z)
	for j in range(90):tick()
	key(KEY_1)
	for i in range(150):
		tick()
		if i%2==0:await snap("pose-d-frames",i/2)
	assert(a.soul_cast_remaining==0 and a.anim.has_animation("soul/communion"))
	key(KEY_Z)
	for j in range(80):tick()
	key(KEY_C);key(KEY_6)
	assert(a.avatar_display.active)
	for i in range(6):key(KEY_B)
	tick()
	var target:Dictionary=a.training_echoes[8]
	assert(target.monster_index==5 and target.immortal)
	var before:int=a.practice_hits
	for i in range(240):
		if i==12 or i==14 or i==16:key(KEY_J)
		if i==140 or i==142 or i==144:key(KEY_K)
		tick()
		if i%2==0:await snap("bestiary-proof-frames",i/2)
	assert(target.hp==100.0 and target.body.visible and target.total_received>0 and a.practice_hits>before)
	print("IMMORTAL VIDEO QA: ",a.practice_hits-before," confirmed; total ",target.total_received,", target integrity 100.")
	quit()
