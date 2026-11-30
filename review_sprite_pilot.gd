extends SceneTree
## Capture matched before/after visual samples of the original monk only.
const VIEW=preload("res://arcade_view.tscn")
var folder:String
var capture:=false
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(1280,720)
	capture=OS.get_cmdline_user_args().has("--capture")
	folder=ProjectSettings.globalize_path("res://design/animation-lab/sprite-pipeline")
	if capture:DirAccess.make_dir_recursive_absolute(folder.path_join("pilot-frames"))
	if capture:DirAccess.make_dir_recursive_absolute(folder.path_join("pilot-frames-v16"))
	var view=VIEW.instantiate();root.add_child(view);await process_frame
	var a=view.arena;a.set_physics_process(false);a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	a.hero.position=Vector3(-13,0,-12);a.camera.position=a.hero.position+a.CAMERA_OFFSET
	for i in range(80):a.step_mobility(1.0/60.0,Vector3.ZERO,false,0.0);a.anim.advance(1.0/60.0)
	a.anim.play("Idle");a.anim.seek(0.25,true);view.set_sprite_enabled(false)
	if capture:await still("pilot-game-before.png")
	view.set_sprite_enabled(true)
	assert(view.sprite_prototype.active,view.sprite_prototype.last_error)
	assert(view.sprite_prototype.manifest_version==2 and view.sprite_prototype.direction_keys.size()==24,"V24 assets were not selected")
	if capture:await still("pilot-game.png")
	a.camera_detail=true
	for i in range(80):a.step_mobility(1.0/60.0,Vector3.ZERO,false,0.0)
	a.anim.play("Idle");a.anim.seek(0.25,true);view.set_sprite_enabled(false)
	if capture:await still("pilot-detail-before.png")
	view.set_sprite_enabled(true)
	if capture:await still("pilot-detail.png")
	var old_pos=a.hero.position;var old_class=a.active_class_index
	view._open_animation_lab();await process_frame
	var lab=view.animation_lab
	lab.playing=false;lab.play_button.text="Reproducir";lab.select_class(3);lab.set_angle(45.0);lab.select_clip("Idle");lab._seek(0.0625)
	lab.set_sprite_enabled(false);if capture:await still("pilot-lab-before.png")
	lab.set_sprite_enabled(true);assert(lab.sprite_prototype.active,lab.sprite_prototype.last_error)
	if capture:await still("pilot-lab.png")
	for angle in [0,45,90,135,180,225,270,315]:
		lab.set_angle(float(angle));lab.select_clip("Idle");lab._seek(0.0625)
		assert(lab.sprite_prototype.active)
		if capture:await still("pilot-dir-%03d.png"%angle)
	if capture:
		for j in range(24):
			var angle:=15.0*float(j)
			lab.set_angle(angle);lab.select_clip("Idle");lab._seek(0.0625)
			await still("pilot-angle-%04d.png"%roundi(angle*10.0))
	var n:=0
	var movement_log:Array=[]
	if capture:
		lab.set_angle(45.0);lab.select_clip("style/normal")
		var duration:float=lab.player.get_animation("style/normal").length
		# Matched four-second orbit using the already-reviewed 16-direction
		# baseline; the 24-direction capture below uses the same phase and angle.
		lab.sprite_prototype.prefer_v24=false
		for i in range(96):
			lab.set_angle(45.0+180.0*float(i)/95.0);lab._seek(fposmod(float(i+72)/24.0,duration)/duration)
			assert(lab.sprite_prototype.manifest_version==2 and lab.sprite_prototype.direction_keys.size()==16)
			await process_frame;await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("pilot-frames-v16").path_join("%04d.png"%i))
		lab.sprite_prototype.prefer_v24=true
		# 3 s of one uninterrupted neutral walking loop, followed by a 4 s
		# continuous orbit. Earlier evidence jumped between camera angles.
		for i in range(168):
			var angle:=45.0 if i<72 else 45.0+180.0*float(i-72)/95.0
			lab.set_angle(angle);lab._seek(fposmod(float(i)/24.0,duration)/duration)
			assert(lab.sprite_prototype.manifest_version==2 and lab.sprite_prototype.direction_keys.size()==24)
			await process_frame;await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("pilot-frames").path_join("%04d.png"%n))
			movement_log.append({"frame":n,"sample":"lab_fixed" if i<72 else "lab_orbit","angle":angle,"active":lab.sprite_prototype.active,"direction":lab.sprite_prototype.displayed_direction,"atlas_frame":lab.sprite_prototype.displayed_frame})
			n+=1
	lab.select_clip("style/glide");assert(not lab.sprite_prototype.active)
	lab.select_clip("Idle");assert(lab.sprite_prototype.active)
	lab.select_class(4);assert(not lab.sprite_prototype.active)
	lab.select_class(3);assert(lab.sprite_prototype.active)
	assert(a.hero.position==old_pos and a.active_class_index==old_class)
	view._close_animation_lab()
	if capture:
		a.camera_detail=false
		a.hero.position=Vector3(-13,0,-12);a.camera.position=a.hero.position+a.CAMERA_OFFSET
		for i in range(120):
			a.step_mobility(1.0/120.0,Vector3(1,0,0),false,0.0);a.anim.advance(1.0/120.0)
		for i in range(72):
			var heading:=PI*0.5-PI*0.5*float(i)/71.0
			for subframe in range(5):
				a.step_mobility(1.0/120.0,Vector3(sin(heading),0,cos(heading)),false,0.0)
				a.anim.advance(1.0/120.0)
			view._sync_sprite_prototype()
			await process_frame;await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("pilot-frames").path_join("%04d.png"%n))
			movement_log.append({"frame":n,"sample":"game_curve","active":view.sprite_prototype.active,"direction":view.sprite_prototype.displayed_direction,"atlas_frame":view.sprite_prototype.displayed_frame,"clip":a.anim.current_animation})
			n+=1
		var log_file:=FileAccess.open(folder.path_join("pilot-motion.json"),FileAccess.WRITE)
		log_file.store_string(JSON.stringify(movement_log));log_file.close()
	print("SPRITE PILOT QA PASS: real game, directions, idle/walk, fallback, class switch, frames ",n)
	quit()
func still(name:String):
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name))
