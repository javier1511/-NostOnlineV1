extends "res://review_mannequin_character.gd"
## Isolated studio renderer of the original abstract astral presentation states.
const STATE_LIBRARY = preload("res://fantasy_combat_state_library.gd")
const PRESENTATION = preload("res://fantasy_combat_presentation.gd")
const STATE_HUD = preload("res://fantasy_combat_preview_hud.gd")
const ASTRAL_OUTPUT = "res://design/animation-lab/astral-gif-library/personaje"
const ASTRAL_FRAME_SIZE := Vector2i(640, 672)
const STATE_ITEMS = [
	["soul_gather", "Canalización del alma", "Luz dorada, partículas y glifo circular se reúnen gradualmente"],
	["soul_hold", "Resonancia del alma", "Aura dorada sostenida con partículas en circulación"],
	["soul_release", "Dispersión luminosa", "El ornamento luminoso se expande y desvanece serenamente"],
	["seal_bloom", "Apertura del sello astral", "Glifo ornamental y cristales luminosos emergen alrededor del maniquí"],
	["shield_appear", "Aparición del escudo mágico", "Aura de protección cian que aparece progresivamente"],
	["shield_hold", "Aura protectora activa", "Aura protectora estable con movimiento circular luminoso"],
	["shield_dissolve", "Disolución del escudo mágico", "El resplandor protector y sus ornamentos se desvanecen"],
	["guard_confirm", "Confirmación del aura", "Destello ornamental de estado confirmado"],
	["guard_depleted", "Aura agotada", "El resplandor protector mengua y la postura se relaja"],
	["guard_recharge", "Renovación del aura", "Retorno progresivo del resplandor protector"],
	["time_enter", "Entrada al eco temporal", "Anillos y marcas temporales aparecen con luz violeta"],
	["time_hold", "Suspensión temporal astral", "Anillos decorativos y puntos de luz sostienen el eco temporal"],
	["time_frozen", "Instante cristalizado", "Cristales y anillos de luz rodean la postura suspendida"],
	["time_exit", "Regreso al presente", "Los ornamentos temporales se disuelven gradualmente"],
	["light_reaction", "Respuesta a un pulso de luz", "Gesto expresivo acompañado por ondas de luz"],
	["soul_fade", "Luz del alma menguante", "Las partículas y el resplandor astral disminuyen"],
	["soul_restore", "Recomposición del alma", "El resplandor vuelve progresivamente con una postura serena"]
]

func run() -> void:
	var preview := OS.get_cmdline_user_args().has("--preview")
	var output := ProjectSettings.globalize_path(ASTRAL_OUTPUT)
	DirAccess.make_dir_recursive_absolute(output.path_join("frames"))
	var stage := SubViewport.new()
	stage.size = ASTRAL_FRAME_SIZE
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var world := Node3D.new()
	stage.add_child(world)
	_create_studio(world)
	_frame_astral_studio(world)
	source_model = MODEL.instantiate() as Node3D
	world.add_child(source_model)
	rig = source_model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var player := source_model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	STATE_LIBRARY.install(player)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for mesh in source_model.find_children("*", "MeshInstance3D", true, false):
		mesh.hide()
	_create_mannequin(world)
	var effects := PRESENTATION.new() as Node3D
	world.add_child(effects)
	await process_frame
	var manifest := {
		"items": [],
		"render_size": [ASTRAL_FRAME_SIZE.x, ASTRAL_FRAME_SIZE.y],
		"fps": FPS, "studio_revision": 2,
		"source": "NostOnline original abstract astral visual states and studio mannequin"
	}
	var chosen: Array = STATE_ITEMS
	if preview:
		chosen = [STATE_ITEMS[1], STATE_ITEMS[3], STATE_ITEMS[5], STATE_ITEMS[12]]
	for item in chosen:
		var id: String = item[0]
		var clip_name := "fantasy_combat/" + id
		assert(player.has_animation(clip_name), "Unknown astral state: " + clip_name)
		var clip := player.get_animation(clip_name)
		var looped := clip.loop_mode == Animation.LOOP_LINEAR
		var frame_count := maxi(3, ceili(clip.length * FPS))
		var folder := output.path_join("frames").path_join(id)
		DirAccess.make_dir_recursive_absolute(folder)
		player.stop()
		player.play(clip_name)
		player.advance(0.0)
		for frame in range(1 if preview else frame_count):
			var phase := 0.52 if preview else float(frame) / float(frame_count if looped else frame_count-1)
			player.seek(minf(phase*clip.length,clip.length-0.00001),true)
			source_model.position = Vector3.ZERO
			rig.force_update_all_bone_transforms()
			_sync_mannequin()
			effects.show_state(id, phase, STATE_HUD.charges_for_state(id,phase))
			await process_frame
			await RenderingServer.frame_post_draw
			var image := stage.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			if image.save_png(folder.path_join("%04d.png" % frame)) != OK:
				push_error("Unable to save astral frame: "+id)
				quit(1)
				return
		manifest.items.append({
			"id": id, "file": id+".gif", "title": item[1], "description": item[2],
			"source": clip_name, "duration_seconds": clip.length, "fps": FPS,
			"loop": looped, "frames": frame_count
		})
		print("ASTRAL CHARACTER CAPTURE: %s | %d frames" % [id, frame_count])
	if not preview:
		var json_file := FileAccess.open(output.path_join("capture_manifest.json"), FileAccess.WRITE)
		json_file.store_string(JSON.stringify(manifest, "\t"))
		json_file.close()
		print("ASTRAL CHARACTER CAPTURE PASS | %d original states" % manifest.items.size())
	quit()

func _frame_astral_studio(world: Node3D) -> void:
	var camera := world.find_children("*", "Camera3D", true, false)[0] as Camera3D
	camera.size = 3.35
	camera.position = Vector3(3.5, 4.15, 6.3)
	camera.look_at(Vector3(0.0, 1.03, 0.0))
	var floor := world.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var towards_camera := Vector3(3.5, 0.0, 6.3).normalized()
	floor.position = towards_camera*3.9 + Vector3.DOWN*0.008
	floor.material_override = _material(Color("636a6d"), 1.0, 0.0)
	var environment_node := world.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment
	environment_node.environment.background_color = Color("a4aaad")
