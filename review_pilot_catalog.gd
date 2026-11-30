extends SceneTree
## Verify that the final pilot preserves the full animation catalogue and its category.
const VIEW = preload("res://arcade_view.tscn")
const BANK = preload("res://original_animation_bank.gd")
const FANTASY = preload("res://fantasy_combat_state_library.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280, 720)
	var v := VIEW.instantiate()
	root.add_child(v)
	await process_frame
	var a = v.arena
	a.set_physics_process(false)
	var prior_count: int = a.anim.get_animation_list().size()
	var old_position: Vector3 = a.hero.position
	v._open_animation_lab()
	await process_frame
	var lab = v.animation_lab
	var candidates := 0
	for clip in lab.clips:
		if BANK.is_candidate(clip):
			candidates += 1
	var total: int = lab.clips.size()
	lab.groups.select(10)
	lab._refresh_list()
	var fantasy_count: int = lab.list.item_count
	print("CATALOG COUNT | runtime=", prior_count, " | candidates=", candidates, " | total=", total, " | fantasy=", fantasy_count)
	var runtime_public_count:=prior_count
	if a.anim.has_animation_library("class_motion"):
		runtime_public_count-=a.anim.get_animation_library("class_motion").get_animation_list().size()
	assert(runtime_public_count >= 67 and candidates == 77 and total == runtime_public_count + candidates)
	assert(fantasy_count == FANTASY.LABELS.size())
	for id in FANTASY.LABELS:
		assert(lab.player.has_animation("fantasy_combat/" + id))
	for clip in ["Idle", "style/normal", "style/sprint", "style/glide", "style/land", "movement/marcha_calmada", "movement/giro_visual_derecho"]:
		assert(lab.player.has_animation(clip))
	assert(a.hero.position == old_position and a.anim.get_animation_list().size() == prior_count)
	lab.groups.select(11);lab._refresh_list();assert(lab.list.item_count==14)
	lab.groups.select(12);lab._refresh_list();assert(lab.list.item_count==8)
	v._close_animation_lab()
	print("PILOT CATALOG PASS | full current catalogue, fantasy category and existing locomotion preserved")
	quit(0)
