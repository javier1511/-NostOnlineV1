extends SceneTree
## Native import QA in a separate minimal stage. No gameplay or settings writes.
const MODEL = preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const COMBOS = preload("res://assets/characters/eclipse-monk/combat/meshy_combat.res")
const DISPLAY = preload("res://demo_avatar_display.gd")
const OUT = "res://design/animation-lab/meshy-combos/"
const CLIPS = ["combo_1_2", "pata_combo_matrix"]
const BONES = ["LeftHand", "RightHand", "LeftFoot", "RightFoot", "Hips", "LeftHandMiddle02", "RightHandMiddle02"]

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var capture := OS.get_cmdline_user_args().has("--capture")
	root.size = Vector2i(96, 96)
	if capture:
		root.position = DisplayServer.screen_get_usable_rect().end - Vector2i(112, 112)
		root.borderless = true
		root.set_flag(Window.FLAG_NO_FOCUS, true)
	var vp := SubViewport.new()
	vp.size = Vector2i(720, 540)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var stage := Node3D.new()
	vp.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("4a545e")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("d1dbea")
	env.environment.ambient_light_energy = 0.65
	stage.add_child(env)
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-54,-30,0)
	lamp.light_energy = 1.24
	lamp.shadow_enabled = true
	stage.add_child(lamp)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-28,150,0)
	rim.light_energy = 0.47
	stage.add_child(rim)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(15, 15)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("3f4f58")
	mat.roughness = 1.0
	ground.material_override = mat
	stage.add_child(ground)
	var model := MODEL.instantiate() as Node3D
	stage.add_child(model)
	var rig: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	player.add_animation_library("meshy_combat", COMBOS)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var avatar = DISPLAY.new()
	avatar.bind(model, rig)
	assert(avatar.select(3), "Real user-supplied visible model missing")
	avatar.set_render_style(true)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.9
	stage.add_child(camera)
	camera.position = Vector3(5.5, 2.5, 6.2)
	camera.look_at(Vector3(0, 1.0, 0))
	camera.current = true
	var report := []
	for id in CLIPS:
		var full_id := "meshy_combat/" + String(id)
		var clip := player.get_animation(full_id)
		assert(clip.get_track_count() == 162 and clip.loop_mode == Animation.LOOP_NONE)
		assert(clip.get_meta("source_fps") == 60 and clip.get_meta("retargeted_blender") and clip.get_meta("authored_digits"))
		assert(absf(clip.length - float(clip.get_meta("source_duration"))) < .00001)
		player.play(full_id, 0.0)
		player.advance(0.0)
		var n := int(round(clip.length / clip.step))
		var event_frames: Array = clip.get_meta("visual_event_frames")
		var event_phases: Array = clip.get_meta("visual_event_phases")
		assert(event_frames.size() == event_phases.size() and event_frames.size() >= 3)
		var prior_frame := -1
		for k in range(event_frames.size()):
			var frame := int(event_frames[k])
			assert(frame > prior_frame and frame < n and absf(float(event_phases[k]) - float(frame) / n) < 0.00001)
			prior_frame = frame
		var ref_min := INF
		var ref_max := -INF
		var visible_min := INF
		var visible_max := -INF
		var contact_frames := 0
		var max_rot := 0.0
		var root_shift := 0.0
		var previous: Dictionary = {}
		var frames := []
		var rest := rig.get_bone_rest(rig.find_bone("Hips")).origin
		for i in range(n + 1):
			player.seek(i * clip.step, true)
			rig.force_update_all_bone_transforms()
			avatar.sync(false, [], 0.0)
			var clearance: float = avatar._sole_height(rig, avatar.REFERENCE_SOLES)
			var visible: float = avatar.visible_outsole_height()
			ref_min = minf(ref_min, clearance)
			ref_max = maxf(ref_max, clearance)
			visible_min = minf(visible_min, visible)
			visible_max = maxf(visible_max, visible)
			if visible < .045: contact_frames += 1
			var hips := rig.get_bone_pose_position(rig.find_bone("Hips"))
			root_shift = maxf(root_shift, Vector2(hips.x - rest.x, hips.z - rest.z).length() / 100)
			var points: Dictionary = {"frame": i, "source_floor_m": clearance, "visible_floor_m": visible}
			for name in BONES:
				var q: Quaternion = rig.get_bone_pose_rotation(rig.find_bone(name))
				assert(q.is_finite() and absf(q.length() - 1.0) < .001)
				if previous.has(name): max_rot = maxf(max_rot, rad_to_deg(q.angle_to(previous[name])))
				previous[name] = q
				var p := rig.to_global(rig.get_bone_global_pose(rig.find_bone(name)).origin)
				points[name] = [p.x, p.y, p.z]
			frames.append(points)
			if capture and (i % 9 == 0 or i == n):
				await process_frame
				await RenderingServer.frame_post_draw
				assert(vp.get_texture().get_image().save_png(OUT + id + "-%03d.png" % i) == OK)
		assert(visible_min >= -.012, "Visible monk boots penetrate the floor")
		assert(root_shift < .181 and contact_frames > n / 2)
		var clip_report := {"id": id, "seconds": clip.length, "source_fps": 60, "tracks": clip.get_track_count(), "frames": n + 1, "root_shift_m": root_shift, "source_floor_min_m": ref_min, "source_floor_max_m": ref_max, "visible_floor_min_m": visible_min, "visible_floor_max_m": visible_max, "visible_grounded_frames": contact_frames, "max_rotation_step_deg": max_rot, "visual_event_frames": event_frames, "visual_event_phases": event_phases, "samples": frames}
		report.append(clip_report)
		print("COMBO NATIVE QA PASS ", id, " | ", n+1, " frames | visible sole ", visible_min, " .. ", visible_max, " | grounded ", contact_frames, " | root shift=", root_shift)
	var file := FileAccess.open(OUT + "qa-runtime.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	quit()
