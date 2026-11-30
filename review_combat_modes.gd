extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var view=VIEW.instantiate();root.add_child(view);var arena=view.arena
	assert(arena.use_catalog_combat and arena.anim.has_animation("combo/guard2"))
	var event:=InputEventKey.new();event.physical_keycode=KEY_F2;event.pressed=true
	view._unhandled_key_input(event)
	assert(not arena.use_catalog_combat and not arena.anim.has_animation("combo/guard2"))
	view._unhandled_key_input(event)
	assert(arena.use_catalog_combat and arena.anim.has_animation("combo/guard2"))
	print("COMPARISON QA: original and Blender/Meshy toggle preserved.");quit()
