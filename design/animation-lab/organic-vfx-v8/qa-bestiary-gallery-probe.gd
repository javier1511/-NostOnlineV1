extends SceneTree
const VIEW=preload("res://arcade_view.tscn")

func _initialize()->void:call_deferred("run")
func frame_wait()->void:
	for i in range(4):await process_frame

func bounds(a:MeshInstance3D)->AABB:
	return a.global_transform*a.mesh.get_aabb()

func _add_obstacle(obstacles:Array,box:AABB,id:String)->void:
	# Grass and floor markings are intentionally shorter than 0.35 m.
	if box.end.y>0.35 and box.position.z<=29 and box.end.z>=10:
		obstacles.append({"box":box,"id":id})

func collect_obstacles(arena:Node3D)->Array:
	var obstacles:Array=[]
	for child in arena.get_children():
		if child is MeshInstance3D and child.mesh!=null and child.is_visible_in_tree():
			_add_obstacle(obstacles,bounds(child),str(child.name))
	for root_name in ["SantuarioArteRefinado","SantuarioDetalle3D","SantuarioArteOriginal"]:
		var group:Node3D=arena.get_node_or_null(root_name)
		if not is_instance_valid(group) or not group.is_visible_in_tree():continue
		for child in group.find_children("*","MeshInstance3D",true,false):
			if child.mesh!=null and child.is_visible_in_tree():
				_add_obstacle(obstacles,bounds(child),str(group.get_path_to(child)))
		for child in group.find_children("*","MultiMeshInstance3D",true,false):
			if child.multimesh==null or child.multimesh.mesh==null or not child.is_visible_in_tree():continue
			for i in range(child.multimesh.instance_count):
				var b:AABB=child.global_transform*child.multimesh.get_instance_transform(i)*child.multimesh.mesh.get_aabb()
				_add_obstacle(obstacles,b,str(child.name)+"#"+str(i))
	return obstacles

func clearance(point:Vector3,r:float,height:float,box:AABB)->float:
	if box.position.y>height or box.end.y<0.01:return INF
	var x:=maxf(maxf(box.position.x-point.x,point.x-box.end.x),0.0)
	var z:=maxf(maxf(box.position.z-point.z,point.z-box.end.z),0.0)
	return sqrt(x*x+z*z)-r

func input_key(code:int,pressed:bool=true)->InputEventKey:
	var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=pressed
	return e

func run()->void:
	root.size=Vector2i(96,96);root.borderless=true;root.set_flag(Window.FLAG_NO_FOCUS,true)
	root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
	var stage:=SubViewport.new();stage.size=Vector2i(1280,720);stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var view:Control=VIEW.instantiate();stage.add_child(view)
	var a:Node3D=view.arena
	a.set_physics_process(false)
	await frame_wait()
	var obstacles:=collect_obstacles(a)
	assert(obstacles.size()>20)
	var smallest:=INF;var min_inspection:=INF
	var collisions:Array[String]=[]
	var homes:Array[Vector2]=[]
	var radius_by_index:Array[float]=[]
	for row in view.bestiary_3d.beasts:
		var t:Dictionary=row.target
		var point:Vector3=t.home
		var r:=0.0
		if row.has("binding"):
			# Meshy FBX skin-space bone transforms can make unposed raw
			# MeshInstance AABBs too small. Use rig's padded normalized bounds.
			var h0:float=row.height
			var half:Vector3=row.binding.pose_bounds.size*0.5-Vector3.ONE*maxf(0.25,h0*0.32)
			r=Vector2(half.x,half.z).length()+0.30
		else:
			for mesh in row.model.find_children("*","MeshInstance3D",true,false):
				if mesh.mesh==null:continue
				var box:=bounds(mesh)
				for i in range(8):
					var corner:=box.get_endpoint(i)-point
					r=maxf(r,Vector2(corner.x,corner.z).length())
			r+=0.30
		var h:float=row.height+0.4
		var mini_dist:=INF;var nearest:=""
		var inspect_dist:=INF
		for obstacle in obstacles:
			var d:=clearance(point,r,h,obstacle.box)
			if d<mini_dist:mini_dist=d;nearest=obstacle.id
			inspect_dist=minf(inspect_dist,clearance(point+Vector3(0,0,1.12),0.85,2.0,obstacle.box))
		smallest=minf(smallest,mini_dist);min_inspection=minf(min_inspection,inspect_dist)
		print("Station ",t.monster_index+1," radius ",snappedf(r,0.001)," pos ",point," clearance ",snappedf(mini_dist,0.001)," near ",nearest," inspect ",snappedf(inspect_dist,0.001))
		if mini_dist<0.0 or inspect_dist<0.0:collisions.append(str(t.monster_index+1)+":"+nearest)
		homes.append(Vector2(point.x,point.z));radius_by_index.append(r)
	assert(homes.size()==18)
	for i in range(homes.size()):
		for j in range(i+1,homes.size()):
			assert(homes[i].distance_to(homes[j])>radius_by_index[i]+radius_by_index[j],"Stations too close %s, %s"%[i+1,j+1])
	print("GEOMETRY obstacles=",obstacles.size()," minimum clearance=",smallest," min inspection=",min_inspection," potential conflicts=",collisions)
	# Geometry is checked after behavior so failures do not hide safe-B evidence.
	# Revisit the formerly overlapping Mastin de Ceniza (station 08).
	a.selected_monster=6
	a._unhandled_key_input(input_key(KEY_B))
	assert(a.bestiary_inspecting)
	var hp:float=a.health
	for i in range(240):a.advance_combo(1.0/60.0)
	assert(is_equal_approx(hp,a.health),"B lost Vida")
	print("SAFE B: hp ",hp," -> ",a.health," after 4 simulated seconds")
	await frame_wait()
	await RenderingServer.frame_post_draw
	assert(stage.get_texture().get_image().save_png("res://design/animation-lab/organic-vfx-v8/bestiario_mastin_inspeccion_segura.png")==OK)
	assert(a.request_combo("light"))
	assert(not a.bestiary_inspecting,"Attack did not exit inspection")
	for i in range(180):a.advance_combo(1.0/60.0)
	assert(a.health<hp,"Hostile pulse did not reactivate")
	print("ATTACK EXIT: hp ",hp," -> ",a.health)
	# Leave combat range before clearing the legitimate guard/reaction timer.
	a.hero.position=Vector3(30,0,0)
	for i in range(180):
		a.update_guard(false,1.0/60.0)
		a.advance_combo(1.0/60.0)
	assert(a.can_switch_class(),"Combat recovery incomplete")
	a._unhandled_key_input(input_key(KEY_B))
	assert(a.bestiary_inspecting)
	var before:Vector3=a.hero.position
	for i in range(10):a.step_mobility(1.0/60.0,Vector3.RIGHT,false,0.0)
	assert(a.hero.position.distance_to(before)>0.01)
	assert(not a.bestiary_inspecting,"Move did not exit inspection")
	print("MOVEMENT EXIT PASS")
	a.hero.position=Vector3(30,0,0)
	for slot in range(3):
		a.skill_loadout.setup("user://qa_bestiary_slots.cfg")
		a.energy=100;var id:String=a.skill_loadout.get_assignment(a.active_class_index,slot)
		assert(not id.is_empty())
		a._unhandled_key_input(input_key(KEY_1+slot))
		assert(a.skill_loadout.is_casting(),"Alias not casting")
		assert(a.skill_loadout.last_cast.id==id)
		print("ALIAS ",slot+1," -> ",slot+4," ",id)
		for i in range(500):a.advance_combo(1.0/60.0)
	assert(collisions.is_empty(),"Geometry conflict "+str(collisions))
	print("BESTIARY GALERY PASS")
	quit()
