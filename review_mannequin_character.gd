extends SceneTree
## Studio preview of original, non-contact movement clips on the NostOnline rig.
const MODEL = preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const GROUND = preload("res://assets/characters/eclipse-monk/locomotion/ground_actions.res")
const STYLE = preload("res://mobility_style.gd")
const MOVEMENT = preload("res://original_movement_library.gd")
const NARRATIVE = preload("res://narrative_movement_library.gd")
const ASTRAL = preload("res://astral_movement_library.gd")
const OUTPUT = "res://design/animation-lab/mannequin-delivery/character"
const FRAME_SIZE := Vector2i(576, 672)
const FPS := 18
const CLIPS = [
	["01_reposo", "Reposo", "Idle", "Ciclo de respiración y postura relajada", "ground"],
	["02_marcha_calmada", "Marcha calmada", "movement/marcha_calmada", "Ciclo de marcha a ritmo tranquilo", "ground"],
	["03_marcha_rapida", "Marcha rápida", "movement/marcha_rapida", "Marcha continua de cadencia animada", "ground"],
	["04_carrera", "Carrera continua", "style/normal", "Locomoción terrestre con ritmo sostenido", "ground"],
	["05_carrera_rapida", "Carrera rápida", "style/sprint", "Locomoción rápida en el lugar", "ground"],
	["06_marcha_atras", "Marcha hacia atrás", "movement/marcha_atras", "Ciclo de desplazamiento hacia atrás", "ground"],
	["07_paso_lateral", "Paso lateral", "movement/paso_lateral_izquierdo", "Ciclo lateral de locomoción", "ground"],
	["08_giro_izquierda", "Giro visual izquierdo", "movement/giro_visual_izquierdo", "Cambio expresivo de orientación", "ground"],
	["09_giro_derecha", "Giro visual derecho", "movement/giro_visual_derecho", "Cambio expresivo de orientación", "ground"],
	["10_observar", "Observar el entorno", "movement/observar_entorno", "Exploración visual del entorno", "ground"],
	["11_saludo", "Saludo", "narrative/greeting", "Gesto social de bienvenida", "ground"],
	["12_reverencia", "Reverencia", "narrative/formal_bow", "Gesto ceremonial", "ground"],
	["13_meditacion", "Meditación", "narrative/meditation", "Ciclo expresivo de concentración tranquila", "ground"],
	["14_despegue", "Despegue astral", "style/takeoff", "Transición hacia una postura suspendida", "takeoff"],
	["15_flotacion", "Flotación serena", "astral/quiet_hover", "Postura suspendida con oscilación suave", "hover"],
	["16_planeo", "Planeo", "style/glide", "Ciclo de travesía aérea fantástica", "glide"],
	["17_aterrizaje", "Aterrizaje", "style/land", "Transición desde la suspensión al suelo", "land"],
	["18_luz_astral", "Apertura de luz astral", "narrative/astral_glow", "Gesto fantástico de apertura luminosa", "ground"]
]

var rig: Skeleton3D
var source_model: Node3D
var mannequin: Node3D
var parts: Dictionary
var shell_material: StandardMaterial3D
var accent_material: StandardMaterial3D
var joint_material: StandardMaterial3D
var visor_material: StandardMaterial3D
var contact_parts: Dictionary
var shadow_material: StandardMaterial3D
var shadow_parts: Dictionary

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var preview := OS.get_cmdline_user_args().has("--preview")
	var output := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(output.path_join("frames"))
	var stage := SubViewport.new()
	stage.size = FRAME_SIZE
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage.msaa_3d = Viewport.MSAA_4X
	root.add_child(stage)
	var world := Node3D.new()
	stage.add_child(world)
	_create_studio(world)
	source_model = MODEL.instantiate() as Node3D
	world.add_child(source_model)
	rig = source_model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var player := source_model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	player.add_animation_library("custom", GROUND.duplicate(true))
	STYLE.install(player)
	MOVEMENT.install(player)
	NARRATIVE.install(player)
	ASTRAL.install(player)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for mesh in source_model.find_children("*", "MeshInstance3D", true, false):
		mesh.hide()
	_create_mannequin(world)
	await process_frame
	var manifest := {"items": [], "render_size": [FRAME_SIZE.x, FRAME_SIZE.y], "fps": FPS, "source": "Original NostOnline rig and isolated articulated studio model", "studio_revision": 2}
	for item in ([CLIPS[0], CLIPS[3], CLIPS[15]] if preview else CLIPS):
		var id: String = item[0]
		var clip_name: String = item[2]
		if not player.has_animation(clip_name):
			push_error("Missing animation: " + clip_name)
			quit(1)
			return
		var clip := player.get_animation(clip_name)
		var looped := clip.loop_mode == Animation.LOOP_LINEAR
		var frame_count := maxi(3, ceili(clip.length * FPS))
		var folder := output.path_join("frames").path_join(id)
		DirAccess.make_dir_recursive_absolute(folder)
		player.stop()
		player.play(clip_name)
		player.advance(0.0)
		for frame in range(1 if preview else frame_count):
			var phase := float(frame) / float(frame_count if looped else maxi(1, frame_count-1))
			var time := minf(phase * clip.length, clip.length - 0.00001)
			player.seek(time, true)
			source_model.position = Vector3.UP * _studio_lift(String(item[4]), phase)
			rig.force_update_all_bone_transforms()
			_sync_mannequin()
			await process_frame
			await RenderingServer.frame_post_draw
			var image := stage.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			if image.save_png(folder.path_join("%04d.png" % frame)) != OK:
				push_error("Could not save frame")
				quit(1)
				return
		manifest.items.append({
			"id": id, "file": id + ".gif", "title": item[1],
			"source": clip_name, "duration_seconds": clip.length,
			"fps": FPS, "loop": looped, "description": item[3],
			"frames": frame_count, "studio_lift": item[4]
		})
		print("CHARACTER CAPTURE: %s | %d frames | %.2fs" % [clip_name, frame_count, clip.length])
	if not preview:
		var json_file := FileAccess.open(output.path_join("capture_manifest.json"), FileAccess.WRITE)
		json_file.store_string(JSON.stringify(manifest, "\t"))
		json_file.close()
		print("CHARACTER CAPTURE PASS | %d clips" % manifest.items.size())
	quit()

func _create_studio(world: Node3D) -> void:
	var env_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("c6cbce")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d1deea")
	environment.ambient_light_energy = 0.32
	env_node.environment = environment
	world.add_child(env_node)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-73, -38, 0)
	key.light_color = Color("fff4e6")
	key.light_energy = 0.95
	key.shadow_enabled = false
	key.shadow_bias = 0.015
	key.shadow_blur = 0.18
	key.shadow_normal_bias = 0.45
	key.directional_shadow_max_distance = 12.0
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-28, 125, 0)
	fill.light_color = Color("d2e9ff")
	fill.light_energy = 0.25
	world.add_child(fill)
	var floor := MeshInstance3D.new()
	floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2(24, 12)
	floor.mesh = plane
	floor.material_override = _material(Color("767a7d"), 1.0, 0.0)
	# A study-stage floor with a straight horizon aligned to the camera.
	var towards_camera := Vector3(3.5, 0.0, 6.3).normalized()
	var stage_right := Vector3.UP.cross(towards_camera).normalized()
	floor.transform = Transform3D(
		Basis(stage_right, Vector3.UP, towards_camera),
		towards_camera * 2.1 + Vector3.DOWN * 0.008
	)
	world.add_child(floor)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.75
	world.add_child(camera)
	camera.position = Vector3(3.5, 2.75, 6.3)
	camera.look_at(Vector3(0.0, 1.16, 0.0))
	camera.current = true

func _material(color: Color, roughness: float, metal: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metal
	return material

func _part(name: String, material: StandardMaterial3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if name in ["chest", "pelvis", "abdomen"] or name.ends_with("_arm") or name.ends_with("forearm") or name.ends_with("thigh") or name.ends_with("shin"):
		node.mesh = _shell_mesh(name == "chest")
	else:
		var mesh := SphereMesh.new()
		mesh.radius = 0.5
		mesh.height = 1.0
		mesh.radial_segments = 24
		mesh.rings = 16
		node.mesh = mesh
	node.material_override = material
	mannequin.add_child(node)
	parts[name] = node
	var shadow := MeshInstance3D.new()
	shadow.mesh = node.mesh
	shadow.material_override = shadow_material
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mannequin.add_child(shadow)
	shadow_parts[name] = shadow
	return node

func _shell_mesh(chest: bool) -> ArrayMesh:
	var rings: Array = [
		Vector2(-0.5, 0.035), Vector2(-0.47, 0.23), Vector2(-0.36, 0.40),
		Vector2(-0.16, 0.475), Vector2(0.10, 0.50), Vector2(0.34, 0.42),
		Vector2(0.46, 0.26), Vector2(0.50, 0.035)
	]
	if chest:
		rings = [
			Vector2(-0.50, 0.025), Vector2(-0.45, 0.22), Vector2(-0.20, 0.36),
			Vector2(0.04, 0.46), Vector2(0.23, 0.50), Vector2(0.36, 0.45),
			Vector2(0.46, 0.26), Vector2(0.50, 0.025)
		]
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 24
	for i in range(rings.size()-1):
		for side in range(SIDES):
			var a := _ring_vertex(rings[i], side, SIDES)
			var b := _ring_vertex(rings[i], side+1, SIDES)
			var c := _ring_vertex(rings[i+1], side, SIDES)
			var d := _ring_vertex(rings[i+1], side+1, SIDES)
			for v in [a, b, c, b, d, c]:
				builder.add_vertex(v)
	builder.generate_normals()
	return builder.commit()

func _ring_vertex(profile: Vector2, index: int, count: int) -> Vector3:
	var angle := TAU*float(index)/count
	return Vector3(cos(angle)*profile.y, profile.x, sin(angle)*profile.y)

func _create_mannequin(world: Node3D) -> void:
	mannequin = Node3D.new()
	world.add_child(mannequin)
	shell_material = _material(Color("7295a8"), 0.58, 0.14)
	accent_material = _material(Color("557b8d"), 0.57, 0.14)
	joint_material = _material(Color("394c57"), 0.68, 0.08)
	visor_material = _material(Color("344e60"), 0.45, 0.16)
	shadow_material = _material(Color("666d70"), 1.0, 0.0)
	shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	for name in ["chest", "abdomen", "pelvis", "head", "neck"]:
		_part(name, shell_material if name != "neck" else joint_material)
	_part("visor", visor_material)
	for side in ["Left", "Right"]:
		for name in ["shoulder", "elbow", "wrist", "hip", "knee", "ankle"]:
			_part(side + name, joint_material)
		for name in ["upper_arm", "forearm", "thigh", "shin", "boot", "palm"]:
			_part(side + name, shell_material if name != "boot" else accent_material)
		for finger in ["Index", "Middle", "Ring", "Pinky", "Thumb"]:
			for index in range(2):
				_part(side + finger + str(index), accent_material)
		var contact := MeshInstance3D.new()
		var contact_mesh := PlaneMesh.new()
		contact_mesh.size = Vector2.ONE
		contact.mesh = contact_mesh
		contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var contact_material := ShaderMaterial.new()
		var contact_shader := Shader.new()
		contact_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float opacity = 0.0;
void fragment() {
	float radius = length(UV*2.0 - 1.0);
	float inner = 1.0 - smoothstep(0.56, 0.76, radius);
	float edge = 1.0 - smoothstep(0.76, 1.0, radius);
	ALBEDO = vec3(0.085, 0.10, 0.11);
	ALPHA = (inner*0.64 + edge*0.36) * opacity;
}
"""
		contact_material.shader = contact_shader
		contact.material_override = contact_material
		world.add_child(contact)
		contact_parts[side] = contact

func _bone(name: String) -> Vector3:
	var index := rig.find_bone(name)
	assert(index >= 0, "Missing mannequin rig bone " + name)
	return rig.to_global(rig.get_bone_global_pose(index).origin)

func _axis_basis(up: Vector3, right_hint: Vector3) -> Basis:
	var y := up.normalized()
	var x := (right_hint - y * right_hint.dot(y)).normalized()
	if x.length_squared() < 0.01:
		x = (Vector3.FORWARD - y * Vector3.FORWARD.dot(y)).normalized()
	if x.length_squared() < 0.01:
		x = Vector3.RIGHT
	var z := x.cross(y).normalized()
	x = y.cross(z).normalized()
	return Basis(x, y, z)

func _place(name: String, center: Vector3, basis: Basis, size: Vector3) -> void:
	var node := parts[name] as MeshInstance3D
	node.global_transform = Transform3D(basis * Basis.from_scale(size), center)
	var shadow := shadow_parts[name] as MeshInstance3D
	# Geometric shadow from the exact posed mesh. Flatten to a thin floor
	# layer, projecting away from the studio key light.
	var projector := Transform3D(
		Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.185, 0.0001, -0.24), Vector3(0.0, 0.0, 1.0)),
		Vector3(0.0, -0.004, 0.0)
	)
	shadow.global_transform = projector * node.global_transform

func _segment(name: String, a: Vector3, b: Vector3, width: float, depth: float, right_hint: Vector3, length_factor: float = 0.96) -> void:
	var length := a.distance_to(b)
	var basis := _axis_basis(b-a, right_hint)
	_place(name, (a+b)*0.5, basis, Vector3(width, length*length_factor, depth))

func _joint(name: String, center: Vector3, size: float) -> void:
	_place(name, center, Basis.IDENTITY, Vector3.ONE*size)

func _sync_mannequin() -> void:
	var hips := _bone("Hips")
	var spine_low := _bone("Spine02")
	var spine_mid := _bone("Spine01")
	var spine_top := _bone("Spine")
	var neck := _bone("neck")
	var head := _bone("Head")
	var head_end := _bone("head_end")
	var torso_right := (_bone("LeftArm") - _bone("RightArm")).normalized()
	var hip_right := (_bone("LeftUpLeg") - _bone("RightUpLeg")).normalized()
	var torso_basis := _axis_basis(neck - spine_mid, torso_right)
	var head_basis := _axis_basis(head_end-head, torso_right)
	var head_forward := (_bone("headfront")-head).normalized()
	_place("chest", (spine_mid+neck)*0.5 + torso_basis.y*0.035, torso_basis, Vector3(0.44, 0.32, 0.22))
	_place("abdomen", (spine_low+spine_mid)*0.5, torso_basis, Vector3(0.25, 0.23, 0.17))
	_place("pelvis", hips - torso_basis.y*0.045, _axis_basis(spine_low-hips, hip_right), Vector3(0.32, 0.22, 0.21))
	_segment("neck", neck, head, 0.10, 0.10, torso_right, 1.7)
	_place("head", head.lerp(head_end, 0.43), head_basis, Vector3(0.20, 0.28, 0.21))
	_place("visor", head.lerp(head_end, 0.53)+head_forward*0.088, head_basis, Vector3(0.16, 0.078, 0.047))
	for side in ["Left", "Right"]:
		var shoulder := _bone(side+"Arm")
		var elbow := _bone(side+"ForeArm")
		var wrist := _bone(side+"Hand")
		var hip := _bone(side+"UpLeg")
		var knee := _bone(side+"Leg")
		var ankle := _bone(side+"Foot")
		var toe := _bone(side+"ToeBase")
		_joint(side+"shoulder", shoulder, 0.155)
		_joint(side+"elbow", elbow, 0.098)
		_joint(side+"wrist", wrist, 0.072)
		_joint(side+"hip", hip, 0.14)
		_joint(side+"knee", knee, 0.115)
		_joint(side+"ankle", ankle, 0.10)
		_segment(side+"upper_arm", shoulder, elbow, 0.145, 0.155, torso_right, 0.98)
		_segment(side+"forearm", elbow, wrist, 0.125, 0.132, torso_right, 1.0)
		_segment(side+"thigh", hip, knee, 0.208, 0.18, hip_right, 1.0)
		_segment(side+"shin", knee, ankle, 0.16, 0.15, hip_right, 0.98)
		var boot_tip := toe + (toe-ankle).normalized()*0.05
		_segment(side+"boot", ankle, boot_tip, 0.126, 0.12, hip_right, 1.08)
		_update_contact(side, ankle, toe, boot_tip)
		var knuckle := (_bone(side+"HandIndex01")+_bone(side+"HandMiddle01")+_bone(side+"HandRing01")+_bone(side+"HandPinky01"))/4.0
		_segment(side+"palm", wrist, knuckle, 0.105, 0.055, torso_right, 1.1)
		for finger in ["Index", "Middle", "Ring", "Pinky", "Thumb"]:
			var prefix: String = side+"Hand"+finger
			var a := _bone(prefix+"01")
			var b := _bone(prefix+"02")
			var c := _bone(prefix+"03")
			_segment(side+finger+"0", a, b, 0.029, 0.027, torso_right, 1.5)
			_segment(side+finger+"1", b, c+(c-b)*0.26, 0.025, 0.025, torso_right, 1.3)

func _update_contact(side: String, ankle: Vector3, toe: Vector3, tip: Vector3) -> void:
	var plane := contact_parts[side] as MeshInstance3D
	var lowest := minf(ankle.y, minf(toe.y, tip.y)) - 0.025
	var opacity := 0.72*(1.0-smoothstep(0.025, 0.18, lowest))
	plane.visible = opacity > 0.01
	if not plane.visible:
		return
	var forward := Vector3(toe.x-ankle.x, 0.0, toe.z-ankle.z).normalized()
	if forward.length_squared() < 0.01:
		forward = Vector3.FORWARD
	var right := Vector3.UP.cross(forward).normalized()
	var center := ankle.lerp(toe, 0.62)
	center.y = 0.003
	plane.global_transform = Transform3D(
		Basis(right*0.19, Vector3.UP, forward*0.28), center
	)
	var material := plane.material_override as ShaderMaterial
	material.set_shader_parameter("opacity", opacity)

func _studio_lift(style: String, phase: float) -> float:
	match style:
		"takeoff": return 0.45*smoothstep(0.22, 1.0, phase)
		"hover": return 0.39 + 0.035*sin(phase*TAU)
		"glide": return 0.45 + 0.023*sin(phase*TAU)
		"land": return 0.45*(1.0-smoothstep(0.0,0.7,phase))
	return 0.0
