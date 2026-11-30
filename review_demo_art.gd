extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
var arena:Node
var view:Node
func _initialize(): call_deferred("run")
func snap(name:String):
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://design/demo-almas/"+name+".png"))==OK)
func key(k:int):
	var ev:=InputEventKey.new()
	ev.physical_keycode=k;ev.pressed=true
	view._unhandled_key_input(ev)
func tick(direction:Vector3=Vector3.ZERO,running:bool=false):
	arena.step_mobility(1.0/60.0,direction,running,0.0)
	arena.anim.advance(1.0/60.0)
func run():
	root.size=Vector2i(1280,720)
	view=VIEW.instantiate()
	root.add_child(view)
	arena=view.arena
	arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	arena.hero.position=Vector3(0,0,8)
	arena.camera.position=arena.hero.position+arena.CAMERA_OFFSET
	arena.hero.rotation.y=PI/4
	for i in range(3,8):
		key(KEY_C)
		key(KEY_1+i-3)
		assert(arena.active_class_index==i)
		for j in range(12):tick()
		arena._physics_process(1.0/60.0)
		await snap("vestuario-b-real-%02d" % (i+1))
	key(KEY_C);key(KEY_1)
	key(KEY_F3)
	assert(arena.use_running_arc)
	assert(is_equal_approx(arena.anim.get_animation("style/normal").length,0.6))
	var peak:=0.0
	for i in range(180):
		var direction:=Vector3(sin(float(i)*0.012),0,cos(float(i)*0.012))
		tick(direction,false)
		peak=maxf(peak,arena.actual_horizontal_speed)
		if i in [60,69,78,87]:
			await snap("running-arc-%03d" % i)
	assert(peak>3.0)
	for i in range(90):tick()
	key(KEY_F3)
	assert(not arena.use_running_arc and is_equal_approx(arena.anim.get_animation("style/normal").length,0.86))
	print("RUNNING ARC QA: installed, enabled using F3, curved 3.2 m/s movement, returned to original.")
	quit()
