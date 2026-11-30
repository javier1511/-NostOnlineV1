extends SceneTree
## Deterministically audit eight visually distinct original energy gestures.
## Render mode samples them on a stationary character, without a target.
const BANK := preload("res://class_impact_library.gd")
const STYLE := preload("res://mobility_style.gd")
const MODEL := preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const WARDROBE := preload("res://demo_wardrobe.gd")
const CLASSES := preload("res://demo_classes.gd")
const OUTPUT := "res://design/animation-lab/matrix-gameplay-capture/pilot-final/class-energy/"
const EXAMPLES := {"lumen_spark":4,"prism_ripple":2,"moon_shards":5,"eclipse_flower":3,"aurora_pillars":6,"gravity_chime":0,"nebula_wreath":1,"celestial_gate":7}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size=Vector2i(960,540)
	var capture := OS.get_cmdline_user_args().has("--capture")
	var out := ProjectSettings.globalize_path(OUTPUT)
	assert(DirAccess.make_dir_recursive_absolute(out)==OK)
	var stage := SubViewport.new()
	stage.size=Vector2i(480,270)
	stage.own_world_3d=true
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var panel := TextureRect.new()
	panel.texture=stage.get_texture()
	panel.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	panel.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	panel.size=Vector2(960,540)
	root.add_child(panel)
	var world := Node3D.new()
	stage.add_child(world)
	var env := WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("1b303f")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("e4eaf0")
	env.environment.ambient_light_energy=0.50
	world.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-57,-38,0)
	light.light_color=Color("fff1d8")
	light.light_energy=1.2
	light.shadow_enabled=true
	world.add_child(light)
	var tile := CylinderMesh.new()
	tile.top_radius=1.36
	tile.bottom_radius=1.36
	tile.height=0.12
	_mesh(world,tile,Vector3(0,-0.07,0),Color("526774"))
	var floor_mesh := BoxMesh.new()
	floor_mesh.size=Vector3(16,0.12,16)
	_mesh(world,floor_mesh,Vector3(0,-0.17,0),Color("344653"))
	var hero := MODEL.instantiate()
	world.add_child(hero)
	var skeleton := hero.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var anim := hero.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	var camera := Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=3.35
	world.add_child(camera)
	camera.position=Vector3(2.7,3.0,5.8)
	camera.look_at(Vector3(0,1.06,0))
	camera.current=true
	var idle := anim.get_animation("Idle")
	var tracks := STYLE._collect_tracks([idle],skeleton)
	var neutral := STYLE._sample_pose(idle,0.0,tracks)
	BANK.install(anim)
	BANK.install(anim)
	assert(anim.get_animation_library(BANK.LIBRARY).get_animation_list().size()==8)
	assert(BANK.LABELS.size()==8 and BANK.STATES.size()==8)
	anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var counts := {"light":0,"heavy":0,"finisher":0}
	var samples: Array[Dictionary]=[]
	var representatives: Array[Animation]=[]
	var tracks_checked := 0
	var fixed_keys := 0
	var pose_distances := {}
	for id in BANK.STATES:
		var spec: Dictionary=BANK.STATES[id]
		var full_id := BANK.LIBRARY+"/"+String(id)
		assert(BANK.LABELS.has(full_id) and anim.has_animation(full_id))
		counts[spec.slot]+=1
		assert(spec.poses.front()=="neutral" and spec.poses.back()=="neutral")
		assert(spec.times.front()==0.0 and spec.times.back()==1.0 and spec.times.size()==spec.poses.size())
		for i in range(1,spec.times.size()):
			assert(spec.times[i]>spec.times[i-1])
		var clip := anim.get_animation(full_id)
		assert(is_equal_approx(clip.length,float(spec.duration)) and clip.loop_mode==Animation.LOOP_NONE)
		assert(bool(clip.get_meta("presentation_only")) and clip.get_meta("motion_assignment_slot")==spec.slot)
		assert(is_equal_approx(float(clip.get_meta("visual_accent_phase")),float(spec.accent)))
		assert(clip.get_track_count()==tracks.size())
		var accent_change := 0.0
		for t in range(clip.get_track_count()):
			var kind := clip.track_get_type(t)
			assert(clip.track_get_key_count(t)>=2)
			if kind==Animation.TYPE_ROTATION_3D:
				var rest: Quaternion=neutral[t]
				assert(absf(clip.rotation_track_interpolate(t,0.0).dot(rest))>0.99999)
				assert(absf(clip.rotation_track_interpolate(t,clip.length).dot(rest))>0.99999)
				var bone := String(tracks[t].bone)
				var grounded := bone=="Hips" or bone.ends_with("Leg") or bone.ends_with("Foot") or bone.ends_with("ToeBase")
				for k in range(clip.track_get_key_count(t)):
					var q: Quaternion=clip.track_get_key_value(t,k)
					assert(q.is_finite() and absf(q.length()-1.0)<0.02)
					if grounded:
						assert(absf(q.dot(rest))>0.99999,"Grounded bone changed: "+bone)
						fixed_keys+=1
				accent_change+=clip.rotation_track_interpolate(t,clip.length*float(spec.accent)).angle_to(rest)
			elif kind==Animation.TYPE_POSITION_3D or kind==Animation.TYPE_SCALE_3D:
				var rest: Vector3=neutral[t]
				for k in range(clip.track_get_key_count(t)):
					var v: Vector3=clip.track_get_key_value(t,k)
					assert(v.is_finite() and v.is_equal_approx(rest),"An ornamental clip changed displacement or scale")
					fixed_keys+=1
			tracks_checked+=1
		assert(accent_change>1.0,"Accent collapses to idle: "+full_id)
		pose_distances[full_id]=accent_change
		representatives.append(clip)
		WARDROBE.apply(skeleton,int(EXAMPLES[id]))
		anim.stop()
		anim.play(full_id)
		anim.advance(0.0)
		for sample in [["entrada",0.18],["acento",spec.accent],["recuperacion",0.78]]:
			var phase := float(sample[1])
			anim.seek(clip.length*phase,true)
			skeleton.force_update_all_bone_transforms()
			var file := "%s-%s.png" % [id,sample[0]]
			if capture:
				await process_frame
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png(out.path_join(file))==OK)
			samples.append({"id":full_id,"label":BANK.LABELS[full_id],"slot":spec.slot,"clase_ejemplo":CLASSES.CLASSES[EXAMPLES[id]].name,"fase":sample[0],"progreso":phase,"duracion":clip.length,"archivo":file})
	assert(counts=={"light":3,"heavy":3,"finisher":2})
	var pairs := 0
	var min_difference := INF
	for i in range(representatives.size()):
		for j in range(i+1,representatives.size()):
			var a := representatives[i]
			var b := representatives[j]
			var difference := 0.0
			for phase in [0.24,0.42,0.60,0.78]:
				for track in range(a.get_track_count()):
					if a.track_get_type(track)==Animation.TYPE_ROTATION_3D:
						difference+=a.rotation_track_interpolate(track,a.length*phase).angle_to(b.rotation_track_interpolate(track,b.length*phase))
			assert(difference>1.0,"Duplicate visual phrase")
			min_difference=minf(min_difference,difference)
			pairs+=1
	assert(pairs==28 and samples.size()==24)
	var report := FileAccess.open(out.path_join("evidencia-energia.json"),FileAccess.WRITE)
	assert(report!=null)
	report.store_string(JSON.stringify({"biblioteca":BANK.LIBRARY,"clips":BANK.STATES.size(),"categorias":counts,"pistas":tracks_checked,"claves_fijas":fixed_keys,"pares_distintos":pairs,"diferencia_minima_rad_suma":min_difference,"separacion_de_reposo":pose_distances,"muestras":samples,"capturas_reales":capture,"alcance":"Energía fantástica original y ornamental: clips de presentación sin objetivo, desplazamiento, daño ni cambios de reglas."},"  "))
	report.close()
	print("CLASS ENERGY PASS|8 clips|3/3/2 categories|",tracks_checked," tracks|",fixed_keys," fixed keys|",pairs," distinct pairs|",samples.size()," phase samples|minimum difference ",min_difference)
	quit(0)

func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, tint: Color) -> void:
	var obj := MeshInstance3D.new()
	obj.mesh=mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color=tint
	mat.roughness=0.87
	obj.material_override=mat
	parent.add_child(obj)
	obj.position=pos
