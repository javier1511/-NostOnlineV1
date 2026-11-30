extends RefCounted
## Stabilize the visible toe during a grounded step while preserving the animated
## heel roll and swing. The controller keeps ownership of the character position.

# Two lower outsole vertices per boot, in their dominant bones' bind spaces.
const OUTSOLES := [
	[Vector3(-10.65010,14.98767,-0.53948),Vector3(5.57266,12.26986,-4.58462)],
	[Vector3(10.92268,14.42154,-0.47623),Vector3(-6.40153,10.24161,-4.64227)]
]

var rig: Skeleton3D
var legs: Array[PackedInt32Array] = []
var anchors := [Vector3.ZERO,Vector3.ZERO]
var weights := [0.0,0.0]
var authored_planted := [false,false]
var spine := -1
var waist := -1
var hips := -1
var visual_joints := PackedInt32Array()
var visual_pose: Array[Quaternion] = []
var transient_leg_joints := PackedInt32Array()
var transient_leg_pose: Array[Quaternion] = []
var transient_leg_weight:=0.0

func bind(skeleton: Skeleton3D) -> void:
	rig = skeleton
	if not rig:
		return
	spine = rig.find_bone("Spine02")
	waist = rig.find_bone("Spine01")
	hips = rig.find_bone("Hips")
	visual_joints.clear()
	visual_pose.clear()
	transient_leg_joints.clear()
	transient_leg_pose.clear()
	transient_leg_weight=0.0
	# A light upper-body continuity pass keeps the robe, arms and gaze from
	# snapping between gait/air poses. The pelvis, legs and root are untouched;
	# those retain the authored timing and the existing contact solver.
	for name in ["Spine01","Spine02","neck","Head","LeftShoulder","RightShoulder","LeftArm","RightArm","LeftForeArm","RightForeArm"]:
		var index:=rig.find_bone(name)
		if index>=0:visual_joints.append(index)
	for side in ["Left","Right"]:
		var leg := PackedInt32Array()
		for suffix in ["UpLeg","Leg","Foot","ToeBase"]:
			leg.append(rig.find_bone(side+suffix))
		if leg.has(-1):
			legs.clear()
			return
		legs.append(leg)
		for joint in leg:
			transient_leg_joints.append(joint)

func smooth_visual_continuity(enabled: bool, delta: float, transient_leg: bool=false) -> void:
	if not enabled or not rig:
		visual_pose.clear()
		transient_leg_pose.clear()
		transient_leg_weight=0.0
		return
	if visual_pose.size()!=visual_joints.size():
		visual_pose.clear()
		for joint in visual_joints:
			visual_pose.append(rig.get_bone_pose_rotation(joint))
		return
	var dt:=clampf(delta,1.0/240.0,1.0/24.0)
	for i in range(visual_joints.size()):
		var joint:=visual_joints[i]
		var target:=rig.get_bone_pose_rotation(joint)
		var distance:=visual_pose[i].angle_to(target)
		# Follow subtle breathing and swing closely; cushion sudden differences
		# without flattening the intended silhouettes or changing clip clocks.
		var rate:=lerpf(38.0,20.0,smoothstep(deg_to_rad(5.0),deg_to_rad(24.0),distance))
		visual_pose[i]=visual_pose[i].slerp(target,1.0-exp(-dt*rate)).normalized()
		rig.set_bone_pose_rotation(joint,visual_pose[i])
	# These legs are filtered only around one-shot transitions, never across a
	# steady gait. Do it before contact solving so the grounded anchor remains
	# authoritative. Ease the weight to prevent a discontinuity on release.
	transient_leg_weight=move_toward(transient_leg_weight,1.0 if transient_leg else 0.0,dt*12.0)
	if transient_leg_pose.size()!=transient_leg_joints.size():
		transient_leg_pose.clear()
		for joint in transient_leg_joints:
			transient_leg_pose.append(rig.get_bone_pose_rotation(joint))
	for i in range(transient_leg_joints.size()):
		var joint:=transient_leg_joints[i]
		var target:=rig.get_bone_pose_rotation(joint)
		var filtered:=transient_leg_pose[i].slerp(target,1.0-exp(-dt*30.0))
		transient_leg_pose[i]=target.slerp(filtered,transient_leg_weight).normalized()
		if transient_leg_weight>0.001:
			rig.set_bone_pose_rotation(joint,transient_leg_pose[i])

func toe_world(index: int) -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(legs[index][3]).origin)

func outsole_world(index: int) -> Vector3:
	var leg := legs[index]
	var heel := rig.to_global(rig.get_bone_global_pose(leg[2])*OUTSOLES[index][0])
	var toe := rig.to_global(rig.get_bone_global_pose(leg[3])*OUTSOLES[index][1])
	return heel if heel.y < toe.y else toe

func jog_entry_phase(sprint_phase: float) -> float:
	# Keep the current support if one foot is loaded. During the flight part
	# of the stride, enter just ahead of the next left or right touchdown.
	if weights[0] > 0.8:
		return 0.39
	if weights[1] > 0.8:
		return 0.89
	return 0.32 if sprint_phase < 0.5 else 0.82

func apply(active: bool, ground: float, corner: float, recovery: float, long_support: bool, settled: bool, arc_contacts:Array[float]=[], preserve_authored:=false, gentle_contact:=false) -> void:
	if legs.is_empty():
		return
	if not active:
		weights.fill(0.0)
		authored_planted.fill(false)
		return
	if preserve_authored:
		# Imported loops already contain their own support and swing. Retain
		# their joint trajectories; prevent sole penetration. The new walk/run
		# alone may keep a tiny, bounded horizontal correction in stable support.
		# Never use the older large world anchors on fast or aerial authored poses.
		for i in range(legs.size()):
			var leg:=legs[i]
			var sole:=outsole_world(i)
			weights[i]=1.0-smoothstep(0.03,0.12,sole.y-ground)
			var toe:=toe_world(i)
			var contact:=gentle_contact and absf(corner)<0.18 and not long_support and (sole.y-ground)<(0.058 if authored_planted[i] else 0.026)
			if not authored_planted[i] or not contact:anchors[i]=toe
			authored_planted[i]=contact
			var shift:=Vector3.ZERO
			if contact:
				shift=anchors[i]-toe
				shift.y=0.0
				shift=shift.limit_length(0.06)*weights[i]
			var floor_error:=ground+0.003-sole.y
			if floor_error>0.003:shift.y=minf(floor_error,0.12)
			if shift.length_squared()>0.000009:
				_solve_leg(leg,rig.get_bone_global_pose(leg[2]).origin+rig.global_basis.inverse()*shift)
				rig.force_update_all_bone_transforms()
		return
	authored_planted.fill(false)
	if hips >= 0 and absf(corner) > 0.001:
		var parent_index := rig.get_bone_parent(hips)
		var parent_basis := rig.get_bone_global_pose(parent_index).basis if parent_index >= 0 else Basis.IDENTITY
		var weight_shift := Vector3(-corner*14.0,-absf(corner)*3.5,0.0)
		rig.set_bone_pose_position(hips,rig.get_bone_pose_position(hips)+parent_basis.inverse()*weight_shift)
		var parent_rotation := parent_basis.orthonormalized().get_rotation_quaternion()
		var pelvic_roll := Quaternion(Vector3.BACK,clampf(corner*0.14,-0.070,0.070))
		rig.set_bone_pose_rotation(hips,(parent_rotation.inverse()*pelvic_roll*parent_rotation*rig.get_bone_pose_rotation(hips)).normalized())
	if waist >= 0 and absf(corner) > 0.001:
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(waist)).basis.orthonormalized().get_rotation_quaternion()
		var lean := Quaternion(Vector3.BACK,corner*0.20)
		var twist := Quaternion(Vector3.UP,-corner*0.21)
		rig.set_bone_pose_rotation(waist,(parent.inverse()*lean*twist*parent*rig.get_bone_pose_rotation(waist)).normalized())
	if spine >= 0 and (absf(corner) > 0.001 or recovery > 0.001):
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(spine)).basis.orthonormalized().get_rotation_quaternion()
		var turn := Quaternion(Vector3.BACK,corner*0.66)
		var chest_twist := Quaternion(Vector3.UP,-clampf(corner*0.12,-0.052,0.052))
		var rise := Quaternion(Vector3.RIGHT,-recovery*0.34)
		rig.set_bone_pose_rotation(spine,(parent.inverse()*turn*chest_twist*rise*parent*rig.get_bone_pose_rotation(spine)).normalized())
	for i in range(legs.size()):
		var leg := legs[i]
		var toe := toe_world(i)
		var toe_height := toe.y-ground
		var strength := 1.0 if settled else 1.0-smoothstep(0.084,0.125,toe_height)
		if arc_contacts.size()==2:
			strength=arc_contacts[i]
		var side := 1.0 if i == 0 else -1.0
		var lateral := rig.global_basis.x.normalized()*side*maxf(0.0,corner*side)*0.30
		var swing := lateral*smoothstep(0.10,0.24,toe_height)
		if arc_contacts.size()==2 and strength<0.95:
			# Preserve the authored contact windows; keep the visibly airborne
			# toe separated from the floor on the retargeted proportions.
			swing.y+=maxf(0.0,0.14-toe_height)*(1.0-strength)
		var ankle := rig.get_bone_global_pose(leg[2]).origin
		if strength < 0.01:
			weights[i] = 0.0
			if swing.length_squared() > 0.000025:
				_solve_leg(leg,ankle+rig.global_basis.inverse()*swing)
			continue
		if weights[i] == 0.0:
			anchors[i] = toe+swing
		weights[i] = strength
		var correction: Vector3 = anchors[i]-toe
		correction.y = 0.0
		# Coasting and side loading hold the support longer than a straight sprint.
		var reach_start := 0.70 if arc_contacts.size()==2 else (0.60 if long_support else 0.16+recovery*0.34+absf(corner)*0.22)
		var reach := 1.0-smoothstep(reach_start,reach_start+0.22,correction.length())
		correction *= strength*reach
		var floor_error := ground+0.003-outsole_world(i).y
		correction.y = maxf(-0.025*strength,floor_error) if strength > 0.95 else maxf(0.0,floor_error)+swing.y
		if correction.length_squared() > 0.0000001:
			var shift := rig.global_basis.inverse()*correction
			_solve_leg(leg,ankle+shift)

func _solve_leg(leg: PackedInt32Array, target: Vector3) -> void:
	var thigh := rig.get_bone_global_pose(leg[0])
	var shin := rig.get_bone_global_pose(leg[1])
	var foot := rig.get_bone_global_pose(leg[2])
	var upper := thigh.origin.distance_to(shin.origin)
	var lower := shin.origin.distance_to(foot.origin)
	var ray := target-thigh.origin
	var axis := ray.normalized()
	var bend := (shin.origin-thigh.origin).slide(axis).normalized()
	if bend.length_squared() < 0.5:
		return
	var distance := clampf(ray.length(),absf(upper-lower)+0.1,upper+lower-0.1)
	var along := (upper*upper+distance*distance-lower*lower)/(2.0*distance)
	var height := sqrt(maxf(0.0,upper*upper-along*along))
	var knee := thigh.origin+axis*along+bend*height
	var ankle := thigh.origin+axis*distance
	var upper_rotation := Quaternion((shin.origin-thigh.origin).normalized(),(knee-thigh.origin).normalized())
	var thigh_basis := (Basis(upper_rotation)*thigh.basis).orthonormalized()
	var lower_rotation := Quaternion((upper_rotation*(foot.origin-shin.origin)).normalized(),(ankle-knee).normalized())
	var shin_basis := (Basis(lower_rotation)*Basis(upper_rotation)*shin.basis).orthonormalized()
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(leg[0])).basis.orthonormalized()
	rig.set_bone_pose_rotation(leg[0],(parent.inverse()*thigh_basis).get_rotation_quaternion())
	rig.set_bone_pose_rotation(leg[1],(thigh_basis.inverse()*shin_basis).get_rotation_quaternion())
	rig.set_bone_pose_rotation(leg[2],(shin_basis.inverse()*foot.basis.orthonormalized()).get_rotation_quaternion())
