extends RefCounted
## Animation-only source supplied by the player. It is independent of combos.
const LIBRARY := "meshy_skill"
const RESOURCE := "res://assets/characters/eclipse-monk/combat/meshy_skill.res"
const LUNA := "meshy_skill/monje_luna_2"

static func install(player:AnimationPlayer)->bool:
	if not is_instance_valid(player):return false
	if player.has_animation_library(LIBRARY):return player.has_animation(LUNA)
	var lib:=load(RESOURCE) as AnimationLibrary
	return lib!=null and lib.has_animation("monje_luna_2") and player.add_animation_library(LIBRARY,lib.duplicate(true))==OK
