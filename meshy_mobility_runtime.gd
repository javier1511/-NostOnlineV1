extends RefCounted
## Normalize game-space translation on the authentic imported clips. In the
## original v4 takes the actor ascends/descends several metres on Hips; the
## traversal controller already owns that displacement. Rotations, timelines,
## and animation source identity remain unchanged.
const CATALOG=preload("res://meshy_animation_catalog.gd")
const FOOT=preload("res://sprint_foot_plant.gd")
const UPLOADED := preload("res://assets/characters/eclipse-monk/locomotion/meshy_mobility.res")

static func install_uploaded(player:AnimationPlayer)->void:
	# The archive is packed against the same 54-bone canonical rig. Only the
	# animation library is installed; never replace the current class model.
	if not player.has_animation_library("meshy_mobility"):
		player.add_animation_library("meshy_mobility",UPLOADED.duplicate(true))
	var style:=player.get_animation_library("style")
	if not style.has_animation("walk"):
		var walk:=player.get_animation("meshy_mobility/walk") if player.has_animation("meshy_mobility/walk") else player.get_animation("custom/walk")
		style.add_animation("walk",walk.duplicate(true))
	if not style.has_animation("fast_run"):
		style.add_animation("fast_run",player.get_animation("style/runfast").duplicate(true))
const AIR_ROOT=["monk_flight_takeoff","v4_monk_flight_takeoff","monk_flight_land","v4_monk_flight_land"]
const LOOP_IDS=["Idle","Walk_Backward_inplace","Lean_Forward_Sprint_inplace","monk_astral_sprint","v4_monk_run_astral","v4_monk_run_normal","monk_flight_glide","v4_monk_flight_glide","monk_flight_hover","v4_monk_flight_boost"]

static func install(player:AnimationPlayer,rig:Skeleton3D)->void:
	if not player.has_animation_library(""):return
	var original:=player.get_animation_library("")
	var library:=original.duplicate(true) as AnimationLibrary
	var hips:=rig.find_bone("Hips")
	if hips<0:return
	for id in library.get_animation_list():
		if not CATALOG.has_clip(id):continue
		var clip:=library.get_animation(id)
		clip.set_meta("meshy_provenance",CATALOG.provenance(id))
		clip.set_meta("meshy_original_id",String(id))
		if id in LOOP_IDS:clip.loop_mode=Animation.LOOP_LINEAR
		var track:=-1
		for i in range(clip.get_track_count()):
			if clip.track_get_path(i).get_subname_count()==1 and clip.track_get_path(i).get_subname(0)=="Hips" and clip.track_get_type(i)==Animation.TYPE_POSITION_3D:
				track=i;break
		if track<0:continue
		var rest:=rig.get_bone_rest(hips).origin
		if id in AIR_ROOT:
			# Evaluate existing orientations once to derive the visible shoe datum;
			# remove the giant animation root Y translation while preserving pose.
			var times:=PackedFloat32Array();var values:=PackedVector3Array()
			var frames:=maxi(1,ceili(clip.length*60.0))
			var tracks:=_bone_tracks(clip,rig)
			var metres_per_unit:=maxf(0.0001,rig.global_basis.get_scale().y)
			for frame in range(frames+1):
				var time:=clip.length*float(frame)/frames
				var pose:=_poses(clip,rig,tracks,time)
				var sole:=_lowest( rig,pose)
				var value:=clip.position_track_interpolate(track,time)
				value.x=rest.x;value.z=rest.z
				value.y+=(0.006-sole)/metres_per_unit
				times.append(time);values.append(value)
			while clip.track_get_key_count(track)>0:clip.track_remove_key(track,0)
			for i in range(times.size()):clip.position_track_insert_key(track,times[i],values[i])
			clip.set_meta("meshy_root_normalization","Ground datum; altitude controlled by game")
		elif id=="v4_monk_flight_boost":
			# In the original take the legs rise above the horizontal torso.
			# Center the whole body, not just the pelvis (which is lower in this
			# pose), so its real lift does not add metres over the flight path.
			var times:=PackedFloat32Array();var values:=PackedVector3Array()
			var frames:=maxi(1,ceili(clip.length*60.0))
			var tracks:=_bone_tracks(clip,rig)
			var metres_per_unit:=maxf(0.0001,rig.global_basis.get_scale().y)
			for frame in range(frames+1):
				var time:=clip.length*float(frame)/frames
				var pose:=_poses(clip,rig,tracks,time)
				var low:=INF;var high:=-INF
				for joint in ["Head","Hips","LeftHand","RightHand","LeftFoot","RightFoot","LeftToeBase","RightToeBase"]:
					var y:float=(rig.global_basis*pose[rig.find_bone(joint)].origin).y
					low=minf(low,y);high=maxf(high,y)
				var p:=clip.position_track_interpolate(track,time)
				p.x=rest.x;p.z=rest.z
				p.y+=maxf(0.78-(low+high)*0.5,0.13-low)/metres_per_unit
				times.append(time);values.append(p)
			while clip.track_get_key_count(track)>0:clip.track_remove_key(track,0)
			for i in range(times.size()):clip.position_track_insert_key(track,times[i],values[i])
			clip.set_meta("meshy_root_normalization","Whole-body center anchored; no duplicated flight lift")
		else:
			# Retain natural in-place vertical motion, but not imported world travel.
			for key in range(clip.track_get_key_count(track)):
				var p:Vector3=clip.track_get_key_value(track,key)
				p.x=rest.x;p.z=rest.z
				clip.track_set_key_value(track,key,p)
			clip.set_meta("meshy_root_normalization","Local pose; horizontal travel controlled by game")
		if id in LOOP_IDS:_close_loop(clip)
	player.remove_animation_library("")
	player.add_animation_library("",library)

static func _close_loop(clip:Animation)->void:
	# Imported loops sometimes have a few degrees/millimetres of endpoint
	# error. Blend only the final 0.14 sec back into their own first pose;
	# no pose is substituted in the actual core of the take.
	var tail:=minf(0.14,clip.length*0.22)
	if tail<0.04:return
	var needs:=false
	for i in range(clip.get_track_count()):
		var count:=clip.track_get_key_count(i)
		if count<2:continue
		var first:Variant=clip.track_get_key_value(i,0)
		var last:Variant=clip.track_get_key_value(i,count-1)
		if first is Quaternion and last is Quaternion and first.angle_to(last)>0.035:needs=true
		if first is Vector3 and last is Vector3 and first.distance_to(last)>0.25:needs=true
	if not needs:return
	var loop_mode:=clip.loop_mode
	clip.loop_mode=Animation.LOOP_NONE
	var start:=clip.length-tail
	var frames:=ceili(tail*60.0)
	for i in range(clip.get_track_count()):
		if clip.track_get_key_count(i)<2:continue
		var kind:=clip.track_get_type(i)
		if kind not in [Animation.TYPE_POSITION_3D,Animation.TYPE_ROTATION_3D,Animation.TYPE_SCALE_3D]:continue
		var first:Variant=clip.track_get_key_value(i,0)
		var samples:Array=[]
		for j in range(frames+1):
			var phase:=float(j)/frames
			var time:=lerpf(start,clip.length,phase)
			var w:=smoothstep(0.0,1.0,phase)
			var value:Variant
			match kind:
				Animation.TYPE_ROTATION_3D:value=clip.rotation_track_interpolate(i,time).slerp(first,w).normalized()
				Animation.TYPE_POSITION_3D:value=clip.position_track_interpolate(i,time).lerp(first,w)
				Animation.TYPE_SCALE_3D:value=clip.scale_track_interpolate(i,time).lerp(first,w)
			samples.append([time,first if j==frames else value])
		for k in range(clip.track_get_key_count(i)-1,-1,-1):
			if clip.track_get_key_time(i,k)>=start:clip.track_remove_key(i,k)
		for sample in samples:clip.track_insert_key(i,sample[0],sample[1])
	clip.loop_mode=loop_mode
	clip.set_meta("meshy_loop_correction_tail",tail)

static func _bone_tracks(clip:Animation,rig:Skeleton3D)->Array[PackedInt32Array]:
	var result:Array[PackedInt32Array]=[]
	for i in range(rig.get_bone_count()):result.append(PackedInt32Array([-1,-1,-1]))
	for i in range(clip.get_track_count()):
		var path:=clip.track_get_path(i)
		if path.get_subname_count()!=1:continue
		var bone:=rig.find_bone(path.get_subname(0))
		if bone<0:continue
		var indices:=result[bone]
		match clip.track_get_type(i):
			Animation.TYPE_POSITION_3D: indices[0]=i
			Animation.TYPE_ROTATION_3D: indices[1]=i
			Animation.TYPE_SCALE_3D: indices[2]=i
		result[bone]=indices
	return result

static func _poses(clip:Animation,rig:Skeleton3D,tracks:Array[PackedInt32Array],time:float)->Array[Transform3D]:
	var result:Array[Transform3D]=[]
	for i in range(rig.get_bone_count()):
		var indices:=tracks[i]
		var rest:=rig.get_bone_rest(i)
		var p:=clip.position_track_interpolate(indices[0],time) if indices[0]>=0 else rest.origin
		var q:=clip.rotation_track_interpolate(indices[1],time).normalized() if indices[1]>=0 else rest.basis.get_rotation_quaternion()
		var s:=clip.scale_track_interpolate(indices[2],time) if indices[2]>=0 else rest.basis.get_scale()
		var local:=Transform3D(Basis(q).scaled_local(s),p)
		var parent:=rig.get_bone_parent(i)
		result.append(result[parent]*local if parent>=0 else local)
	return result

static func _lowest(rig:Skeleton3D,poses:Array[Transform3D])->float:
	var lowest:=INF
	for i in range(2):
		var side:="Left" if i==0 else "Right"
		var foot:=rig.find_bone(side+"Foot");var toe:=rig.find_bone(side+"ToeBase")
		lowest=minf(lowest,(rig.global_basis*(poses[foot]*FOOT.OUTSOLES[i][0])).y)
		lowest=minf(lowest,(rig.global_basis*(poses[toe]*FOOT.OUTSOLES[i][1])).y)
	return lowest
