extends RefCounted
## Original, nonviolent character-animation studies for narrative, exploration,
## social interaction and astral ambience. No root travel, gameplay effects or
## copies of third-party choreography. The source Idle defines the rig's rest
## pose, not the motion: all expressive pose keys below are authored here.

const STYLE = preload("res://mobility_style.gd")
const LIBRARY := "narrative"
const LABELS := {
	"greeting": "Saludo de bienvenida",
	"farewell": "Despedida cordial",
	"formal_bow": "Reverencia ceremonial",
	"inspect_relic": "Examinar una reliquia imaginaria",
	"listen": "Escuchar con atención",
	"celebrate": "Celebración jubilosa",
	"nod": "Asentimiento",
	"shake_head": "Negación tranquila",
	"collect_relic": "Recoger una reliquia imaginaria",
	"show_route": "Indicar un camino",
	"wonder": "Asombro tranquilo",
	"show_relic": "Ofrecer un objeto imaginario",
	"read_map": "Consultar un mapa imaginario",
	"contemplate": "Contemplación",
	"meditation": "Meditación tranquila",
	"astral_glow": "Apertura de luz astral",
	"tired": "Cansancio expresivo",
	"gratitude": "Gratitud ceremonial"
}

static func install(anim: AnimationPlayer) -> void:
	if anim == null or anim.has_animation_library(LIBRARY):
		return
	assert(anim.has_animation("Idle"), "Narrative movement requires the retained Idle rig")
	var skeletons := anim.get_parent().find_children("*", "Skeleton3D", true, false)
	assert(not skeletons.is_empty(), "Narrative movement requires Skeleton3D")
	var skeleton := skeletons[0] as Skeleton3D
	var idle := anim.get_animation("Idle")
	var tracks := STYLE._collect_tracks([idle], skeleton)
	var indices: Dictionary = {}
	for i in range(tracks.size()):
		if tracks[i].type == Animation.TYPE_ROTATION_3D:
			indices[tracks[i].bone] = i
	var neutral := STYLE._sample_pose(idle, 0.0, tracks)
	var poses: Dictionary = {"neutral": neutral}
	# Each vector is a joint direction in the existing model's skeleton space
	# (+Y up, +Z forward). The actual rig determines local rotations and limb length.
	# Gestures remain relaxed, expressive and non-offensive.
	var authored := _pose_descriptions()
	for name in authored:
		poses[name] = _pose(neutral, skeleton, indices, authored[name])
	var lib := AnimationLibrary.new()
	_add(lib, "greeting", 1.85, false, poses, ["neutral","wave_lift","wave_out","wave_in","wave_out","wave_release","neutral"], [0.0,0.22,0.34,0.46,0.59,0.76,1.0], tracks)
	_add(lib, "farewell", 1.65, false, poses, ["neutral","farewell_open","farewell_tilt","farewell_open","neutral"], [0.0,0.27,0.47,0.68,1.0], tracks)
	_add(lib, "formal_bow", 2.15, false, poses, ["neutral","courtesy","bow_low","bow_hold","courtesy","neutral"], [0.0,0.17,0.42,0.62,0.84,1.0], tracks)
	_add(lib, "inspect_relic", 3.10, false, poses, ["neutral","relic_approach","relic_check","relic_turn","relic_check","relic_approach","neutral"], [0.0,0.17,0.34,0.55,0.72,0.85,1.0], tracks)
	# Quiet attention: inhale, listen, acknowledge and exhale without moving feet.
	# The longer relaxed breath and clear nod remain readable on armored avatars.
	_add(lib, "listen", 3.20, true, poses, ["listen_low","listen_inhale","listen_lean","listen_nod","listen_recover","listen_exhale","listen_low"], [0.0,0.24,0.40,0.52,0.64,0.84,1.0], tracks)
	_add(lib, "celebrate", 2.25, false, poses, ["neutral","joy_start","joy_open","joy_high","joy_open","joy_start","neutral"], [0.0,0.14,0.30,0.46,0.64,0.79,1.0], tracks)
	_add(lib, "nod", 1.05, false, poses, ["neutral","nod_up","nod_down","neutral","nod_down","neutral"], [0.0,0.13,0.32,0.51,0.73,1.0], tracks)
	_add(lib, "shake_head", 1.45, false, poses, ["neutral","no_left","no_right","no_left","neutral"], [0.0,0.22,0.45,0.67,1.0], tracks)
	_add(lib, "collect_relic", 2.70, false, poses, ["neutral","collect_look","collect_reach","collect_carry","relic_approach","neutral"], [0.0,0.18,0.44,0.59,0.79,1.0], tracks)
	_add(lib, "show_route", 2.55, false, poses, ["neutral","route_start","route_open","route_hold","route_start","neutral"], [0.0,0.20,0.38,0.66,0.84,1.0], tracks)
	_add(lib, "wonder", 2.35, false, poses, ["neutral","wonder_start","wonder_open","wonder_hold","wonder_start","neutral"], [0.0,0.16,0.36,0.65,0.81,1.0], tracks)
	_add(lib, "show_relic", 2.65, false, poses, ["neutral","relic_approach","offer_low","offer_high","offer_low","relic_approach","neutral"], [0.0,0.18,0.32,0.52,0.69,0.83,1.0], tracks)
	_add(lib, "read_map", 3.55, false, poses, ["neutral","map_open","map_down","map_left","map_right","map_down","neutral"], [0.0,0.19,0.34,0.47,0.64,0.78,1.0], tracks)
	_add(lib, "contemplate", 3.60, true, poses, ["thought_low","thought_up","thought_side","thought_up","thought_low"], [0.0,0.25,0.50,0.74,1.0], tracks)
	_add(lib, "meditation", 4.20, true, poses, ["meditate_low","meditate_middle","meditate_high","meditate_middle","meditate_low"], [0.0,0.25,0.50,0.75,1.0], tracks)
	_add(lib, "astral_glow", 3.80, false, poses, ["neutral","astral_begin","astral_open","astral_bright","astral_open","astral_begin","neutral"], [0.0,0.17,0.33,0.57,0.73,0.88,1.0], tracks)
	_add(lib, "tired", 3.05, false, poses, ["neutral","tired_start","tired_low","tired_hold","recover","neutral"], [0.0,0.16,0.39,0.61,0.83,1.0], tracks)
	_add(lib, "gratitude", 2.50, false, poses, ["neutral","thanks_open","thanks_heart","thanks_bow","thanks_heart","neutral"], [0.0,0.16,0.34,0.59,0.77,1.0], tracks)
	assert(lib.get_animation_list().size() == LABELS.size())
	anim.add_animation_library(LIBRARY, lib)

static func _add(lib: AnimationLibrary, id: String, duration: float, looped: bool, poses: Dictionary, pose_ids: Array, times: Array, tracks: Array[Dictionary]) -> void:
	var keys: Array = []
	for pose_id in pose_ids:
		keys.append(poses[pose_id])
	var clip := STYLE._keyed_transition(duration, keys, times, tracks)
	if looped:
		clip.loop_mode = Animation.LOOP_LINEAR
	clip.resource_name = id
	var result := lib.add_animation(id, clip)
	assert(result == OK)

static func _pose_descriptions() -> Dictionary:
	# Body angles are intentionally small; faces do not hinge in extreme angles.
	# Arm, forearm and hand direction hints shape readable silhouettes; unlisted
	# joints stay at the Idle pose, in particular hips, legs and foot contact.
	return {
		"wave_lift": {"spine":Vector3(-1,5,-2),"neck":Vector3(-3,-5,2),"RightArm":Vector3(-0.75,-0.65,0.10),"RightForeArm":Vector3(-0.18,0.83,0.35),"RightHand":Vector3(-0.07,0.92,0.16)},
		"wave_out": {"spine":Vector3(-1,6,-2),"neck":Vector3(-3,-5,2),"RightArm":Vector3(-0.76,-0.57,0.12),"RightForeArm":Vector3(-0.27,0.91,0.20),"RightHand":Vector3(-0.35,0.91,0.08)},
		"wave_in": {"spine":Vector3(-1,5,-2),"neck":Vector3(-3,-4,1),"RightArm":Vector3(-0.73,-0.60,0.17),"RightForeArm":Vector3(-0.03,0.94,0.24),"RightHand":Vector3(0.25,0.94,0.15)},
		"wave_release": {"spine":Vector3(0,2,-1),"RightArm":Vector3(-0.34,-0.90,0.15),"RightForeArm":Vector3(-0.24,0.02,0.75)},
		"farewell_open": {"spine":Vector3(-2,-4,2),"neck":Vector3(0,5,-2),"LeftArm":Vector3(0.83,-0.53,0.12),"LeftForeArm":Vector3(0.24,0.80,0.40),"LeftHand":Vector3(0.30,0.91,0.20)},
		"farewell_tilt": {"spine":Vector3(-1,-5,2),"neck":Vector3(2,6,-3),"LeftArm":Vector3(0.82,-0.52,0.17),"LeftForeArm":Vector3(0.09,0.92,0.30),"LeftHand":Vector3(-0.23,0.93,0.13)},
		"courtesy": {"spine":Vector3(4,0,0),"neck":Vector3(4,0,0),"LeftArm":Vector3(0.20,-0.95,0.12),"RightArm":Vector3(-0.20,-0.95,0.12)},
		"bow_low": {"spine":Vector3(16,0,0),"spine_lower":Vector3(8,0,0),"neck":Vector3(9,0,0),"LeftArm":Vector3(0.12,-0.98,0.13),"RightArm":Vector3(-0.12,-0.98,0.13)},
		"bow_hold": {"spine":Vector3(14,0,0),"spine_lower":Vector3(8,0,0),"neck":Vector3(9,0,0),"LeftArm":Vector3(0.12,-0.98,0.13),"RightArm":Vector3(-0.12,-0.98,0.13)},
		"relic_approach": {"spine":Vector3(2,1,0),"neck":Vector3(5,-1,0),"LeftArm":Vector3(0.23,-0.92,0.30),"LeftForeArm":Vector3(-0.05,0.08,0.99),"LeftHand":Vector3(-0.05,0.20,0.98)},
		"relic_check": {"spine":Vector3(5,4,0),"neck":Vector3(14,8,-3),"head":Vector3(4,4,0),"LeftArm":Vector3(0.24,-0.89,0.40),"LeftForeArm":Vector3(-0.20,0.52,0.83),"LeftHand":Vector3(-0.12,0.36,0.89)},
		"relic_turn": {"spine":Vector3(4,2,2),"neck":Vector3(13,7,-6),"head":Vector3(3,5,-5),"LeftArm":Vector3(0.26,-0.87,0.41),"LeftForeArm":Vector3(-0.28,0.60,0.75),"LeftHand":Vector3(0.15,0.46,0.84)},
		"listen_low": {"spine_lower":Vector3(0,-1,1),"spine":Vector3(1,-2,0),"neck":Vector3(-2,-8,4),"head":Vector3(-1,2,-2)},
		"listen_inhale": {"spine_lower":Vector3(-2,-2,-1),"spine":Vector3(-4,-3,2),"neck":Vector3(-4,-11,8),"head":Vector3(-1,2,-4),"shoulder_left":Vector3(-2,0,3),"shoulder_right":Vector3(-2,0,-3)},
		"listen_lean": {"spine_lower":Vector3(2,-3,-1),"spine":Vector3(5,-5,2),"neck":Vector3(1,-15,10),"head":Vector3(1,3,0),"shoulder_left":Vector3(1,1,0),"shoulder_right":Vector3(1,-1,0)},
		"listen_nod": {"spine_lower":Vector3(1,-3,-1),"spine":Vector3(4,-5,2),"neck":Vector3(15,-10,4),"head":Vector3(6,1,1)},
		"listen_recover": {"spine_lower":Vector3(-1,-1,0),"spine":Vector3(-2,-3,0),"neck":Vector3(-5,-9,5),"head":Vector3(-3,2,-2)},
		"listen_exhale": {"spine_lower":Vector3(1,-1,1),"spine":Vector3(2,-2,-1),"neck":Vector3(-1,-8,4),"head":Vector3(-1,2,-2),"shoulder_left":Vector3(1,0,-1),"shoulder_right":Vector3(1,0,1)},
		"joy_start": {"spine":Vector3(-2,0,0),"neck":Vector3(-4,0,0),"LeftArm":Vector3(0.48,-0.86,0.12),"RightArm":Vector3(-0.48,-0.86,0.12)},
		"joy_open": {"spine":Vector3(-4,0,0),"neck":Vector3(-8,0,0),"LeftArm":Vector3(0.88,0.42,0.07),"RightArm":Vector3(-0.88,0.42,0.07),"LeftForeArm":Vector3(0.55,0.83,0.12),"RightForeArm":Vector3(-0.55,0.83,0.12)},
		"joy_high": {"spine":Vector3(-5,0,0),"neck":Vector3(-10,0,0),"LeftArm":Vector3(0.80,0.60,0.05),"RightArm":Vector3(-0.80,0.60,0.05),"LeftForeArm":Vector3(0.38,0.92,0.11),"RightForeArm":Vector3(-0.38,0.92,0.11)},
		"nod_up": {"neck":Vector3(-7,0,0),"head":Vector3(-3,0,0)},
		"nod_down": {"neck":Vector3(14,0,0),"head":Vector3(6,0,0)},
		"no_left": {"neck":Vector3(0,18,0),"head":Vector3(0,10,0)},
		"no_right": {"neck":Vector3(0,-18,0),"head":Vector3(0,-10,0)},
		"collect_look": {"spine":Vector3(8,0,0),"neck":Vector3(10,2,0),"head":Vector3(4,0,0)},
		"collect_reach": {"spine":Vector3(21,4,-2),"spine_lower":Vector3(7,2,0),"neck":Vector3(10,2,0),"head":Vector3(6,0,0),"LeftArm":Vector3(0.18,-0.84,0.51),"LeftForeArm":Vector3(-0.04,-0.84,0.52),"LeftHand":Vector3(-0.13,-0.72,0.68)},
		"collect_carry": {"spine":Vector3(12,2,0),"spine_lower":Vector3(4,1,0),"neck":Vector3(9,2,0),"LeftArm":Vector3(0.23,-0.88,0.40),"LeftForeArm":Vector3(-0.12,-0.12,0.98),"LeftHand":Vector3(-0.07,-0.05,0.99)},
		"route_start": {"spine":Vector3(0,6,0),"neck":Vector3(0,10,0),"LeftArm":Vector3(0.50,-0.86,0.12),"LeftForeArm":Vector3(0.60,-0.61,0.51)},
		"route_open": {"spine":Vector3(-1,9,1),"neck":Vector3(-2,24,1),"LeftArm":Vector3(0.87,-0.42,0.25),"LeftForeArm":Vector3(0.93,-0.16,0.33),"LeftHand":Vector3(0.91,-0.09,0.39)},
		"route_hold": {"spine":Vector3(-1,9,1),"neck":Vector3(-2,19,1),"LeftArm":Vector3(0.85,-0.46,0.25),"LeftForeArm":Vector3(0.92,-0.21,0.32),"LeftHand":Vector3(0.90,-0.13,0.41)},
		"wonder_start": {"spine":Vector3(-3,0,0),"neck":Vector3(-6,0,0),"LeftArm":Vector3(0.28,-0.95,0.05),"RightArm":Vector3(-0.28,-0.95,0.05)},
		"wonder_open": {"spine":Vector3(-5,0,0),"neck":Vector3(-9,0,0),"head":Vector3(-7,0,0),"LeftArm":Vector3(0.67,-0.73,0.13),"RightArm":Vector3(-0.67,-0.73,0.13),"LeftForeArm":Vector3(0.57,-0.22,0.79),"RightForeArm":Vector3(-0.57,-0.22,0.79),"LeftHand":Vector3(0.58,-0.12,0.80),"RightHand":Vector3(-0.58,-0.12,0.80)},
		"wonder_hold": {"spine":Vector3(-4,0,0),"neck":Vector3(-8,0,0),"head":Vector3(-5,3,0),"LeftArm":Vector3(0.65,-0.75,0.12),"RightArm":Vector3(-0.65,-0.75,0.12),"LeftForeArm":Vector3(0.52,-0.28,0.79),"RightForeArm":Vector3(-0.52,-0.28,0.79),"LeftHand":Vector3(0.52,-0.24,0.81),"RightHand":Vector3(-0.52,-0.24,0.81)},
		"offer_low": {"spine":Vector3(2,0,0),"neck":Vector3(2,1,1),"LeftArm":Vector3(0.29,-0.89,0.36),"LeftForeArm":Vector3(0.03,0.20,0.97),"LeftHand":Vector3(0.02,0.37,0.93)},
		"offer_high": {"spine":Vector3(0,0,0),"neck":Vector3(-2,1,1),"LeftArm":Vector3(0.29,-0.84,0.43),"LeftForeArm":Vector3(0.01,0.31,0.95),"LeftHand":Vector3(0.02,0.39,0.91)},
		"map_open": {"spine":Vector3(3,0,0),"neck":Vector3(6,0,0),"LeftArm":Vector3(0.35,-0.89,0.28),"RightArm":Vector3(-0.35,-0.89,0.28),"LeftForeArm":Vector3(-0.10,0.13,0.98),"RightForeArm":Vector3(0.10,0.13,0.98),"LeftHand":Vector3(-0.16,0.13,0.98),"RightHand":Vector3(0.16,0.13,0.98)},
		"map_down": {"spine":Vector3(5,0,0),"neck":Vector3(14,0,0),"head":Vector3(4,0,0),"LeftArm":Vector3(0.35,-0.86,0.36),"RightArm":Vector3(-0.35,-0.86,0.36),"LeftForeArm":Vector3(-0.15,0.18,0.97),"RightForeArm":Vector3(0.15,0.18,0.97),"LeftHand":Vector3(-0.18,0.13,0.98),"RightHand":Vector3(0.18,0.13,0.98)},
		"map_left": {"spine":Vector3(5,2,0),"neck":Vector3(14,14,2),"head":Vector3(3,4,1),"LeftArm":Vector3(0.35,-0.86,0.36),"RightArm":Vector3(-0.35,-0.86,0.36),"LeftForeArm":Vector3(-0.15,0.18,0.97),"RightForeArm":Vector3(0.15,0.18,0.97),"LeftHand":Vector3(-0.18,0.13,0.98),"RightHand":Vector3(0.18,0.13,0.98)},
		"map_right": {"spine":Vector3(5,-2,0),"neck":Vector3(14,-14,-2),"head":Vector3(3,-4,-1),"LeftArm":Vector3(0.35,-0.86,0.36),"RightArm":Vector3(-0.35,-0.86,0.36),"LeftForeArm":Vector3(-0.15,0.18,0.97),"RightForeArm":Vector3(0.15,0.18,0.97),"LeftHand":Vector3(-0.18,0.13,0.98),"RightHand":Vector3(0.18,0.13,0.98)},
		"thought_low": {"spine":Vector3(2,1,1),"neck":Vector3(4,7,-6),"head":Vector3(0,3,-2)},
		"thought_up": {"spine":Vector3(0,1,0),"neck":Vector3(-5,7,-4),"head":Vector3(-4,3,-2)},
		"thought_side": {"spine":Vector3(1,-1,0),"neck":Vector3(-3,-4,3),"head":Vector3(-2,-7,2)},
		"meditate_low": {"spine":Vector3(1,0,0),"neck":Vector3(5,0,0),"head":Vector3(3,0,0),"LeftArm":Vector3(0.32,-0.94,0.12),"RightArm":Vector3(-0.32,-0.94,0.12),"LeftForeArm":Vector3(0.35,-0.93,0.08),"RightForeArm":Vector3(-0.35,-0.93,0.08)},
		"meditate_middle": {"spine":Vector3(0,0,0),"neck":Vector3(4,0,0),"head":Vector3(3,0,0),"LeftArm":Vector3(0.33,-0.93,0.12),"RightArm":Vector3(-0.33,-0.93,0.12),"LeftForeArm":Vector3(0.36,-0.92,0.08),"RightForeArm":Vector3(-0.36,-0.92,0.08)},
		"meditate_high": {"spine":Vector3(-2,0,0),"neck":Vector3(3,0,0),"head":Vector3(3,0,0),"LeftArm":Vector3(0.35,-0.93,0.13),"RightArm":Vector3(-0.35,-0.93,0.13),"LeftForeArm":Vector3(0.38,-0.91,0.09),"RightForeArm":Vector3(-0.38,-0.91,0.09)},
		"astral_begin": {"spine":Vector3(-1,0,0),"neck":Vector3(-2,0,0),"LeftArm":Vector3(0.42,-0.90,0.08),"RightArm":Vector3(-0.42,-0.90,0.08),"LeftForeArm":Vector3(0.54,-0.83,0.13),"RightForeArm":Vector3(-0.54,-0.83,0.13)},
		"astral_open": {"spine":Vector3(-3,0,0),"neck":Vector3(-5,0,0),"head":Vector3(-4,0,0),"LeftArm":Vector3(0.78,-0.62,0.10),"RightArm":Vector3(-0.78,-0.62,0.10),"LeftForeArm":Vector3(0.87,-0.32,0.36),"RightForeArm":Vector3(-0.87,-0.32,0.36),"LeftHand":Vector3(0.84,-0.16,0.52),"RightHand":Vector3(-0.84,-0.16,0.52)},
		"astral_bright": {"spine":Vector3(-5,0,0),"neck":Vector3(-8,0,0),"head":Vector3(-5,0,0),"LeftArm":Vector3(0.85,-0.51,0.13),"RightArm":Vector3(-0.85,-0.51,0.13),"LeftForeArm":Vector3(0.82,-0.16,0.55),"RightForeArm":Vector3(-0.82,-0.16,0.55),"LeftHand":Vector3(0.72,0.14,0.68),"RightHand":Vector3(-0.72,0.14,0.68)},
		"tired_start": {"spine":Vector3(5,0,-1),"spine_lower":Vector3(2,0,0),"neck":Vector3(5,0,1)},
		"tired_low": {"spine":Vector3(10,0,-2),"spine_lower":Vector3(4,0,0),"neck":Vector3(13,0,1),"head":Vector3(4,0,0),"LeftArm":Vector3(0.16,-0.99,0.06),"RightArm":Vector3(-0.16,-0.99,0.06)},
		"tired_hold": {"spine":Vector3(9,0,-2),"spine_lower":Vector3(4,0,0),"neck":Vector3(12,0,1),"head":Vector3(4,0,0),"LeftArm":Vector3(0.15,-0.99,0.06),"RightArm":Vector3(-0.15,-0.99,0.06)},
		"recover": {"spine":Vector3(-2,0,0),"neck":Vector3(-4,0,0),"head":Vector3(-1,0,0)},
		"thanks_open": {"spine":Vector3(1,0,0),"neck":Vector3(1,0,0),"RightArm":Vector3(-0.27,-0.91,0.29),"RightForeArm":Vector3(0.25,0.35,0.90)},
		"thanks_heart": {"spine":Vector3(3,2,0),"neck":Vector3(3,-2,0),"RightArm":Vector3(-0.10,-0.90,0.42),"RightForeArm":Vector3(0.54,0.81,-0.23),"RightHand":Vector3(0.77,0.60,-0.22)},
		"thanks_bow": {"spine":Vector3(7,2,0),"spine_lower":Vector3(3,0,0),"neck":Vector3(6,-2,0),"RightArm":Vector3(-0.10,-0.90,0.42),"RightForeArm":Vector3(0.54,0.81,-0.23),"RightHand":Vector3(0.77,0.60,-0.22)}
	}

static func _axis_angles(angles: Vector3) -> Quaternion:
	return (Quaternion(Vector3.UP, deg_to_rad(angles.y)) * Quaternion(Vector3.FORWARD, deg_to_rad(-angles.z)) * Quaternion(Vector3.RIGHT, deg_to_rad(angles.x))).normalized()

static func _pose(neutral: Array, skeleton: Skeleton3D, indices: Dictionary, description: Dictionary) -> Array:
	var values := neutral.duplicate()
	var world_rotations: Array[Quaternion] = []
	for i in range(skeleton.get_bone_count()):
		var bone := skeleton.get_bone_name(i)
		var index: int = indices.get(bone, -1)
		var rest := skeleton.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
		var local: Quaternion = values[index] if index >= 0 else rest
		var parent_id := skeleton.get_bone_parent(i)
		var parent_rotation := world_rotations[parent_id] if parent_id >= 0 else Quaternion.IDENTITY
		var world_rotation := (parent_rotation * local).normalized()
		var key := ""
		match bone:
			"Spine01": key = "spine_lower"
			"Spine02": key = "spine"
			"neck": key = "neck"
			"Head": key = "head"
			"LeftShoulder": key = "shoulder_left"
			"RightShoulder": key = "shoulder_right"
		if not key.is_empty() and description.has(key):
			world_rotation = (_axis_angles(description[key]) * world_rotation).normalized()
		# Align the arm's rest longitudinal axis with a world-space direction while
		# preserving roll from the neutral pose. Hands never form a strike pose.
		# `neck` is also a bone name; its description is angular, never a vector.
		var is_arm := (bone.begins_with("Left") or bone.begins_with("Right")) and (bone.ends_with("Arm") or bone.ends_with("Hand"))
		if is_arm and description.has(bone):
			var direction: Vector3 = description[bone]
			if direction.length_squared() > 0.0001:
				var correction := Quaternion((world_rotation * Vector3.UP).normalized(), direction.normalized())
				world_rotation = (correction * world_rotation).normalized()
		local = (parent_rotation.inverse() * world_rotation).normalized()
		if index >= 0:
			values[index] = local
		world_rotations.append(world_rotation)
	return values
