extends SceneTree
## One-off geometry measurement of the supplied visual Monk's skin. Identify
## sole points in dominant bind-bone coordinates for inexpensive runtime grounding.
func _initialize()->void:call_deferred("run")
func run()->void:
	var model:Node3D=load("res://assets/demo-almas/class_models/monje_eclipse_nuevo.glb").instantiate()
	root.add_child(model)
	var rig:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
	for n in model.find_children("*","AnimationPlayer",true,false):
		n.stop();n.active=false
	rig.reset_bone_poses();rig.force_update_all_bone_transforms()
	var points:Dictionary={}
	for mesh_node in model.find_children("*","MeshInstance3D",true,false):
		var mesh:MeshInstance3D=mesh_node
		if mesh.skin==null:continue
		for surface in range(mesh.mesh.get_surface_count()):
			var arrays:=mesh.mesh.surface_get_arrays(surface)
			var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var joints:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
			var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
			var count:=joints.size()/verts.size()
			for i in range(verts.size()):
				var best:=0
				for j in range(1,count):
					if weights[i*count+j]>weights[i*count+best]:best=j
				if weights[i*count+best]<0.75:continue
				var bind_idx:=joints[i*count+best]
				var bone:=mesh.skin.get_bind_bone(bind_idx)
				if bone<0:bone=rig.find_bone(mesh.skin.get_bind_name(bind_idx))
				if bone<0:continue
				var name:=rig.get_bone_name(bone)
				if name not in ["LeftFoot","LeftToeBase","RightFoot","RightToeBase"]:continue
				var local:=mesh.skin.get_bind_pose(bind_idx)*verts[i]
				var world:=rig.to_global(rig.get_bone_global_pose(bone)*local)
				if not points.has(name):points[name]=[]
				points[name].append({"local":local,"world":world})
	for name in points:
		var candidates:Array=points[name];candidates.sort_custom(func(a,b):return a.world.y<b.world.y)
		var lowest:float=candidates[0].world.y
		var sole:Array=candidates.filter(func(p):return p.world.y<lowest+0.025)
		print(name," points ",candidates.size()," sole ",sole.size()," lowest ",lowest)
		# Sample spread across heel/toe and left/right shell edges, not only a
		# single vertex that may become higher once the boot pitches in a stride.
		var selected:Array=[sole[0]]
		for axis in [0,2]:
			sole.sort_custom(func(a,b):return a.world[axis]<b.world[axis])
			selected.append(sole[0]);selected.append(sole.back())
		for p in selected:print("  ",p.local," world ",p.world)
	quit()
