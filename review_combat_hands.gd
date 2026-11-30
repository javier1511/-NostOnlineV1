extends SceneTree
## Visual-only QA for the avatar's optional hand morph. No gameplay values changed.
const VIEW = preload("res://arcade_view.tscn")
const DT := 1.0 / 60.0
const OPEN_MAX := 0.18
const CLOSED_MIN := 0.68

var hand_meshes: Array[MeshInstance3D] = []
var hand_shapes: Array[int] = []

func _initialize() -> void:
	call_deferred("review")

func require(condition: bool, detail: String) -> bool:
	if not condition:
		push_error("HAND MORPH QA: " + detail)
		quit(1)
	return condition

func read_min() -> float:
	var weight := 1.0
	for i in range(hand_meshes.size()):
		weight = minf(weight, hand_meshes[i].get_blend_shape_value(hand_shapes[i]))
	return weight

func read_max() -> float:
	var weight := 0.0
	for i in range(hand_meshes.size()):
		weight = maxf(weight, hand_meshes[i].get_blend_shape_value(hand_shapes[i]))
	return weight

func tick(arena, held: bool = false, direction := Vector3.ZERO, running: bool = false) -> void:
	# Advance the same visual state path used by the normal physics loop;
	# explicit input keeps the headless test deterministic.
	arena.update_guard(held, DT)
	arena.advance_combo(DT)
	arena.step_mobility(DT, direction, running, 0.0)
	arena.anim.advance(DT)

func ticks(arena, count: int, held: bool = false, direction := Vector3.ZERO, running: bool = false) -> void:
	for n in range(count):
		tick(arena, held, direction, running)

func review() -> void:
	var view = VIEW.instantiate()
	root.add_child(view)
	var arena = view.arena
	if not require(is_instance_valid(arena.hero_visual) and is_instance_valid(arena.anim), "Avatar or animation player unavailable"):
		return
	arena.set_physics_process(false)
	arena.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for child in arena.hero_visual.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := child as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var shape_index := mesh_instance.find_blend_shape_by_name("CombatClosed")
		if shape_index >= 0:
			hand_meshes.append(mesh_instance)
			hand_shapes.append(shape_index)
	if not require(not hand_meshes.is_empty(), "CombatClosed blend shape missing; no candidate hand resource was loaded"):
		return

	ticks(arena, 30)
	if not require(read_max() <= OPEN_MAX, "Idle should retain relaxed hands"):
		return

	for catalog in [true, false]:
		arena.set_combat_animation_set(catalog)
		for action in ["light", "heavy"]:
			if not require(arena.request_combo(action), "Could not start virtual action " + action):
				return
			var peak := 0.0
			for frame in range(100):
				tick(arena)
				if arena.combo.is_executing():
					peak = maxf(peak, read_min())
			if not require(peak >= CLOSED_MIN, "Hand morph not closed during %s (catalog=%s, peak=%.3f)" % [action, str(catalog), peak]):
				return
			ticks(arena, 75)
			if not require(read_max() <= OPEN_MAX, "Hands should reopen after " + action):
				return
			print("HAND MORPH ACTION: ", action, " | catalog=", catalog, " | peak=", peak)
		ticks(arena, 25, true)
		if not require(arena.guarding and read_min() >= CLOSED_MIN, "Guard did not close avatar hands"):
			return
		ticks(arena, 100)
		if not require(read_max() <= OPEN_MAX, "Hands should reopen after guard release"):
			return

	# Locomotion uses the existing 24-bone rig and relaxed visual form.
	ticks(arena, 45, false, Vector3.RIGHT, true)
	if not require(arena.last_clip == "style/sprint" and read_max() <= OPEN_MAX, "Sprint should preserve relaxed hands"):
		return
	arena.set_flight(true)
	ticks(arena, 45, false, Vector3.RIGHT, false)
	if not require(arena.flying and read_max() <= OPEN_MAX, "Glide should preserve relaxed hands"):
		return
	print("HAND MORPH QA: ", hand_meshes.size(), " mesh(es); closed in both virtual action libraries and guard; open at rest, sprint and glide.")
	quit()
