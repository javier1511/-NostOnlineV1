extends SceneTree

const MODEL = preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility.glb")
const CLIPS = ["monk_astral_sprint", "monk_walk_to_sprint_trans", "monk_sprint_brake_trans", "monk_flight_takeoff", "monk_flight_glide", "monk_flight_hover", "monk_flight_land"]

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	root.size = Vector2i(640,640)
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("152033")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b8c9e5")
	env.environment.ambient_light_energy = 1.0
	stage.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40,-20,0)
	key.light_energy = 2.1
	stage.add_child(key)
	var floor_mesh := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(8,0.1,8)
	floor_mesh.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("35445a")
	floor_mesh.material_override = m
	stage.add_child(floor_mesh)
	floor_mesh.position.y = -0.05
	var model := MODEL.instantiate() as Node3D
	stage.add_child(model)
	var anim := model.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.5
	cam.current = true
	var out := ProjectSettings.globalize_path("res://review_mobility")
	DirAccess.make_dir_recursive_absolute(out)
	var views := {"front":Vector3(0,1.25,6),"profile":Vector3(6,1.25,0),"iso":Vector3(4,4,4)}
	for clip in CLIPS:
		anim.play(clip)
		anim.seek(anim.get_animation(clip).length*0.45,true)
		anim.pause()
		model.position.y = 0.65 if clip in ["monk_flight_glide","monk_flight_hover","monk_flight_takeoff"] else 0.0
		for view in views:
			cam.position = views[view]
			cam.look_at(Vector3(0,1.1,0))
			await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			assert(im.save_png(out.path_join(clip+"_"+view+".png"))==OK)
	print("REVIEW: captured 21 frames")
	quit()
