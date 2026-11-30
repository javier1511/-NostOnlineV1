extends SceneTree
const ARENA:=preload("res://arena.tscn")
const BESTIARY:=preload("res://isometric_bestiary.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	root.size=Vector2i(1280,720)
	if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":root.position=Vector2i(-20000,-20000)
	var arena=ARENA.instantiate();root.add_child(arena)
	await process_frame
	arena.set_physics_process(false)
	var targets:Array=arena.training_echoes.duplicate()
	var orbs:Array=arena.orbs.duplicate()
	var sentinel:Node3D=arena.sentinel
	var original_labels:Array=[]
	for t in targets:original_labels.append(t.label)
	var colls:=arena.find_children("*","CollisionObject3D",true,false).size()
	var result:=BESTIARY.install(arena)
	assert(result.beasts.size()==18 and result.sentinel!=null)
	assert(BESTIARY.install(arena)==result)
	var signatures:Dictionary={}
	var tri_count:=0
	var meshy_count:=0
	for row in result.beasts:
		assert(not row.model.visible and row.sprite.visible and row.shadow.visible)
		assert(row.target.body.is_ancestor_of(row.model))
		if row.has("binding"):
			meshy_count+=1
			assert(row.target.monster_index in BESTIARY.MESHY_APPROVED)
			assert(row.binding.skeleton.get_bone_count()>20)
			assert(row.binding.soles.size()>=4 and absf(row.binding.floor_y())<.06)
			var shape:Array=[]
			var skinned:=0
			for child in row.model.find_children("*","MeshInstance3D",true,false):
				var imported:=child as MeshInstance3D
				if imported.skin!=null:skinned+=1
				for surface in range(imported.mesh.get_surface_count()):
					var arr:=imported.mesh.surface_get_arrays(surface)
					var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
					assert(vertices.size()>500)
					for v in vertices:assert(v.is_finite())
					shape.append(vertices)
					tri_count+=arr[Mesh.ARRAY_INDEX].size()/3
					assert(imported.get_active_material(surface) is BaseMaterial3D)
					assert((imported.get_active_material(surface) as BaseMaterial3D).albedo_texture!=null)
			assert(skinned>0)
			var sig:=hash(shape)
			assert(not signatures.has(sig))
			signatures[sig]=true
			continue
		var visual:MeshInstance3D=row.model.get_child(0)
		var mesh:=visual.mesh
		assert(mesh.get_surface_count()>=1 and mesh.get_surface_count()<=3)
		var bbox:=mesh.get_aabb()
		assert(bbox.size.x>0.20 and bbox.size.y>0.45 and bbox.size.z>0.10)
		var shape:Array=[]
		for i in range(mesh.get_surface_count()):
			var arr:=mesh.surface_get_arrays(i)
			var vs:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
			assert(vs.size()>0 and arr[Mesh.ARRAY_COLOR].size()==vs.size())
			for v in vs:assert(v.is_finite())
			tri_count+=arr[Mesh.ARRAY_INDEX].size()/3
			shape.append([arr[Mesh.ARRAY_VERTEX],arr[Mesh.ARRAY_COLOR]])
		var sig:=hash(shape)
		assert(not signatures.has(sig))
		signatures[sig]=true
	BESTIARY.set_active(arena,result,true)
	assert(result.sentinel.visible)
	for row in result.beasts:assert(row.model.visible and not row.sprite.visible and not row.shadow.visible)
	for c in result.sentinel_legacy:assert(not c.visible)
	assert(sentinel.visible and arena.sentinel==sentinel)
	BESTIARY.sync(result)
	# Benchmark only the real visual update work, without altering the arena's
	# simulation, targets or clocks after the test. Report CPU cost separately
	# from rendering; this is not a gameplay FPS claim.
	var clocks:Array[float]=[]
	for row in result.beasts:clocks.append(float(row.target.clock))
	var elapsed_usecs:=0
	var max_usecs:=0
	for frame in range(90):
		for row in result.beasts:row.target.clock+=1.0/60.0
		var start:=Time.get_ticks_usec()
		BESTIARY.sync(result)
		var sample:=Time.get_ticks_usec()-start
		elapsed_usecs+=sample;max_usecs=maxi(max_usecs,sample)
	for i in range(result.beasts.size()):result.beasts[i].target.clock=clocks[i]
	BESTIARY.sync(result)
	print("BESTIARY VISUAL UPDATE | mean ",snappedf(float(elapsed_usecs)/90000.0,0.001)," ms | peak ",snappedf(float(max_usecs)/1000.0,0.001)," ms | ",meshy_count," skinned models")
	BESTIARY.set_active(arena,result,false)
	assert(not result.sentinel.visible)
	for row in result.beasts:assert(not row.model.visible and row.sprite.visible and row.shadow.visible)
	for c in result.sentinel_legacy:assert(c.visible)
	assert(arena.orbs==orbs and arena.training_echoes==targets)
	for i in range(targets.size()):assert(targets[i].label==original_labels[i])
	assert(arena.find_children("*","CollisionObject3D",true,false).size()==colls)
	if OS.get_cmdline_user_args().has("--capture"):
		BESTIARY.set_active(arena,result,true)
		arena.get_node("SantuarioArteOriginal").hide()
		for child in arena.get_children():
			if child is CanvasLayer:child.hide()
		var out:=ProjectSettings.globalize_path("res://design/animation-lab/isometric-3d/stage")
		var args:=OS.get_cmdline_user_args()
		var out_index:=args.find("--capture-dir")
		if out_index>=0 and out_index+1<args.size():out=args[out_index+1]
		DirAccess.make_dir_recursive_absolute(out)
		for sample in [{"name":"bestiary_a","pos":Vector3(-9,0,12)},{"name":"bestiary_b","pos":Vector3(9,0,18)},{"name":"bestiary_c","pos":Vector3(9,0,24)},{"name":"obelisk","pos":Vector3(0,0,6)}]:
			arena.camera.position=sample.pos+arena.CAMERA_OFFSET
			await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join(sample.name+".png"))==OK)
	print("BESTIARY QA PASS | 18 unique models (",meshy_count," verified Meshy) + Inmutable replacement | ",tri_count," triangles total | modes reversible | target data/names/physics intact")
	quit()
