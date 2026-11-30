extends RefCounted
## Visual-only retarget. The proven controller, collisions and original motion rig remain intact.
const MODEL_PATHS := {
	3:"res://assets/demo-almas/class_models/roster_v7/monje_eclipse.glb",
	4:"res://assets/demo-almas/class_models/roster_v7/impulso.glb",
	5:"res://assets/demo-almas/class_models/roster_v7/espectro.glb",
	6:"res://assets/demo-almas/class_models/roster_v7/arcanista.glb",
	7:"res://assets/demo-almas/class_models/roster_v7/centinela.glb"
}
const NEXT := {"Hips":"Spine02","Spine02":"Spine01","Spine01":"Spine","Spine":"neck","neck":"Head","Head":"head_end","LeftShoulder":"LeftArm","RightShoulder":"RightArm","LeftArm":"LeftForeArm","RightArm":"RightForeArm","LeftForeArm":"LeftHand","RightForeArm":"RightHand","LeftUpLeg":"LeftLeg","RightUpLeg":"RightLeg","LeftLeg":"LeftFoot","RightLeg":"RightFoot","LeftFoot":"LeftToeBase","RightFoot":"RightToeBase"}
const HEIGHTS := {3:1.90,4:1.76,5:1.82,6:1.78,7:1.94}
# Shoe sole samples measured against the supplied Monk mesh's actual skin
# (build-tools/probe_monje_outsoles.gd). Joint height alone is not shoe height.
const MONK_SOLES := {
	"LeftFoot":[Vector3(-13.95761,6.184678,6.214607),Vector3(-14.54046,8.77358,1.19469),Vector3(-1.001066,19.97394,7.474703),Vector3(-12.2938,6.004234,8.445358),Vector3(-7.313368,20.52983,-3.317228)],
	"LeftToeBase":[Vector3(-6.145271,7.076719,-4.942502),Vector3(6.933346,8.492807,-4.817198),Vector3(-5.973709,9.002413,-3.215319),Vector3(-6.446518,5.932714,-3.358603),Vector3(2.973635,14.83513,-2.690397)],
	"RightFoot":[Vector3(13.15189,11.4743,-0.012739),Vector3(0.807241,19.83403,7.231613),Vector3(13.73552,10.35402,-0.079922),Vector3(12.14776,5.349358,8.512789),Vector3(7.737761,20.40612,-3.426016)],
	"RightToeBase":[Vector3(5.850325,6.541199,-4.835353),Vector3(5.677065,8.894016,-4.418277),Vector3(-7.035749,8.703213,-3.045653),Vector3(5.81632,6.209183,-2.346692),Vector3(-2.981468,14.51147,-2.92232)]
}
const REFERENCE_SOLES := {
	"LeftFoot":[Vector3(-10.65010,14.98767,-0.53948)],"LeftToeBase":[Vector3(5.57266,12.26986,-4.58462)],
	"RightFoot":[Vector3(10.92268,14.42154,-0.47623)],"RightToeBase":[Vector3(-6.40153,10.24161,-4.64227)]
}
const CHAR_SHADER=preload("res://arcade_character.gdshader")
const OUTLINE=preload("res://arcade_outline.gdshader")
const MATERIALS=preload("res://isometric_materials.gd")
var smooth_render:=false
var render_pairs:Array[Dictionary]=[]
var base:Node3D
var source:Skeleton3D
var model:Node3D
var target:Skeleton3D
var source_rest:Array[Transform3D]=[]
var target_rest:Array[Transform3D]=[]
var mapping:Array[int]=[]
var original_meshes:Array[MeshInstance3D]=[]
var active:=false
var source_hips:=-1
var target_hips:=-1
var source_toes:Array[int]=[]
var target_toes:Array[int]=[]
var parent_align:=Basis.IDENTITY
var idle_weight:=1.0
var current_class:=0
var display_anchors:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var display_support:Array[float]=[0.0,0.0]
var complete_meshy_avatar:=false
var exact_pose_avatar:=false
var outsole_samples:Array[Array]=[]
# Only compact bone/position/weight sample arrays; never retain the PackedScene
# or GLB textures. This cache survives class changes but stays scoped to one
# display/controller and is invalidated by source path + modification date.
var outsole_cache:Dictionary={}
var outsole_cache_hits:=0
var outsole_measurements:=0
var outsole_bones:Array[int]=[]
var outsole_world:Array[Transform3D]=[]
func bind(base_node:Node3D,source_skeleton:Skeleton3D):
	base=base_node
	source=source_skeleton
	source_rest=_rest(source)
	source_hips=source.find_bone("Hips")
	for name in ["LeftToeBase","RightToeBase"]:
		source_toes.append(source.find_bone(name))
	for child in base.find_children("*","MeshInstance3D",true,false):
		var mesh:=child as MeshInstance3D
		if mesh.skin!=null:
			original_meshes.append(mesh)
func _rest(s:Skeleton3D)->Array[Transform3D]:
	var poses:Array[Transform3D]=[]
	for i in range(s.get_bone_count()):
		var p:=s.get_bone_parent(i)
		poses.append((poses[p] if p>=0 else Transform3D.IDENTITY)*s.get_bone_rest(i))
	return poses
func _map_name(name:String)->String:
	var value:=name
	if ":" in value:value=value.get_slice(":",value.get_slice_count(":")-1)
	if value.begins_with("mixamorig_"):value=value.trim_prefix("mixamorig_")
	if name.to_lower().contains("mixamo"):
		match value:
			"Spine":return "Spine02"
			"Spine1":return "Spine01"
			"Spine2":return "Spine"
			"Neck":return "neck"
	if value=="Neck":value="neck"
	return value
func _show_base(visible:bool):
	for mesh in original_meshes:
		if is_instance_valid(mesh):mesh.visible=visible
	for child in source.get_children():
		if child is BoneAttachment3D and child.name.begins_with("VestuarioB"):
			child.visible=visible
func clear():
	active=false
	render_pairs.clear()
	_show_base(true)
	if is_instance_valid(model):
		base.remove_child(model)
		model.queue_free()
	model=null
	target=null
	target_hips=-1
	mapping.clear()
	target_toes.clear()
	complete_meshy_avatar=false
	exact_pose_avatar=false
	outsole_samples.clear()
	outsole_bones.clear()
	outsole_world.clear()
	display_support.fill(0.0)
func select(index:int,preview_path:="")->bool:
	clear()
	if not MODEL_PATHS.has(index):return false
	var path:String=preview_path if not preview_path.is_empty() else MODEL_PATHS[index]
	complete_meshy_avatar=path.contains("/roster_v7/")
	exact_pose_avatar=index==3 and not complete_meshy_avatar
	if not ResourceLoader.exists(path):return false
	var packed:=load(path) as PackedScene
	if packed==null:return false
	model=packed.instantiate() as Node3D
	if model==null:return false
	model.name="ModeloClaseB"
	base.add_child(model)
	var candidates:=model.find_children("*","Skeleton3D",true,false)
	if candidates.is_empty():
		clear()
		return false
	target=candidates[0] as Skeleton3D
	for ap in model.find_children("*","AnimationPlayer",true,false):
		ap.stop()
		ap.active=false
	var bounds:=AABB()
	var first:=true
	for n in model.find_children("*","MeshInstance3D",true,false):
		var m:=n as MeshInstance3D
		if not m.mesh:continue
		var local:Transform3D=base.global_transform.affine_inverse()*m.global_transform
		var b: AABB=local*m.mesh.get_aabb()
		# Meshy skins bind metre-space vertices through a centimetre-scale armature.
		# The raw skinned AABB is authored in metres; avoid applying scale twice.
		if m.skin!=null and b.size.y<0.1 and m.mesh.get_aabb().size.y>0.5:
			b=m.mesh.get_aabb()
		bounds=b if first else bounds.merge(b)
		first=false
		for surf in range(m.mesh.get_surface_count()):
			var prev:=m.get_active_material(surf)
			if prev is BaseMaterial3D and prev.albedo_texture:
				var pair:Dictionary
				if index==3 or complete_meshy_avatar:
					# The supplied appearance already has authored albedo,
					# normal and metallic/roughness maps. Preserve the imported
					# PBR material as-is, instead of tinting or reinterpreting it.
					pair={"pixel":prev,"smooth":prev,"user_material_fidelity":true}
				else:
					pair=MATERIALS.character_pair(prev,{"wardrobe_strength":0.0,"asset_brightness":1.12,"silhouette_rim":0.48,"contrast":0.76},true)
				pair.mesh=m;pair.surface=surf
				render_pairs.append(pair)
				m.set_surface_override_material(surf,pair.smooth if smooth_render else pair.pixel)
	if first or bounds.size.y<0.10:
		clear()
		return false
	var ratio:float=float(HEIGHTS[index])/bounds.size.y
	model.scale*=ratio
	model.position.y-=bounds.position.y*ratio
	model.position.x-=bounds.get_center().x*ratio
	model.position.z-=bounds.get_center().z*ratio
	target_rest=_rest(target)
	for i in range(target.get_bone_count()):
		var name:=_map_name(target.get_bone_name(i))
		var s:=source.find_bone(name)
		if s<0:
			for j in range(source.get_bone_count()):
				if source.get_bone_name(j).to_lower()==name.to_lower():
					s=j
					break
		mapping.append(s)
		if s==source_hips:target_hips=i
		if s in source_toes:target_toes.append(i)
	if target_hips<0 or mapping.count(-1)>mapping.size()/2:
		clear()
		return false
	parent_align=target.global_basis.orthonormalized().inverse()*source.global_basis.orthonormalized()
	if complete_meshy_avatar:
		# Cache only the five canonical models; arbitrary preview paths retain
		# their original uncached validation, including changed bind layouts.
		var canonical:bool=path==String(MODEL_PATHS[index])
		var version:=FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else 0
		var key:="%s|%d"%[path,version]
		if canonical and outsole_cache.has(key):
			outsole_samples.assign(outsole_cache[key].duplicate(true))
			outsole_cache_hits+=1
		else:
			_measure_outsole_samples()
			outsole_measurements+=1
			if canonical and not outsole_samples.is_empty():
				# Drop older versions of this same model, never keep a GLB alive.
				for previous in outsole_cache.keys():
					if String(previous).begins_with(path+"|"):outsole_cache.erase(previous)
				outsole_cache[key]=outsole_samples.duplicate(true)
		_index_outsole_samples()
		if outsole_samples.is_empty():
			clear()
			return false
	_show_base(false)
	active=true
	current_class=index
	idle_weight=1.0
	if index==7 and not complete_meshy_avatar:
		preload("res://centinela_display_sword.gd").attach(target)
	if index==3 or complete_meshy_avatar:
		model.set_meta("user_supplied_appearance",true)
	sync(true)
	# The user's Monk is a complete appearance. Never graft the previous
	# vestments or generated attachments onto this new model.
	if index!=3 and not complete_meshy_avatar:preload("res://demo_wardrobe.gd").apply_visible_model(target,index)
	return true
func set_render_style(use_smooth:bool):
	smooth_render=use_smooth
	MATERIALS.apply_pairs(render_pairs,smooth_render)
	if is_instance_valid(model):MATERIALS.style_wardrobe(model,smooth_render)

func _sole_height(rig:Skeleton3D,points:Dictionary)->float:
	var lowest:=INF
	for name in points:
		var bone:=rig.find_bone(name)
		if bone<0:continue
		var pose:=rig.get_bone_global_pose(bone)
		for point in points[name]:
			lowest=minf(lowest,rig.to_global(pose*point).y)
	return lowest

func visible_outsole_height()->float:
	if complete_meshy_avatar and is_instance_valid(target):
		return _visible_skin_outsole()
	return _sole_height(target,MONK_SOLES) if current_class==3 and is_instance_valid(target) else INF

func _measure_outsole_samples()->void:
	# Select real skinned shoe vertices in their original bind space. These
	# points support every Meshy rig's distinct size, orientation and footwear.
	outsole_samples.clear()
	var candidates:Dictionary={}
	# Resolve bone names and compose the rest transform once. Most vertices
	# are not dominated by a shoe bone, so never build term dictionaries for
	# those vertices. The exact weight threshold and sample selection remain.
	var foot_names:Dictionary={}
	for i in range(target.get_bone_count()):
		var name:=_map_name(target.get_bone_name(i))
		if name in ["LeftFoot","LeftToeBase","RightFoot","RightToeBase"]:foot_names[i]=name
	var target_to_world:=target.global_transform
	var rest_world:Array[Transform3D]=[]
	for rest_transform in target_rest:rest_world.append(target_to_world*rest_transform)
	for mesh_node in model.find_children("*","MeshInstance3D",true,false):
		var mesh:=mesh_node as MeshInstance3D
		if not mesh.mesh or not mesh.skin:continue
		var bind_bones:=PackedInt32Array()
		var bind_poses:Array[Transform3D]=[]
		for b in range(mesh.skin.get_bind_count()):
			var bone:=mesh.skin.get_bind_bone(b)
			if bone<0:bone=target.find_bone(mesh.skin.get_bind_name(b))
			bind_bones.append(bone)
			bind_poses.append(mesh.skin.get_bind_pose(b))
		for surface in range(mesh.mesh.get_surface_count()):
			var arrays:=mesh.mesh.surface_get_arrays(surface)
			if not arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array or not arrays[Mesh.ARRAY_BONES] is PackedInt32Array or not arrays[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array:continue
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var joints:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
			var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
			if vertices.is_empty():continue
			var count:int=joints.size()/vertices.size()
			if count not in [4,8] or weights.size()!=joints.size():continue
			for i in range(vertices.size()):
				var first:=i*count
				var best:=0
				for j in range(1,count):
					if weights[first+j]>weights[first+best]:best=j
				if weights[first+best]<0.65:continue
				var slot:=joints[first+best]
				if slot<0 or slot>=bind_bones.size():continue
				var dominant:=bind_bones[slot]
				if dominant<0 or dominant>=target.get_bone_count():continue
				if not foot_names.has(dominant):continue
				var name:String=foot_names[dominant]
				var entries:Array[Dictionary]=[]
				var rest:=Vector3.ZERO
				for j in range(count):
					var weight:=weights[first+j]
					if weight<=0.00001:continue
					var bind_index:=joints[first+j]
					if bind_index<0 or bind_index>=bind_bones.size():continue
					var bone:=bind_bones[bind_index]
					if bone<0 or bone>=target.get_bone_count():continue
					var local:=bind_poses[bind_index]*vertices[i]
					entries.append({"bone":bone,"local":local,"weight":weight})
					rest+=(rest_world[bone]*local)*weight
				if entries.is_empty():continue
				if not candidates.has(name):candidates[name]=[]
				var bucket:Array=candidates[name]
				bucket.append({"rest":rest,"entries":entries})
				if bucket.size()>256:
					bucket.sort_custom(func(a,b):return a.rest.y<b.rest.y)
					bucket.resize(128)
	for name in candidates:
		var bucket:Array=candidates[name]
		if bucket.is_empty():continue
		bucket.sort_custom(func(a,b):return a.rest.y<b.rest.y)
		var lowest:float=bucket[0].rest.y
		var sole:Array=bucket.filter(func(point):return point.rest.y<=lowest+0.035)
		for i in range(mini(12,sole.size())):outsole_samples.append(sole[i].entries)
		for axis in [0,2]:
			sole.sort_custom(func(a,b):return a.rest[axis]<b.rest[axis])
			outsole_samples.append(sole[0].entries)
			outsole_samples.append(sole.back().entries)

func _index_outsole_samples()->void:
	outsole_bones.clear()
	outsole_world.clear()
	var slots:Dictionary={}
	for sample in outsole_samples:
		for entry in sample:
			var bone:int=entry.bone
			if not slots.has(bone):
				slots[bone]=outsole_bones.size()
				outsole_bones.append(bone)
				outsole_world.append(Transform3D.IDENTITY)
			entry.slot=slots[bone]

func _visible_skin_outsole()->float:
	var lowest:=INF
	# A handful of foot/toe/leg bone poses are shared by all ~64 samples.
	# Compose each exactly once per current pose instead of querying the
	# Skeleton3D and world transform for every weighted vertex contribution.
	var skeleton_world:=target.global_transform
	for i in range(outsole_bones.size()):
		outsole_world[i]=skeleton_world*target.get_bone_global_pose(outsole_bones[i])
	for sample in outsole_samples:
		var point:=Vector3.ZERO
		for entry in sample:
			point+=(outsole_world[entry.slot]*entry.local)*float(entry.weight)
		lowest=minf(lowest,point.y)
	return lowest

func debug_outsole_cache()->Dictionary:
	return {"models":outsole_cache.size(),"measurements":outsole_measurements,"hits":outsole_cache_hits,"samples":outsole_samples.size(),"unique_bones":outsole_bones.size()}

func sync(idle:=false,support:Array=[],ground_height:=NAN):
	if not active or not is_instance_valid(target):return
	source.force_update_all_bone_transforms()
	# The supplied Monk was bound to an exact duplicate of the source rig.
	# Keep the actual animation pose, without the generic avatar's neutral
	# idle corrections designed for differing body proportions.
	idle_weight=0.0 if exact_pose_avatar or complete_meshy_avatar else lerpf(idle_weight,1.0 if idle else 0.0,0.19)
	var new_world:Array[Basis]=[]
	var inverse:=parent_align.inverse()
	for i in range(target.get_bone_count()):
		var parent:=target.get_bone_parent(i)
		var parent_basis:Basis=new_world[parent] if parent>=0 else Basis.IDENTITY
		var src:=mapping[i]
		var desired:Basis
		if src>=0:
			var src_rot:=source.get_bone_global_pose(src).basis.orthonormalized()
			var delta:=src_rot*source_rest[src].basis.orthonormalized().inverse()
			desired=(parent_align*delta*inverse*target_rest[i].basis.orthonormalized()).orthonormalized()
			var next_name:String=NEXT.get(source.get_bone_name(src),"")
			if not exact_pose_avatar and not next_name.is_empty():
				var src_child:=source.find_bone(next_name)
				var tgt_child:=target.find_bone(next_name)
				if src_child>=0 and tgt_child>=0:
					var aim:Vector3=(parent_align*(source.get_bone_global_pose(src_child).origin-source.get_bone_global_pose(src).origin)).normalized()
					var current:Vector3=(desired*target.get_bone_rest(tgt_child).origin).normalized()
					if aim.length_squared()>0.8 and current.length_squared()>0.8:
						desired=(Basis(Quaternion(current,aim))*desired).orthonormalized()
			if complete_meshy_avatar and source.get_bone_name(src).contains("Hand") and source.get_bone_name(src).length()>9:
				# The new meshes keep independently fitted finger chains. Apply
				# the local authored flexion relative to the visible hand parent.
				var digit_delta:=source.get_bone_rest(src).basis.orthonormalized().inverse()*Basis(source.get_bone_pose_rotation(src))
				desired=(parent_basis*target.get_bone_rest(i).basis.orthonormalized()*digit_delta).orthonormalized()
		else:
			desired=parent_basis*target.get_bone_rest(i).basis.orthonormalized()
		if idle_weight>0.001:
			var neutral:=target_rest[i].basis.orthonormalized()
			var name:=target.get_bone_name(i)
			if name=="Head":
				neutral=Basis(Vector3.RIGHT,deg_to_rad(-12.0))*neutral
			for side_name in ["Left","Right"]:
				var side:=1.0 if side_name=="Left" else -1.0
				if name==side_name+"Arm" or name==side_name+"ForeArm":
					var next_id:=target.find_bone(side_name+"ForeArm" if name==side_name+"Arm" else side_name+"Hand")
					if next_id>=0:
						var current_dir:Vector3=(neutral*target.get_bone_rest(next_id).origin).normalized()
						var spread:=0.17 if current_class!=5 else 0.28
						var aim:=Vector3(side*spread,-0.96,0.12)
						neutral=(Basis(Quaternion(current_dir,aim.normalized()))*neutral).orthonormalized()
			desired=Basis(desired.get_rotation_quaternion().slerp(neutral.get_rotation_quaternion(),idle_weight))
		target.set_bone_pose_rotation(i,(parent_basis.inverse()*desired).get_rotation_quaternion())
		new_world.append(desired)
	var delta_pos:=source.get_bone_pose_position(source_hips)-source.get_bone_rest(source_hips).origin
	var ratio:float=source.global_basis.get_scale().y/maxf(0.00001,target.global_basis.get_scale().y)
	target.set_bone_pose_position(target_hips,target.get_bone_rest(target_hips).origin+parent_align*delta_pos*ratio)
	target.force_update_all_bone_transforms()
	if exact_pose_avatar or complete_meshy_avatar:
		# This exact rig already follows the source's corrected stance. A second
		# independent IK lock distorted the visible knees, particularly at turns.
		# Correct only shoe geometry clearance, never re-solve the legs here.
		var measured:=_visible_skin_outsole() if complete_meshy_avatar else _sole_height(target,MONK_SOLES)
		var reference:=_sole_height(source,REFERENCE_SOLES)
		if is_finite(ground_height):
			# The original gait includes a real airborne phase. Keep that phase,
			# but set ordinary support/idle frames down onto the actual floor.
			var clearance:=reference-ground_height
			reference=ground_height+(0.005 if idle or clearance<0.075 else clearance)
		var max_fit:=0.45 if complete_meshy_avatar else 0.24
		var fit:=clampf(reference-measured,-max_fit,max_fit)
		if is_finite(fit):
			var p:=target.get_bone_pose_position(target_hips)+target.global_basis.inverse()*Vector3.UP*fit
			target.set_bone_pose_position(target_hips,p)
			target.force_update_all_bone_transforms()
		display_support.fill(0.0)
		return
	if target_toes.size()==2 and source_toes.size()==2:
		var sr:=INF
		var dr:=INF
		for j in range(2):
			if source_toes[j]>=0:
				sr=minf(sr,source.to_global(source.get_bone_global_pose(source_toes[j]).origin).y)
			dr=minf(dr,target.to_global(target.get_bone_global_pose(target_toes[j]).origin).y)
		var fit:float=clampf(sr-dr,-0.17,0.17)
		if is_finite(fit):
			var p:Vector3=target.get_bone_pose_position(target_hips)+target.global_basis.inverse()*Vector3.UP*fit
			target.set_bone_pose_position(target_hips,p)
			target.force_update_all_bone_transforms()
	if not idle and support.size()==2:
		for j in range(2):
			var side:="Left" if j==0 else "Right"
			var toe_id:=target.find_bone(side+"ToeBase")
			var foot_id:=target.find_bone(side+"Foot")
			if toe_id<0 or foot_id<0:continue
			var dst_toe:=target.to_global(target.get_bone_global_pose(toe_id).origin)
			if float(support[j])<0.72:
				display_support[j]=0.0
				continue
			if display_support[j]==0.0:
				display_anchors[j]=dst_toe
			display_support[j]=float(support[j])
			# The visible model has different limb lengths and a different idle
			# stance. Lock its own toes, not the invisible reference rig's toes.
			var shift:Vector3=display_anchors[j]-dst_toe
			shift.y=clampf(shift.y,-0.06,0.06)
			shift=shift.limit_length(0.28)*display_support[j]
			_display_leg(side,target.get_bone_global_pose(foot_id).origin+target.global_basis.inverse()*shift)
			target.force_update_all_bone_transforms()
	else:
		display_support.fill(0.0)
func _display_leg(side:String,desired:Vector3):
	var upper_id:=target.find_bone(side+"UpLeg")
	var lower_id:=target.find_bone(side+"Leg")
	var foot_id:=target.find_bone(side+"Foot")
	if min(upper_id,lower_id,foot_id)<0:return
	var thigh:=target.get_bone_global_pose(upper_id)
	var shin:=target.get_bone_global_pose(lower_id)
	var foot:=target.get_bone_global_pose(foot_id)
	var upper:=thigh.origin.distance_to(shin.origin)
	var lower:=shin.origin.distance_to(foot.origin)
	var ray:=desired-thigh.origin
	var axis:=ray.normalized()
	var bend:Vector3=(shin.origin-thigh.origin).slide(axis).normalized()
	if bend.length_squared()<0.4:return
	var distance:=clampf(ray.length(),absf(upper-lower)+0.1,upper+lower-0.1)
	var along:float=(upper*upper+distance*distance-lower*lower)/(2*distance)
	var h:=sqrt(maxf(0.0,upper*upper-along*along))
	var knee:=thigh.origin+axis*along+bend*h
	var ankle:=thigh.origin+axis*distance
	var q1:=Quaternion((shin.origin-thigh.origin).normalized(),(knee-thigh.origin).normalized())
	var tb:Basis=(Basis(q1)*thigh.basis).orthonormalized()
	var q2:=Quaternion((q1*(foot.origin-shin.origin)).normalized(),(ankle-knee).normalized())
	var sb:Basis=(Basis(q2)*Basis(q1)*shin.basis).orthonormalized()
	var parent:=target.get_bone_global_pose(target.get_bone_parent(upper_id)).basis.orthonormalized()
	target.set_bone_pose_rotation(upper_id,(parent.inverse()*tb).get_rotation_quaternion())
	target.set_bone_pose_rotation(lower_id,(tb.inverse()*sb).get_rotation_quaternion())
	target.set_bone_pose_rotation(foot_id,(sb.inverse()*foot.basis.orthonormalized()).get_rotation_quaternion())

