extends SceneTree
## Pure presentation review: stationary and traversal imagery, no gameplay changes.
const VIEW=preload("res://arcade_view.tscn")
const FPS:=24.0
var folder:String
var capture:=false
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(1280,720)
	capture=OS.get_cmdline_user_args().has("--capture")
	folder=ProjectSettings.globalize_path("res://design/animation-lab/graphics-clarity")
	if capture:
		DirAccess.make_dir_recursive_absolute(folder);DirAccess.make_dir_recursive_absolute(folder.path_join("frames"))
	var view=VIEW.instantiate();root.add_child(view);await process_frame
	var a=view.arena;a.set_physics_process(false);a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	a.hero.position=Vector3(-13,0,-12);a.camera.position=a.hero.position+a.CAMERA_OFFSET
	for i in range(80):a.step_mobility(1.0/60.0,Vector3.ZERO,false,0.0);a.anim.advance(1.0/60.0)
	a.anim.play("Idle");a.anim.seek(0.45,true)
	assert(view.buffer.size==Vector2i(1280,720))
	if capture:await still("game-normal.png")
	a.camera_detail=true
	for i in range(80):a.step_mobility(1.0/60.0,Vector3.ZERO,false,0.0)
	a.anim.seek(0.45,true)
	if capture:await still("game-detail.png")
	var old_pos=a.hero.position;var old_class=a.active_class_index
	view._open_animation_lab();await process_frame
	var lab=view.animation_lab;lab.playing=false;lab.play_button.text="Reproducir";lab.select_clip("Idle")
	var grid:Vector2=lab.view.material.get_shader_parameter("logical_size")
	assert(grid.x>=160 and grid.y>=90 and absf(grid.x/grid.y-16.0/9.0)<0.03)
	for class_id in [3,4,5,6,7]:
		lab.select_class(class_id);lab.backdrop.select(0);lab.set_backdrop(0);lab.set_angle(35.0);lab.select_clip("Idle");lab._seek(0.42)
		for i in range(36):lab.avatar.sync(true)
		if capture:await still("class-%d-idle.png"%class_id)
		lab.select_clip("style/normal");lab._seek(0.32);if capture:await still("class-%d-walk.png"%class_id)
		await process_frame
	lab.select_class(3);lab.backdrop.select(2);lab.set_backdrop(2);lab.set_angle(0.0);lab.select_clip("Idle");lab._seek(0.42)
	if capture:await still("monk-front-dark.png")
	lab.set_angle(90.0);if capture:await still("monk-profile-dark.png")
	lab.set_angle(35.0);lab.select_clip("style/glide");lab._seek(0.4);if capture:await still("monk-glide.png")
	var count:=0
	if capture:
		for class_id in [3,4,7]:
			lab.select_class(class_id);lab.backdrop.select(0);lab.set_backdrop(0);lab.set_angle(35.0);lab.select_clip("style/normal")
			for i in range(48):
				lab._seek(fposmod(float(i)/FPS,lab.player.get_animation("style/normal").length)/lab.player.get_animation("style/normal").length)
				await process_frame;await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(folder.path_join("frames").path_join("%04d.png"%count));count+=1
	assert(a.hero.position==old_pos and a.active_class_index==old_class)
	view._close_animation_lab()
	print("GRAPHICS QA PASS | grid ",grid," | 5 characters | original arena preserved | video frames ",count)
	quit()
func still(name:String):
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name))
