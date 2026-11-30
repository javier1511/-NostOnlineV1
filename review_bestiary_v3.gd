extends SceneTree
## Geometry/appearance audit of all 18 original local bestiary creatures.
## The archived V2 builder and refined V3 builder render with one camera,
## light, viewport and geometry scale in an isolated stage.
const BANK:=preload("res://isometric_bestiary.gd")
const DEMO:=preload("res://demo_monsters.gd")
const SURFACE:=preload("res://bestiary_surface_v3.gdshader")
const OUT:="res://design/animation-lab/bestiary-v3/"

func _initialize()->void:call_deferred("run")

func run()->void:
	var capture:=OS.get_cmdline_user_args().has("--capture")
	root.size=Vector2i(96,96) if capture else Vector2i(1280,720)
	if capture:
		root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
		root.borderless=true;root.set_flag(Window.FLAG_NO_FOCUS,true)
	var out:=ProjectSettings.globalize_path(OUT)
	assert(DirAccess.make_dir_recursive_absolute(out)==OK)
	var old:=GDScript.new()
	old.source_code=FileAccess.get_file_as_string(out.path_join("profile-v2.gd.txt"))
	assert(old.reload()==OK)
	if capture and RenderingServer.get_current_rendering_method()=="gl_compatibility":
		out=out.path_join("compatibility")
		assert(DirAccess.make_dir_recursive_absolute(out)==OK)
	var previous=old.Builder.new()
	var refined=BANK.Builder.new()
	var stage:=SubViewport.new()
	stage.size=Vector2i(480,480)
	stage.msaa_3d=Viewport.MSAA_2X
	stage.own_world_3d=true;stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var world:=Node3D.new();stage.add_child(world)
	var env:=WorldEnvironment.new();env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("243846")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("b3cde3")
	env.environment.ambient_light_energy=0.57
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		env.environment.tonemap_mode=Environment.TONE_MAPPER_AGX
		env.environment.tonemap_exposure=1.12
	world.add_child(env)
	for data in [[Vector3(-48,-52,0),Color("ffe1bd"),1.4],[Vector3(-24,128,0),Color("a0cee8"),0.32]]:
		var light:=DirectionalLight3D.new()
		light.rotation_degrees=data[0];light.light_color=data[1];light.light_energy=data[2]
		world.add_child(light)
	var tile:=CylinderMesh.new();tile.height=0.05;tile.top_radius=0.83;tile.bottom_radius=0.88
	var disk:=MeshInstance3D.new();disk.mesh=tile;disk.position.y=-0.025
	var matte:=StandardMaterial3D.new();matte.albedo_color=Color("45616d");matte.roughness=0.87
	disk.material_override=matte;world.add_child(disk)
	var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=1.82;world.add_child(camera);camera.position=Vector3(2.4,1.75,3.5);camera.look_at(Vector3(0,0.48,0));camera.current=true
	var metrics:Array[Dictionary]=[]
	var triangles_old:=0;var triangles_new:=0
	var shapes:Dictionary={}
	for index in range(DEMO.MONSTERS.size()):
		var a:MeshInstance3D=previous.creature(index)
		var b:MeshInstance3D=refined.creature(index)
		var a_box:=a.mesh.get_aabb();var b_box:=b.mesh.get_aabb()
		assert(a.mesh.get_surface_count()<=3 and b.mesh.get_surface_count()<=3)
		assert(b.has_meta("bestiary_surface_version"))
		var old_count:=_audit_mesh(a,false)
		var new_count:=_audit_mesh(b,true)
		assert(new_count>old_count,"No actual geometric refinement")
		triangles_old+=old_count;triangles_new+=new_count
		var shape:Array=[]
		for s in range(b.mesh.get_surface_count()):shape.append(b.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
		var signature:=hash(shape)
		assert(not shapes.has(signature),"Distinct creatures share identical geometry")
		shapes[signature]=true
		var height_change:=absf(a_box.size.y-b_box.size.y)
		var record:Dictionary={"index":index,"name":DEMO.MONSTERS[index][0],"runtime_height_scale_m":DEMO.MONSTERS[index][1],"old_triangles":old_count,"new_triangles":new_count,"surfaces":b.mesh.get_surface_count(),"old_normalized_height":a_box.size.y,"new_normalized_height":b_box.size.y,"normalized_height_delta":height_change,"base_height_delta":absf(a_box.position.y-b_box.position.y)}
		# Bound the new volume to the same declared visual size; no target,
		# label, movement, collision or height-scale changed in install/sync.
		assert(height_change<0.13 and absf(a_box.position.y-b_box.position.y)<0.09,"Height envelope changed: "+String(DEMO.MONSTERS[index][0]))
		if capture:
			for row in [[a,"v2"],[b,"v3"]]:
				var model:MeshInstance3D=row[0]
				world.add_child(model)
				for i in range(2):await process_frame
				await RenderingServer.frame_post_draw
				var file:="%02d-%s.png"%[index+1,row[1]]
				assert(stage.get_texture().get_image().save_png(out.path_join(file))==OK)
				world.remove_child(model)
				record[String(row[1])]=file
		a.free();b.free()
		metrics.append(record)
		print("BESTIARY V3 ",record.name," | ",old_count," -> ",new_count," triangles | height delta ",height_change)
	assert(shapes.size()==18)
	# The existing Inmutable fallback remains the genuine older mesh/style.
	var old_shrine:MeshInstance3D=previous.shrine()
	var fallback:MeshInstance3D=BANK.Builder.new(false).shrine()
	assert(old_shrine.mesh.get_surface_count()==fallback.mesh.get_surface_count())
	for s in range(old_shrine.mesh.get_surface_count()):
		assert(old_shrine.mesh.surface_get_arrays(s)==fallback.mesh.surface_get_arrays(s))
	old_shrine.free();fallback.free()
	var report:=FileAccess.open(out.path_join("qa-bestiary-v3.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"models":metrics,"old_total_triangles":triangles_old,"new_total_triangles":triangles_new,"native_frames":36 if capture else 0,"fallback_shrine_unchanged":true,"scope":"Original V2 and V3 creature geometry under the same light and camera, no external models or gameplay changes."},"  "));report.close()
	print("BESTIARY V3 PASS | 18 distinct | ",triangles_old," → ",triangles_new," triangles | 3 surfaces maximum | unchanged fallback | ",36 if capture else 0," native images")
	quit(0)

func _audit_mesh(model:MeshInstance3D,polished:bool)->int:
	var count:=0
	for s in range(model.mesh.get_surface_count()):
		var array:=model.mesh.surface_get_arrays(s)
		var v:PackedVector3Array=array[Mesh.ARRAY_VERTEX]
		var n:PackedVector3Array=array[Mesh.ARRAY_NORMAL]
		var tris:PackedInt32Array=array[Mesh.ARRAY_INDEX]
		assert(v.size()==n.size() and v.size()==array[Mesh.ARRAY_COLOR].size())
		for i in range(v.size()):
			assert(v[i].is_finite() and n[i].is_finite() and absf(n[i].length()-1.0)<0.02)
		for index in tris:assert(index>=0 and index<v.size())
		if polished:
			var mat:=model.mesh.surface_get_material(s) as ShaderMaterial
			assert(is_instance_valid(mat) and mat.shader==SURFACE and mat.next_pass==null)
		count+=tris.size()/3
	return count
