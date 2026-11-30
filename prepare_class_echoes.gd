extends SceneTree
const ARENA=preload("res://arena.tscn")
func _initialize():call_deferred("run")
func run():
	var a=ARENA.instantiate()
	root.add_child(a)
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var buffer:=SubViewport.new()
	buffer.size=Vector2i(128,128)
	buffer.transparent_bg=true
	buffer.own_world_3d=true
	buffer.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(buffer)
	var stage:=Node3D.new()
	buffer.add_child(stage)
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-50,-40,0);light.light_energy=1.25
	stage.add_child(light)
	var cam:=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=2.35
	stage.add_child(cam);cam.current=true
	var out:=ProjectSettings.globalize_path("res://assets/demo-almas/class_echoes")
	DirAccess.make_dir_recursive_absolute(out)
	for index in range(4,8):
		assert(a.switch_demo_class(index) and a.avatar_display.active)
		a.anim.play("style/normal")
		a.anim.seek(0.22,true)
		a.avatar_display.idle_weight=0.0
		a.avatar_display.sync(false)
		var source:Skeleton3D=a.avatar_display.target
		var render_model:=a.avatar_display.model.duplicate() as Node3D
		stage.add_child(render_model)
		var destination:Skeleton3D=render_model.find_children("*","Skeleton3D",true,false)[0]
		for i in range(source.get_bone_count()):
			destination.set_bone_pose_rotation(i,source.get_bone_pose_rotation(i))
			destination.set_bone_pose_position(i,source.get_bone_pose_position(i))
		destination.force_update_all_bone_transforms()
		for angle in range(8):
			var t:=float(angle)*PI/4
			cam.position=Vector3(sin(t)*3.0,3.25,cos(t)*3.0)
			cam.look_at(Vector3.UP*0.85)
			await process_frame
			await RenderingServer.frame_post_draw
			var im:=buffer.get_texture().get_image()
			assert(im.save_png(out.path_join("echo_%02d_%d.png" % [index+1,angle]))==OK)
		stage.remove_child(render_model);render_model.queue_free()
	print("Class-specific original mesh echoes: 32.")
	quit()
