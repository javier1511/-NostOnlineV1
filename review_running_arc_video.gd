extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
var a:Node
var v:Node
func _initialize():call_deferred("run")
func key(k:int):
	var e:=InputEventKey.new();e.physical_keycode=k;e.pressed=true
	v._unhandled_key_input(e)
func tick(d:=Vector3.ZERO):
	a.step_mobility(1.0/60.0,d,false,0.0)
	a.anim.advance(1.0/60.0)
func run():
	root.size=Vector2i(1280,720)
	v=VIEW.instantiate();root.add_child(v)
	a=v.arena;a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	a.hero.position=Vector3(-25,0,-23)
	a.camera.position=a.hero.position+a.CAMERA_OFFSET
	key(KEY_C);key(KEY_8)
	key(KEY_F3)
	a._physics_process(1.0/60.0)
	var detail:=OS.get_cmdline_user_args().has("--detail")
	var folder:=ProjectSettings.globalize_path("res://design/demo-almas/running-arc-detail-frames" if detail else "res://design/demo-almas/running-arc-frames")
	DirAccess.make_dir_recursive_absolute(folder)
	if detail:key(KEY_Z)
	for i in range(80):tick()
	var seen_start:=false
	var seen_stop:=false
	var seen_right:=false
	var seen_left:=false
	var frame:=0
	for i in range(450):
		var t:=float(i-180)
		var angle:=float(i)*0.012 if i<180 else 2.16-t*0.012
		var dir:=Vector3(sin(angle),0,cos(angle)) if i<360 else Vector3.ZERO
		tick(dir)
		seen_start=seen_start or a.anim.current_animation.begins_with("style/arc_start")
		seen_stop=seen_stop or a.anim.current_animation.begins_with("style/arc_brake")
		seen_right=seen_right or a.anim.current_animation=="style/running_arc_right"
		seen_left=seen_left or (a.anim.current_animation=="style/normal" and a.use_running_arc)
		if i%2==0:
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("%04d.png" % frame))
			frame+=1
	assert(seen_start and seen_stop and seen_right and seen_left and a.last_clip=="Idle")
	print("RUNNING ARC VIDEO: ",frame," frames, both original/mirror directions, start and stop verified.")
	quit()
