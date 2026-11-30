extends SceneTree
## Verify and optionally capture the new assignable original fantasy poses.
## This is a stationary ornamental animation review, not gameplay combat.
const BANK = preload("res://class_style_fantasy_library.gd")
const MODEL = preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const WARDROBE = preload("res://demo_wardrobe.gd")
const CLASSES = preload("res://demo_classes.gd")
const EXAMPLES := [
	["pulse_orbit",4], ["seal_radiance",6], ["guard_constellation",7], ["time_veil",5], ["soul_bloom",3]
]
const OUTPUT := "res://design/animation-lab/matrix-gameplay-capture/pilot-final/class-fantasy/"

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(960,540)
	var capture := OS.get_cmdline_user_args().has("--capture")
	var output := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(output)
	var stage := SubViewport.new()
	stage.size = Vector2i(480,270)
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var panel := TextureRect.new()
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
	env.environment.background_color = Color("1b303f")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("d0dee8")
	env.environment.ambient_light_energy = 0.45
	world.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-57,-38,0)
	light.light_color = Color("fff1d8")
	light.light_energy = 1.1
	light.shadow_enabled = true
	world.add_child(light)
	var tile := CylinderMesh.new()
	tile.top_radius = 1.32
	tile.bottom_radius = 1.32
	tile.height = 0.12
	_mesh(world,tile,Vector3(0,-0.07,0),Color("516772"))
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(16,0.12,16)
	_mesh(world,floor_mesh,Vector3(0,-0.17,0),Color("344653"))
	var hero = MODEL.instantiate()
	world.add_child(hero)
	var rig := hero.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var anim := hero.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.20
	world.add_child(camera)
	camera.position = Vector3(3.3,3.4,5.4)
	camera.look_at(Vector3(0,0.96,0))
	camera.current = true
	BANK.install(anim)
	BANK.install(anim) # idempotent even in release exports
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var library := anim.get_animation_library(BANK.LIBRARY)
	assert(library.get_animation_list().size()==5 and BANK.LABELS.size()==5)
	var tracks_checked := 0
	var positions_checked := 0
	var samples: Array[Dictionary] = []
	var representative: Array[Animation] = []
	for row in EXAMPLES:
		var id: String = row[0]
		var class_id: int = row[1]
		var full_id := BANK.LIBRARY + "/" + id
		assert(anim.has_animation(full_id) and BANK.LABELS.has(full_id))
		var spec: Dictionary = BANK.STATES[id]
		var clip := anim.get_animation(full_id)
		assert(clip.length == float(spec.duration) or is_equal_approx(clip.length,float(spec.duration)))
		assert(clip.loop_mode == (Animation.LOOP_LINEAR if spec.loop else Animation.LOOP_NONE))
		assert(clip.get_track_count()>=20 and bool(clip.get_meta("presentation_only")))
		for track in range(clip.get_track_count()):
			assert(clip.track_get_key_count(track)>=2)
			var kind := clip.track_get_type(track)
			if kind == Animation.TYPE_ROTATION_3D:
				for key in range(clip.track_get_key_count(track)):
					var q: Quaternion = clip.track_get_key_value(track,key)
					assert(q.is_finite() and absf(q.length()-1.0)<0.02)
				var begin := clip.rotation_track_interpolate(track,0.0)
				var finish := clip.rotation_track_interpolate(track,clip.length)
				assert(absf(begin.dot(finish))>0.9999)
			elif kind == Animation.TYPE_POSITION_3D:
				# STYLE._sample_pose deliberately centers the horizontal Hips
				# channels at rig rest. Verify the retained centered value,
				# rather than the raw imported Idle offsets.
				var original: Vector3 = clip.track_get_key_value(track,0)
				if clip.track_get_path(track).get_subname(0)=="Hips":
					var rest := rig.get_bone_rest(rig.find_bone("Hips")).origin
					assert(is_equal_approx(rest.x,original.x) and is_equal_approx(rest.z,original.z))
				for key in range(clip.track_get_key_count(track)):
					var vec: Vector3 = clip.track_get_key_value(track,key)
					assert(vec.is_finite() and vec.is_equal_approx(original))
					positions_checked+=1
			tracks_checked+=1
		representative.append(clip)
		WARDROBE.apply(rig,class_id)
		anim.stop()
		anim.play(full_id)
		anim.advance(0.0)
		for phase in [0.25,0.55,0.82]:
			anim.seek(clip.length*phase,true)
			rig.force_update_all_bone_transforms()
			var file := "%s-%02d.png" % [id,int(phase*100)]
			if capture:
				await process_frame
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png(output.path_join(file))==OK)
			samples.append({"id":full_id,"label":BANK.LABELS[full_id],"ejemplo_clase":CLASSES.CLASSES[class_id].name,"fase":phase,"archivo":file,"duracion":clip.length,"bucle":spec.loop})
	var comparisons := 0
	for i in range(representative.size()):
		for j in range(i+1,representative.size()):
			var total := 0.0
			var first := representative[i]
			var second := representative[j]
			for track in range(first.get_track_count()):
				if first.track_get_type(track)==Animation.TYPE_ROTATION_3D:
					total+=first.rotation_track_interpolate(track,first.length*0.55).angle_to(second.rotation_track_interpolate(track,second.length*0.55))
			assert(total>0.30,"Two style tableaux are visually identical")
			comparisons+=1
	var report := FileAccess.open(output.path_join("evidencia-clases.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify({"banco":BANK.LIBRARY,"clips":5,"pistas":tracks_checked,"posiciones_inalteradas":positions_checked,"pares_distintos":comparisons,"muestras":samples,"capturas_reales":capture,"alcance":"Gestos ornamentales de fantasía originales con el rig del proyecto. Cuatro regresan a neutral, y la constelación cierra un bucle exacto; el controlador puede asignar o retimar sus fuentes visuales sin modificar las reglas de juego."},"  "))
	report.close()
	print("CLASS FANTASY PASS|5 original candidates|",tracks_checked," tracks|",positions_checked," fixed position keys|",comparisons," distinct pairs|",samples.size()," phase samples")
	quit(0)

func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, tint: Color) -> void:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.88
	obj.material_override = mat
	parent.add_child(obj)
	obj.position = pos
