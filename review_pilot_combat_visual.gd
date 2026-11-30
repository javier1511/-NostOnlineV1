extends SceneTree
## Local A/B of original fantasy-game glyphs and state feedback. The same
## static stage, camera, character, palette and phase are used for both FX
## revisions. No game input, movement, attack choreography or mechanics.
const FANTASY = preload("res://fantasy_combat_presentation.gd")
const COMBO = preload("res://eclipse_combo_fx.gd")
const FANTASY_STATES = preload("res://fantasy_combat_state_library.gd")
const MODEL = preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const WARDROBE = preload("res://demo_wardrobe.gd")
const BASE = "res://design/animation-lab/matrix-gameplay-capture/pilot-final/baseline/"
const OUT = "res://design/animation-lab/matrix-gameplay-capture/pilot-final/combat-ab/"
const CASES := [
	["01-eco-dorado", "soul_release", 0.50, -1],
	["02-sello-violeta", "seal_bloom", 0.50, -1],
	["03-proteccion-dos", "shield_hold", 0.40, 2],
	["04-proteccion-uno", "shield_hold", 0.40, 1],
	["05-proteccion-cero", "guard_depleted", 0.40, 0],
	["06-renovacion", "guard_recharge", 0.80, 2],
	["07-foco-temporal", "time_hold", 0.45, -1],
	["08-instante-cristalizado", "time_frozen", 0.45, -1],
	["09-disipacion", "time_frozen_exit", 0.75, -1]
]

var capture := false
var output := ""
var records: Array = []

func _initialize() -> void:
	call_deferred("run")

func _baseline(file: String) -> GDScript:
	# The source archive is excluded from normal Godot importing. Loading the
	# exact preserved text here keeps this comparison independent of F2 aliases.
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(BASE + file)
	assert(not script.source_code.is_empty())
	assert(script.reload() == OK)
	return script

func run() -> void:
	root.size = Vector2i(960, 540)
	capture = OS.get_cmdline_user_args().has("--capture")
	output = ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(output)
	var stage := SubViewport.new()
	stage.size = Vector2i(480,270)
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var panel := TextureRect.new()
	# Deliberately compare at a fixed logical pixel resolution.
	panel.texture = stage.get_texture()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	panel.size = Vector2(960,540)
	root.add_child(panel)
	var world := Node3D.new()
	stage.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("192a36")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c8d7df")
	env.environment.ambient_light_energy = 0.52
	world.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-57,-38,0)
	light.light_color = Color("fff1d8")
	light.light_energy = 1.1
	light.shadow_enabled = true
	world.add_child(light)
	var tiles := [Color("46555b"),Color("5f6769"),Color("56605f"),Color("6e7570")]
	for x in range(-3,4):
		for z in range(-3,4):
			var tile := BoxMesh.new()
			tile.size = Vector3(0.98,0.10,0.98)
			_mesh(world,tile,Vector3(x,-0.06,z),tiles[posmod(x+z*3,4)])
	var hero = MODEL.instantiate()
	world.add_child(hero)
	var rig := hero.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	WARDROBE.apply(rig,3)
	var anim := hero.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	if anim.has_animation("Idle"):
		anim.play("Idle")
		anim.seek(0.50,true)
		anim.pause()
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.8
	world.add_child(camera)
	camera.position = Vector3(3.3,3.7,4.7)
	camera.look_at(Vector3(0,0.83,0))
	camera.current = true
	var archived_fantasy = _baseline("fantasy_combat_presentation.gd").new()
	var current_fantasy = FANTASY.new()
	world.add_child(archived_fantasy)
	world.add_child(current_fantasy)
	for row in CASES:
		for variant in ["anterior","pulida"]:
			var fx = archived_fantasy if variant == "anterior" else current_fantasy
			archived_fantasy.clear()
			current_fantasy.clear()
			fx.show_state(row[1],row[2],row[3])
			assert(fx.active_state == row[1] and fx._instance.visible and fx._mesh.get_surface_count() == 1)
			var file: String = row[0] + "-" + variant + ".png"
			await _capture(file)
			records.append({"archivo":file,"estado":row[1],"fase":row[2],"cargas":row[3],"variante":variant,"aabb":str(fx._mesh.get_aabb())})
	archived_fantasy.clear()
	current_fantasy.clear()
	assert(current_fantasy._mesh.get_surface_count() == 0 and not current_fantasy._instance.visible)
	# The isolated relic fixture displays only the abstract audiovisual event
	# glyph, not an avatar action. Existing game timing stays entirely untouched.
	var archived_combo = _baseline("eclipse_combo_fx.gd").new()
	var current_combo = COMBO.new()
	world.add_child(archived_combo)
	world.add_child(current_combo)
	var relic := PrismMesh.new()
	relic.size = Vector3(0.40,0.96,0.40)
	var fixture := _mesh(world,relic,Vector3(0.98,0.52,0.0),Color("374d66"))
	fixture.rotation_degrees.y = 22.5
	for sample in [["10-confirmacion-suave",1,false,"",0.05], ["11-confirmacion-mayor",2,true,"",0.07], ["12-sello-final",3,true,"KKK",0.10]]:
		for variant in ["anterior","pulida"]:
			var effect = archived_combo if variant == "anterior" else current_combo
			effect.trigger_combat(sample[1],Vector3(0.98,1.04,0),Vector3.RIGHT,sample[2],sample[3])
			assert(effect.last_visual_event.kind == "combat" and effect.last_visual_event.stage == sample[1])
			effect.advance(sample[4])
			var file: String = sample[0] + "-" + variant + ".png"
			assert(effect.effect_mesh.get_surface_count()==1)
			await _capture(file)
			records.append({"archivo":file,"estado":"confirmacion_abstracta","nivel":sample[1],"variante":variant,"aabb":str(effect.effect_mesh.get_aabb())})
			effect.advance(1.0)
			assert(effect.bursts.is_empty() and effect.particles.is_empty() and effect.effect_mesh.get_surface_count()==0)
	fixture.hide()
	for slow in [true,false]:
		for variant in ["anterior","pulida"]:
			var effect = archived_combo if variant == "anterior" else current_combo
			effect.set_slow_motion(slow)
			effect.set_time_stop(not slow)
			effect.advance(0.30)
			assert(effect.overlay.visible)
			var file: String = ("13-capa-foco" if slow else "14-capa-tiempo") + "-" + variant + ".png"
			await _capture(file)
			records.append({"archivo":file,"estado":"capa_temporal","foco":slow,"variante":variant})
			effect.set_slow_motion(false)
			effect.set_time_stop(false)
			effect.advance(1.0)
			assert(not effect.overlay.visible and effect.freeze_amount<=0.003 and effect.slow_amount<=0.003)
	# Separately compare the authored magical tableau candidates without any
	# VFX. Root, positional tracks and clip duration remain unchanged.
	var archived_states := _baseline("fantasy_combat_state_library.gd")
	archived_states.install(anim)
	var archive_library := anim.get_animation_library("fantasy_combat").duplicate(true) as AnimationLibrary
	anim.remove_animation_library("fantasy_combat")
	FANTASY_STATES.install(anim)
	var candidate_library := anim.get_animation_library("fantasy_combat")
	anim.add_animation_library("fantasy_baseline",archive_library)
	assert(candidate_library.get_animation_list().size()==17 and archive_library.get_animation_list().size()==17)
	var positions_checked := 0
	for id in candidate_library.get_animation_list():
		var current_clip := candidate_library.get_animation(id)
		var baseline_clip := archive_library.get_animation(id)
		assert(is_equal_approx(current_clip.length,baseline_clip.length) and current_clip.loop_mode==baseline_clip.loop_mode)
		for track in range(current_clip.get_track_count()):
			if current_clip.track_get_type(track) == Animation.TYPE_POSITION_3D:
				for phase in [0.0,0.24,0.5,0.76,1.0]:
					assert(current_clip.position_track_interpolate(track,current_clip.length*phase).is_equal_approx(baseline_clip.position_track_interpolate(track,baseline_clip.length*phase)))
					positions_checked+=1
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for sample in [["15-pose-eco","soul_release",0.32],["16-pose-sello","seal_bloom",0.56],["17-pose-proteccion","guard_confirm",0.28],["18-pose-cristal","time_frozen",0.50]]:
		for variant in ["anterior","pulida"]:
			var lib_name := "fantasy_baseline" if variant=="anterior" else "fantasy_combat"
			var clip_name: String = lib_name+"/"+sample[1]
			anim.stop()
			anim.play(clip_name)
			anim.advance(0.0)
			anim.seek(anim.get_animation(clip_name).length*sample[2],true)
			rig.force_update_all_bone_transforms()
			var file: String = sample[0]+"-"+variant+".png"
			await _capture(file)
			records.append({"archivo":file,"estado":sample[1],"fase":sample[2],"variante":variant,"tipo":"silueta_mágica_sin_VFX"})
	var report := FileAccess.open(output.path_join("evidencia-ab.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify({"capturas":records,"resolucion_logica":[480,270],"salida":[960,540],"metodo":"Mismo escenario, rig y fase. Efectos comparados de forma aislada sobre una pose estable, y siluetas rituales comparadas por separado sin VFX. Las confirmaciones se muestran en un útil de escena inmóvil, sin coreografía propia ni ajena.","duraciones_y_loop":"17 clips, idénticos a la base","muestras_posicion_identicas":positions_checked,"cierre":"Mallas, partículas y capas temporales terminan vacías/invisibles."},"  "))
	report.close()
	print("PILOT COMBAT A/B PASS|", records.size(), " examples | same scene | no lingering geometry or overlays")
	quit(0)

func _capture(file: String) -> void:
	if not capture:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(output.path_join(file)) == OK)

func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, tint: Color) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.88
	obj.material_override = mat
	parent.add_child(obj)
	obj.position = pos
	return obj
