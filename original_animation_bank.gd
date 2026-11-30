extends RefCounted
## Candidate animation bank isolated from live gameplay until individual review.
const MOVEMENT=preload("res://original_movement_library.gd")
const NARRATIVE=preload("res://narrative_movement_library.gd")
const ASTRAL=preload("res://astral_movement_library.gd")
const FANTASY_COMBAT=preload("res://fantasy_combat_state_library.gd")
const CLASS_MOVEMENT=preload("res://class_style_movement_library.gd")
const CLASS_FANTASY=preload("res://class_style_fantasy_library.gd")
const CLASS_IMPACT=preload("res://class_impact_library.gd")
const WINDSTRIDE=preload("res://windstride_movement_library.gd")
const PREFIXES=["movement/","narrative/","astral/","fantasy_combat/","class_style_motion/","class_style_fantasy/","class_impact/","windstride_motion/"]
static func install(player:AnimationPlayer)->void:
	MOVEMENT.install(player)
	NARRATIVE.install(player)
	ASTRAL.install(player)
	FANTASY_COMBAT.install(player)
	CLASS_MOVEMENT.install(player)
	CLASS_FANTASY.install(player)
	CLASS_IMPACT.install(player)
	WINDSTRIDE.install(player)
static func is_candidate(clip:String)->bool:
	for prefix in PREFIXES:
		if clip.begins_with(prefix):return true
	return false
static func is_movement_candidate(clip:String)->bool:
	return clip.begins_with("movement/") or clip.begins_with("narrative/") or clip.begins_with("astral/") or clip.begins_with("windstride_motion/")
static func family(clip:String)->String:
	if clip.begins_with("movement/"):return "locomoción original"
	if clip.begins_with("narrative/"):return "expresión y narrativa original"
	if clip.begins_with("astral/"):return "travesía astral original"
	if clip.begins_with("fantasy_combat/"):return "presentación de combate fantástico"
	if clip.begins_with("class_style_motion/"):return "estilo de clase · locomoción"
	if clip.begins_with("class_style_fantasy/"):return "estilo de clase · fantasía"
	if clip.begins_with("class_impact/"):return "golpes arcade de energía"
	if clip.begins_with("windstride_motion/"):return "locomoción original · Viento astral"
	return "biblioteca previa"
static func label(clip:String)->String:
	if MOVEMENT.LABELS.has(clip):return MOVEMENT.LABELS[clip]
	if clip.begins_with("narrative/") and NARRATIVE.LABELS.has(clip.get_file()):return NARRATIVE.LABELS[clip.get_file()]
	if ASTRAL.LABELS.has(clip):return ASTRAL.LABELS[clip]
	if CLASS_MOVEMENT.LABELS.has(clip):return CLASS_MOVEMENT.LABELS[clip]
	if CLASS_FANTASY.LABELS.has(clip):return CLASS_FANTASY.LABELS[clip]
	if CLASS_IMPACT.LABELS.has(clip):return CLASS_IMPACT.LABELS[clip]
	if WINDSTRIDE.LABELS.has(clip):return WINDSTRIDE.LABELS[clip]
	if clip.begins_with("fantasy_combat/"):
		if FANTASY_COMBAT.LABELS.has(clip):return FANTASY_COMBAT.LABELS[clip]
		if FANTASY_COMBAT.LABELS.has(clip.get_file()):return FANTASY_COMBAT.LABELS[clip.get_file()]
	return ""
