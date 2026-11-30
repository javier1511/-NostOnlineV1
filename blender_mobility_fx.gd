extends Node3D
## Blender-authored meshes, moving additive energy shaders and fixed-size wake pools.
## Meshes are in +Z-forward metres; the visual system never moves the hero.
const SOURCE_PATH := "res://assets/vfx/mobility/astral_mobility.glb"
const SHADER := preload("res://astral_mobility_effect.gdshader")
const DUST_SHADER := preload("res://astral_mobility_dust.gdshader")
const RIBBON_NAMES := ["RunSlipstream", "GlideStreamers", "CometMantle"]
const RIBBON_OPACITY := [0.82, 0.62, 0.83]
const RIBBON_POWER := [1.32, 1.12, 1.90]
const WAVE_CAPS := {"FootCrescent": 5, "ShockRing": 5, "ShockArcHalo": 6}
const MOTE_CAP := 28
const DUST_CAP := 14
const RUN_COLOR := Color("32e9de")
const GLIDE_COLOR := Color("74caff")
const COMET_COLOR := Color("ffc479")

var mesh_bank: Dictionary = {}
var ribbons: Array[MeshInstance3D] = []
var wave_pool: Array[Dictionary] = []
var mote_pool: Array[Dictionary] = []
var dust_pool: Array[Dictionary] = []
var ribbon_weights := PackedFloat32Array([0.0, 0.0, 0.0])
var tier := 0
var wave_clock := 0.0
var mote_clock := 0.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	name = "BlenderMobilityFX"
	rng.seed = 601846
	var source := load(SOURCE_PATH) as PackedScene
	if source == null:
		push_warning("No se pudo cargar los efectos Blender de movilidad")
		return
	var imported := source.instantiate()
	for node in imported.find_children("*", "MeshInstance3D", true, false):
		if node.mesh:
			mesh_bank[String(node.name)] = node.mesh
	imported.free()
	for entry in RIBBON_NAMES:
		var ribbon := _instance(entry, 1.0)
		if ribbon == null:
			return
		ribbons.append(ribbon)
	for kind in WAVE_CAPS:
		for i in range(int(WAVE_CAPS[kind])):
			var wave := _instance(kind, 0.0 if kind == "ShockRing" else 1.0)
			wave_pool.append({"node": wave, "kind": kind, "age": 0.0, "life": 0.0})
	for i in range(MOTE_CAP):
		var mote := _instance("AetherMote", 1.0)
		mote_pool.append({"node": mote, "age": 0.0, "life": 0.0})
	for i in range(DUST_CAP):
		var dust := _instance("DustBillow", 0.0)
		if dust == null:
			break
		var mat := ShaderMaterial.new()
		mat.shader = DUST_SHADER
		mat.set_shader_parameter("variation",rng.randf_range(0.0,30.0))
		dust.material_override = mat
		dust_pool.append({"node": dust, "age": 0.0, "life": 0.0})

func _instance(mesh_name: String, tip_fade: float) -> MeshInstance3D:
	if not mesh_bank.has(mesh_name):
		push_warning("Falta la malla Blender de movilidad: " + mesh_name)
		return null
	var node := MeshInstance3D.new()
	node.name = mesh_name
	node.mesh = mesh_bank[mesh_name]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("preserve_arcade_material", true)
	node.set_meta("blender_mesh", mesh_name)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("tip_fade", tip_fade)
	mat.set_shader_parameter("variation", rng.randf_range(0.0, TAU))
	node.material_override = mat
	add_child(node)
	node.hide()
	return node

func _style(node: MeshInstance3D, color: Color, opacity: float, power: float, rate: float) -> void:
	var mat := node.material_override as ShaderMaterial
	mat.set_shader_parameter("energy_color", color)
	mat.set_shader_parameter("opacity", opacity)
	mat.set_shader_parameter("power", power)
	mat.set_shader_parameter("flow_rate", rate)

func _heading_basis(heading: Vector3) -> Basis:
	return Basis.looking_at(-heading, Vector3.UP)

func update_effects(hero_world: Vector3, direction: Vector3, speed: float, active: bool, in_air: bool, boosting: bool, delta: float, soul_color: Color = Color.WHITE, soul_weight: float = 0.0) -> void:
	if ribbons.size() != 3:
		return
	var heading := Vector3(direction.x, 0.0, direction.z).normalized()
	if heading.length_squared() < 0.01:
		heading = Vector3.FORWARD
	var side := Vector3.UP.cross(heading)
	var orientation := _heading_basis(heading)
	var last_tier := tier
	tier = 0 if not active or speed < 1.0 else (3 if in_air and boosting else (2 if in_air else 1))
	var ground_fast := tier == 1 and speed >= 6.2
	var ground_soft := tier == 1 and not ground_fast
	var strength := clampf(speed / (9.0 if tier == 1 else (16.0 if tier == 3 else 5.0)), 0.25 if tier == 1 else 0.48, 1.15)
	var run_color := RUN_COLOR.lerp(soul_color, soul_weight * 0.6)
	var glide_color := GLIDE_COLOR.lerp(soul_color, soul_weight * 0.62)
	var comet_color := COMET_COLOR.lerp(soul_color, soul_weight * 0.36)
	var colors: Array[Color] = [run_color, glide_color, comet_color]
	var targets: Array[float] = [minf(strength,1.0) if tier == 1 else 0.0, 0.78 if tier == 2 else (0.82 if tier == 3 else 0.0), 0.95 if tier == 3 else 0.0]
	for i in range(ribbons.size()):
		var node := ribbons[i]
		ribbon_weights[i] = lerpf(ribbon_weights[i], targets[i], 1.0-exp(-delta*(13.0 if targets[i] > 0.0 else 9.0)))
		node.visible = ribbon_weights[i] > 0.025
		if not node.visible:
			continue
		var scale_factor := 0.85 + strength * 0.16
		var length := (0.76 + strength * 0.38) if i == 0 else (1.23 if tier == 3 and i == 1 else 1.0)
		if i == 0 and ground_soft:
			scale_factor=0.52
			length=0.65
		# Ribbons stay alongside the feet/body; the face and torso remain readable.
		var offset := -heading*0.48 if i == 0 and ground_soft else Vector3.ZERO
		node.global_transform = Transform3D(orientation * Basis.from_scale(Vector3(scale_factor, scale_factor, length)), hero_world + Vector3.UP * (0.025 if i == 0 else 0.92) + offset)
		_style(node, colors[i], ribbon_weights[i] * float(RIBBON_OPACITY[i]) * (0.56 if i==0 and ground_soft else 1.0), float(RIBBON_POWER[i]), (2.1 if i == 0 else (3.1 if i == 1 else 4.8)))
		var mat := node.material_override as ShaderMaterial
		mat.set_shader_parameter("flutter", 0.012 if i == 0 else (0.07 if i == 1 else 0.10))

	wave_clock -= delta
	mote_clock -= delta
	if last_tier != tier and tier != 0:
		wave_clock = 0.0
		mote_clock = 0.0
	if tier > 0 and wave_clock <= 0.0:
		match tier:
			1:
				wave_clock = 0.32 if ground_soft else 0.17
				if ground_fast:
					var warm_tint := run_color.lerp(Color("ffe2a2"),0.46)
					_spawn_wave("FootCrescent", hero_world + Vector3.UP*0.060 - heading*0.35, heading, warm_tint, 0.38, 0.58, 1.35, 0.56)
				elif speed>1.5:
					emit_dust(hero_world + Vector3.UP*0.025 - heading*0.38,heading,strength*0.7)
			2:
				wave_clock = 0.34
				_spawn_wave("ShockArcHalo", hero_world + Vector3.UP*0.92 - heading*0.62, heading, glide_color, 0.49, 0.58, 1.02, 0.42)
			3:
				wave_clock = 0.21
				_spawn_wave("ShockRing", hero_world + Vector3.UP*0.94 - heading*0.86, heading, comet_color, 0.42, 0.57, 1.45, 0.77)
				_spawn_wave("ShockArcHalo", hero_world + Vector3.UP*0.94 - heading*0.92, heading, glide_color, 0.48, 0.66, 1.50, 0.70)
	if tier > 0 and mote_clock <= 0.0:
		mote_clock = [0.0, 0.15 if ground_soft else 0.075, 0.10, 0.066][tier]
		var count: int = [0, 1 if ground_soft else 2, 2, 3][tier]
		for i in range(count):
			var sign_side := float(1 if i%2 == 0 else -1)
			var lateral := side*sign_side*rng.randf_range(0.48, 1.03 if in_air else 0.86)
			var lift := rng.randf_range(0.42, 1.40) if in_air else rng.randf_range(0.09, 0.35)
			var pos := hero_world + lateral + Vector3.UP * lift - heading*rng.randf_range(-0.16, 0.54)
			var drift := -heading*rng.randf_range(1.5, 3.6 if tier < 3 else 8.7) + lateral*0.64 + Vector3.UP*rng.randf_range(0.05, 0.48)
			var base: Color = Color("ffe3a2") if tier == 1 and i == 2 else colors[tier-1]
			var color: Color = base.lerp(Color("f5fcff"),rng.randf_range(0.06, 0.38))
			var size := rng.randf_range(0.16,0.28) if ground_soft else rng.randf_range(0.35,0.65 if tier < 3 else 1.05)
			_spawn_mote(pos, drift, heading, color, rng.randf_range(0.18,0.30 if tier < 3 else 0.42), size, tier)
	_update_waves(delta)
	_update_motes(delta)
	_update_dust(delta)

func _spawn_wave(kind: String, pos: Vector3, heading: Vector3, color: Color, life: float, initial_scale: float, final_scale: float, alpha: float) -> void:
	var entry: Dictionary = {}
	for candidate in wave_pool:
		if candidate.kind == kind and (candidate.life <= 0.0 or entry.is_empty() or candidate.age > entry.age):
			entry = candidate
			if candidate.life <= 0.0:
				break
	if entry.is_empty() or not is_instance_valid(entry.node):
		return
	entry.age = 0.0
	entry.life = life
	entry.pos = pos
	entry.heading = heading
	entry.color = color
	entry.initial_scale = initial_scale
	entry.final_scale = final_scale
	entry.alpha = alpha
	entry.spin = rng.randf_range(-0.7, 0.7)
	entry.phase = rng.randf_range(-0.28, 0.28)
	entry.node.show()

func _update_waves(delta: float) -> void:
	for entry in wave_pool:
		if entry.life <= 0.0:
			continue
		entry.age += delta
		var t := float(entry.age)/float(entry.life)
		if t >= 1.0:
			entry.life = 0.0
			entry.node.hide()
			continue
		var ground: bool = entry.kind == "FootCrescent"
		var progress := 1.0-pow(1.0-t, 2.4)
		var radius := lerpf(entry.initial_scale, entry.final_scale, progress)
		var heading: Vector3 = entry.heading
		var offset := -heading * float(entry.age) * (0.2 if ground else 1.1)
		var orientation := _heading_basis(heading)
		if not ground:
			orientation = orientation * Basis(Vector3.BACK, float(entry.phase)+float(entry.spin)*t)
		var node: MeshInstance3D = entry.node
		node.global_transform = Transform3D(orientation.scaled(Vector3(radius, radius, radius)), (entry.pos as Vector3) + offset)
		_style(node, entry.color, float(entry.alpha)*pow(1.0-t,1.4)*smoothstep(0.0,0.075,t), 1.3 if ground else 1.72, 2.3)

func _spawn_mote(pos: Vector3, velocity: Vector3, heading: Vector3, color: Color, life: float, size: float, effect_tier: int) -> void:
	var entry: Dictionary = {}
	for candidate in mote_pool:
		if candidate.life<=0.0 or entry.is_empty() or candidate.age>entry.age:
			entry = candidate
			if candidate.life<=0.0:
				break
	if entry.is_empty() or not is_instance_valid(entry.node):
		return
	entry.age = 0.0
	entry.life = life
	entry.pos = pos
	entry.velocity = velocity
	entry.heading = heading
	entry.color = color
	entry.size = size
	entry.tier = effect_tier
	entry.node.show()

func _update_motes(delta: float) -> void:
	for entry in mote_pool:
		if entry.life <= 0.0:
			continue
		entry.age += delta
		var t := float(entry.age)/float(entry.life)
		if t >= 1.0:
			entry.life = 0.0
			entry.node.hide()
			continue
		var heading: Vector3 = entry.heading
		var pos := (entry.pos as Vector3)+(entry.velocity as Vector3)*float(entry.age)
		var size := float(entry.size)*(1.0-t*0.52)
		var length := size*(1.4 if entry.tier == 3 else 0.62)
		var node: MeshInstance3D = entry.node
		node.global_transform = Transform3D(_heading_basis(heading)*Basis.from_scale(Vector3(size,size,length)),pos)
		_style(node, entry.color, pow(1.0-t,1.05)*0.82, 1.65 if entry.tier == 3 else (1.05 if entry.tier == 1 else 1.10), 1.9)

func emit_dust(point: Vector3, heading: Vector3, strength: float) -> void:
	var side := Vector3.UP.cross(heading)
	for i in range(2):
		var entry: Dictionary = {}
		for candidate in dust_pool:
			if candidate.life <= 0.0 or entry.is_empty() or candidate.age > entry.age:
				entry = candidate
				if candidate.life <= 0.0:
					break
		if entry.is_empty():
			return
		var scatter := side*float(-1 if i == 0 else 1)*rng.randf_range(0.14,0.32)
		entry.age = 0.0
		entry.life = rng.randf_range(0.32,0.53)
		entry.pos = point + scatter + Vector3.UP*0.11
		entry.drift = -heading*rng.randf_range(0.6,1.6)*strength + scatter*1.8
		entry.size = rng.randf_range(0.23,0.39)*clampf(strength,0.7,1.3)
		entry.alpha = 0.50
		entry.node.show()

func _update_dust(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var frame := camera.global_basis if camera else Basis.IDENTITY
	for entry in dust_pool:
		if entry.life <= 0.0:
			continue
		entry.age += delta
		var t := float(entry.age)/float(entry.life)
		if t >= 1.0:
			entry.life = 0.0
			entry.node.hide()
			continue
		var size := float(entry.size)*(1.0+t*1.65)
		var pos := (entry.pos as Vector3) + (entry.drift as Vector3)*float(entry.age) + Vector3.UP*0.17*t
		var node: MeshInstance3D = entry.node
		node.global_transform = Transform3D(frame*Basis.from_scale(Vector3(size,size*0.62,size)),pos)
		var mat := node.material_override as ShaderMaterial
		mat.set_shader_parameter("opacity",float(entry.alpha)*pow(1.0-t,1.2)*smoothstep(0.0,0.14,t))

func debug_state() -> Dictionary:
	var active_ribbons := 0
	var active_waves := 0
	var active_motes := 0
	var active_dust := 0
	for node in ribbons:
		active_ribbons += int(node.visible)
	for entry in wave_pool:
		active_waves += int(is_instance_valid(entry.node) and entry.node.visible)
	for entry in mote_pool:
		active_motes += int(is_instance_valid(entry.node) and entry.node.visible)
	for entry in dust_pool:
		active_dust += int(is_instance_valid(entry.node) and entry.node.visible)
	return {"tier":tier,"mesh_count":mesh_bank.size(),"mesh_names":mesh_bank.keys(),"active_ribbons":active_ribbons,"active_waves":active_waves,"active_motes":active_motes,"active_dust":active_dust}
