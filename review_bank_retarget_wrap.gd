extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
const BANK=preload("res://original_animation_bank.gd")
func _initialize():call_deferred("run")
func run():
	var game=VIEW.instantiate();root.add_child(game);game._open_animation_lab();await process_frame
	var lab=game.animation_lab;lab.playing=false
	var max_angle:=0.0;var max_pos:=0.0;var tested:=0
	for class_id in [4,5,6,7]:
		lab.select_class(class_id)
		for id in lab.clips:
			if not BANK.is_movement_candidate(id) or lab.player.get_animation(id).loop_mode!=Animation.LOOP_LINEAR:continue
			lab.select_clip(id);lab._seek(0.0)
			# Let the existing class-switch transition weight settle, so this tests
			# continuous loop playback rather than entry into a newly selected class.
			for i in range(100):lab.avatar.sync(false)
			var rig:Skeleton3D=lab.avatar.target
			assert(is_instance_valid(rig))
			var start_positions:Array[Vector3]=[];var start_rotations:Array[Quaternion]=[]
			for i in range(rig.get_bone_count()):
				start_positions.append(rig.get_bone_pose_position(i));start_rotations.append(rig.get_bone_pose_rotation(i))
			lab._seek(1.0)
			var angle:=0.0;var distance:=0.0
			for i in range(rig.get_bone_count()):
				angle=maxf(angle,rad_to_deg(start_rotations[i].angle_to(rig.get_bone_pose_rotation(i))))
				distance=maxf(distance,start_positions[i].distance_to(rig.get_bone_pose_position(i)))
			max_angle=maxf(max_angle,angle);max_pos=maxf(max_pos,distance);tested+=1
			assert(angle<0.20 and distance<0.05,"Retargeted loop pose mismatch: "+id+" class "+str(class_id)+" rot "+str(angle)+" pos "+str(distance))
		await process_frame
	assert(tested==60)
	print("RETARGET WRAP PASS|",tested," loops/classes | max rotation degrees ",max_angle," | max pose-position units ",max_pos)
	game._close_animation_lab();quit()
