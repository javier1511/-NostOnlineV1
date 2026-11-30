extends SceneTree
## Standalone validation: narrative library must not alter existing clips,
## root travel, leg contact values or limb scales; all keys remain finite.
const ARENA = preload("res://arena.tscn")
const NARRATIVE = preload("res://narrative_movement_library.gd")
const STYLE = preload("res://mobility_style.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var arena = ARENA.instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	var anim: AnimationPlayer = arena.anim
	anim.stop()
	var had_library := anim.has_animation_library(NARRATIVE.LIBRARY)
	var previous := anim.get_animation_list().size()
	NARRATIVE.install(anim)
	var count := NARRATIVE.LABELS.size()
	assert(anim.get_animation_list().size() == previous + (0 if had_library else count))
	var lib := anim.get_animation_library(NARRATIVE.LIBRARY)
	assert(lib.get_animation_list().size() == count)
	NARRATIVE.install(anim)
	assert(anim.get_animation_library(NARRATIVE.LIBRARY) == lib)
	var skeleton: Skeleton3D = arena.hero_skeleton
	var tracks := STYLE._collect_tracks([anim.get_animation("Idle")], skeleton)
	var base := STYLE._sample_pose(anim.get_animation("Idle"), 0.0, tracks)
	if OS.get_cmdline_user_args().has("--listen-metrics"):
		var listen := lib.get_animation("listen")
		anim.play("narrative/listen")
		anim.seek(0.0,true)
		skeleton.force_update_all_bone_transforms()
		var names := ["Spine02","Spine01","neck","Head","LeftShoulder","RightShoulder"]
		var first := {}
		var last := {}
		var largest := {}
		for bone_name in names:
			var idx := skeleton.find_bone(bone_name)
			first[bone_name] = skeleton.get_bone_global_pose(idx).basis.orthonormalized().get_rotation_quaternion()
			largest[bone_name] = 0.0
		for key in range(193):
			anim.seek(float(key)/192.0*listen.length,true)
			skeleton.force_update_all_bone_transforms()
			for bone_name in names:
				var idx := skeleton.find_bone(bone_name)
				var rotation := skeleton.get_bone_global_pose(idx).basis.orthonormalized().get_rotation_quaternion()
				var change := rad_to_deg(2.0*acos(clampf(absf(rotation.dot(first[bone_name])),0.0,1.0)))
				largest[bone_name] = maxf(change,largest[bone_name])
				last[bone_name] = change
		print("LISTEN METRICS global peak (deg) ",largest," loop closure (deg) ",last)
	if OS.get_cmdline_user_args().has("--diagnose"):
		for sample in [["Idle",0.0],["Idle",1.0],["narrative/greeting",0.0],["narrative/greeting",0.92],["narrative/meditation",2.1]]:
			anim.play(sample[0]);anim.seek(sample[1],true);skeleton.force_update_all_bone_transforms()
			print("DIAG ",sample)
			for bone_name in ["Hips","Spine02","Spine01","Spine","neck","Head","head_end"]:
				var i:=skeleton.find_bone(bone_name)
				var local:=skeleton.get_bone_pose_rotation(i)
				var global_pose:=skeleton.get_bone_global_pose(i)
				print(bone_name, " local=",local," pos=",global_pose.origin," global Y=",global_pose.basis.y.normalized())
	var evaluated := 0
	for id in NARRATIVE.LABELS:
		assert(lib.has_animation(id))
		var clip := lib.get_animation(id)
		assert(clip.get_track_count() == tracks.size())
		assert(clip.length > 0.9 and clip.length < 4.5)
		var changed := 0
		for i in range(clip.get_track_count()):
			var kind := clip.track_get_type(i)
			var key_count := clip.track_get_key_count(i)
			assert(key_count >= 60)
			assert(is_equal_approx(clip.track_get_key_time(i,0),0.0))
			assert(is_equal_approx(clip.track_get_key_time(i,key_count-1),clip.length))
			var first: Variant = clip.track_get_key_value(i,0)
			var final: Variant = clip.track_get_key_value(i,key_count-1)
			var bone: String = tracks[i].bone
			for k in range(key_count):
				var sample: Variant = clip.track_get_key_value(i,k)
				if kind == Animation.TYPE_ROTATION_3D:
					assert(sample.is_finite() and is_equal_approx(sample.length(),1.0))
					if bone in ["Spine01","Spine02","Spine","neck","Head"]:
						# Head and torso bends must remain within this authored expressive range.
						assert(absf(sample.dot(base[i])) > cos(deg_to_rad(40.0)*0.5))
					if bone == "Hips" or bone.contains("Leg") or bone.contains("Foot") or bone.contains("Toe"):
						assert(absf(sample.dot(base[i])) > 0.99999)
					if absf(sample.dot(first)) < 0.99995:
						changed += 1
				else:
					assert(sample.is_finite() and sample.distance_to(base[i]) < 0.0001)
				evaluated += 1
			if kind == Animation.TYPE_ROTATION_3D:
				assert(absf(first.dot(final)) > 0.99999)
			else:
				assert(first.distance_to(final) < 0.0001)
		assert(changed > 0, "Narrative animation must contain actual pose changes: " + id)
		anim.play("narrative/"+id)
		for fraction in [0.0,0.25,0.5,0.75,1.0]:
			anim.seek(clip.length*fraction,true)
			skeleton.force_update_all_bone_transforms()
			for bone_index in range(skeleton.get_bone_count()):
				assert(skeleton.get_bone_global_pose(bone_index).is_finite())
		print("NARRATIVE CLIP OK: ",id,"  ",clip.length," sec  loop=",clip.loop_mode != Animation.LOOP_NONE,"  changed keys=",changed)
	print("NARRATIVE PASS: ", count," original clips; ",evaluated," pose keys validated")
	quit(0)
