extends SceneTree

const FX = preload("res://fantasy_combat_presentation.gd")
const MODEL = preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.size = Vector2i(960, 540)
	var world := Node3D.new()
	root.add_child(world)
	var fx := FX.new()
	world.add_child(fx)
	var checks := 0
	for state in FX.STATES:
		for frame in range(61):
			var phase:=float(frame)/60.0
			fx.show_state(state, phase)
			assert(fx.active_state == state)
			var dissipated:bool=phase>=0.995 and state in ["soul_release","seal_bloom","shield_dissolve","guard_depleted","time_exit","time_frozen_exit","light_reaction","soul_fade"]
			dissipated=dissipated or (state=="soul_release" and 1.0-fx._smooth(phase)<0.020)
			if dissipated:
				assert(fx._mesh.get_surface_count()==0 and not fx._instance.visible)
			else:
				assert(fx._mesh.get_surface_count() == 1)
				assert(fx._instance.visible)
				assert(fx._mesh.get_aabb().size.length() > 0.10)
			checks += 1
	for charge in [0, 1, 2]:
		fx.show_state("shield_hold", 0.33, charge)
		assert(fx.active_charges == charge)
		assert(fx._mesh.get_aabb().size.length() > 0.10)
	fx.clear()
	assert(not fx._instance.visible and fx._mesh.get_surface_count() == 0)
	print("FANTASY FX PASS ", FX.STATES.size(), " states | ", checks, " phase samples | 3 charge counts | clear")
	if "--capture" in OS.get_cmdline_user_args():
		await _capture(world, fx)
	quit()


func _capture(world: Node3D, fx: Node3D) -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("172331")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c8d7df")
	env.environment.ambient_light_energy = 0.45
	world.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-57, -38, 0)
	world.add_child(light)
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(14, 0.1, 14)
	_mesh(world, floor_mesh, Vector3(0, -0.08, 0), Color("263846"))
	var disk_mesh := CylinderMesh.new()
	disk_mesh.top_radius = 1.38
	disk_mesh.bottom_radius = 1.38
	disk_mesh.height = 0.045
	_mesh(world, disk_mesh, Vector3(0, -0.0225, 0), Color("435e69"))
	var character := MODEL.instantiate()
	world.add_child(character)
	var anim := character.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	if anim.has_animation("Idle"):
		anim.play("Idle")
		anim.seek(0.5, true)
		anim.pause()
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.85
	world.add_child(camera)
	camera.position = Vector3(2.8, 2.7, 4.0)
	camera.look_at(Vector3(0, 0.82, 0))
	camera.current = true
	var output := ProjectSettings.globalize_path("res://design/animation-lab/combat-presentation/fx-previews")
	DirAccess.make_dir_recursive_absolute(output)
	for state in FX.STATES:
		fx.show_state(state, 0.50)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join(state + ".png"))
	print("FX CAPTURE PASS ", FX.STATES.size(), " images")


func _mesh(world: Node3D, mesh: Mesh, pos: Vector3, tint: Color) -> void:
	var instance := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(instance)
	instance.position = pos
