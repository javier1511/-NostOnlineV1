extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
func _initialize() -> void:
	call_deferred("check_all")
func check_all() -> void:
	var patterns=["JJJ","JJK","JKJ","JKK","KJJ","KJK","KKJ","KKK"]
	for pattern in patterns:
		var view=VIEW.instantiate()
		root.add_child(view)
		var arena=view.arena
		arena.set_physics_process(false)
		arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var target=arena.training_echoes[0]
		# Exercise the legacy recharge branch explicitly; public demo targets are immortal.
		target.immortal=false
		var expected_damage:=0.0
		var expected_clips:Array[String]=[]
		for i in range(3):
			var heavy:bool=pattern[i]=="K"
			var e:=InputEventKey.new()
			e.physical_keycode=KEY_K if heavy else KEY_J
			e.pressed=true
			view._unhandled_key_input(e)
			expected_damage+=18.0+5.0*i if heavy else 10.0+4.0*i
			expected_clips.append(("combo/burst" if i==2 else "combo/heavy%d"%(i+1)) if heavy else "combo/echo%d"%(i+1))
		var seen:={}
		for f in range(200):
			arena._physics_process(1.0/60.0)
			arena.anim.advance(1.0/60.0)
			seen[arena.last_clip]=true
		assert(arena.practice_hits==3,pattern+" did not register three virtual contacts")
		assert(is_equal_approx(float(target.hp),100.0-expected_damage),pattern+" contact values incorrect")
		for clip in expected_clips:
			assert(seen.has(clip),pattern+" missing "+clip)
		print(pattern," OK | total ",expected_damage," | ",expected_clips)
		view.free()
	print("ALL COMBOS QA: 8 patterns, 24 contacts, six clips and all stage mappings verified.")
	quit()
