extends RefCounted
## Original, purely fantastical game presentation states. These are abstract
## rituals, a magical aura and time ambience, not physical fighting techniques.
## The retained Idle supplies only the rest pose; root/legs/scales stay fixed.
const STYLE=preload("res://mobility_style.gd")
const NARRATIVE=preload("res://narrative_movement_library.gd")
const LIBRARY:="fantasy_combat"
const LABELS:={
	"soul_gather":"Alma · canalización",
	"soul_hold":"Alma · resonancia estable",
	"soul_release":"Alma · dispersión luminosa",
	"seal_bloom":"Sello · apertura astral",
	"shield_appear":"Escudo mágico · aparición",
	"shield_hold":"Escudo mágico · aura activa",
	"shield_dissolve":"Escudo mágico · disolución",
	"guard_confirm":"Escudo mágico · destello de confirmación",
	"guard_depleted":"Escudo mágico · aura agotada",
	"guard_recharge":"Escudo mágico · renovación",
	"time_enter":"Tiempo · entrada al eco",
	"time_hold":"Tiempo · suspensión astral",
	"time_frozen":"Tiempo · instante cristalizado",
	"time_exit":"Tiempo · regreso al presente",
	"light_reaction":"Respuesta expresiva a un pulso de luz",
	"soul_fade":"Alma · luz menguante",
	"soul_restore":"Alma · recomposición serena"
}

## States list the first/last authored poses so transitions can be validated.
## Durations belong to visual presentation only, not to contact or game rules.
const STATES:={
	"soul_gather":{"duration":1.60,"loop":false,"poses":["neutral","gather_low","gather_rise","soul_focus"],"times":[0.0,0.24,0.61,1.0]},
	"soul_hold":{"duration":3.00,"loop":true,"poses":["soul_focus","soul_inhale","soul_relax","soul_focus"],"times":[0.0,0.36,0.72,1.0]},
	"soul_release":{"duration":1.35,"loop":false,"poses":["soul_focus","soul_unfurl","soul_release_settle","neutral"],"times":[0.0,0.32,0.72,1.0]},
	"seal_bloom":{"duration":2.35,"loop":false,"poses":["neutral","gather_low","seal_lift","seal_open","seal_echo","gather_low","neutral"],"times":[0.0,0.20,0.40,0.56,0.72,0.86,1.0]},
	"shield_appear":{"duration":1.45,"loop":false,"poses":["neutral","shield_low","shield_lift","shield_stable"],"times":[0.0,0.29,0.67,1.0]},
	"shield_hold":{"duration":3.20,"loop":true,"poses":["shield_stable","shield_breath","shield_soft","shield_stable"],"times":[0.0,0.37,0.76,1.0]},
	"shield_dissolve":{"duration":1.45,"loop":false,"poses":["shield_stable","shield_soft","shield_low","neutral"],"times":[0.0,0.30,0.64,1.0]},
	"guard_confirm":{"duration":1.20,"loop":false,"poses":["shield_stable","shield_shimmer","shield_breath","shield_stable"],"times":[0.0,0.28,0.58,1.0]},
	"guard_depleted":{"duration":1.75,"loop":false,"poses":["shield_stable","shield_faint","faded_low","faded"],"times":[0.0,0.32,0.67,1.0]},
	"guard_recharge":{"duration":2.10,"loop":false,"poses":["faded","restore_breathe","shield_low","shield_lift","shield_stable"],"times":[0.0,0.24,0.49,0.72,1.0]},
	"time_enter":{"duration":1.80,"loop":false,"poses":["neutral","time_look","time_lift","time_anchor"],"times":[0.0,0.25,0.62,1.0]},
	"time_hold":{"duration":3.60,"loop":true,"poses":["time_anchor","time_drift","time_refocus","time_anchor"],"times":[0.0,0.33,0.69,1.0]},
	"time_frozen":{"duration":3.60,"loop":true,"poses":["freeze_still","freeze_breath","freeze_still"],"times":[0.0,0.50,1.0]},
	"time_exit":{"duration":1.80,"loop":false,"poses":["time_anchor","time_lift","time_look","neutral"],"times":[0.0,0.31,0.68,1.0]},
	"light_reaction":{"duration":1.90,"loop":false,"poses":["neutral","light_look","light_wonder","light_settle","neutral"],"times":[0.0,0.17,0.43,0.69,1.0]},
	"soul_fade":{"duration":1.80,"loop":false,"poses":["neutral","fade_start","faded_low","faded"],"times":[0.0,0.27,0.70,1.0]},
	"soul_restore":{"duration":2.25,"loop":false,"poses":["faded","restore_breathe","restore_open","restore_settle","neutral"],"times":[0.0,0.26,0.53,0.76,1.0]}
}

static func install(anim:AnimationPlayer)->void:
	if anim==null or anim.has_animation_library(LIBRARY):return
	assert(anim.has_animation("Idle"))
	var skeletons=anim.get_parent().find_children("*","Skeleton3D",true,false)
	assert(not skeletons.is_empty())
	var skeleton:Skeleton3D=skeletons[0]
	var idle=anim.get_animation("Idle")
	var tracks=STYLE._collect_tracks([idle],skeleton)
	var indices:Dictionary={}
	for i in range(tracks.size()):
		if tracks[i].type==Animation.TYPE_ROTATION_3D:indices[tracks[i].bone]=i
	var neutral=STYLE._sample_pose(idle,0.0,tracks)
	var poses:Dictionary={"neutral":neutral}
	var descriptions=_descriptions()
	for id in descriptions:
		poses[id]=NARRATIVE._pose(neutral,skeleton,indices,descriptions[id])
	var library=AnimationLibrary.new()
	for id in STATES:
		var spec:Dictionary=STATES[id]
		var key_poses:Array=[]
		for key in spec.poses:key_poses.append(poses[key])
		var clip=STYLE._keyed_transition(float(spec.duration),key_poses,spec.times,tracks)
		clip.loop_mode=Animation.LOOP_LINEAR if spec.loop else Animation.LOOP_NONE
		clip.resource_name=id
		# Release/Web builds omit assertions; the registration must never be a
		# side effect of assert().
		var result=library.add_animation(id,clip)
		assert(result==OK)
		if result!=OK:push_error("Could not register fantasy presentation state: "+String(id))
	assert(library.get_animation_list().size()==LABELS.size())
	anim.add_animation_library(LIBRARY,library)

## Symmetric, gently open arms for a fictional aura. Left/right directions
## are mirrored only for aesthetic symmetry; no limb trajectory aims at a target.
static func _aura(arm:Vector3,forearm:Vector3,hand:Vector3,torso:Vector3=Vector3.ZERO,neck:Vector3=Vector3.ZERO,head:Vector3=Vector3.ZERO)->Dictionary:
	return {"spine":torso,"neck":neck,"head":head,
		"LeftArm":arm,"RightArm":Vector3(-arm.x,arm.y,arm.z),
		"LeftForeArm":forearm,"RightForeArm":Vector3(-forearm.x,forearm.y,forearm.z),
		"LeftHand":hand,"RightHand":Vector3(-hand.x,hand.y,hand.z)}

static func _descriptions()->Dictionary:
	# Expressive poses are designed from scratch as ambient magical tableaux.
	# The shoulders breathe lightly and the lower body stays grounded.
	var d:Dictionary={}
	# Soul resonance: hands drift into a loose, open bowl around imagined light.
	d.gather_low=_aura(Vector3(.32,-.90,.16),Vector3(-.10,-.42,.80),Vector3(-.08,-.20,.91),Vector3(1,0,0),Vector3(3,0,0))
	d.gather_rise=_aura(Vector3(.38,-.83,.36),Vector3(-.23,.40,.83),Vector3(-.19,.36,.86),Vector3(-2,0,0),Vector3(1,0,0))
	d.soul_focus=_aura(Vector3(.43,-.82,.35),Vector3(-.25,.57,.73),Vector3(-.15,.48,.80),Vector3(-4,0,0),Vector3(-2,0,0),Vector3(-2,0,0))
	d.soul_inhale=_aura(Vector3(.46,-.80,.36),Vector3(-.20,.62,.72),Vector3(-.12,.54,.76),Vector3(-7,0,0),Vector3(-5,0,0),Vector3(-1,0,0))
	d.soul_relax=_aura(Vector3(.41,-.83,.35),Vector3(-.25,.52,.77),Vector3(-.16,.42,.82),Vector3(-2,0,0),Vector3(0,0,0))
	# The release is its own quiet visual phrase, rather than a reversed
	# channeling loop. A floating imagined light opens the bowl of the arms;
	# the final pose still connects to the retained neutral silhouette.
	d.soul_unfurl=_aura(Vector3(.67,-.71,.14),Vector3(.52,-.05,.85),Vector3(.43,.25,.87),Vector3(-5,0,0),Vector3(-4,0,0))
	d.soul_release_settle=_aura(Vector3(.31,-.95,.09),Vector3(.30,-.64,.70),Vector3(.27,-.44,.85),Vector3(-1,0,0),Vector3(-1,0,0))
	d.soul_inhale.spine_lower=Vector3(-2,0,0)
	d.soul_inhale.shoulder_left=Vector3(0,0,3)
	d.soul_inhale.shoulder_right=Vector3(0,0,-3)
	# Seal bloom: an abstract flower-like opening toward the sky, not downward
	# or forward arm acceleration. The silhouette reads without the VFX too.
	d.seal_lift=_aura(Vector3(.51,-.71,.45),Vector3(-.19,.81,.50),Vector3(-.14,.89,.38),Vector3(-5,0,0),Vector3(-7,0,0))
	d.seal_open=_aura(Vector3(.84,.27,.19),Vector3(.65,.72,.18),Vector3(.48,.86,.15),Vector3(-8,0,0),Vector3(-11,0,0),Vector3(-3,0,0))
	d.seal_echo=_aura(Vector3(.80,-.53,.19),Vector3(.79,.25,.47),Vector3(.70,.33,.60),Vector3(-4,0,0),Vector3(-6,0,0))
	# Arcane aura: a relaxed, outward-opening shape below shoulder height.
	d.shield_low=_aura(Vector3(.34,-.92,.05),Vector3(.30,-.83,.39),Vector3(.34,-.70,.56),Vector3(-1,0,0),Vector3(-1,0,0))
	d.shield_lift=_aura(Vector3(.60,-.79,.03),Vector3(.70,-.24,.62),Vector3(.67,.01,.68),Vector3(-3,0,0),Vector3(-3,0,0))
	d.shield_stable=_aura(Vector3(.68,-.70,.03),Vector3(.67,-.08,.71),Vector3(.63,.12,.68),Vector3(-3,0,0),Vector3(-2,0,0))
	d.shield_breath=_aura(Vector3(.71,-.67,.08),Vector3(.70,.04,.70),Vector3(.64,.20,.68),Vector3(-6,0,0),Vector3(-4,0,0),Vector3(-1,0,0))
	d.shield_soft=_aura(Vector3(.62,-.77,.04),Vector3(.65,-.20,.71),Vector3(.62,.01,.72),Vector3(-1,0,0),Vector3(0,0,0))
	# Small asymmetrical response to a surrounding magical glow. It returns
	# to the exact same stable aura and is not a physical defensive gesture.
	d.shield_shimmer={"spine":Vector3(-5,-1,2),"neck":Vector3(-6,-3,4),"head":Vector3(-2,-2,1),"LeftArm":Vector3(.80,-.58,.07),"LeftForeArm":Vector3(.62,.40,.68),"LeftHand":Vector3(.50,.52,.68),"RightArm":Vector3(-.72,-.68,.10),"RightForeArm":Vector3(-.70,.10,.70),"RightHand":Vector3(-.65,.24,.70)}
	d.shield_faint=_aura(Vector3(.39,-.90,.10),Vector3(.27,-.55,.72),Vector3(.24,-.50,.75),Vector3(4,0,0),Vector3(5,0,0))
	d.shield_breath.spine_lower=Vector3(-2,0,0)
	# Ethereal clock: asymmetry to distinguish the visual mode; the raised
	# hand follows an imaginary light above the palm, not another character.
	d.time_look={"spine":Vector3(-2,-2,1),"neck":Vector3(-5,-6,2),"head":Vector3(-3,-4,1),"LeftArm":Vector3(.32,-.92,.17),"LeftForeArm":Vector3(.08,-.22,.91),"LeftHand":Vector3(.10,.03,.98)}
	d.time_lift={"spine":Vector3(-3,-3,1),"neck":Vector3(-6,-4,3),"head":Vector3(-2,-2,2),"LeftArm":Vector3(.65,-.71,.18),"LeftForeArm":Vector3(.16,.81,.53),"LeftHand":Vector3(.11,.90,.38),"RightArm":Vector3(-.36,-.92,.05),"RightForeArm":Vector3(-.31,-.84,.31)}
	d.time_anchor={"spine":Vector3(-5,-4,2),"spine_lower":Vector3(-1,-1,0),"neck":Vector3(-8,-5,4),"head":Vector3(-3,-3,2),"LeftArm":Vector3(.83,-.47,.19),"LeftForeArm":Vector3(.27,.90,.21),"LeftHand":Vector3(.19,.93,.23),"RightArm":Vector3(-.47,-.87,.13),"RightForeArm":Vector3(-.53,-.48,.66),"RightHand":Vector3(-.49,-.25,.83)}
	d.time_drift={"spine":Vector3(-7,-3,3),"spine_lower":Vector3(-2,-1,1),"neck":Vector3(-11,-8,5),"head":Vector3(-5,-2,1),"LeftArm":Vector3(.85,-.44,.14),"LeftForeArm":Vector3(.22,.94,.16),"LeftHand":Vector3(.10,.94,.30),"RightArm":Vector3(-.50,-.85,.12),"RightForeArm":Vector3(-.56,-.40,.69),"RightHand":Vector3(-.50,-.20,.83)}
	d.time_refocus={"spine":Vector3(-4,-2,1),"spine_lower":Vector3(-1,0,0),"neck":Vector3(-5,1,2),"head":Vector3(-2,3,1),"LeftArm":Vector3(.78,-.51,.18),"LeftForeArm":Vector3(.35,.90,.12),"LeftHand":Vector3(.26,.94,.14),"RightArm":Vector3(-.43,-.89,.13),"RightForeArm":Vector3(-.48,-.53,.65),"RightHand":Vector3(-.45,-.26,.84)}
	# A second, nearly motionless crystal tableau: raised face and an open
	# symmetrical frame. Tiny breathing keeps it alive without suggesting movement.
	d.freeze_still=_aura(Vector3(.47,-.84,.28),Vector3(-.10,.84,.52),Vector3(.10,.91,.41),Vector3(-7,0,0),Vector3(-10,0,0),Vector3(-4,0,0))
	d.freeze_breath=_aura(Vector3(.48,-.84,.28),Vector3(-.09,.85,.52),Vector3(.11,.91,.41),Vector3(-8,0,0),Vector3(-11,0,0),Vector3(-4,0,0))
	# Wonder at a brief light: mild head turn and naturally opening hands.
	d.light_look={"spine":Vector3(-2,3,1),"neck":Vector3(-8,12,2),"head":Vector3(-4,8,1)}
	d.light_wonder=_aura(Vector3(.39,-.89,.13),Vector3(.41,-.30,.85),Vector3(.38,-.10,.88),Vector3(-4,0,0),Vector3(-8,5,1),Vector3(-3,3,1))
	d.light_settle=_aura(Vector3(.26,-.96,.10),Vector3(.24,-.66,.66),Vector3(.20,-.57,.73),Vector3(0,0,0),Vector3(-2,2,0))
	# Loss/recovery of imagined luminosity, not impact, injury or fall.
	d.fade_start={"spine":Vector3(4,0,0),"spine_lower":Vector3(1,0,0),"neck":Vector3(6,0,0),"head":Vector3(2,0,0)}
	d.faded_low=_aura(Vector3(.20,-.98,.04),Vector3(.13,-.98,.07),Vector3(.11,-.98,.10),Vector3(11,0,0),Vector3(12,0,0),Vector3(4,0,0))
	d.faded=_aura(Vector3(.18,-.98,.06),Vector3(.13,-.98,.08),Vector3(.12,-.97,.11),Vector3(9,0,0),Vector3(9,0,0),Vector3(3,0,0))
	d.faded_low.spine_lower=Vector3(5,0,0)
	d.faded.spine_lower=Vector3(4,0,0)
	d.restore_breathe=_aura(Vector3(.29,-.94,.13),Vector3(.18,-.68,.71),Vector3(.18,-.50,.83),Vector3(1,0,0),Vector3(2,0,0))
	d.restore_open=_aura(Vector3(.51,-.85,.13),Vector3(.53,-.35,.77),Vector3(.45,-.05,.86),Vector3(-5,0,0),Vector3(-5,0,0),Vector3(-1,0,0))
	d.restore_settle=_aura(Vector3(.30,-.95,.08),Vector3(.28,-.70,.66),Vector3(.25,-.58,.74),Vector3(-1,0,0),Vector3(0,0,0))
	d.restore_open.spine_lower=Vector3(-2,0,0)
	return d
