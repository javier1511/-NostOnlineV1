extends SceneTree
const ROSTER=preload("res://meshy_bestiary_v7.gd")
const DEMO=preload("res://demo_monsters.gd")
const PROXY:="res://assets/demo-almas/class_models/monje_eclipse_nuevo.glb"
var records:Array[Dictionary]=[]
var capture_view:SubViewport
var camera:Camera3D
var capture_dir:=""

func _initialize()->void:
	call_deferred("review")

func studio(stage:Node3D)->void:
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(0.035,0.041,0.055)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(0.80,0.84,0.95)
	env.ambient_light_energy=0.70
	var world:=WorldEnvironment.new();world.environment=env;stage.add_child(world)
	for params in [[Vector3(-40.0,-25.0,0.0),Color(1.0,0.89,0.74),2.0],[Vector3(-25.0,145.0,0.0),Color(0.7,0.86,1.0),1.2]]:
		var light:=DirectionalLight3D.new()
		stage.add_child(light);light.rotation_degrees=params[0];light.light_color=params[1];light.light_energy=params[2]
		light.shadow_enabled=true
	var plane:=MeshInstance3D.new();var mesh:=PlaneMesh.new();mesh.size=Vector2(14,14);plane.mesh=mesh
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color(0.08,0.082,0.10);mat.roughness=0.85;plane.material_override=mat
	stage.add_child(plane)
	camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;stage.add_child(camera);camera.current=true

func shot(binding,height:float,label:String,clip:String,elapsed:float,angle:=0.0)->bool:
	if capture_view==null:return true
	binding.home.visible=true
	if not binding.advance(elapsed,clip):return false
	camera.position=Vector3(sin(angle)*5.0,height*0.65,cos(angle)*5.0)
	camera.size=height*1.25
	camera.look_at(Vector3(0,height*0.5,0))
	for frame in range(2):await process_frame
	await RenderingServer.frame_post_draw
	var image:=capture_view.get_texture().get_image()
	if image==null or image.is_empty():return false
	return image.save_png(capture_dir.path_join(label+".png"))==OK

func sample_skin(binding,mesh:MeshInstance3D)->Dictionary:
	var rig:Skeleton3D=binding.skeleton
	var local_rows:Array[Array]=[]
	var edges:Array[Vector3]=[]
	if mesh.skin==null:return {"rows":local_rows,"edges":edges}
	var slots:Array[int]=[]
	for slot in range(mesh.skin.get_bind_count()):
		var bone:=mesh.skin.get_bind_bone(slot)
		if bone<0:bone=rig.find_bone(mesh.skin.get_bind_name(slot))
		slots.append(bone)
	for surf in range(mesh.mesh.get_surface_count()):
		var arr:=mesh.mesh.surface_get_arrays(surf)
		var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var indices=arr[Mesh.ARRAY_INDEX]
		var joints=arr[Mesh.ARRAY_BONES]
		var weights=arr[Mesh.ARRAY_WEIGHTS]
		if joints==null or weights==null or verts.is_empty() or indices==null or indices.is_empty():continue
		var stride:=int(joints.size()/verts.size())
		var existing:Dictionary={}
		for offset in range(0,indices.size()-2,3*maxi(1,int(indices.size()/2400.0))):
			for j in range(3):
				var pair:Array[int]=[indices[offset+j],indices[offset+(j+1)%3]]
				var endpoints:Array[int]=[]
				var rest_points:Array[Vector3]=[]
				for id in pair:
					if not existing.has(id):
						var terms:Array[Dictionary]=[]
						for w in range(stride):
							var slot:int=joints[id*stride+w]
							var weight:float=weights[id*stride+w]
							if weight<.001 or slot<0 or slot>=slots.size() or slots[slot]<0:continue
							terms.append({"bone":slots[slot],"local":mesh.skin.get_bind_pose(slot)*verts[id],"weight":weight})
						existing[id]=local_rows.size()
						local_rows.append(terms)
					endpoints.append(existing[id])
					var rest:=Vector3.ZERO
					for term in local_rows[existing[id]]:rest+=(binding.neutral[term.bone]*term.local)*float(term.weight)
					rest_points.append(binding.home.to_local(rig.to_global(rest)))
				var length:=rest_points[0].distance_to(rest_points[1])
				if length>=.002:edges.append(Vector3(endpoints[0],endpoints[1],length))
	return {"rows":local_rows,"edges":edges}

func deformation(binding,geometry:Array)->Dictionary:
	var rig:Skeleton3D=binding.skeleton
	var extreme:=1.0
	var stretched:=0
	var collapsed:=0
	var tested:=0
	for record in geometry:
		var points:Array[Vector3]=[]
		for terms in record.rows:
			var point:=Vector3.ZERO
			for term in terms:point+=(rig.get_bone_global_pose(term.bone)*term.local)*float(term.weight)
			points.append(binding.home.to_local(rig.to_global(point)))
		for edge:Vector3 in record.edges:
			var ratio:=points[int(edge.x)].distance_to(points[int(edge.y)])/edge.z
			extreme=maxf(extreme,ratio)
			if ratio>3.0:stretched+=1
			if ratio<.15:collapsed+=1
			tested+=1
	return {"edges":tested,"max_stretch":extreme,"stretched_fraction":float(stretched)/maxi(tested,1),"collapsed_fraction":float(collapsed)/maxi(tested,1)}

func review()->void:
	var args:=OS.get_cmdline_user_args()
	var capture_index:=args.find("--capture-dir")
	if capture_index>=0 and capture_index+1<args.size() and DisplayServer.get_name()!="headless":
		capture_dir=args[capture_index+1]
		DirAccess.make_dir_recursive_absolute(capture_dir)
		root.size=Vector2i(96,96)
		root.position=Vector2i(-20000,-20000)
		capture_view=SubViewport.new();capture_view.size=Vector2i(960,960);capture_view.own_world_3d=true
		capture_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(capture_view)
	var stage:=Node3D.new()
	if capture_view!=null:
		capture_view.add_child(stage);studio(stage)
	else:root.add_child(stage)
	var driver=ROSTER.Driver.new()
	if not driver.bind(stage):
		push_error("The shared animation bank is unavailable")
		quit(1);return
	var proxy:="--proxy" in args
	var review_index:=args.find("--index")
	var index:=int(args[review_index+1])-1 if review_index>=0 and review_index+1<args.size() else -1
	var indexes_arg:=args.find("--indexes")
	var done:=0
	var failed:=0
	var indexes:=[0] if proxy else ([index] if index>=0 else range(ROSTER.SLUGS.size()))
	if not proxy and indexes_arg>=0 and indexes_arg+1<args.size():
		indexes=[]
		for value in args[indexes_arg+1].split(",",false):
			var id:=int(value)-1
			if id>=0 and id<ROSTER.SLUGS.size() and id not in indexes:indexes.append(id)
	var count:=indexes.size()
	for i:int in indexes:
		var body:=Node3D.new()
		stage.add_child(body)
		if capture_view==null:
			body.position=Vector3(float(i%6)*3.5,0.0,float(i/6)*4.0)
			body.rotation.y=float(i)*0.2
		var height:float=DEMO.MONSTERS[i][1]
		var binding=ROSTER.attach(body,i,height,driver,PROXY if proxy else "")
		if binding==null:
			print("MISSING/INVALID: ",ROSTER.asset_path(i))
			failed+=1;continue
		var geometry:Array=[]
		for mesh in binding.model.find_children("*","MeshInstance3D",true,false):geometry.append(sample_skin(binding,mesh))
		var before:Transform3D=binding.skeleton.get_bone_global_pose(binding.skeleton.find_bone("LeftLeg"))
		var changed:=false
		var worst_floor:=0.0
		var worst_stretch:=0.0
		var worst_stretch_ratio:=0.0
		var worst_collapse:=0.0
		var sampled_edges:=0
		var passed:=true
		for clip in ["Idle","v4_monk_run_normal"]:
			for tick in range(15):
				if not binding.advance(float(tick)*0.1,clip):passed=false;continue
				var floor:float=binding.floor_y()
				if not is_finite(floor):passed=false;continue
				worst_floor=maxf(worst_floor,absf(floor))
				var bones:Skeleton3D=binding.skeleton
				for j in range(bones.get_bone_count()):
					if not bones.get_bone_global_pose(j).is_finite():passed=false
				changed=changed or not before.is_equal_approx(bones.get_bone_global_pose(bones.find_bone("LeftLeg")))
				if tick%4==0:
					var deform:=deformation(binding,geometry)
					worst_stretch=maxf(worst_stretch,float(deform.stretched_fraction))
					worst_stretch_ratio=maxf(worst_stretch_ratio,float(deform.max_stretch))
					worst_collapse=maxf(worst_collapse,float(deform.collapsed_fraction))
					sampled_edges=int(deform.edges)
		if worst_floor>0.06 or not changed or sampled_edges<100 or worst_stretch>0.02 or worst_collapse>0.02:passed=false
		if capture_view!=null:
			var slug:String=ROSTER.SLUGS[i]
			passed=(await shot(binding,height,slug+"_idle_front","Idle",0.32)) and passed
			passed=(await shot(binding,height,slug+"_idle_quarter","Idle",0.85,0.64)) and passed
			passed=(await shot(binding,height,slug+"_run_quarter","v4_monk_run_normal",0.42,0.64)) and passed
		var result:={"monster":ROSTER.SLUGS[i],"proxy":proxy,"sole_samples":binding.soles.size(),"max_clearance_m":snappedf(worst_floor,0.001),"animations_move":changed,"sampled_edges":sampled_edges,"maximum_edge_stretch":worst_stretch_ratio,"fraction_edges_stretched_over_3x":worst_stretch,"fraction_edges_collapsed":worst_collapse,"passed":passed}
		records.append(result)
		print("REVIEW ",JSON.stringify(result))
		if passed:done+=1
		else:failed+=1
		body.free()
	print("Shared sample count: ",driver.samples.size()," | valid: ",done," / ",count," | failed: ",failed," | proxy_test: ",proxy)
	var report_index:=args.find("--report")
	if report_index>=0 and report_index+1<args.size():
		var report:=FileAccess.open(args[report_index+1],FileAccess.WRITE)
		if report!=null:report.store_string(JSON.stringify({"pass":failed==0,"proxy":proxy,"records":records},"  "));report.close()
	stage.free()
	quit(1 if failed else 0)
