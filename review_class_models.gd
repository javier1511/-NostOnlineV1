extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
var a:Node
var v:Node
var render:=false
var frame:=0
var arc_folder:="running-arc-frames"
func _initialize():call_deferred("run")
func key(k:int):
	var e:=InputEventKey.new();e.physical_keycode=k;e.pressed=true
	v._unhandled_key_input(e)
func snap(name:String):
	if not render:return
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	assert(image.save_png(ProjectSettings.globalize_path("res://design/demo-almas/"+name+".png"))==OK)
func tick(dir:=Vector3.ZERO,run_fast:=false):
	a.step_mobility(1.0/60.0,dir,run_fast,0.0)
	a.anim.advance(1.0/60.0)
func run():
	render=OS.get_cmdline_user_args().has("--render-models")
	root.size=Vector2i(1280,720)
	v=VIEW.instantiate();root.add_child(v)
	a=v.arena
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for i in range(4,8):
		a.hero.position=Vector3(-20,0,-10)
		a.camera.position=a.hero.position+a.CAMERA_OFFSET
		a.hero.rotation.y=PI/4
		key(KEY_C);key(KEY_1+i-3)
		assert(a.active_class_index==i and a.avatar_display.active)
		assert(a.avatar_display.mapping.size()==24 and a.avatar_display.mapping.count(-1)==0)
		a._physics_process(1.0/60.0)
		for j in range(18):tick()
		var target:Skeleton3D=a.avatar_display.target
		var arm:=target.find_bone("LeftArm")
		var initial:=target.get_bone_pose_rotation(arm)
		await snap("clase-b-%02d-frente" % (i+1))
		key(KEY_Z)
		for j in range(75):tick()
		await snap("clase-b-%02d-detalle" % (i+1))
		key(KEY_Z)
		for j in range(75):tick()
		var changed:=0.0
		for j in range(100):
			tick(Vector3(1,0,0),true)
			changed=maxf(changed,initial.angle_to(target.get_bone_pose_rotation(arm)))
			assert(target.get_bone_global_pose(arm).origin.is_finite())
			if j==75:
				await snap("clase-b-%02d-carrera" % (i+1))
		assert(changed>0.10)
		a.set_flight(true)
		for j in range(100):
			tick(Vector3(1,0,0),false)
			if j==48:await snap("clase-b-%02d-planeo" % (i+1))
		assert(a.avatar_display.active)
		for j in range(420):tick()
		assert(not a.flying)
		print("CLASS ",a.active_class_name,": 24 bones connected, motion active, flight returned.")
	if OS.get_cmdline_user_args().has("--classes-only"):
		v.free()
		quit()
		return
	# A complete curved Running Arc clip in the original game, on the selected B class.
	a.hero.position=Vector3(-25,0,-23)
	a.camera.position=a.hero.position+a.CAMERA_OFFSET
	key(KEY_F3)
	assert(a.use_running_arc)
	a._physics_process(1.0/60.0)
	if OS.get_cmdline_user_args().has("--arc-detail"):
		arc_folder="running-arc-detail-frames"
		key(KEY_Z)
		for j in range(75):tick()
	if render:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://design/demo-almas/"+arc_folder))
	for j in range(360):
		var angle:=float(j)*0.012 if j<180 else 2.16-float(j-180)*0.012
		tick(Vector3(sin(angle),0,cos(angle)),false)
		if render and j%2==0:
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://design/demo-almas/"+arc_folder+"/%04d.png" % frame))
			frame+=1
	for j in range(90):
		tick()
		if render and j%2==0:
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://design/demo-almas/"+arc_folder+"/%04d.png" % frame))
			frame+=1
	assert(a.last_clip=="Idle")
	print("RUNNING ARC CAPTURE: ",frame," frames; source clip active in class B.")
	v.free()
	quit()
