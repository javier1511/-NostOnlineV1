extends RefCounted
## Presentation-only aliases for existing magical shield/clock states. They
## preserve the previous runtime IDs, lengths and loop modes. No gameplay
## clock, input, attack choreography or collision rule is changed.
const STATES=preload("res://fantasy_combat_state_library.gd")
const ALIASES={"guard":"shield_hold","guard1":"guard_confirm","guard2":"guard_depleted","time_stop":"time_enter"}
static func apply(player:AnimationPlayer,library:AnimationLibrary):
	var already=player.has_animation_library("fantasy_combat")
	if not already:STATES.install(player)
	var source=player.get_animation_library("fantasy_combat")
	for id in ALIASES:
		if not library.has_animation(id):continue
		var old=library.get_animation(id)
		var candidate=source.get_animation(ALIASES[id])
		var replacement=_retime(candidate,old.length,old.loop_mode)
		replacement.set_meta("fantasy_source",ALIASES[id])
		replacement.set_meta("previous_duration",old.length)
		library.remove_animation(id)
		library.add_animation(id,replacement)
	if not already:player.remove_animation_library("fantasy_combat")

static func _retime(source:Animation,length_seconds:float,mode:Animation.LoopMode)->Animation:
	var clip=Animation.new();clip.length=length_seconds;clip.loop_mode=mode;clip.step=1.0/60.0
	for i in range(source.get_track_count()):
		var t=clip.add_track(source.track_get_type(i));clip.track_set_path(t,source.track_get_path(i))
		clip.track_set_interpolation_type(t,source.track_get_interpolation_type(i))
		for k in range(source.track_get_key_count(i)):
			clip.track_insert_key(t,source.track_get_key_time(i,k)*length_seconds/source.length,source.track_get_key_value(i,k),source.track_get_key_transition(i,k))
	return clip
