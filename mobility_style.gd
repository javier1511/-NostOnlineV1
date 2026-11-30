extends RefCounted
## Rig-aware, original movement cycles. Ground gait comes from the clean Meshy
## library clips; aerial articulation is deliberately authored in skeleton space
## so the character faces its travel direction and never rolls over or pedals.

const RUNNING_ARC = preload("res://assets/characters/eclipse-monk/mixamo/running_arc.res")
const RUNFAST = preload("res://assets/characters/eclipse-monk/locomotion/meshy_runfast.res")
const IDLE := "Idle"
const SOURCE_SPRINT := "Lean_Forward_Sprint_inplace"
const SOURCE_HOVER := "monk_flight_hover"
const SAMPLE_RATE := 60.0
const JOG_STRIDE_RATE := 4.4
const SPRINT_STRIDE_RATE := 12.0
const SPRINT_CYCLE_DURATION := 0.40
const START_STEP_DURATION := 0.22
const ARC_START_DURATION:=0.28
const ARC_START_PHASE:=0.0
const START_JOG_PHASE := 0.35

## Measured mobility-only timing maps; original pose trajectory and durations retained.
const TRANSITION_TIMES := {
	"boost_entry": [Vector2(0.00000000, 0.00000000), Vector2(0.01619048, 0.00292838), Vector2(0.03238095, 0.01713988), Vector2(0.04857143, 0.02702496), Vector2(0.06476190, 0.03640129), Vector2(0.08095238, 0.04514141), Vector2(0.09714286, 0.05462583), Vector2(0.11333333, 0.06439856), Vector2(0.12952381, 0.07997677), Vector2(0.14571428, 0.11824261), Vector2(0.16190476, 0.13336146), Vector2(0.17809523, 0.14549613), Vector2(0.19428571, 0.15676937), Vector2(0.21047619, 0.16854787), Vector2(0.22666666, 0.18222920), Vector2(0.24285714, 0.21604332), Vector2(0.25904761, 0.24942418), Vector2(0.27523809, 0.26940809), Vector2(0.29142857, 0.28784502), Vector2(0.30761904, 0.30782583), Vector2(0.32380952, 0.33079516), Vector2(0.33999999, 0.33999999)],
	"boost_exit": [Vector2(0.00000000, 0.00000000), Vector2(0.01647059, 0.00405927), Vector2(0.03294117, 0.01904316), Vector2(0.04941176, 0.02864640), Vector2(0.06588235, 0.03730811), Vector2(0.08235294, 0.04524515), Vector2(0.09882352, 0.05368562), Vector2(0.11529411, 0.06268944), Vector2(0.13176470, 0.07572087), Vector2(0.14823529, 0.11938511), Vector2(0.16470587, 0.14390265), Vector2(0.18117646, 0.16300669), Vector2(0.19764705, 0.18036100), Vector2(0.21411764, 0.19747014), Vector2(0.23058822, 0.21563650), Vector2(0.24705881, 0.23724679), Vector2(0.26352940, 0.26285513), Vector2(0.27999999, 0.27999999)],
	"takeoff": [Vector2(0.00000000, 0.00000000), Vector2(0.01625000, 0.00124684), Vector2(0.03250000, 0.00916667), Vector2(0.04875000, 0.02066480), Vector2(0.06500000, 0.03050824), Vector2(0.08125000, 0.03911769), Vector2(0.09750000, 0.04720888), Vector2(0.11375000, 0.05617774), Vector2(0.13000000, 0.06549839), Vector2(0.14624999, 0.09529377), Vector2(0.16249999, 0.12473171), Vector2(0.17874999, 0.14335693), Vector2(0.19499999, 0.15949927), Vector2(0.21124999, 0.17515977), Vector2(0.22749999, 0.19158550), Vector2(0.24374999, 0.21046789), Vector2(0.25999999, 0.24149593), Vector2(0.27624999, 0.29622108), Vector2(0.29249999, 0.31721705), Vector2(0.30874999, 0.33402950), Vector2(0.32499999, 0.34883667), Vector2(0.34124999, 0.36254430), Vector2(0.35749999, 0.37560282), Vector2(0.37374999, 0.38827862), Vector2(0.38999999, 0.40092291), Vector2(0.40624999, 0.41376282), Vector2(0.42249998, 0.42703027), Vector2(0.43874998, 0.44111454), Vector2(0.45499998, 0.45681148), Vector2(0.47124998, 0.47538913), Vector2(0.48749998, 0.49518001), Vector2(0.50374998, 0.51440296), Vector2(0.51999998, 0.51999998)],
	"takeoff_run": [Vector2(0.00000000, 0.00000000), Vector2(0.01625000, 0.00120175), Vector2(0.03250000, 0.00879762), Vector2(0.04875000, 0.02028339), Vector2(0.06500000, 0.03061886), Vector2(0.08125000, 0.04000493), Vector2(0.09750000, 0.04917757), Vector2(0.11375000, 0.05972080), Vector2(0.13000000, 0.07589620), Vector2(0.14624999, 0.11602590), Vector2(0.16249999, 0.13587108), Vector2(0.17874999, 0.15228705), Vector2(0.19499999, 0.16761167), Vector2(0.21124999, 0.18305734), Vector2(0.22749999, 0.19994974), Vector2(0.24374999, 0.22122075), Vector2(0.25999999, 0.27773532), Vector2(0.27624999, 0.30491180), Vector2(0.29249999, 0.32354937), Vector2(0.30874999, 0.33898421), Vector2(0.32499999, 0.35288727), Vector2(0.34124999, 0.36595706), Vector2(0.35749999, 0.37854151), Vector2(0.37374999, 0.39084165), Vector2(0.38999999, 0.40311493), Vector2(0.40624999, 0.41564927), Vector2(0.42249998, 0.42864776), Vector2(0.43874998, 0.44247521), Vector2(0.45499998, 0.45789686), Vector2(0.47124998, 0.47614082), Vector2(0.48749998, 0.49558963), Vector2(0.50374998, 0.51456307), Vector2(0.51999998, 0.51999998)],
}

static func install(anim: AnimationPlayer) -> void:
	if anim == null or anim.has_animation_library("style"):
		return
	for source in [IDLE, SOURCE_SPRINT, SOURCE_HOVER]:
		assert(anim.has_animation(source), "Missing movement source: " + source)
	var idle := anim.get_animation(IDLE)
	var sprint := anim.get_animation(SOURCE_SPRINT)
	var legacy_normal := anim.get_animation("custom/run") if anim.has_animation("custom/run") else sprint
	var normal := RUNFAST.get_animation("runfast")
	var hover := anim.get_animation(SOURCE_HOVER)
	var skeletons := anim.get_parent().find_children("*", "Skeleton3D", true, false)
	assert(not skeletons.is_empty(), "The Monje animation rig requires a Skeleton3D")
	var skeleton := skeletons[0] as Skeleton3D
	var tracks := _collect_tracks([idle, legacy_normal, sprint, hover], skeleton)
	var rot_indices := {}
	for i in range(tracks.size()):
		if tracks[i].type == Animation.TYPE_ROTATION_3D:
			rot_indices[tracks[i].bone] = i
	var style := AnimationLibrary.new()
	# The player's supplied Meshy 60fps RunFast, retargeted in Blender and
	# grounded for the 3.2m/s controller. Keep the older gait independently
	# available for already-selected visual styles and comparison in the lab.
	style.add_animation("normal",normal.duplicate(true))
	style.add_animation("runfast",normal.duplicate(true))
	style.add_animation("normal_original",_ground_loop("normal",legacy_normal,0.86,skeleton,tracks,rot_indices))
	var original_sprint := _ground_loop("sprint",sprint,SPRINT_CYCLE_DURATION,skeleton,tracks,rot_indices)
	style.add_animation("sprint_original",original_sprint)
	style.add_animation("sprint",original_sprint.duplicate(true))
	style.add_animation("running_arc",RUNNING_ARC.get_animation("running_arc").duplicate(true))
	style.add_animation("running_arc_right",RUNNING_ARC.get_animation("running_arc_right").duplicate(true))
	# No root elevation is embedded in these poses. The controller owns height.
	style.add_animation("glide",_air_loop("glide",2.0,skeleton,tracks,rot_indices))
	style.add_animation("boost",_air_loop("boost",1.35,skeleton,tracks,rot_indices))
	style.add_animation("hover",_air_loop("hover",2.4,skeleton,tracks,rot_indices))
	var standing := _sample_pose(idle,0.0,tracks)
	var running := _ground_frame("sprint",sprint,0.0,skeleton,tracks,rot_indices)
	var first_step := _ground_frame("normal",normal,START_JOG_PHASE,skeleton,tracks,rot_indices)
	var anticipation := standing.duplicate()
	var push := _ground_frame("normal",normal,0.21,skeleton,tracks,rot_indices)
	for i in range(tracks.size()):
		var track := tracks[i]
		if track.bone == "Hips" and track.type == Animation.TYPE_POSITION_3D:
			anticipation[i].y -= 2.4
			anticipation[i].x -= 3.0
			anticipation[i].z += 4.0
		elif track.bone == "Spine01" and track.type == Animation.TYPE_ROTATION_3D:
			anticipation[i] = (_pitch(8.0)*anticipation[i]).normalized()
		elif track.bone in ["RightUpLeg","RightLeg","RightFoot","RightToeBase"]:
			push[i] = standing[i]
	style.add_animation("step_start",_keyed_transition(START_STEP_DURATION,[standing,anticipation,push,first_step],[0.0,0.29,0.65,1.0],tracks))
	# The Mixamo clip receives a distinct entry and exit, sampled from that
	# same asset rather than the existing unrelated straight jog.
	for turn_side in ["left","right"]:
		var arc:Animation=RUNNING_ARC.get_animation("running_arc_right" if turn_side=="right" else "running_arc")
		var arc_pose:=_sample_pose(arc,ARC_START_PHASE*arc.length,tracks)
		var windup:=standing.duplicate()
		var approach:=standing.duplicate()
		for k in range(tracks.size()):
			var track:=tracks[k]
			if track.bone=="Hips" and track.type==Animation.TYPE_POSITION_3D:
				windup[k].y-=2.1
				windup[k].z+=1.6
			elif track.bone=="Spine01" and track.type==Animation.TYPE_ROTATION_3D:
				windup[k]=(_pitch(7.0)*windup[k]).normalized()
			approach[k]=_mix(windup[k],arc_pose[k],0.54)
		style.add_animation("arc_start_"+turn_side,_keyed_transition(ARC_START_DURATION,[standing,windup,approach,arc_pose],[0.0,0.25,0.64,1.0],tracks))
		for support_side in ["left","right"]:
			var phase:float=0.43 if (support_side=="left")==(turn_side=="left") else 0.91
			var loaded:=_sample_pose(arc,phase*arc.length,tracks)
			var ease_stop:=standing.duplicate()
			for k in range(tracks.size()):
				ease_stop[k]=_mix(loaded[k],standing[k],0.72)
			style.add_animation("arc_brake_"+turn_side+"_"+support_side,_keyed_transition(0.42,[loaded,ease_stop,standing],[0.0,0.64,1.0],tracks))
	for side in ["left","right"]:
		style.add_animation("brake_"+side,_ground_brake(normal,standing,side == "left",false,skeleton,tracks,rot_indices))
		style.add_animation("brake_sprint_"+side,_ground_brake(normal,standing,side == "left",true,skeleton,tracks,rot_indices))
	style.add_animation("takeoff",_launch_transition(0.52,standing,skeleton,tracks,rot_indices))
	style.add_animation("takeoff_run",_launch_transition(0.52,running,skeleton,tracks,rot_indices))
	style.add_animation("land_prepare",_landing_preparation(0.34,skeleton,tracks,rot_indices))
	style.add_animation("land",_landing_transition(0.45,standing,skeleton,tracks,rot_indices))
	style.add_animation("land_run",_landing_transition(0.40,running,skeleton,tracks,rot_indices))
	style.add_animation("boost_entry",_boost_transition(true,0.34,skeleton,tracks,rot_indices))
	style.add_animation("boost_exit",_boost_transition(false,0.28,skeleton,tracks,rot_indices))
	for clip_name in TRANSITION_TIMES:
		var clip := style.get_animation(clip_name)
		var improved := _retime_transition(clip,TRANSITION_TIMES[clip_name])
		style.remove_animation(clip_name)
		style.add_animation(clip_name,improved)
	anim.add_animation_library("style", style)

static func _ground_brake(normal: Animation,standing: Array,left: bool,fast: bool,skeleton: Skeleton3D,tracks: Array[Dictionary],rot_indices: Dictionary) -> Animation:
	var lead_phase := 0.34 if left else 0.81
	var lead := _ground_frame("normal",normal,lead_phase,skeleton,tracks,rot_indices)
	var brace := _ground_frame("normal",normal,lead_phase+(0.135 if fast else 0.065),skeleton,tracks,rot_indices)
	var gather := _ground_frame("normal",normal,0.42 if left else 0.92,skeleton,tracks,rot_indices)
	var release := _ground_frame("normal",normal,0.19 if left else 0.66,skeleton,tracks,rot_indices)
	var step_in := standing.duplicate()
	var recover := standing.duplicate()
	var settle := standing.duplicate()
	var trailing_side := "Right" if left else "Left"
	for i in range(tracks.size()):
		var track := tracks[i]
		var trailing_leg: bool = track.bone in [trailing_side+"UpLeg",trailing_side+"Leg",trailing_side+"Foot",trailing_side+"ToeBase"]
		if track.bone == "Hips" and track.type == Animation.TYPE_POSITION_3D:
			brace[i].y -= 19.0 if fast else 8.0
			brace[i].z -= 6.0 if fast else 2.4
			recover[i].y -= 2.4 if fast else 1.7
			settle[i].y -= 0.8 if fast else 0.5
		elif track.bone == "Spine01" and track.type == Animation.TYPE_ROTATION_3D:
			brace[i] = (_pitch(-23.0 if fast else -15.0)*brace[i]).normalized()
		elif track.bone.ends_with("Arm") and track.type == Animation.TYPE_ROTATION_3D:
			brace[i] = _mix(lead[i],standing[i],0.35)
		if not trailing_leg:
			gather[i] = _mix(brace[i],standing[i],0.27 if fast else 0.38)
			step_in[i] = _mix(brace[i],standing[i],0.59 if fast else 0.66)
			if track.bone.ends_with("UpLeg") or track.bone.ends_with("Leg") or track.bone.ends_with("Foot") or track.bone.ends_with("ToeBase"):
				recover[i] = _mix(standing[i],release[i],0.75)
				if fast and (track.bone.ends_with("Foot") or track.bone.ends_with("ToeBase")):
					settle[i] = _mix(standing[i],recover[i],0.13)
			elif track.type == Animation.TYPE_ROTATION_3D and track.bone.ends_with("Arm"):
				recover[i] = _mix(step_in[i],standing[i],0.72)
				settle[i] = _mix(recover[i],standing[i],0.72)
		elif track.bone == trailing_side+"Leg" and track.type == Animation.TYPE_ROTATION_3D:
			var resting: Quaternion = standing[i]
			var bent: Quaternion = brace[i]
			var bend_angle := maxf(resting.angle_to(bent),0.001)
			var amount := minf(1.0,deg_to_rad(2.6 if fast else 2.0)/bend_angle)
			recover[i] = resting.slerp(bent,amount).normalized()
			settle[i] = resting.slerp(bent,minf(1.0,deg_to_rad(0.8)/bend_angle)).normalized()
	var progress := [0.0,0.34,0.52,0.66,0.82,0.91,1.0] if fast else [0.0,0.34,0.47,0.61,0.79,0.90,1.0]
	var brake := _keyed_transition(0.47,[lead,brace,gather,step_in,recover,settle,standing],progress,tracks)
	if fast:
		for i in range(tracks.size()):
			if tracks[i].bone == "Hips" and tracks[i].type == Animation.TYPE_POSITION_3D:
				# The support contacts keep their original timing. Compress the
				# pelvis through the stop and recover without pausing at each key.
				for key in range(brake.track_get_key_count(i)):
					var phase := brake.track_get_key_time(i,key)/brake.length
					var position: Vector3 = brake.track_get_key_value(i,key)
					position.y = lerpf(lead[i].y,brace[i].y,_ease(phase/0.49)) if phase < 0.49 else lerpf(brace[i].y,standing[i].y,_ease((phase-0.49)/0.51))
					brake.track_set_key_value(i,key,position)
				continue
			# The feet finish the recovery first. Let the chest settle a beat later.
			var bone: String = tracks[i].bone
			var is_upper_body := bone in ["Spine01","Spine02","neck","Head"] or bone.ends_with("Arm") or bone.ends_with("Shoulder")
			if tracks[i].type != Animation.TYPE_ROTATION_3D or not is_upper_body:
				continue
			var delayed: Array[Quaternion] = []
			for key in range(brake.track_get_key_count(i)):
				var time := brake.track_get_key_time(i,key)
				var progress_to_rest := clampf((time/brake.length-0.55)/0.45,0.0,1.0)
				var lag := 0.043*sin(PI*progress_to_rest)
				var spring_phase := clampf((time/brake.length-0.43)/0.25,0.0,1.0)
				var spring := 3.4*sin(TAU*spring_phase)*exp(-3.5*spring_phase)
				var chest_weight := 1.0 if bone in ["Spine01","Spine02"] else (-0.45 if bone in ["neck","Head"] else 0.0)
				var pose := brake.rotation_track_interpolate(i,time-lag)
				delayed.append((_pitch(spring*chest_weight)*pose).normalized())
			for key in range(delayed.size()):
				brake.track_set_key_value(i,key,delayed[key])
	return brake

static func _retime_transition(source: Animation, times: Array) -> Animation:
	# All tracks use the same monotonic timing map, so articulation stays coherent.
	var result := source.duplicate() as Animation
	for i in range(source.get_track_count()):
		for key in range(result.track_get_key_count(i)-1,-1,-1):
			result.track_remove_key(i,key)
		for j in range(times.size()):
			var sample: Vector2 = times[j]
			var t := source.length if j == times.size()-1 else sample.x
			var old := source.length if j == times.size()-1 else sample.y
			var value: Variant
			match source.track_get_type(i):
				Animation.TYPE_ROTATION_3D: value = source.rotation_track_interpolate(i,old).normalized()
				Animation.TYPE_POSITION_3D: value = source.position_track_interpolate(i,old)
				Animation.TYPE_SCALE_3D: value = source.scale_track_interpolate(i,old)
				_: continue
			result.track_insert_key(i,t,value)
	return result

static func _collect_tracks(sources: Array, skeleton: Skeleton3D) -> Array[Dictionary]:
	var tracks: Array[Dictionary] = []
	var collected := {}
	for source: Animation in sources:
		for i in source.get_track_count():
			var path := source.track_get_path(i)
			var kind := source.track_get_type(i)
			if path.get_subname_count() != 1 or kind not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
				continue
			var bone := String(path.get_subname(0))
			var bone_index := skeleton.find_bone(bone)
			if bone_index < 0:
				continue
			var id := String(path) + ":" + str(kind)
			if collected.has(id):
				continue
			collected[id] = true
			var rest := skeleton.get_bone_rest(bone_index)
			var fallback: Variant = rest.origin
			if kind == Animation.TYPE_ROTATION_3D:
				fallback = rest.basis.orthonormalized().get_rotation_quaternion()
			elif kind == Animation.TYPE_SCALE_3D:
				fallback = rest.basis.get_scale()
			tracks.append({"path": path, "bone": bone, "type": kind, "rest": fallback})
	return tracks

static func _sample(source: Animation, track: Dictionary, time: float) -> Variant:
	var index := source.find_track(track.path, track.type)
	if index < 0:
		return track.rest
	if source.track_get_key_count(index) == 1:
		return source.track_get_key_value(index, 0)
	match track.type:
		Animation.TYPE_ROTATION_3D:
			return source.rotation_track_interpolate(index,time).normalized()
		Animation.TYPE_POSITION_3D:
			return source.position_track_interpolate(index,time)
		Animation.TYPE_SCALE_3D:
			return source.scale_track_interpolate(index,time)
	return track.rest

static func _mix(a: Variant, b: Variant, weight: float) -> Variant:
	if a is Quaternion:
		return a.slerp(b,weight).normalized()
	return a.lerp(b,weight)

static func _ease(t: float) -> float:
	var x := clampf(t,0.0,1.0)
	return x*x*(3.0-2.0*x)

static func _pitch(degrees: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT,deg_to_rad(degrees))

static func _yaw(degrees: float) -> Quaternion:
	return Quaternion(Vector3.UP,deg_to_rad(degrees))

static func _roll(degrees: float) -> Quaternion:
	return Quaternion(Vector3(0.0,0.0,1.0),deg_to_rad(degrees))

static func _sample_pose(source: Animation,time: float,tracks: Array[Dictionary]) -> Array:
	var values: Array = []
	for track in tracks:
		var v: Variant = _sample(source,track,time)
		if track.bone == "Hips" and track.type == Animation.TYPE_POSITION_3D:
			# Horizontal travel is exclusively owned by the character controller.
			v.x = track.rest.x
			v.z = track.rest.z
		values.append(v)
	return values

static func _limb_direction(mode: String,bone: String,phase: float) -> Vector3:
	# Direction of the next joint in skeleton space (+Y up, +Z forward).
	# Limb roll is derived from the original rest rig, not a copied game pose.
	var left := bone.begins_with("Left")
	var side := 1.0 if left else -1.0
	var wave := sin(phase + (0.0 if left else PI))
	if mode == "sprint":
		if bone.ends_with("ForeArm"):
			var follow := sin(phase+(PI if not left else 0.0)-0.56)
			var tuck := 0.069*smoothstep(0.0,1.0,(1.0-follow)*0.5)
			return Vector3(side*(0.28+0.12*follow-tuck),-0.58+0.23*follow,-0.63+0.31*follow)
		if bone.ends_with("Arm"):
			var tuck := 0.072*smoothstep(0.0,1.0,(1.0-wave)*0.5)
			return Vector3(side*(0.25+0.05*wave-tuck),-0.47+0.15*wave,-0.87+0.19*wave)
		return Vector3.ZERO
	if mode == "glide":
		if bone.ends_with("Hand"):
			return Vector3(side*0.67,-0.40+0.025*wave,-0.66)
		if bone.ends_with("ForeArm"):
			return Vector3(side*(0.81 if left else 0.70),-0.29+0.025*wave,-0.51 if left else -0.69)
		if bone.ends_with("Arm"):
			return Vector3(side*0.82,-0.30+0.025*wave,-0.53)
		if bone.ends_with("UpLeg"):
			return Vector3(side*(0.13 if left else 0.18),-0.90 if left else -0.78,-0.39+0.022*wave if left else -0.61+0.02*wave)
		if bone.ends_with("Leg"):
			return Vector3(side*0.08,-0.84 if left else -0.60,-0.54+0.02*wave if left else -0.80+0.025*wave)
		if bone.ends_with("Foot"):
			return Vector3(side*0.10,-0.82 if left else -0.88,-0.54 if left else -0.46)
	if mode == "boost":
		# Compact swept-back arms and a folded trailing-leg silhouette make the
		# accelerating mode identifiable even when the sprite is small.
		if bone.ends_with("Hand"):
			return Vector3(side*0.18,-0.10,-0.98)
		if bone.ends_with("ForeArm"):
			return Vector3(side*(0.22 if left else 0.33),-0.12+0.022*wave,-0.96)
		if bone.ends_with("Arm"):
			return Vector3(side*(0.24 if left else 0.38),-0.47+0.025*wave,-0.85)
		if bone.ends_with("UpLeg"):
			return Vector3(side*(0.14 if left else 0.16),-0.85 if left else -0.56,0.51+0.025*wave if left else -0.82+0.025*wave)
		if bone.ends_with("Leg"):
			return Vector3(side*0.09,-0.50 if left else -0.57,-0.86+0.025*wave if left else -0.81+0.022*wave)
		if bone.ends_with("Foot"):
			return Vector3(side*0.09,-0.86 if left else -0.80,-0.50 if left else -0.59)
	if mode == "hover":
		if bone.ends_with("ForeArm"):
			return Vector3(side*0.51,-0.80,0.18)
		if bone.ends_with("Arm"):
			return Vector3(side*0.61,-0.78,-0.10)
		if bone.ends_with("UpLeg"):
			return Vector3(side*0.15,-0.98,-0.06 if left else -0.12)
		if bone.ends_with("Leg"):
			return Vector3(side*0.08,-0.96,-0.19 if left else -0.25)
		if bone.ends_with("Foot"):
			return Vector3(side*0.10,-0.43,0.88)
	if mode == "launch_coil":
		if bone.ends_with("ForeArm"):
			return Vector3(side*0.34,-0.55,0.76 if left else 0.46)
		if bone.ends_with("Arm"):
			return Vector3(side*0.29,-0.68,-0.65 if left else -0.42)
		if bone.ends_with("UpLeg"):
			return Vector3(side*0.12,-0.70 if left else -0.92,0.70 if left else 0.36)
		if bone.ends_with("Leg"):
			return Vector3(side*0.11,-0.66 if left else -0.88,-0.74 if left else -0.46)
		if bone.ends_with("Foot"):
			return Vector3(side*0.12,-0.30 if left else -0.65,0.94 if left else 0.75)
	if mode == "launch_reach":
		if bone.ends_with("ForeArm"):
			return Vector3(side*(0.64 if left else 0.50),0.12 if left else 0.20,0.75 if left else 0.84)
		if bone.ends_with("Arm"):
			return Vector3(side*(0.71 if left else 0.59),-0.28 if left else -0.38,-0.64 if left else -0.70)
		if bone.ends_with("UpLeg"):
			return Vector3(side*0.14,-0.36 if left else -0.86,0.92 if left else -0.49)
		if bone.ends_with("Leg"):
			return Vector3(side*0.10,-0.93 if left else -0.94,-0.36 if left else -0.33)
		if bone.ends_with("Foot"):
			return Vector3(side*0.12,-0.77 if left else -0.66,0.62 if left else 0.74)
	if mode == "boost_coil":
		if bone.ends_with("ForeArm"):
			return Vector3(side*0.17,0.38,0.91 if left else 0.74)
		if bone.ends_with("Arm"):
			return Vector3(side*0.33,-0.78,0.53 if left else -0.39)
		if bone.ends_with("UpLeg"):
			return Vector3(side*0.12,-0.31 if left else -0.82,0.94 if left else 0.54)
		if bone.ends_with("Leg"):
			return Vector3(side*0.11,-0.93 if left else -0.63,-0.34 if left else -0.76)
		if bone.ends_with("Foot"):
			return Vector3(side*0.10,-0.66 if left else -0.83,0.74 if left else 0.54)
	if mode == "boost_reach":
		if bone.ends_with("ForeArm"):
			return Vector3(side*0.45,-0.12 if left else -0.20,-0.88)
		if bone.ends_with("Arm"):
			return Vector3(side*0.52,-0.37,-0.77)
		if bone.ends_with("UpLeg"):
			return Vector3(side*0.14,-0.63 if left else -0.93,0.75 if left else -0.33)
		if bone.ends_with("Leg"):
			return Vector3(side*0.10,-0.87 if left else -0.91,-0.48 if left else -0.39)
		if bone.ends_with("Foot"):
			return Vector3(side*0.11,-0.79 if left else -0.66,0.60 if left else 0.74)
	if mode == "land_contact":
		if bone.ends_with("ForeArm"):
			return Vector3(side*0.58,-0.44,0.69 if left else 0.33)
		if bone.ends_with("Arm"):
			return Vector3(side*0.62,-0.76,-0.20)
		if bone.ends_with("UpLeg"):
			return Vector3(side*0.15,-0.91 if left else -0.97,0.39 if left else -0.15)
		if bone.ends_with("Leg"):
			return Vector3(side*0.06,-0.98 if left else -0.90,-0.15 if left else -0.43)
		if bone.ends_with("Foot"):
			return Vector3(side*0.10,0.03 if left else -0.33,0.99 if left else 0.94)
	if mode == "land_brace":
		if bone.ends_with("ForeArm"):
			return Vector3(side*0.43,-0.64,0.63 if left else 0.40)
		if bone.ends_with("Arm"):
			return Vector3(side*0.39,-0.85,0.34 if left else -0.34)
		if bone.ends_with("UpLeg"):
			return Vector3(side*0.18,-0.70 if left else -0.86,0.69 if left else 0.48)
		if bone.ends_with("Leg"):
			return Vector3(side*0.07,-0.77 if left else -0.79,-0.63 if left else -0.61)
		if bone.ends_with("Foot"):
			return Vector3(side*0.12,-0.05 if left else -0.32,0.99 if left else 0.94)
	return Vector3.ZERO

static func _orient_limbs(mode: String,values: Array,skeleton: Skeleton3D,rot_indices: Dictionary,phase: float) -> void:
	var world_rotations: Array[Quaternion] = []
	for i in range(skeleton.get_bone_count()):
		var bone := skeleton.get_bone_name(i)
		var rest := skeleton.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
		var index: int = rot_indices.get(bone,-1)
		var q: Quaternion = values[index] if index >= 0 else rest
		if mode == "sprint":
			if bone == "Hips":
				q = (_yaw(-5.0*sin(phase+0.20))*_roll(2.0*sin(phase))*q).normalized()
			elif bone == "Spine01":
				q = (_yaw(6.0*sin(phase+0.20))*_roll(-2.0*sin(phase))*q).normalized()
			elif bone == "Spine02":
				# Stronger upper-body lean; retain source pelvis and foot gait.
				q = (_yaw(4.0*sin(phase))*_pitch(44.0+2.5*cos(phase*2.0))*q).normalized()
			elif bone == "neck":
				q = (_pitch(-8.0)*q).normalized()
			elif bone.ends_with("Shoulder"):
				var side := 1.0 if bone.begins_with("Left") else -1.0
				var motion := sin(phase-0.18)
				var shoulder := motion*(0.78+0.22*motion*motion)
				q = (_roll(-3.2*shoulder)*_yaw(side*3.0+5.8*shoulder)*q.slerp(rest,0.42)).normalized()
		else:
			# Torso banking is modest and comes from the rig, not a forced whole-
			# model tilt. The one-shots have independent, flowing silhouettes.
			if bone == "Hips":
				var lean := 5.0
				var twist := 1.0*sin(phase)
				var bank := 1.6*sin(phase)
				match mode:
					"glide":
						lean = 7.0+0.8*sin(phase)
						twist = 0.8*sin(phase)
						bank = -1.7+0.8*sin(phase)
					"boost":
						lean = 35.0+1.1*sin(phase)
						twist += 3.0
						bank += 1.5
					"hover": lean = 1.5
					"launch_coil": lean = 24.0
					"launch_reach":
						lean = 14.0
						twist = -3.0
						bank = -2.5
					"boost_coil":
						lean = 31.0
						twist = -13.0
						bank = -8.0
					"boost_reach":
						lean = 32.0
						twist = 4.0
						bank = 3.0
					"land_contact": lean = 10.0
					"land_brace": lean = 25.0
				q = (_yaw(twist)*_roll(bank)*_pitch(lean)*rest).normalized()
			elif bone == "Spine02":
				var spine_lean := 8.0 if mode in ["boost","boost_reach"] else 4.0 if mode in ["boost_coil","launch_coil","land_brace"] else 0.0
				q = (_pitch(spine_lean)*rest).normalized()
			elif bone == "neck":
				var neck_lean := -31.0 if mode in ["boost","boost_reach"] else -18.0 if mode in ["boost_coil","launch_coil","land_brace"] else -4.0
				q = (_pitch(neck_lean)*rest).normalized()
		var parent_id := skeleton.get_bone_parent(i)
		var pq := world_rotations[parent_id] if parent_id >= 0 else Quaternion.IDENTITY
		var global_q := (pq*q).normalized()
		if mode == "sprint" and bone in ["neck","Head"]:
			# The source drops the chin roughly 37 degrees. Counter the body lean
			# and let the eyes stay directed down the travel path.
			var neutral := skeleton.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion()
			var gaze := (_pitch(12.0 if bone == "neck" else 4.0)*neutral).normalized()
			global_q = global_q.slerp(gaze,0.65 if bone == "neck" else 0.85).normalized()
			q = (pq.inverse()*global_q).normalized()
		var desired := _limb_direction(mode,bone,phase)
		if desired.length_squared() > 0.01:
			# Rotate a joint around its pivot to align its +Y axis with the next
			# limb segment. Preserve its original longitudinal orientation.
			var correction := Quaternion((global_q*Vector3.UP).normalized(),desired.normalized())
			if mode == "sprint" and bone.ends_with("Arm"):
				correction = Quaternion.IDENTITY.slerp(correction,0.94)
			global_q = (correction*global_q).normalized()
			q = (pq.inverse()*global_q).normalized()
		if index >= 0:
			values[index] = q
		world_rotations.append(global_q)

static func _ground_frame(mode: String,source: Animation,progress: float,skeleton: Skeleton3D,tracks: Array[Dictionary],rot_indices: Dictionary) -> Array:
	var values := _sample_pose(source,progress*source.length,tracks)
	if mode == "sprint":
		_orient_limbs(mode,values,skeleton,rot_indices,progress*TAU)
	return values

static func _air_frame(mode: String,progress: float,skeleton: Skeleton3D,tracks: Array[Dictionary],rot_indices: Dictionary) -> Array:
	var values: Array = []
	var phase := progress*TAU
	for track in tracks:
		var v: Variant = track.rest
		if track.bone == "Hips" and track.type == Animation.TYPE_POSITION_3D:
			# Airborne height is exclusively owned by the controller. Compression
			# poses at launch and landing lower the pelvis, never raise it.
			v.y = track.rest.y
			if mode == "launch_coil":
				v.y = track.rest.y-10.0
			elif mode == "land_contact":
				v.y = track.rest.y-3.0
			elif mode == "land_brace":
				v.y = track.rest.y-12.0
		values.append(v)
	_orient_limbs(mode,values,skeleton,rot_indices,phase)
	return values

static func _new_clip(duration: float,looped: bool,tracks: Array[Dictionary]) -> Animation:
	var clip := Animation.new()
	clip.length = duration
	clip.step = 1.0/SAMPLE_RATE
	clip.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
	for track in tracks:
		var i := clip.add_track(track.type)
		clip.track_set_path(i,track.path)
		clip.track_set_interpolation_type(i,Animation.INTERPOLATION_LINEAR)
	return clip

static func _write_frame(clip: Animation,time: float,values: Array) -> void:
	for i in range(values.size()):
		clip.track_insert_key(i,time,values[i])

static func _ground_loop(mode: String,source: Animation,duration: float,skeleton: Skeleton3D,tracks: Array[Dictionary],rot_indices: Dictionary) -> Animation:
	var clip := _new_clip(duration,true,tracks)
	var count := maxi(2,ceili(duration*SAMPLE_RATE))
	var first := _ground_frame(mode,source,0.0,skeleton,tracks,rot_indices)
	var last := _ground_frame(mode,source,1.0,skeleton,tracks,rot_indices)
	for frame in range(count+1):
		var p := float(frame)/count
		if frame == count:
			_write_frame(clip,duration,first)
			continue
		var source_progress := p
		if mode == "sprint":
			# Keep the toes' backward sweep in step with world travel during
			# stance, leaving more of each cycle for the airborne recovery.
			var offset := 0.015*TAU*2.0
			source_progress += 0.052*(sin(p*TAU*2.0+offset)-sin(offset))
		var values := _ground_frame(mode,source,source_progress,skeleton,tracks,rot_indices)
		var correction := _ease((source_progress-0.72)/0.28)
		for i in range(values.size()):
			if values[i] is Quaternion:
				var q: Quaternion = values[i]
				var end: Quaternion = last[i]
				var start: Quaternion = first[i]
				values[i] = (q*Quaternion.IDENTITY.slerp(end.inverse()*start,correction)).normalized()
			else:
				values[i] += (first[i]-last[i])*correction
		_write_frame(clip,p*duration,values)
	return clip

static func _air_loop(mode: String,duration: float,skeleton: Skeleton3D,tracks: Array[Dictionary],rot_indices: Dictionary) -> Animation:
	var clip := _new_clip(duration,true,tracks)
	var count := maxi(2,ceili(duration*SAMPLE_RATE))
	var first := _air_frame(mode,0.0,skeleton,tracks,rot_indices)
	for frame in range(count+1):
		var p := float(frame)/count
		var values := first if frame == count else _air_frame(mode,p,skeleton,tracks,rot_indices)
		_write_frame(clip,p*duration,values)
	return clip

static func _launch_transition(duration: float,ground: Array,skeleton: Skeleton3D,tracks: Array[Dictionary],rot_indices: Dictionary) -> Animation:
	# One quick compression, a distinct asymmetric push and a sweeping
	# opening into the stable glide. These are original poses in rig space.
	var coil := _air_frame("launch_coil",0.0,skeleton,tracks,rot_indices)
	var reach := _air_frame("launch_reach",0.0,skeleton,tracks,rot_indices)
	var glide := _air_frame("glide",0.0,skeleton,tracks,rot_indices)
	return _keyed_transition(duration,[ground,coil,reach,glide],[0.0,0.16,0.49,1.0],tracks)

static func _landing_preparation(duration: float,skeleton: Skeleton3D,tracks: Array[Dictionary],rot_indices: Dictionary) -> Animation:
	var glide := _air_frame("glide",0.0,skeleton,tracks,rot_indices)
	var contact := _air_frame("land_contact",0.0,skeleton,tracks,rot_indices)
	return _keyed_transition(duration,[glide,contact],[0.0,1.0],tracks)

static func _landing_transition(duration: float,ground: Array,skeleton: Skeleton3D,tracks: Array[Dictionary],rot_indices: Dictionary) -> Animation:
	var contact := _air_frame("land_contact",0.0,skeleton,tracks,rot_indices)
	var brace := _air_frame("land_brace",0.0,skeleton,tracks,rot_indices)
	var recover: Array = []
	for i in range(tracks.size()):
		recover.append(_mix(brace[i],ground[i],0.66))
	return _keyed_transition(duration,[contact,brace,recover,ground],[0.0,0.33,0.70,1.0],tracks)

static func _boost_transition(enter: bool,duration: float,skeleton: Skeleton3D,tracks: Array[Dictionary],rot_indices: Dictionary) -> Animation:
	var glide := _air_frame("glide",0.0,skeleton,tracks,rot_indices)
	var boost := _air_frame("boost",0.0,skeleton,tracks,rot_indices)
	var reach := _air_frame("boost_reach",0.0,skeleton,tracks,rot_indices)
	if enter:
		var coil := _air_frame("boost_coil",0.0,skeleton,tracks,rot_indices)
		return _keyed_transition(duration,[glide,coil,reach,boost],[0.0,0.26,0.61,1.0],tracks)
	return _keyed_transition(duration,[boost,reach,glide],[0.0,0.32,1.0],tracks)

static func _keyed_transition(duration: float,poses: Array,progress_keys: Array,tracks: Array[Dictionary]) -> Animation:
	var clip := _new_clip(duration,false,tracks)
	var count := maxi(2,ceili(duration*SAMPLE_RATE))
	var segment := 0
	for frame in range(count+1):
		var p := float(frame)/count
		while segment < progress_keys.size()-2 and p > float(progress_keys[segment+1]):
			segment += 1
		var local_t := (p-float(progress_keys[segment]))/(float(progress_keys[segment+1])-float(progress_keys[segment]))
		var weight := _ease(local_t)
		var start: Array = poses[segment]
		var finish: Array = poses[segment+1]
		var values: Array = []
		for i in range(tracks.size()):
			values.append(_mix(start[i],finish[i],weight))
		_write_frame(clip,p*duration,values)
	return clip
