extends RefCounted
## Independent cosmetic articulation of the avatar's ten digit chains.
## No gameplay state, collision or action changes. Add local deltas to the
## GLTF rest quaternion; NEVER layer them over the baked CombatClosed shape.

const DIGITS := ["Index", "Middle", "Ring", "Pinky", "Thumb"]
const MODE_NEUTRAL := &"neutral"
const MODE_RELAXED := &"relaxed"
const MODE_GLIDE := &"glide"
const MODE_ASTRAL := &"astral"

var _skeleton: Skeleton3D
var _records: Array[Dictionary] = []
var _angles := Vector3.ZERO
var bound_count: int = 0
var enabled := false

func bind(skeleton: Skeleton3D) -> bool:
	reset_neutral()
	_records.clear()
	_skeleton = skeleton
	bound_count = 0
	enabled = false
	if not is_instance_valid(skeleton):
		return false
	for side in ["LeftHand", "RightHand"]:
		var direction: float = -1.0 if side == "LeftHand" else 1.0
		for digit in DIGITS:
			var factor := 0.42 if digit == "Thumb" else (1.10 if digit == "Pinky" else 1.0)
			for segment in range(1, 4):
				var name: String = side + digit + "%02d" % segment
				var index := skeleton.find_bone(name)
				if index < 0:
					_records.clear()
					return false
				var rest := skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
				_records.append({"index":index, "rest":rest, "segment":segment - 1, "factor":factor * direction})
	bound_count = _records.size()
	enabled = bound_count == 30
	reset_neutral()
	return enabled

func _mode_angles(mode: StringName) -> Vector3:
	match mode:
		MODE_RELAXED:
			return Vector3(10.0, 15.0, 10.0)
		MODE_GLIDE:
			return Vector3(3.0, 7.0, 5.0)
		MODE_ASTRAL:
			return Vector3(10.0, 16.0, 11.0)
		_:
			return Vector3.ZERO

func advance(delta: float, mode: StringName, morph_weight: float, force_neutral: bool = false) -> void:
	if not enabled or not is_instance_valid(_skeleton):
		return
	# Any visible shape-blend or upcoming shape-driven pose must clear the
	# cosmetic deltas immediately, rather than blend two deformations.
	if force_neutral or morph_weight > 0.0:
		reset_neutral()
		return
	var target := _mode_angles(mode)
	var fraction := 1.0 - exp(-10.0 * maxf(0.0, delta))
	_angles = _angles.lerp(target, fraction)
	if _angles.distance_squared_to(target) < 0.00001:
		_angles = target
	_apply()

func reset_neutral() -> void:
	_angles = Vector3.ZERO
	if not is_instance_valid(_skeleton):
		return
	for record in _records:
		var rest: Quaternion = record.rest
		_skeleton.set_bone_pose_rotation(int(record.index), rest)

func _apply() -> void:
	for record in _records:
		var rest: Quaternion = record.rest
		var segment: int = record.segment
		var angle: float = deg_to_rad(_angles[segment] * float(record.factor))
		var local_delta := Quaternion(Vector3(0.0, 0.0, 1.0), angle)
		_skeleton.set_bone_pose_rotation(int(record.index), (rest * local_delta).normalized())

func current_angles() -> Vector3:
	return _angles
