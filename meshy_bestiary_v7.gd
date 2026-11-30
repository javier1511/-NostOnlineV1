extends RefCounted
## Optional visual replacement for the original 18 training targets. Does not
## own health, locations, movement, combat, or target IDs. Missing models leave
## the current presentation intact; one invisible rig supplies shared clips.

const ROSTER_ROOT:="res://assets/demo-almas/bestiary_models/roster_v7/"
const SLUGS:=["01_litoptero_de_alba","02_zancudo_de_brisa","03_brote_caminante","04_rescoldo_errante","05_escarabajo_de_coraza","06_automata_de_relojeria","07_silfo_de_resina","08_mastin_de_ceniza","09_espora_nocturna","10_golem_de_mica","11_mantis_de_pantano","12_centinela_de_escarcha","13_salamandra_de_escoria","14_espectro_de_marea","15_avispon_de_cumbre","16_arbolario_de_esporas","17_titan_de_obsidiana","18_coloso_de_forja"]
const SHARED_SOURCE:="res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb"
const REQUIRED:=["Hips","Head","LeftArm","LeftForeArm","LeftHand","RightArm","RightForeArm","RightHand","LeftUpLeg","LeftLeg","LeftFoot","RightUpLeg","RightLeg","RightFoot"]
const FEET:=["LeftFoot","LeftToeBase","RightFoot","RightToeBase"]
const SAMPLE_HZ:=20.0

static func asset_path(index:int)->String:
	if index<0 or index>=SLUGS.size():return ""
	return ROSTER_ROOT+SLUGS[index]+".glb"

static func rest(s:Skeleton3D)->Array[Transform3D]:
	var transforms:Array[Transform3D]=[]
	for i in range(s.get_bone_count()):
		var p:=s.get_bone_parent(i)
		transforms.append((transforms[p] if p>=0 else Transform3D.IDENTITY)*s.get_bone_rest(i))
	return transforms

static func name_key(name:String)->String:
	var value:=name
	if ":" in value:value=value.get_slice(":",value.get_slice_count(":")-1)
	if value.begins_with("mixamorig_"):value=value.trim_prefix("mixamorig_")
	if name.to_lower().contains("mixamo"):
		match value:
			"Spine":value="Spine02"
			"Spine1":value="Spine01"
			"Spine2":value="Spine"
	return value.to_lower()

static func bone_map(rig:Skeleton3D)->Dictionary:
	var result:Dictionary={}
	for i in range(rig.get_bone_count()):result[name_key(rig.get_bone_name(i))]=i
	return result

class Driver extends RefCounted:
	var root:Node3D
	var skeleton:Skeleton3D
	var player:AnimationPlayer
	var neutral:Array[Transform3D]=[]
	var names:Dictionary={}
	var axes:=Basis.IDENTITY
	var samples:Dictionary={}

	func bind(parent:Node3D)->bool:
		if is_instance_valid(root):return true
		if not ResourceLoader.exists(SHARED_SOURCE):return false
		var packed:=load(SHARED_SOURCE) as PackedScene
		if packed==null:return false
		root=packed.instantiate() as Node3D
		if root==null:return false
		root.name="FuentePosesBestiario"
		root.visible=false
		root.process_mode=Node.PROCESS_MODE_DISABLED
		parent.add_child(root)
		var rigs:=root.find_children("*","Skeleton3D",true,false)
		var players:=root.find_children("*","AnimationPlayer",true,false)
		if rigs.is_empty() or players.is_empty():
			root.free();root=null
			return false
		skeleton=rigs[0] as Skeleton3D
		player=players[0] as AnimationPlayer
		player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		# The shared game's own source already uses the canonical bone names.
		for i in range(skeleton.get_bone_count()):
			var p:=skeleton.get_bone_parent(i)
			neutral.append((neutral[p] if p>=0 else Transform3D.IDENTITY)*skeleton.get_bone_rest(i))
			names[skeleton.get_bone_name(i).to_lower()]=i
		axes=(root.global_basis.inverse()*skeleton.global_basis).orthonormalized()
		return player.has_animation("Idle")

	func sample(clip:String,elapsed:float)->Array[Transform3D]:
		if player==null or not player.has_animation(clip):return []
		var length:=player.get_animation(clip).length
		if length<=0.0:return []
		var tick:=int(floor(fposmod(elapsed,length)*SAMPLE_HZ))
		var key:=clip+":"+str(tick)
		if samples.has(key):return samples[key]
		if player.current_animation!=clip:player.play(clip,0.0)
		player.seek(float(tick)/SAMPLE_HZ,true)
		skeleton.force_update_all_bone_transforms()
		var pose:Array[Transform3D]=[]
		for i in range(skeleton.get_bone_count()):pose.append(skeleton.get_bone_global_pose(i))
		samples[key]=pose
		return pose

class RigBinding extends RefCounted:
	var home:Node3D
	var model:Node3D
	var skeleton:Skeleton3D
	var neutral:Array[Transform3D]=[]
	var mapping:Array[int]=[]
	var soles:Array[Dictionary]=[]
	var axes:=Basis.IDENTITY
	var model_ground_y:=0.0
	var last_tick:=-1
	var last_clip:=""
	var height:=0.0
	var driver:Driver
	# Conservative animated bounds with padding. The notifier gives native
	# visibility events; the synchronous plane test avoids a one-frame stale
	# notification when the camera cuts/turns toward a previously culled mesh.
	var notifier:VisibleOnScreenNotifier3D
	var pose_bounds:=AABB()
	var pose_updates:=0
	var frustum_skips:=0

	func setup_visibility(bounds:AABB)->void:
		pose_bounds=bounds
		notifier=VisibleOnScreenNotifier3D.new()
		notifier.name="VisibilidadPosesBestiario"
		notifier.aabb=pose_bounds
		home.add_child(notifier)

	func intersects_camera()->bool:
		if not is_instance_valid(home) or not home.is_inside_tree():return true
		# When the model is inspected separately (without a camera), preserve
		# the source behavior. Never suppress its initial grounded pose.
		var camera:=home.get_viewport().get_camera_3d()
		if not is_instance_valid(camera) or pose_bounds.size.length_squared()<0.001:return true
		var planes:=camera.get_frustum()
		if planes.size()!=6:return true
		var tr:=home.global_transform
		var center:=tr*pose_bounds.get_center()
		var half:=pose_bounds.size*0.5
		for plane:Plane in planes:
			# Project the three oriented world extents onto each plane. Positive
			# signed distance means outside (Godot camera-frustum convention).
			var n:=plane.normal
			var radius:=absf(n.dot(tr.basis.x))*half.x+absf(n.dot(tr.basis.y))*half.y+absf(n.dot(tr.basis.z))*half.z
			if plane.distance_to(center)>radius:return false
		return true

	func debug_state()->Dictionary:
		return {"pose_updates":pose_updates,"frustum_skips":frustum_skips,"last_tick":last_tick,"near_frustum":intersects_camera(),"notifier_active":is_instance_valid(notifier) and notifier.is_inside_tree()}

	func sample_soles(mesh:MeshInstance3D)->void:
		# Sample mesh skin rather than assuming toe joints lie on shoe soles.
		if mesh.skin==null or mesh.mesh==null:return
		var bind_map:Array[int]=[]
		for slot in range(mesh.skin.get_bind_count()):
			var bone:=mesh.skin.get_bind_bone(slot)
			if bone<0:bone=skeleton.find_bone(mesh.skin.get_bind_name(slot))
			bind_map.append(bone)
		var by_foot:Dictionary={}
		for bone_name in FEET:
			var bone:=skeleton.find_bone(bone_name)
			if bone>=0:by_foot[bone]=[]
		var skin_to_home:=home.global_transform.affine_inverse()*skeleton.global_transform
		var bind_poses:Array[Transform3D]=[]
		for slot in range(mesh.skin.get_bind_count()):bind_poses.append(mesh.skin.get_bind_pose(slot))
		for surf in range(mesh.mesh.get_surface_count()):
			var arrays:=mesh.mesh.surface_get_arrays(surf)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices=arrays[Mesh.ARRAY_BONES]
			var weights=arrays[Mesh.ARRAY_WEIGHTS]
			if indices==null or weights==null or vertices.is_empty():continue
			var stride:=int(indices.size()/vertices.size())
			if stride<=0:continue
			for i in range(0,vertices.size(),maxi(1,int(vertices.size()/12000.0))):
				var dominant:=-1
				var largest:=0.0
				var first:=i*stride
				# Scan influence weights first. Skip non-shoe vertices without any
				# per-vertex dictionary allocation, bind transform or string work.
				for j in range(stride):
					var weight:float=weights[first+j]
					var slot:int=indices[first+j]
					if weight<0.001 or slot<0 or slot>=bind_map.size():continue
					var bone:int=bind_map[slot]
					if bone<0:continue
					if weight>largest:dominant=bone;largest=weight
				if not by_foot.has(dominant):continue
				var terms:Array[Dictionary]=[]
				for j in range(stride):
					var weight:float=weights[first+j]
					var slot:int=indices[first+j]
					if weight<0.001 or slot<0 or slot>=bind_map.size():continue
					var bone:int=bind_map[slot]
					if bone<0:continue
					terms.append({"bone":bone,"point":bind_poses[slot]*vertices[i],"weight":weight})
				if terms.is_empty():continue
				var p:=Vector3.ZERO
				for term in terms:p+=(neutral[term.bone]*term.point)*float(term.weight)
				var y:float=(skin_to_home*p).y
				by_foot[dominant].append({"y":y,"terms":terms})
		for entries:Array in by_foot.values():
			entries.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.y<b.y)
			for i in range(mini(8,entries.size())):soles.append(entries[i])

	func floor_y()->float:
		var lowest:=INF
		for entry in soles:
			var p:=Vector3.ZERO
			for term in entry.terms:p+=(skeleton.get_bone_global_pose(term.bone)*term.point)*float(term.weight)
			lowest=minf(lowest,home.to_local(skeleton.to_global(p)).y)
		return lowest

	func advance(elapsed:float,clip:="Idle",force_initial:=false)->bool:
		if driver==null or not is_instance_valid(skeleton):return false
		if not force_initial and not intersects_camera():
			frustum_skips+=1
			# Keep last_tick unchanged. The next visible call samples current
			# animation time, not the old frozen pose or an incremental catch-up.
			return true
		var tick:=int(floor(elapsed*SAMPLE_HZ))
		if tick==last_tick and clip==last_clip:return true
		var pose:=driver.sample(clip,elapsed)
		if pose.is_empty():return false
		last_tick=tick;last_clip=clip
		pose_updates+=1
		var inverse:=axes.inverse()
		var world:Array[Basis]=[]
		for i in range(skeleton.get_bone_count()):
			var p:=skeleton.get_bone_parent(i)
			var parent_basis:=world[p] if p>=0 else Basis.IDENTITY
			var src:=mapping[i]
			var desired:Basis
			if src>=0:
				var delta:=pose[src].basis.orthonormalized()*driver.neutral[src].basis.orthonormalized().inverse()
				desired=(axes*delta*inverse*neutral[i].basis.orthonormalized()).orthonormalized()
			else:desired=parent_basis*skeleton.get_bone_rest(i).basis.orthonormalized()
			skeleton.set_bone_pose_rotation(i,(parent_basis.inverse()*desired).get_rotation_quaternion())
			world.append(desired)
		skeleton.force_update_all_bone_transforms()
		# Explicitly in place. Ground sampled sole geometry; the existing combat
		# system still owns the model's parent and sets recoil/position/facing.
		model.position.y=model_ground_y
		var floor:=floor_y()
		if is_finite(floor):model.position.y-=clampf(floor,-height*0.22,height*0.22)
		return true

static func attach(parent:Node3D,index:int,height:float,driver:Driver,override_path:="")->RigBinding:
	var path:=asset_path(index) if override_path.is_empty() else override_path
	if path.is_empty() or not ResourceLoader.exists(path) or driver==null:return null
	var packed:=load(path) as PackedScene
	if packed==null:return null
	var model:=packed.instantiate() as Node3D
	if model==null:return null
	var home:=Node3D.new()
	home.name="BestiarioMeshyV7"
	home.set_meta("meshy_bestiary_v7",true)
	parent.add_child(home)
	home.add_child(model)
	var rigs:=model.find_children("*","Skeleton3D",true,false)
	if rigs.size()!=1:
		home.free();return null
	var rig:=rigs[0] as Skeleton3D
	var names:=bone_map(rig)
	for required in REQUIRED:
		if not names.has(required.to_lower()):
			home.free();return null
	for player in model.find_children("*","AnimationPlayer",true,false):
		player.stop();player.active=false
	var meshes:=model.find_children("*","MeshInstance3D",true,false)
	var bounds:=AABB()
	var first:=true
	var skin_count:=0
	for child in meshes:
		var mesh:=child as MeshInstance3D
		if mesh.mesh==null:continue
		var local:=home.global_transform.affine_inverse()*mesh.global_transform
		var b:=local*mesh.mesh.get_aabb()
		if mesh.skin!=null:
			skin_count+=1
			if b.size.y<0.1 and mesh.mesh.get_aabb().size.y>0.5:b=mesh.mesh.get_aabb()
		bounds=b if first else bounds.merge(b)
		first=false
		mesh.set_meta("preserve_arcade_material",true)
		mesh.lod_bias=0.8
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if first or bounds.size.y<0.1 or skin_count==0:
		home.free();return null
	var ratio:=height/bounds.size.y
	model.scale*=ratio
	model.position-=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*ratio
	var binding:=RigBinding.new()
	binding.home=home;binding.model=model;binding.skeleton=rig
	binding.height=height;binding.driver=driver;binding.neutral=rest(rig)
	for i in range(rig.get_bone_count()):binding.mapping.append(driver.names.get(name_key(rig.get_bone_name(i)),-1))
	if binding.mapping.count(-1)>binding.mapping.size()/2:
		home.free();return null
	binding.axes=(home.global_basis.inverse()*rig.global_basis).orthonormalized().inverse()*driver.axes
	binding.model_ground_y=model.position.y
	rig.reset_bone_poses()
	rig.force_update_all_bone_transforms()
	for child in meshes:binding.sample_soles(child)
	if binding.soles.size()<4:
		home.free();return null
	# Include ample padding for animated limbs and root fitting. The box is in
	# the home's local metres after class scaling, not raw bind centimetres.
	var pad:=maxf(0.25,height*0.32)
	var half:=bounds.size*ratio*0.5+Vector3.ONE*pad
	var center:=Vector3(0,height*0.5,0)
	binding.setup_visibility(AABB(center-half,half*2.0))
	binding.advance(0.0,"Idle",true)
	home.visible=false
	return binding
