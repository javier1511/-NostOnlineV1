extends RefCounted
## Original energy tableaux for the assignable arcade presentation slots.
## The imagined light stays around the performer, never aimed at an actor.
## These authored sources do not specify gameplay motion, timing or damage.
const STYLE = preload("res://mobility_style.gd")
const NARRATIVE = preload("res://narrative_movement_library.gd")
const FANTASY = preload("res://fantasy_combat_state_library.gd")
const LIBRARY := "class_impact"

const LABELS := {
	"class_impact/lumen_spark": "Chispa de lucero",
	"class_impact/prism_ripple": "Onda prismática",
	"class_impact/moon_shards": "Destello lunar",
	"class_impact/eclipse_flower": "Flor del eclipse",
	"class_impact/aurora_pillars": "Pilares de aurora",
	"class_impact/gravity_chime": "Campanas de gravedad",
	"class_impact/nebula_wreath": "Corona de nebulosa",
	"class_impact/celestial_gate": "Portal celeste"
}

const STATES := {
	"lumen_spark": {"duration":0.84,"loop":false,"slot":"light","accent":0.27,"poses":["neutral","spark_wake","spark_star","spark_star","spark_dim","neutral"],"times":[0.0,0.12,0.27,0.36,0.62,1.0]},
	"prism_ripple": {"duration":0.96,"loop":false,"slot":"light","accent":0.48,"poses":["neutral","prism_blue","prism_violet","prism_echo","neutral"],"times":[0.0,0.20,0.48,0.74,1.0]},
	"moon_shards": {"duration":1.08,"loop":false,"slot":"light","accent":0.43,"poses":["neutral","moon_bowl","moon_crescent","moon_crescent","moon_glimmer","neutral"],"times":[0.0,0.16,0.34,0.48,0.72,1.0]},
	"eclipse_flower": {"duration":1.24,"loop":false,"slot":"heavy","accent":0.41,"poses":["neutral","flower_seed","flower_petals","flower_petals","flower_dusk","neutral"],"times":[0.0,0.19,0.36,0.51,0.76,1.0]},
	"aurora_pillars": {"duration":1.50,"loop":false,"slot":"heavy","accent":0.49,"poses":["neutral","aurora_wick","aurora_rise","aurora_pillars","aurora_pillars","aurora_veil","neutral"],"times":[0.0,0.14,0.30,0.46,0.60,0.80,1.0]},
	"gravity_chime": {"duration":1.40,"loop":false,"slot":"heavy","accent":0.49,"poses":["neutral","chime_wait","chime_float","chime_resonate","chime_resonate","chime_rest","neutral"],"times":[0.0,0.24,0.36,0.49,0.64,0.83,1.0]},
	"nebula_wreath": {"duration":1.72,"loop":false,"slot":"finisher","accent":0.46,"poses":["neutral","wreath_wake","wreath_arc","wreath_crown","wreath_crown","wreath_stars","wreath_glow","neutral"],"times":[0.0,0.12,0.28,0.43,0.58,0.72,0.86,1.0]},
	"celestial_gate": {"duration":1.84,"loop":false,"slot":"finisher","accent":0.51,"poses":["neutral","gate_ember","gate_diagonal","gate_open","gate_open","gate_other","gate_dusk","neutral"],"times":[0.0,0.14,0.30,0.46,0.60,0.74,0.86,1.0]}
}

static func install(player: AnimationPlayer) -> void:
	if player == null or player.has_animation_library(LIBRARY):
		return
	assert(player.has_animation("Idle"))
	var skeletons := player.get_parent().find_children("*", "Skeleton3D", true, false)
	assert(not skeletons.is_empty())
	var skeleton := skeletons[0] as Skeleton3D
	var idle := player.get_animation("Idle")
	var tracks := STYLE._collect_tracks([idle],skeleton)
	var indices: Dictionary = {}
	for i in range(tracks.size()):
		if tracks[i].type == Animation.TYPE_ROTATION_3D:
			indices[tracks[i].bone] = i
	# Center the skeleton on its canonical rest origin. No lower-body or
	# positional channel is authored by this library.
	var neutral := STYLE._sample_pose(idle,0.0,tracks)
	var poses: Dictionary = {"neutral":neutral}
	var descriptions := _descriptions()
	for key in descriptions:
		poses[key] = NARRATIVE._pose(neutral,skeleton,indices,descriptions[key])
	var library := AnimationLibrary.new()
	for id in STATES:
		var state: Dictionary = STATES[id]
		var sequence: Array = []
		for pose_id in state.poses:
			sequence.append(poses[pose_id])
		var clip := STYLE._keyed_transition(float(state.duration),sequence,state.times,tracks)
		clip.loop_mode = Animation.LOOP_NONE
		clip.resource_name = id
		clip.set_meta("origin","NostOnline · energía astral original")
		clip.set_meta("presentation_only",true)
		clip.set_meta("motion_assignment_slot",state.slot)
		clip.set_meta("visual_accent_phase",state.accent)
		var registered := library.add_animation(id,clip)
		assert(registered==OK)
		if registered!=OK:
			push_error("No se pudo registrar el gesto de energía: "+String(id))
	var result := player.add_animation_library(LIBRARY,library)
	assert(result==OK)
	if result!=OK:
		push_error("No se pudo instalar el banco de energía astral")

static func _shape(left: Array, right: Array, torso: Vector3, neck: Vector3, head:=Vector3.ZERO) -> Dictionary:
	return {"spine":torso,"neck":neck,"head":head,"LeftArm":left[0],"LeftForeArm":left[1],"LeftHand":left[2],"RightArm":right[0],"RightForeArm":right[1],"RightHand":right[2]}

static func _descriptions() -> Dictionary:
	var d: Dictionary = {}
	# Chispa: a tiny imaginary floating star on one side of the face.
	var quiet_r := [Vector3(-.22,-.97,.06),Vector3(-.18,-.90,.35),Vector3(-.14,-.75,.60)]
	d.spark_wake = _shape([Vector3(.39,-.89,.21),Vector3(.16,.20,.94),Vector3(.09,.61,.78)],quiet_r,Vector3(-1,2,-1),Vector3(-2,7,-3))
	d.spark_star = _shape([Vector3(.68,-.63,.18),Vector3(.02,.96,.27),Vector3(.38,.91,.10)],quiet_r,Vector3(-3,1,-3),Vector3(-8,12,-4),Vector3(-2,6,-2))
	d.spark_dim = _shape([Vector3(.33,-.93,.10),Vector3(.29,-.61,.73),Vector3(.25,-.18,.95)],quiet_r,Vector3(0,1,-1),Vector3(-1,3,-2))

	# Prisma: two hovering colored light panes at different heights, with a
	# flowing exchange of their silhouettes, like an aurora changing color.
	d.prism_blue = _shape([Vector3(.22,-.95,.20),Vector3(-.19,.30,.93),Vector3(-.11,.65,.75)],[Vector3(-.64,-.48,.38),Vector3(-.36,.86,.29),Vector3(-.41,.85,.25)],Vector3(-3,-4,2),Vector3(-5,-8,3))
	d.prism_violet = _shape([Vector3(.59,-.35,.25),Vector3(.50,.78,.35),Vector3(.58,.78,.14)],[Vector3(-.43,-.87,.12),Vector3(-.25,-.54,.81),Vector3(-.30,-.43,.85)],Vector3(-3,4,-3),Vector3(-5,9,-3))
	d.prism_echo = _shape([Vector3(.36,-.93,.13),Vector3(.26,-.52,.81),Vector3(.22,-.15,.94)],[Vector3(-.37,-.91,.14),Vector3(-.31,-.46,.82),Vector3(-.29,-.10,.95)],Vector3(0,1,0),Vector3(0,2,1))

	# Luna: a compact crescent below the ribs. Both hands remain gentle and
	# symmetric, making this low shape distinct from the two asymmetric lights.
	d.moon_bowl = FANTASY._aura(Vector3(.33,-.92,.16),Vector3(-.25,-.12,.95),Vector3(-.27,.39,.88),Vector3(4,0,0),Vector3(7,0,0),Vector3(3,0,0))
	d.moon_crescent = FANTASY._aura(Vector3(.59,-.80,.03),Vector3(.59,-.36,.70),Vector3(.15,.68,.72),Vector3(2,0,0),Vector3(3,0,0))
	d.moon_glimmer = FANTASY._aura(Vector3(.43,-.90,.08),Vector3(.39,-.70,.58),Vector3(.30,-.50,.80),Vector3(0,0,0),Vector3(1,0,0))

	# Flor: a large petal canopy with outward, raised hands and a gentle dusk.
	d.flower_seed = FANTASY._aura(Vector3(.39,-.82,.38),Vector3(-.12,.76,.63),Vector3(-.08,.88,.43),Vector3(-3,0,0),Vector3(-4,0,0))
	d.flower_petals = FANTASY._aura(Vector3(.91,.28,.10),Vector3(.78,.60,.17),Vector3(.68,.72,.10),Vector3(-10,0,0),Vector3(-13,0,0),Vector3(-4,0,0))
	d.flower_dusk = FANTASY._aura(Vector3(.74,-.66,.11),Vector3(.66,-.24,.70),Vector3(.45,.29,.83),Vector3(-3,0,0),Vector3(-4,0,0))

	# Aurora: tall, separated upright light columns, an extended tableau with
	# an upward gaze and two sequentially illuminated forms.
	d.aurora_wick = FANTASY._aura(Vector3(.45,-.84,.27),Vector3(.31,.39,.83),Vector3(.31,.77,.55),Vector3(-2,0,0),Vector3(-4,0,0))
	d.aurora_rise = _shape([Vector3(.58,.55,.27),Vector3(.12,.98,.12),Vector3(.16,.98,.09)],[Vector3(-.55,-.61,.41),Vector3(-.04,.91,.41),Vector3(-.13,.94,.24)],Vector3(-6,0,-2),Vector3(-8,4,-2))
	d.aurora_pillars = FANTASY._aura(Vector3(.52,.81,.16),Vector3(.10,.99,.05),Vector3(.05,.99,.04),Vector3(-8,0,0),Vector3(-13,0,0),Vector3(-5,0,0))
	d.aurora_veil = FANTASY._aura(Vector3(.62,-.68,.22),Vector3(.17,.83,.51),Vector3(.19,.91,.33),Vector3(-3,0,0),Vector3(-5,0,0))

	# Campanas: two imagined suspended bells are low beside the character.
	# A slow held moment and inward-focused gaze give a sense of floating mass.
	d.chime_wait = FANTASY._aura(Vector3(.24,-.97,.05),Vector3(.28,-.93,.22),Vector3(.24,-.85,.46),Vector3(5,0,0),Vector3(10,0,0),Vector3(3,0,0))
	d.chime_float = _shape([Vector3(.54,-.83,.09),Vector3(.48,-.78,.40),Vector3(.16,-.80,.58)],[Vector3(-.34,-.91,.16),Vector3(-.44,-.50,.74),Vector3(-.27,-.12,.95)],Vector3(6,-3,5),Vector3(12,-8,6),Vector3(4,-3,2))
	d.chime_resonate = _shape([Vector3(.60,-.77,.07),Vector3(.64,-.72,.25),Vector3(.32,-.80,.49)],[Vector3(-.61,-.78,.10),Vector3(-.67,-.69,.25),Vector3(-.30,-.84,.45)],Vector3(9,0,0),Vector3(13,0,0),Vector3(4,0,0))
	d.chime_rest = FANTASY._aura(Vector3(.31,-.95,.09),Vector3(.34,-.82,.46),Vector3(.22,-.62,.74),Vector3(2,0,0),Vector3(4,0,0))

	# Nebulosa: an ornate halo suspended above the actor, never a directed
	# motion; slender arch, inward light curve, then a wider field of stars.
	d.wreath_wake = FANTASY._aura(Vector3(.40,-.83,.35),Vector3(.29,.48,.81),Vector3(.24,.77,.55),Vector3(-3,0,0),Vector3(-3,0,0))
	d.wreath_arc = FANTASY._aura(Vector3(.85,.44,.17),Vector3(-.12,.96,.24),Vector3(-.30,.94,.15),Vector3(-7,0,0),Vector3(-10,0,0))
	d.wreath_crown = FANTASY._aura(Vector3(.72,.65,.13),Vector3(-.46,.87,.14),Vector3(-.55,.81,.12),Vector3(-5,0,0),Vector3(-11,0,0),Vector3(-3,0,0))
	d.wreath_stars = FANTASY._aura(Vector3(.88,.41,.15),Vector3(.76,.60,.18),Vector3(.54,.83,.13),Vector3(-7,0,0),Vector3(-10,0,0))
	d.wreath_glow = FANTASY._aura(Vector3(.57,-.81,.12),Vector3(.47,-.18,.86),Vector3(.44,.34,.83),Vector3(-1,0,0),Vector3(-3,0,0))

	# Portal: a diagonal decorative arrangement unfolds until the actor is
	# centered inside a broad sideways light frame, then changes constellation.
	d.gate_ember = FANTASY._aura(Vector3(.34,-.87,.36),Vector3(-.13,.42,.90),Vector3(.04,.61,.78),Vector3(-3,0,0),Vector3(-2,0,0))
	d.gate_diagonal = _shape([Vector3(.60,.64,.25),Vector3(.47,.85,.15),Vector3(.32,.93,.10)],[Vector3(-.74,-.65,.06),Vector3(-.70,-.54,.43),Vector3(-.45,-.16,.87)],Vector3(-4,2,-5),Vector3(-7,8,-3))
	d.gate_open = FANTASY._aura(Vector3(.98,-.01,.08),Vector3(.93,.12,.32),Vector3(.73,.52,.43),Vector3(-5,0,0),Vector3(-5,0,0),Vector3(-2,0,0))
	d.gate_other = _shape([Vector3(.74,-.65,.06),Vector3(.70,-.54,.43),Vector3(.45,-.16,.87)],[Vector3(-.60,.64,.25),Vector3(-.47,.85,.15),Vector3(-.32,.93,.10)],Vector3(-4,-2,5),Vector3(-7,-8,3))
	d.gate_dusk = FANTASY._aura(Vector3(.50,-.86,.12),Vector3(.46,-.41,.75),Vector3(.38,-.14,.91),Vector3(-2,0,0),Vector3(-2,0,0))
	return d
