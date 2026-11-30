extends SceneTree
## Validation of the original fantasy presentation library, isolated from gameplay.
const ARENA=preload("res://arena.tscn")
const LIB=preload("res://fantasy_combat_state_library.gd")
const STYLE=preload("res://mobility_style.gd")

func _initialize()->void:call_deferred("run")

func _pose_angle(a:Quaternion,b:Quaternion)->float:
	# Dot-based comparison is stable for nearly equal quaternions (float rig).
	return rad_to_deg(2.0*acos(clampf(absf(a.dot(b)),0.0,1.0)))

func run()->void:
	var arena=ARENA.instantiate();root.add_child(arena);arena.set_physics_process(false)
	var player:AnimationPlayer=arena.anim;player.stop()
	var previous=player.get_animation_list().size()
	var had=player.has_animation_library(LIB.LIBRARY)
	LIB.install(player)
	var library=player.get_animation_library(LIB.LIBRARY)
	assert(library.get_animation_list().size()==17)
	assert(player.get_animation_list().size()==previous+(0 if had else 17))
	LIB.install(player);assert(player.get_animation_library(LIB.LIBRARY)==library)
	var skeleton:Skeleton3D=arena.hero_skeleton
	var tracks=STYLE._collect_tracks([player.get_animation("Idle")],skeleton)
	var neutral=STYLE._sample_pose(player.get_animation("Idle"),0.0,tracks)
	var total:=0
	var loop_count:=0
	var max_loop_angle:=0.0
	var max_step:=0.0
	for id in LIB.STATES:
		var spec:Dictionary=LIB.STATES[id]
		assert(library.has_animation(id));assert(LIB.LABELS.has(id))
		var clip:Animation=library.get_animation(id)
		assert(clip.get_track_count()==tracks.size());assert(is_equal_approx(clip.length,spec.duration))
		assert((clip.loop_mode==Animation.LOOP_LINEAR)==spec.loop)
		loop_count+=1 if spec.loop else 0
		var changed:=0;var peak_step:=0.0
		for i in range(clip.get_track_count()):
			var n:=clip.track_get_key_count(i);assert(n>=60)
			assert(is_equal_approx(clip.track_get_key_time(i,0),0.0));assert(is_equal_approx(clip.track_get_key_time(i,n-1),clip.length))
			var first:Variant=clip.track_get_key_value(i,0)
			var last:Variant=clip.track_get_key_value(i,n-1)
			var prior:Variant=first
			var bone:String=tracks[i].bone
			for k in range(n):
				var v:Variant=clip.track_get_key_value(i,k)
				if v is Quaternion:
					assert(v.is_finite() and is_equal_approx(v.length(),1.0))
					if bone in ["Spine","Spine01","Spine02","neck","Head"]:
						assert(_pose_angle(v,neutral[i])<38.0,"Excess torso/head bend "+id+" "+bone)
					if bone=="Hips" or bone.contains("Leg") or bone.contains("Foot") or bone.contains("Toe"):
						assert(_pose_angle(v,neutral[i])<0.15)
					var delta=_pose_angle(v,prior);peak_step=maxf(peak_step,delta)
					assert(delta<8.0,"Unsmoothed angular jump in "+id+" "+bone)
					if _pose_angle(v,first)>0.4:changed+=1
				elif v is Vector3:
					assert(v.is_finite() and v.distance_to(neutral[i])<0.0001)
				prior=v;total+=1
			if spec.loop:
				if first is Quaternion:
					var err=_pose_angle(first,last);max_loop_angle=maxf(max_loop_angle,err);assert(err<0.15)
				else:assert(first.distance_to(last)<0.0001)
		assert(changed>0,"Clip has no pose evolution: "+id)
		max_step=maxf(max_step,peak_step)
		player.play(LIB.LIBRARY+"/"+id)
		for fraction in [0.0,0.18,0.40,0.62,0.85,1.0]:
			player.seek(clip.length*fraction,true);skeleton.force_update_all_bone_transforms()
			for i in range(skeleton.get_bone_count()):assert(skeleton.get_bone_global_pose(i).is_finite())
		print("FANTASY CLIP OK|",id,"|",clip.length,"|loop ",spec.loop,"|max key step ° ",snappedf(peak_step,0.001))
	# Every pair sharing the same authored endpoint must actually match in all tracks.
	var pair_count:=0;var pair_max:=0.0
	for a in LIB.STATES:
		for b in LIB.STATES:
			if a==b:continue
			var source_spec:Dictionary=LIB.STATES[a];var dest_spec:Dictionary=LIB.STATES[b]
			if source_spec.poses.back()!=dest_spec.poses.front():continue
			var source:Animation=library.get_animation(a);var dest:Animation=library.get_animation(b)
			for i in range(source.get_track_count()):
				var p:Variant=source.track_get_key_value(i,source.track_get_key_count(i)-1)
				var q:Variant=dest.track_get_key_value(i,0)
				if p is Quaternion:
					var err=_pose_angle(p,q);pair_max=maxf(pair_max,err);assert(err<0.15,"Endpoint mismatch "+a+" -> "+b)
				else:assert(p.distance_to(q)<0.0001)
			pair_count+=1
	print("FANTASY PASS|",library.get_animation_list().size()," clips|",loop_count," loop states|",total," finite keys|",pair_count," matched clip pairs|loop ° ",max_loop_angle,"|pair ° ",pair_max,"|max sample step ° ",max_step)
	quit(0)
