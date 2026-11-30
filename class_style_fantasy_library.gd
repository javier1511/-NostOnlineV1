extends RefCounted
## Original, assignable class-style gestures for the fantasy game. These
## describe light, ritual and imaginary magical shapes, never a physical
## fighting motion. Assigning a source in the game changes presentation only.
const STYLE = preload("res://mobility_style.gd")
const NARRATIVE = preload("res://narrative_movement_library.gd")
const FANTASY = preload("res://fantasy_combat_state_library.gd")
const LIBRARY := "class_style_fantasy"
const LABELS := {
	"class_style_fantasy/pulse_orbit": "Órbita luminosa",
	"class_style_fantasy/seal_radiance": "Radiancia del sello",
	"class_style_fantasy/guard_constellation": "Constelación protectora",
	"class_style_fantasy/time_veil": "Velo del tiempo",
	"class_style_fantasy/soul_bloom": "Floración del alma"
}

const STATES := {
	"pulse_orbit": {"duration": 1.32, "loop": false, "poses": ["neutral", "gather_low", "orbit_rise", "orbit_open", "orbit_settle", "neutral"], "times": [0.0, 0.21, 0.40, 0.59, 0.81, 1.0]},
	"seal_radiance": {"duration": 1.80, "loop": false, "poses": ["neutral", "gather_low", "radiance_up", "radiance_crown", "radiance_down", "neutral"], "times": [0.0, 0.20, 0.43, 0.59, 0.82, 1.0]},
	"guard_constellation": {"duration": 2.60, "loop": true, "poses": ["constellation_open", "constellation_breathe", "constellation_turn", "constellation_open"], "times": [0.0, 0.36, 0.70, 1.0]},
	"time_veil": {"duration": 1.62, "loop": false, "poses": ["neutral", "time_look", "veil_lift", "veil_hover", "veil_settle", "neutral"], "times": [0.0, 0.23, 0.43, 0.66, 0.83, 1.0]},
	"soul_bloom": {"duration": 1.44, "loop": false, "poses": ["neutral", "gather_low", "bloom_cup", "bloom_open", "bloom_fade", "neutral"], "times": [0.0, 0.19, 0.39, 0.59, 0.82, 1.0]}
}

static func install(player: AnimationPlayer) -> void:
	if player == null or player.has_animation_library(LIBRARY):
		return
	assert(player.has_animation("Idle"))
	var skeletons := player.get_parent().find_children("*", "Skeleton3D", true, false)
	assert(not skeletons.is_empty())
	var skeleton := skeletons[0] as Skeleton3D
	var idle := player.get_animation("Idle")
	var tracks := STYLE._collect_tracks([idle], skeleton)
	var indices: Dictionary = {}
	for i in range(tracks.size()):
		if tracks[i].type == Animation.TYPE_ROTATION_3D:
			indices[tracks[i].bone] = i
	var neutral := STYLE._sample_pose(idle, 0.0, tracks)
	var poses: Dictionary = {"neutral": neutral}
	var descriptions := _descriptions()
	for key in descriptions:
		poses[key] = NARRATIVE._pose(neutral, skeleton, indices, descriptions[key])
	var library := AnimationLibrary.new()
	for id in STATES:
		var spec: Dictionary = STATES[id]
		var sequence: Array = []
		for key in spec.poses:
			sequence.append(poses[key])
		var clip := STYLE._keyed_transition(float(spec.duration), sequence, spec.times, tracks)
		clip.loop_mode = Animation.LOOP_LINEAR if spec.loop else Animation.LOOP_NONE
		clip.resource_name = id
		clip.set_meta("origin", "NostOnline · gesto ritual original")
		clip.set_meta("presentation_only", true)
		var registered := library.add_animation(id, clip)
		assert(registered == OK)
		if registered != OK:
			push_error("No se pudo registrar el estilo de clase: " + String(id))
	var result := player.add_animation_library(LIBRARY, library)
	assert(result == OK)
	if result != OK:
		push_error("No se pudo instalar el banco de estilos de clase")

static func _descriptions() -> Dictionary:
	# Reuse a neutral gathering posture from the project's own bank. Every
	# new key below is authored as an ornamental, non-directed magical tableau.
	var d := FANTASY._descriptions()
	# Orbit: follow a floating imagined lantern beside the figure, asymmetrical.
	d.orbit_rise = {"spine":Vector3(-3,2,-3), "neck":Vector3(-7,7,-4), "head":Vector3(-3,6,-3), "LeftArm":Vector3(.53,-.82,.21), "LeftForeArm":Vector3(.16,.64,.75), "LeftHand":Vector3(.14,.74,.64), "RightArm":Vector3(-.36,-.92,.11), "RightForeArm":Vector3(-.33,-.66,.68), "RightHand":Vector3(-.28,-.50,.82)}
	d.orbit_open = {"spine":Vector3(-3,3,-2), "neck":Vector3(-8,12,-4), "head":Vector3(-3,6,-2), "LeftArm":Vector3(.85,-.49,.12), "LeftForeArm":Vector3(.69,.58,.38), "LeftHand":Vector3(.45,.83,.30), "RightArm":Vector3(-.45,-.88,.10), "RightForeArm":Vector3(-.30,-.40,.86), "RightHand":Vector3(-.20,-.12,.93)}
	d.orbit_settle = FANTASY._aura(Vector3(.31,-.94,.10),Vector3(.21,-.63,.74),Vector3(.18,-.44,.87),Vector3(-1,0,0),Vector3(-2,3,0))
	# Radiance: tall symmetrical crown, open hands supporting imagined stars.
	d.radiance_up = FANTASY._aura(Vector3(.64,-.46,.46),Vector3(-.08,.89,.43),Vector3(.02,.91,.42),Vector3(-5,0,0),Vector3(-9,0,0))
	d.radiance_crown = FANTASY._aura(Vector3(.65,.70,.20),Vector3(.37,.91,.14),Vector3(.10,.98,.14),Vector3(-8,0,0),Vector3(-12,0,0),Vector3(-4,0,0))
	d.radiance_down = FANTASY._aura(Vector3(.65,-.72,.10),Vector3(.65,-.10,.74),Vector3(.53,.20,.82),Vector3(-3,0,0),Vector3(-5,0,0))
	# Constellation: grounded, broad open celestial frame. A quiet breathing
	# loop is the only repeating candidate and closes at an exact authored key.
	d.constellation_open = FANTASY._aura(Vector3(.76,-.61,.08),Vector3(.81,-.35,.46),Vector3(.49,.12,.86),Vector3(-2,0,0),Vector3(-1,0,0))
	d.constellation_breathe = FANTASY._aura(Vector3(.78,-.58,.08),Vector3(.79,-.28,.53),Vector3(.48,.20,.86),Vector3(-5,0,0),Vector3(-4,0,0))
	d.constellation_turn = FANTASY._aura(Vector3(.73,-.65,.10),Vector3(.78,-.40,.46),Vector3(.49,.06,.87),Vector3(-1,1,0),Vector3(-2,-4,2))
	# The veil frames a small imagined clock high on the opposite side from
	# Orbit, while the other arm remains relaxed. No motion is directed at a target.
	d.veil_lift = {"spine":Vector3(-4,-2,3), "neck":Vector3(-9,-7,4), "head":Vector3(-5,-4,1), "LeftArm":Vector3(.43,-.89,.14), "LeftForeArm":Vector3(.43,-.53,.71), "LeftHand":Vector3(.33,-.34,.88), "RightArm":Vector3(-.66,-.60,.40), "RightForeArm":Vector3(.04,.90,.44), "RightHand":Vector3(-.06,.95,.30)}
	d.veil_hover = {"spine":Vector3(-6,-3,4), "neck":Vector3(-11,-8,4), "head":Vector3(-5,-3,3), "LeftArm":Vector3(.50,-.85,.12), "LeftForeArm":Vector3(.52,-.44,.73), "LeftHand":Vector3(.44,-.10,.89), "RightArm":Vector3(-.65,.16,.43), "RightForeArm":Vector3(.03,.95,.30), "RightHand":Vector3(.03,.96,.27)}
	d.veil_settle = FANTASY._aura(Vector3(.34,-.93,.14),Vector3(.21,-.68,.70),Vector3(.19,-.53,.83),Vector3(0,0,0),Vector3(-3,-2,0))
	# Bloom: a low cupped floral shape opens horizontally around the avatar's
	# own source of light, distinct from the high star crown.
	d.bloom_cup = FANTASY._aura(Vector3(.27,-.89,.36),Vector3(-.23,.18,.95),Vector3(-.15,.26,.95),Vector3(3,0,0),Vector3(7,0,0),Vector3(3,0,0))
	d.bloom_open = FANTASY._aura(Vector3(.82,-.45,.15),Vector3(.84,-.07,.54),Vector3(.65,.34,.67),Vector3(-6,0,0),Vector3(-7,0,0),Vector3(-3,0,0))
	d.bloom_fade = FANTASY._aura(Vector3(.41,-.90,.11),Vector3(.47,-.58,.66),Vector3(.35,-.36,.86),Vector3(-1,0,0),Vector3(-2,0,0))
	return d
