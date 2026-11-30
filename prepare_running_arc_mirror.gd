extends SceneTree
const MODEL=preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const PATH="res://assets/characters/eclipse-monk/mixamo/running_arc.res"
const NEXT={"Hips":"Spine02","Spine02":"Spine01","Spine01":"Spine","Spine":"neck","neck":"Head","LeftArm":"LeftForeArm","RightArm":"RightForeArm","LeftForeArm":"LeftHand","RightForeArm":"RightHand","LeftUpLeg":"LeftLeg","RightUpLeg":"RightLeg","LeftLeg":"LeftFoot","RightLeg":"RightFoot","LeftFoot":"LeftToeBase","RightFoot":"RightToeBase"}
func _initialize():call_deferred("run")
func mirrored(name:String)->String:
	if name.begins_with("Left"):return "Right"+name.trim_prefix("Left")
	if name.begins_with("Right"):return "Left"+name.trim_prefix("Right")
	return name
func run():
	var node=MODEL.instantiate();root.add_child(node)
	var rig:Skeleton3D=node.find_children("*","Skeleton3D",true,false)[0]
	var anim:AnimationPlayer=node.find_children("*","AnimationPlayer",true,false)[0]
	var library:AnimationLibrary=load(PATH)
	if library.has_animation("running_arc_right"):library.remove_animation("running_arc_right")
	var left:=library.get_animation("running_arc")
	anim.add_animation_library("arc",library)
	var right:=Animation.new();right.length=left.length;right.loop_mode=Animation.LOOP_LINEAR;right.step=1.0/60.0
	var tracks:Dictionary={}
	var rest:Array[Transform3D]=[]
	var pos_track:=-1
	for i in range(rig.get_bone_count()):
		var p:=rig.get_bone_parent(i)
		rest.append((rest[p] if p>=0 else Transform3D.IDENTITY)*rig.get_bone_rest(i))
	for i in range(left.get_track_count()):
		var name:=str(left.track_get_path(i).get_subname(0))
		var b:=rig.find_bone(name)
		var tr:=right.add_track(left.track_get_type(i))
		right.track_set_path(tr,left.track_get_path(i))
		if left.track_get_type(i)==Animation.TYPE_ROTATION_3D:tracks[b]=tr
		else:pos_track=tr
	var reflection:=Basis.from_scale(Vector3(-1,1,1))
	anim.play("arc/running_arc")
	for f in range(37):
		var t:=float(f)/60
		anim.seek(t,true);rig.force_update_all_bone_transforms()
		var world:Array[Basis]=[]
		for i in range(rig.get_bone_count()):
			var p:=rig.get_bone_parent(i)
			var parent:Basis=world[p] if p>=0 else Basis.IDENTITY
			var basis:=parent*rig.get_bone_rest(i).basis.orthonormalized()
			if tracks.has(i):
				var name:=rig.get_bone_name(i)
				var mirrored_id:=rig.find_bone(mirrored(name))
				var delta:=rig.get_bone_global_pose(mirrored_id).basis.orthonormalized()*rest[mirrored_id].basis.orthonormalized().inverse()
				basis=(reflection*delta*reflection*rest[i].basis.orthonormalized()).orthonormalized()
				var child_name:String=NEXT.get(name,"")
				if not child_name.is_empty():
					var child:=rig.find_bone(child_name)
					var mirror_child:=rig.find_bone(mirrored(child_name))
					if child>=0 and mirror_child>=0:
						var actual:Vector3=(basis*rig.get_bone_rest(child).origin).normalized()
						var desired:Vector3=(reflection*(rig.get_bone_global_pose(mirror_child).origin-rig.get_bone_global_pose(mirrored_id).origin)).normalized()
						if actual.length_squared()>0.8 and desired.length_squared()>0.8:basis=(Basis(Quaternion(actual,desired))*basis).orthonormalized()
				right.rotation_track_insert_key(tracks[i],t,(parent.inverse()*basis).get_rotation_quaternion())
			world.append(basis)
		var h:=rig.get_bone_pose_position(rig.find_bone("Hips"))
		right.position_track_insert_key(pos_track,t,Vector3(-h.x,h.y,h.z))
	library.add_animation("running_arc_right",right)
	assert(ResourceSaver.save(library,PATH)==OK)
	print("MIXAMO mirror: 37 frames; original left clip retained.")
	quit()
