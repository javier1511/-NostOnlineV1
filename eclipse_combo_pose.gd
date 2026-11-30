extends RefCounted
## Original, exaggerated arcade contact silhouettes for the retained Monje rig.
## These are fantasy game pose keys, with no root motion or copied choreography.
const STYLE = preload("res://mobility_style.gd")
const CASTS := {"echo1":0.44,"echo2":0.48,"echo3":0.62,"burst":0.76,"time_stop":0.68}

static func install(anim: AnimationPlayer) -> void:
	if anim == null or anim.has_animation_library("combo"):
		return
	assert(anim.has_animation("Idle"),"Eclipse combo requires the original Idle animation")
	var skeletons := anim.get_parent().find_children("*","Skeleton3D",true,false)
	assert(not skeletons.is_empty(),"Eclipse combo requires the retained humanoid skeleton")
	var skeleton := skeletons[0] as Skeleton3D
	var idle := anim.get_animation("Idle")
	var tracks := STYLE._collect_tracks([idle],skeleton)
	var rotation_indices := {}
	for i in range(tracks.size()):
		if tracks[i].type == Animation.TYPE_ROTATION_3D:
			rotation_indices[tracks[i].bone] = i
	var neutral := STYLE._sample_pose(idle,0.0,tracks)
	# Ready, snap, exaggeration and recoil keep each action readable even in
	# a tiny pixel-art silhouette. Peak pose keys agree with the combo clock.
	var ready := _arcade_pose("ready",neutral,skeleton,rotation_indices)
	var pose_a := _arcade_pose("snap_a",neutral,skeleton,rotation_indices)
	var pose_b := _arcade_pose("snap_b",neutral,skeleton,rotation_indices)
	var pose_c := _arcade_pose("snap_c",neutral,skeleton,rotation_indices)
	var high := _arcade_pose("heavy_high",neutral,skeleton,rotation_indices)
	var heavy := _arcade_pose("heavy_flash",neutral,skeleton,rotation_indices)
	var heavy_arc := _arcade_pose("heavy_arc",neutral,skeleton,rotation_indices)
	var recoil := _arcade_pose("recoil",neutral,skeleton,rotation_indices)
	var gather := _arcade_pose("gather",neutral,skeleton,rotation_indices)
	var settle := _arcade_pose("settle",neutral,skeleton,rotation_indices)
	var clock := _arcade_pose("clock",neutral,skeleton,rotation_indices)
	var lib := AnimationLibrary.new()
	var guard_pose := _arcade_pose("guard",neutral,skeleton,rotation_indices)
	var guard := STYLE._keyed_transition(0.9,[guard_pose,guard_pose],[0.0,1.0],tracks)
	guard.loop_mode = Animation.LOOP_LINEAR
	lib.add_animation("guard",guard)
	lib.add_animation("echo1",STYLE._keyed_transition(CASTS.echo1,[neutral,ready,pose_a,pose_a,recoil,neutral],[0.0,0.17,0.33,0.41,0.63,1.0],tracks))
	lib.add_animation("echo2",STYLE._keyed_transition(CASTS.echo2,[neutral,ready,pose_b,pose_b,recoil,neutral],[0.0,0.16,0.36,0.44,0.65,1.0],tracks))
	lib.add_animation("echo3",STYLE._keyed_transition(CASTS.echo3,[neutral,ready,pose_c,pose_c,recoil,neutral],[0.0,0.15,0.35,0.43,0.70,1.0],tracks))
	# Heavy chain stages have distinct exaggerated game silhouettes instead of
	# repeating the same single clip. They are original animation keys.
	lib.add_animation("heavy1",STYLE._keyed_transition(CASTS.burst,[neutral,high,pose_c,pose_c,recoil,ready],[0.0,0.19,0.34,0.43,0.70,1.0],tracks))
	lib.add_animation("heavy2",STYLE._keyed_transition(CASTS.burst,[ready,gather,heavy_arc,heavy_arc,recoil,ready],[0.0,0.21,0.34,0.43,0.70,1.0],tracks))
	lib.add_animation("burst",STYLE._keyed_transition(CASTS.burst,[neutral,high,heavy,heavy,recoil,neutral],[0.0,0.21,0.33,0.42,0.69,1.0],tracks))
	lib.add_animation("time_stop",STYLE._keyed_transition(CASTS.time_stop,[neutral,gather,clock,clock,settle,neutral],[0.0,0.18,0.46,0.70,0.86,1.0],tracks))
	anim.add_animation_library("combo",lib)
	var prayer := _arcade_pose("soul_prayer",neutral,skeleton,rotation_indices)
	var soul_lib := AnimationLibrary.new()
	soul_lib.add_animation("communion",STYLE._keyed_transition(0.92,[neutral,prayer,prayer,neutral],[0.0,0.25,0.76,1.0],tracks))
	anim.add_animation_library("soul",soul_lib)

static func _pitch(degrees: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT,deg_to_rad(degrees))
static func _yaw(degrees: float) -> Quaternion:
	return Quaternion(Vector3.UP,deg_to_rad(degrees))
static func _roll(degrees: float) -> Quaternion:
	return Quaternion(Vector3.FORWARD,deg_to_rad(degrees))

static func _arm_direction(mode: String,bone: String) -> Vector3:
	var left := bone.begins_with("Left")
	var side := 1.0 if left else -1.0
	var upper := bone.ends_with("Arm") and not bone.ends_with("ForeArm")
	var fore := bone.ends_with("ForeArm")
	var hand := bone.ends_with("Hand")
	if not (upper or fore or hand):
		return Vector3.ZERO
	match mode:
		"guard":
			if upper: return Vector3(side*0.40,-0.30,0.85)
			if fore: return Vector3(-side*0.31,0.90,0.31)
			return Vector3(-side*0.15,0.95,0.22)
		"ready":
			if upper: return Vector3(side*0.43,-0.68,0.60)
			if fore: return Vector3(-side*0.12,0.70,0.69)
			return Vector3(0.0,0.30,0.95)
		"snap_a":
			if left:
				if upper: return Vector3(0.06,0.12,1.0)
				return Vector3(-0.05,0.08,1.0)
			if upper: return Vector3(-0.52,-0.83,-0.20)
			if fore: return Vector3(0.10,0.44,0.90)
			return Vector3(0.0,0.28,0.96)
		"snap_b":
			if not left:
				if upper: return Vector3(0.19,0.28,0.96)
				return Vector3(0.52,0.11,0.85)
			if upper: return Vector3(0.85,-0.52,-0.12)
			if fore: return Vector3(0.18,0.09,0.98)
			return Vector3(0.0,0.18,0.98)
		"snap_c":
			if upper: return Vector3(side*0.30,0.18,0.95)
			if fore: return Vector3(-side*0.18,0.38,0.90)
			return Vector3(-side*0.09,0.06,1.0)
		"heavy_high":
			if upper: return Vector3(side*0.5,0.75,-0.45)
			if fore: return Vector3(-side*0.24,0.88,0.36)
			return Vector3(0.0,0.65,0.76)
		"heavy_flash":
			if upper: return Vector3(side*0.28,-0.31,0.90)
			if fore: return Vector3(-side*0.19,-0.22,0.96)
			return Vector3(0.0,-0.05,1.0)
		"heavy_arc":
			if upper: return Vector3(side*(0.80 if left else 0.24),0.31 if left else -0.49,0.52 if left else 0.84)
			if fore: return Vector3(-side*0.30,0.28 if left else 0.35,0.88)
			return Vector3(0.0,0.11,0.99)
		"recoil":
			if upper: return Vector3(side*0.70,-0.70,-0.12)
			if fore: return Vector3(side*0.05,0.38,0.93)
			return Vector3(0.0,0.23,0.97)
		"soul_prayer":
			if upper: return Vector3(side*0.03,-0.77,0.64)
			if fore: return Vector3(-side*(0.83 if left else 0.77),0.52,0.14 if left else 0.53)
			return Vector3(-side*0.05,1.0,0.02)
		"gather":
			if upper: return Vector3(side*0.48,-0.65,0.68)
			if fore: return Vector3(-side*0.20,0.50,0.86)
			return Vector3(-side*0.18,0.56,0.81)
		"settle":
			if upper: return Vector3(side*0.50,-0.86,0.16)
			if fore: return Vector3(side*0.25,-0.60,0.76)
			return Vector3(side*0.22,-0.72,0.65)
		"clock":
			if upper: return Vector3(side*0.76,0.22,0.59)
			if fore: return Vector3(side*0.22,0.9,0.38)
			return Vector3(-side*0.12,0.92,0.37)
	return Vector3.ZERO

static func _arcade_pose(mode: String, neutral: Array, skeleton: Skeleton3D, rotation_indices: Dictionary) -> Array:
	var values := neutral.duplicate()
	var world_rotations: Array[Quaternion] = []
	var world_positions:Array[Vector3]=[]
	var prayer_elbows:Dictionary={}
	var prayer_wrists:Dictionary={}
	var turn := 0.0
	var raise := 0.0
	var sway := 0.0
	match mode:
		"ready": raise = 5.0
		"snap_a":
			turn = 18.0
			raise = 12.0
			sway = -5.0
		"snap_b":
			turn = -22.0
			raise = 8.0
			sway = 8.0
		"snap_c": raise = 13.0
		"heavy_high": raise = -16.0
		"heavy_flash": raise = 24.0
		"heavy_arc":
			raise = 12.0
			turn = -28.0
			sway = 10.0
		"recoil": raise = -5.0
		"gather": raise = 5.0
		"clock": raise = -4.0
		"settle": raise = 2.0
	for i in range(skeleton.get_bone_count()):
		var bone := skeleton.get_bone_name(i)
		var rest := skeleton.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
		var idx: int = rotation_indices.get(bone,-1)
		var q: Quaternion = values[idx] if idx>=0 else rest
		if bone == "Spine02":
			q = (_yaw(turn)*_roll(sway)*_pitch(raise)*q).normalized()
		elif bone == "neck":
			q = (_pitch(-raise*0.65)*_yaw(-turn*0.55)*q).normalized()
		elif bone.ends_with("Shoulder"):
			q = q.slerp(rest,0.42).normalized()
		var parent_id := skeleton.get_bone_parent(i)
		var pq := world_rotations[parent_id] if parent_id>=0 else Quaternion.IDENTITY
		var global_q := (pq*q).normalized()
		var origin:Vector3=(world_positions[parent_id]+pq*skeleton.get_bone_rest(i).origin) if parent_id>=0 else skeleton.get_bone_rest(i).origin
		var desired := _arm_direction(mode,bone)
		if mode=="soul_prayer" and (bone.begins_with("Left") or bone.begins_with("Right")):
			var side_name:="Left" if bone.begins_with("Left") else "Right"
			var side:=1.0 if side_name=="Left" else -1.0
			if bone==side_name+"Arm":
				var fore:=skeleton.find_bone(side_name+"ForeArm")
				var hand:=skeleton.find_bone(side_name+"Hand")
				var upper_len:=skeleton.get_bone_rest(fore).origin.length()
				var lower_len:=skeleton.get_bone_rest(hand).origin.length()
				var wrist:=Vector3(side*2.55,135.5,25.0)
				var axis:Vector3=(wrist-origin).normalized()
				var d:=clampf(wrist.distance_to(origin),absf(upper_len-lower_len)+0.001,upper_len+lower_len-0.001)
				var along:float=(upper_len*upper_len-lower_len*lower_len+d*d)/(2.0*d)
				var radius:=sqrt(maxf(0.0,upper_len*upper_len-along*along))
				var pole:=Vector3(side*0.85,-0.75,0.27)
				pole=(pole-axis*pole.dot(axis)).normalized()
				var elbow:=origin+axis*along+pole*radius
				prayer_elbows[side_name]=elbow
				prayer_wrists[side_name]=wrist
				desired=elbow-origin
			elif bone==side_name+"ForeArm" and prayer_wrists.has(side_name):
				desired=prayer_wrists[side_name]-origin
			elif bone==side_name+"Hand":
				desired=Vector3(-side*0.07,1.0,0.02)
		if desired.length_squared()>0.01:
			# Solve directions in skeleton space with the authored rest-roll preserved.
			var correction := Quaternion((global_q*Vector3.UP).normalized(),desired.normalized())
			global_q = (correction*global_q).normalized()
			q = (pq.inverse()*global_q).normalized()
		if idx>=0:
			values[idx] = q
		world_rotations.append(global_q)
		world_positions.append(origin)
	return values
