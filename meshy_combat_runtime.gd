extends RefCounted
## Player-supplied, Blender-retargeted Meshy clips. Keep the native duration and
## their own finger articulation, without inheriting the synthetic combo poses.
const LIBRARY := "meshy_combat"
const RESOURCE := "res://assets/characters/eclipse-monk/combat/meshy_combat.res"
const COMBO := "meshy_combat/combo_1_2"
const PATA := "meshy_combat/pata_combo_matrix"

static func install(player: AnimationPlayer) -> bool:
	if not is_instance_valid(player):return false
	if player.has_animation_library(LIBRARY):return true
	if not ResourceLoader.exists(RESOURCE):return false
	var lib := load(RESOURCE) as AnimationLibrary
	if not lib or not lib.has_animation("combo_1_2") or not lib.has_animation("pata_combo_matrix"):return false
	return player.add_animation_library(LIBRARY,lib.duplicate(true))==OK

static func for_action(action: String) -> String:
	return PATA if action=="heavy" else COMBO

static func is_imported(clip: Animation)->bool:
	return clip!=null and clip.has_meta("meshy_source")

static func contact_phases(clip: Animation) -> Array:
	var phases: Variant=clip.get_meta("visual_event_phases",clip.get_meta("hit_times_normalized",[]))
	if phases is PackedFloat32Array or phases is PackedFloat64Array:
		return Array(phases)
	if phases is Array and not phases.is_empty():return phases
	return [float(clip.get_meta("contact_phase",0.40))]
