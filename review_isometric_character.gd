extends SceneTree
## Isolated material audit on NostOnline's original animated rig. Run with
## --capture in the Compatibility renderer to produce actual GPU evidence.
const NEW := preload("res://isometric_character.gdshader")
const OLD := preload("res://arcade_character.gdshader")
const MODEL := preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const WARDROBE := preload("res://demo_wardrobe.gd")
const CLASSES := preload("res://demo_classes.gd")
const OUT := "res://design/animation-lab/isometric-pilot/character-shader/"

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var uniforms: Array[String] = []
	for item in NEW.get_shader_uniform_list():
		uniforms.append(String(item.name))
	for item in OLD.get_shader_uniform_list():
		assert(uniforms.has(String(item.name)),"Legacy material parameter missing: "+String(item.name))
	for id in ["use_vertex_color","material_detail","ambient_fill","use_normal_map","normal_map","normal_strength"]:
		assert(uniforms.has(id))
	var capture := OS.get_cmdline_user_args().has("--capture")
	root.size=Vector2i(1000,640)
	root.msaa_3d=Viewport.MSAA_4X
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("243442")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("ccdced")
	env.environment.ambient_light_energy=0.55
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-57,-38,0)
	sun.light_color=Color("fff0da")
	sun.light_energy=1.10
	sun.shadow_enabled=true
	sun.shadow_blur=1.4
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-22,144,0)
	fill.light_color=Color("c5dbff")
	fill.light_energy=0.20
	world.add_child(fill)
	var tile := CylinderMesh.new()
	tile.top_radius=1.34
	tile.bottom_radius=1.40
	tile.height=0.13
	_mesh(world,tile,Vector3(0,-0.078,0),Color("536874"))
	var floor_mesh := BoxMesh.new()
	floor_mesh.size=Vector3(12,0.12,12)
	_mesh(world,floor_mesh,Vector3(0,-0.20,0),Color("374d5b"))
	var hero := MODEL.instantiate()
	world.add_child(hero)
	var rig := hero.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var anim := hero.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	anim.play("Idle")
	anim.advance(0.0)
	anim.seek(0.18,true)
	rig.force_update_all_bone_transforms()
	var camera := Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	world.add_child(camera)
	camera.position=Vector3(3.6,3.0,5.4)
	camera.look_at(Vector3(0,1.02,0))
	camera.current=true
	var records: Array[Dictionary]=[]
	for class_id in [3,6]:
		WARDROBE.apply(rig,class_id)
		var surfaces := _original_surfaces(hero)
		var textured := 0
		var vertex_colored := 0
		var normal_mapped := 0
		for row in surfaces:
			if row.material.albedo_texture:
				textured+=1
				if row.material.normal_enabled and row.material.normal_texture:
					normal_mapped+=1
			elif row.material.vertex_color_use_as_albedo:
				vertex_colored+=1
		assert(textured>0 and vertex_colored>0,"Review needs both painted and geometric wardrobe materials")
		var changed := _apply(surfaces,class_id,NEW,true)
		assert(changed==textured+vertex_colored)
		for row in surfaces:
			var active: Material = row.node.get_active_material(row.surface)
			if active is ShaderMaterial:
				assert(active.shader==NEW and active.next_pass==null)
		if capture:
			var dir := ProjectSettings.globalize_path(OUT)
			assert(DirAccess.make_dir_recursive_absolute(dir)==OK)
			# Capture at the same projection and lighting before/after. There is
			# no pixel or outline pass in the new material.
			for size in [3.24,6.20]:
				camera.size=size
				_apply(surfaces,class_id,OLD,false)
				var before := await _frame()
				_apply(surfaces,class_id,NEW,true)
				var after := await _frame()
				var tag := "%d-%s" % [class_id,"near" if size<4.0 else "game"]
				assert(before.save_png(dir.path_join(tag+"-before.png"))==OK)
				assert(after.save_png(dir.path_join(tag+"-after.png"))==OK)
				var delta := 0.0
				var pixels := 0
				for y in range(80,560,3):
					for x in range(340,660,3):
						var a := before.get_pixel(x,y)
						var b := after.get_pixel(x,y)
						delta += absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
						pixels+=1
				assert(delta/float(pixels)>0.005,"New material did not change the rendered pixels")
				records.append({"class":CLASSES.CLASSES[class_id].name,"camera_size":size,"textured_surfaces":textured,"vertex_color_surfaces":vertex_colored,"normal_mapped_surfaces":normal_mapped,"mean_pixel_delta":delta/float(pixels),"before":tag+"-before.png","after":tag+"-after.png"})
		# Restore all originals before rebuilding the wardrobe for the next
		# class, so metadata and texture parameters never become recursive.
		_restore(surfaces)
		print("ISOMETRIC CHARACTER ",CLASSES.CLASSES[class_id].name," | ",textured," textured | ",vertex_colored," vertex-colored | ",normal_mapped," normal-mapped surfaces")
	if capture:
		var report:=FileAccess.open(ProjectSettings.globalize_path(OUT.path_join("material-audit.json")),FileAccess.WRITE)
		assert(report!=null)
		report.store_string(JSON.stringify({"compatibility_uniforms":uniforms,"renderer":RenderingServer.get_current_rendering_method(),"samples":records,"notes":"Same model, camera, textures and scene lighting; original shader without outline/pixel compositor vs continuous scene-lit material."},"  "))
		report.close()
	print("ISOMETRIC CHARACTER PASS | ",uniforms.size()," uniforms | 2 classes | ",records.size()," rendered comparisons")
	quit(0)

func _original_surfaces(hero: Node3D) -> Array[Dictionary]:
	var rows: Array[Dictionary]=[]
	for node in hero.find_children("*","MeshInstance3D",true,false):
		if not node.mesh:
			continue
		for surface in range(node.mesh.get_surface_count()):
			var old: Material=node.get_active_material(surface)
			if old is BaseMaterial3D and (old.albedo_texture or old.vertex_color_use_as_albedo):
				rows.append({"node":node,"surface":surface,"material":old,"override":node.material_override,"surface_override":node.get_surface_override_material(surface)})
	return rows

func _restore(rows: Array[Dictionary]) -> void:
	for row in rows:
		row.node.material_override=row.override
		row.node.set_surface_override_material(row.surface,row.surface_override)

func _apply(rows: Array[Dictionary],class_id: int,shader: Shader,vertex_colored: bool) -> int:
	_restore(rows)
	var count := 0
	for row in rows:
		var source: BaseMaterial3D=row.material
		var painted := source.albedo_texture!=null
		if not painted and not vertex_colored:
			continue
		var target := ShaderMaterial.new()
		target.shader=shader
		if painted:
			target.set_shader_parameter("albedo_map",source.albedo_texture)
			if shader==NEW and source.normal_enabled and source.normal_texture:
				target.set_shader_parameter("use_normal_map",true)
				target.set_shader_parameter("normal_map",source.normal_texture)
		else:
			target.set_shader_parameter("use_vertex_color",true)
			target.set_shader_parameter("wardrobe_strength",0.0)
		target.set_shader_parameter("albedo_tint",source.albedo_color)
		target.set_shader_parameter("demo_class_tint",CLASSES.CLASSES[class_id].tint if painted else Color.WHITE)
		target.set_shader_parameter("wardrobe_cloth",WARDROBE.PALETTES[class_id][0])
		target.set_shader_parameter("wardrobe_trim",WARDROBE.PALETTES[class_id][2])
		row.node.material_override=null
		row.node.set_surface_override_material(row.surface,target)
		count+=1
	return count

func _frame() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _mesh(parent: Node3D,model: Mesh,position: Vector3,color: Color) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh=model
	instance.position=position
	var material:=StandardMaterial3D.new()
	material.albedo_color=color
	material.roughness=0.87
	instance.material_override=material
	parent.add_child(instance)
