extends SceneTree
## Converts Blender's sampled target poses to an animation-only native asset.
## Godot --headless --path . --script build-tools/pack_meshy_combos.gd
const MODEL = preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const DATA = "res://design/animation-lab/meshy-combos/"
const OUTPUT = "res://assets/characters/eclipse-monk/combat/meshy_combat.res"
const CLIPS = ["combo_1_2", "pata_combo_matrix"]

func _initialize() -> void: call_deferred("run")

func vector(data: Array) -> Vector3:
	return Vector3(float(data[0]), float(data[1]), float(data[2]))

func quat(data: Array) -> Quaternion:
	return Quaternion(float(data[0]), float(data[1]), float(data[2]), float(data[3])).normalized()

func run() -> void:
	var skill_mode := "--luna-skill" in OS.get_cmdline_user_args()
	var data_root := "res://design/animation-lab/monje-luna-skill/" if skill_mode else DATA
	var output_path := "res://assets/characters/eclipse-monk/combat/meshy_skill.res" if skill_mode else OUTPUT
	var clip_ids := ["monje_luna_2"] if skill_mode else CLIPS
	var model: Node = MODEL.instantiate()
	root.add_child(model)
	var rig: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	var idle: Animation = player.get_animation("Idle")
	var hip_track := -1
	for i in range(idle.get_track_count()):
		if idle.track_get_type(i) == Animation.TYPE_POSITION_3D and idle.track_get_path(i).get_subname_count() == 1 and idle.track_get_path(i).get_subname(0) == "Hips":
			hip_track = i
			break
	assert(hip_track >= 0)
	var skeleton_path := String(idle.track_get_path(hip_track)).get_slice(":", 0)
	var library := AnimationLibrary.new()
	for id in clip_ids:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(data_root + id + ".json"))
		var clip := Animation.new()
		clip.resource_name = "Meshy | " + id
		clip.length = float(data.duration_seconds)
		clip.step = 1.0 / float(data.sample_fps)
		clip.loop_mode = Animation.LOOP_NONE
		for i in range(rig.get_bone_count()):
			var bone := rig.get_bone_name(i)
			assert(data.rotations.has(bone), "Missing retargeted bone " + bone)
			var track_path := NodePath(skeleton_path + ":" + bone)
			var rotation := clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(rotation, track_path)
			var seq: Array = data.rotations[bone]
			for k in range(seq.size()):
				var q := quat(seq[k])
				assert(q.is_finite())
				clip.rotation_track_insert_key(rotation, k * clip.step, q)
			var position := clip.add_track(Animation.TYPE_POSITION_3D)
			clip.track_set_path(position, track_path)
			if bone == "Hips":
				var rest := rig.get_bone_rest(i).origin
				for k in range(data.hips.size()):
					var value := vector(data.hips[k])
					assert(Vector2(value.x - rest.x, value.z - rest.z).length() < 18.1)
					clip.position_track_insert_key(position, k * clip.step, value)
			else:
				clip.position_track_insert_key(position, 0.0, rig.get_bone_rest(i).origin)
				clip.position_track_insert_key(position, clip.length, rig.get_bone_rest(i).origin)
			var scale := clip.add_track(Animation.TYPE_SCALE_3D)
			clip.track_set_path(scale, track_path)
			clip.scale_track_insert_key(scale, 0.0, rig.get_bone_rest(i).basis.get_scale())
			clip.scale_track_insert_key(scale, clip.length, rig.get_bone_rest(i).basis.get_scale())
		clip.set_meta("meshy_source", String(data.source_filename))
		clip.set_meta("meshy_source_sha256", String(data.source_sha256))
		clip.set_meta("retargeted_blender", true)
		clip.set_meta("source_fps", int(data.source_fps))
		clip.set_meta("source_duration", float(data.source_duration_seconds))
		clip.set_meta("root_motion", false)
		clip.set_meta("bounded_local_root_m", float(data.bounded_local_root_m))
		clip.set_meta("authored_digits", true)
		if data.has("visual_event_phases"):
			clip.set_meta("visual_event_phases", data.visual_event_phases)
			clip.set_meta("visual_event_frames", data.visual_event_frames)
		library.add_animation(id, clip)
		print("MESHY COMBO PACK OK: ", id, " | ", clip.length, " s | ", clip.get_track_count(), " tracks")
	assert(ResourceSaver.save(library, output_path) == OK)
	print("Saved ", output_path)
	quit()
