extends SceneTree
const ARENA := preload("res://arena.tscn")
const STAGE_DETAIL := preload("res://isometric_stage_detail.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size=Vector2i(1280,720)
	var arena = ARENA.instantiate()
	root.add_child(arena)
	await process_frame
	arena.set_physics_process(false)
	var legacy: Node3D = arena.get_node("SantuarioArteOriginal")
	var legacy_children := legacy.get_child_count()
	var targets: Array = arena.training_echoes.duplicate()
	var target_positions: Array[Vector3] = []
	for target in targets:
		target_positions.append(target.node.position)
	var original_sentinel = arena.sentinel
	var original_orbs: Array = arena.orbs.duplicate()
	var initial_hero_pos: Vector3 = arena.hero.position
	var pads: Array = arena.practice_pads.duplicate(true)
	var collisions_before: int = arena.find_children("*","CollisionObject3D",true,false).size()
	var art: Node3D = STAGE_DETAIL.install(arena)
	assert(STAGE_DETAIL.install(arena)==art,"Idempotence")
	assert(art.find_children("*","CollisionObject3D",true,false).is_empty(),"Art must not participate in gameplay physics")
	assert(arena.find_children("*","CollisionObject3D",true,false).size()==collisions_before)
	assert(legacy.get_child_count()==legacy_children and legacy.visible)
	assert(arena.sentinel==original_sentinel and arena.sentinel.visible)
	assert(arena.orbs==original_orbs and arena.practice_pads==pads)
	assert(arena.hero.position==initial_hero_pos)
	assert(arena.training_echoes==targets)
	for index in range(target_positions.size()):
		assert(arena.training_echoes[index].node.position==target_positions[index])
	var seen:=0
	for item in art.get_children():
		assert(item is MultiMeshInstance3D)
		var mm: MultiMesh = item.multimesh
		seen+=mm.instance_count
		assert(mm.use_colors)
	assert(seen==art.get_meta("decorative_instances"))
	assert(art.get_child_count()==art.get_meta("decorative_batches"))
	# The dummy renderer cannot return actual multimesh transforms. These
	# metadata are counted from the authored transforms before upload.
	var near_spawn: int = art.get_meta("spawn_count")
	var max_center_height: float = art.get_meta("spawn_max_height")
	assert(near_spawn>=40)
	assert(max_center_height<=1.35,"Near spawn ornaments must stay low around camera")
	assert(art.get_child_count()<145,"Oversized draw call budget")
	art.hide()
	assert(legacy.visible and original_sentinel.visible)
	art.show()
	assert(legacy.visible and original_sentinel.visible)
	if OS.get_cmdline_user_args().has("--capture"):
		legacy.hide()
		for child in arena.get_children():
			if child is CanvasLayer: child.hide()
		var out := ProjectSettings.globalize_path("res://design/animation-lab/isometric-3d/stage")
		DirAccess.make_dir_recursive_absolute(out)
		for sample in [{"name":"spawn","origin":Vector3.ZERO},{"name":"garden","origin":Vector3(-5,0,-4)},{"name":"court","origin":Vector3(-10,0,19)}]:
			arena.camera.position=sample.origin+arena.CAMERA_OFFSET
			await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join(sample.name+".png"))==OK)
		legacy.show()
	print("ISOMETRIC STAGE QA PASS | instances=",seen," batches=",art.get_child_count()," near spawn=",near_spawn," max near height=",max_center_height," | legacy, sentinel, ",targets.size()," targets, ",original_orbs.size()," orbs, ",pads.size()," pads retained")
	quit(0)
