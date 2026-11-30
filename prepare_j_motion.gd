extends SceneTree
## Convert the supplied animation to the existing visual skeleton.
const SOURCE = "res://assets/characters/eclipse-monk/mixamo/j_motion_source.glb"
const TARGET = "res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb"
const OUTPUT = "res://assets/characters/eclipse-monk/mixamo/j_motion.res"
const CLIP_NAME = "202611291450_mp4"
const MAP = {"Spine02":"Spine", "Spine01":"Spine1", "Spine":"Spine2", "neck":"Neck"}
const NEXT = {"Hips":"Spine02", "Spine02":"Spine01", "Spine01":"Spine", "Spine":"neck", "neck":"Head", "LeftShoulder":"LeftArm", "RightShoulder":"RightArm", "LeftArm":"LeftForeArm", "RightArm":"RightForeArm", "LeftForeArm":"LeftHand", "RightForeArm":"RightHand", "LeftUpLeg":"LeftLeg", "RightUpLeg":"RightLeg", "LeftLeg":"LeftFoot", "RightLeg":"RightFoot", "LeftFoot":"LeftToeBase", "RightFoot":"RightToeBase"}

func _initialize():
	call_deferred("run")

func source_name(name: String) -> String:
	return "mixamorig_" + str(MAP.get(name, name))

func run():
	var source = load(SOURCE).instantiate()
	var target = load(TARGET).instantiate()
	root.add_child(source)
	root.add_child(target)
	var ss: Skeleton3D = source.find_children("*", "Skeleton3D", true, false)[0]
	var ds: Skeleton3D = target.find_children("*", "Skeleton3D", true, false)[0]
	var sp: AnimationPlayer = source.find_children("*", "AnimationPlayer", true, false)[0]
	var dp: AnimationPlayer = target.find_children("*", "AnimationPlayer", true, false)[0]
	var original: Animation = sp.get_animation(CLIP_NAME)
	# The first key is the calibration pose. The captured sequence starts at 1/30.
	var first_time := 1.0 / 30.0
	var duration := original.length - first_time
	sp.play(CLIP_NAME)
	sp.seek(0.0, true)
	ss.force_update_all_bone_transforms()
	var reference: Array[Basis] = []
	for i in range(ss.get_bone_count()):
		reference.append(ss.get_bone_global_pose(i).basis.orthonormalized())
	var align := ds.global_basis.orthonormalized().inverse() * ss.global_basis.orthonormalized()
	var inverse := align.inverse()
	var out := Animation.new()
	out.resource_name = "Imported J motion"
	out.length = duration
	out.loop_mode = Animation.LOOP_NONE
	out.step = 1.0 / 60.0
	var neutral := dp.get_animation("Idle")
	var tracks := {}
	var pos_track := -1
	for i in range(neutral.get_track_count()):
		var path := neutral.track_get_path(i)
		if path.get_subname_count() == 0: continue
		var name := str(path.get_subname(path.get_subname_count() - 1))
		var bone := ds.find_bone(name)
		if bone < 0: continue
		if neutral.track_get_type(i) == Animation.TYPE_ROTATION_3D and ss.find_bone(source_name(name)) >= 0:
			tracks[bone] = out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(tracks[bone], path)
		elif neutral.track_get_type(i) == Animation.TYPE_POSITION_3D and name == "Hips":
			pos_track = out.add_track(Animation.TYPE_POSITION_3D)
			out.track_set_path(pos_track, path)
	assert(tracks.size() >= 20 and pos_track >= 0)
	var samples := roundi(duration * 60.0)
	var dst_toes: Array[float] = []
	var src_toes: Array[float] = []
	for sample in range(samples + 1):
		var t := duration * float(sample) / samples
		sp.seek(first_time + t, true)
		ss.force_update_all_bone_transforms()
		var world: Array[Basis] = []
		var points: Array[Vector3] = []
		for bone in range(ds.get_bone_count()):
			var parent := ds.get_bone_parent(bone)
			var parent_basis := world[parent] if parent >= 0 else Basis.IDENTITY
			var name := ds.get_bone_name(bone)
			var sb := ss.find_bone(source_name(name))
			var basis := parent_basis * ds.get_bone_rest(bone).basis.orthonormalized()
			if tracks.has(bone):
				var pose := ss.get_bone_global_pose(sb)
				var delta := align * pose.basis.orthonormalized() * reference[sb].inverse() * inverse
				basis = (delta * ds.get_bone_global_rest(bone).basis.orthonormalized()).orthonormalized()
				var next_name: String = NEXT.get(name, "")
				if not next_name.is_empty():
					var sc := ss.find_bone(source_name(next_name))
					var dc := ds.find_bone(next_name)
					if sc >= 0 and dc >= 0:
						var desired := (align * (ss.get_bone_global_pose(sc).origin - pose.origin)).normalized()
						var current := (basis * ds.get_bone_rest(dc).origin).normalized()
						if current.length_squared() > 0.8 and desired.length_squared() > 0.8:
							basis = (Basis(Quaternion(current, desired)) * basis).orthonormalized()
				out.rotation_track_insert_key(tracks[bone], t, (parent_basis.inverse() * basis).get_rotation_quaternion())
			world.append(basis)
			points.append(points[parent] + parent_basis * ds.get_bone_rest(bone).origin if parent >= 0 else ds.get_bone_rest(bone).origin)
		dst_toes.append(minf(points[ds.find_bone("LeftToeBase")].y, points[ds.find_bone("RightToeBase")].y))
		src_toes.append(minf((align * ss.get_bone_global_pose(ss.find_bone("mixamorig_LeftToeBase")).origin).y, (align * ss.get_bone_global_pose(ss.find_bone("mixamorig_RightToeBase")).origin).y))
	var ground: float = src_toes.min()
	var hip_rest := ds.get_bone_rest(ds.find_bone("Hips")).origin
	for sample in range(samples + 1):
		var t := duration * float(sample) / samples
		var height := clampf(src_toes[sample] - ground, 0.0, 30.0)
		out.position_track_insert_key(pos_track, t, Vector3(hip_rest.x, hip_rest.y - dst_toes[sample] + 5.2 + height, hip_rest.z))
	var library := AnimationLibrary.new()
	library.add_animation("imported", out)
	assert(ResourceSaver.save(library, OUTPUT) == OK)
	print("J MOTION: ", tracks.size(), " rotation tracks; ", samples + 1, " samples; ", duration, " seconds")
	source.free()
	target.free()
	quit()
