extends SceneTree
func _initialize() -> void:
	var lib := AnimationLibrary.new()
	for pair in [["walk","res://assets/characters/eclipse-monk/rig/walking_glb.glb"],["run","res://assets/characters/eclipse-monk/rig/running_glb.glb"]]:
		var root: Node = load(pair[1]).instantiate()
		var players := root.find_children("*","AnimationPlayer",true,false)
		assert(not players.is_empty())
		var player: AnimationPlayer = players[0]
		var clip := player.get_animation(player.get_animation_list()[0]).duplicate(true) as Animation
		lib.add_animation(pair[0],clip)
		root.free()
	assert(ResourceSaver.save(lib,"res://assets/characters/eclipse-monk/locomotion/ground_actions.res")==OK)
	print("Ground-only animations saved")
	quit()
