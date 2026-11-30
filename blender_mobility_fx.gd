extends Node3D
## Blender-authored meshes, moving additive energy shaders and fixed-size wake pools.
## Meshes are in +Z-forward metres; the visual system never moves the hero.
const SOURCE_PATH := "res://assets/vfx/mobility/astral_mobility.glb"
const SHADER := preload("res://astral_mobility_effect.gdshader")
const DUST_SHADER := preload("res://astral_mobility_dust.gdshader")
const RIBBON_NAMES := ["RunSlipstream", "GlideStreamers", "CometMantle"]
const RIBBON_OPACITY := [0.94, 0.80, 0.89]
const RIBBON_POWER := [1.14, 1.15, 1.72]
const WAVE_CAPS := {"FootCrescent": 5, "ShockRing": 5, "ShockArcHalo": 6}
const MOTE_CAP := 42
const DUST_CAP := 30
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
var mist_clock := 0.0
var rng := RandomNumberGenerator.new()
var motion_mode := "idle"
var last_speed := 0.0
var last_heading := Vector3.FORWARD

# The tier integer is the legacy diagnostic contract. The authored motion
# profile is richer: walk, jog, power-run and full sprint each have a distinct
# wake, while braking uses a one-shot, ground-attached residual plume.
func _movement_mode(active: bool, in_air: bool, boosting: bool, speed: float, authored_state: String) -> String:
	if authored_state in ["stop", "braking"] and not in_air:
		return "stop"
	if not active or speed < 0.35:
		return "idle"
	if in_air:
		return "air_boost" if boosting else "glide"
	match authored_state:
		"walk", "run", "runfast", "sprint":
			return authored_state
	return "sprint" if speed >= 10.4 else ("runfast" if speed >= 6.2 else ("run" if speed >= 2.2 else "walk"))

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
			var wave := _instance(kind, 1.0)
			wave_pool.append({"node": wave, "kind": kind, "age": 0.0, "life": 0.0})
	for i in range(MOTE_CAP):
		var mote := _instance("AetherMote", 1.0)
		if mote != null:
			(mote.material_override as ShaderMaterial).set_shader_parameter("turbulence", 0.42)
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

func update_effects(hero_world: Vector3, direction: Vector3, speed: float, active: bool, in_air: bool, boosting: bool, delta: float, soul_color: Color = Color.WHITE, soul_weight: float = 0.0, authored_state: String = "") -> void:
	if ribbons.size() != 3:
		return
	var heading := Vector3(direction.x, 0.0, direction.z).normalized()
	if heading.length_squared() < 0.01:
		heading = Vector3.FORWARD
	var side := Vector3.UP.cross(heading)
	var orientation := _heading_basis(heading)
	var prior_mode := motion_mode
	motion_mode = _movement_mode(active,in_air,boosting,speed,authored_state)
	var last_tier := tier
	tier = 0 if motion_mode in ["idle", "stop"] else (3 if motion_mode == "air_boost" else (2 if motion_mode == "glide" else 1))
	var ground_sprint := motion_mode == "sprint"
	var ground_fast := motion_mode in ["runfast", "sprint"]
	var ground_soft := tier == 1 and not ground_fast
	var ground_walk := motion_mode == "walk"
	var strength := clampf(speed / (10.0 if tier == 1 else (16.0 if tier == 3 else 5.0)), 0.21 if tier == 1 else 0.48, 1.15)
	var run_color := RUN_COLOR.lerp(soul_color, soul_weight * 0.6)
	if ground_sprint:
		run_color = run_color.lerp(Color("c6fff0"),0.37)
	var glide_color := GLIDE_COLOR.lerp(soul_color, soul_weight * 0.62)
	var comet_color := COMET_COLOR.lerp(soul_color, soul_weight * 0.36)
	var colors: Array[Color] = [run_color, glide_color, comet_color]
	var ground_target := 0.0 if ground_walk else (0.37 if ground_soft else (0.70 if not ground_sprint else 1.0))
	var targets: Array[float] = [ground_target if tier == 1 else 0.0, 0.88 if tier == 2 else (0.72 if tier == 3 else 0.0), 0.96 if tier == 3 else 0.0]
	for i in range(ribbons.size()):
		var node := ribbons[i]
		ribbon_weights[i] = lerpf(ribbon_weights[i], targets[i], 1.0-exp(-delta*(13.0 if targets[i] > 0.0 else (16.0 if motion_mode=="stop" else 9.0))))
		node.visible = ribbon_weights[i] > 0.025
		if not node.visible:
			continue
		var scale_factor := 0.91 + strength * 0.19
		var length := (0.80 + strength * 0.42 + (0.21 if ground_sprint else 0.0)) if i == 0 else (1.18 if tier == 3 and i == 1 else (1.19 if i == 2 else 1.10))
		if i == 0 and ground_soft:
			scale_factor=0.64
			length=0.71
		# Ribbons stay alongside the feet/body; the face and torso remain readable.
		var offset := -heading*(0.42 if ground_soft else (0.25 if ground_sprint else 0.40)) if i==0 else -heading*0.14
		node.global_transform = Transform3D(orientation * Basis.from_scale(Vector3(scale_factor, scale_factor, length)), hero_world + Vector3.UP * (0.025 if i == 0 else 0.92) + offset)
		_style(node, colors[i], ribbon_weights[i] * float(RIBBON_OPACITY[i]) * (0.74 if i==0 and ground_soft else 1.0), float(RIBBON_POWER[i]) * (1.15 if ground_sprint or tier==3 else 1.0), (2.1 if i == 0 else (2.3 if i == 1 else 4.8)))
		var mat := node.material_override as ShaderMaterial
		mat.set_shader_parameter("flutter", 0.052 if i == 0 else (0.135 if i == 1 else 0.19))
		mat.set_shader_parameter("turbulence", 0.85 if i == 0 else (0.89 if i == 1 else 0.79))
		mat.set_shader_parameter("vapor", 0.42 if i==0 else (0.77 if i==1 else 0.62))
		# Preserve the bright distant comet, but keep the silhouette readable at
		# its attachment. Gemini flagged dense lines near the aerial avatar.
		mat.set_shader_parameter("attachment_fade", 0.76 if i==0 and ground_sprint else (0.93 if i==0 else (0.87 if tier==3 else 0.58)))
		mat.set_shader_parameter("secondary_color",Color("ffd498"))
		mat.set_shader_parameter("secondary_mix",0.82 if i==0 and ground_sprint else 0.0)
		mat.set_shader_parameter("age", 1.0-clampf(ribbon_weights[i],0.0,1.0))

	wave_clock -= delta
	mote_clock -= delta
	mist_clock -= delta
	if (last_tier != tier or prior_mode != motion_mode) and tier != 0:
		wave_clock = 0.0
		mote_clock = 0.0
		mist_clock = 0.0
	# The authored stop clip holds the feet while velocity dissipates. Emit
	# one inertial fan at entry, not another cloud on every frame of the clip.
	if motion_mode == "stop" and prior_mode != "stop" and last_speed >= 1.25:
		_emit_brake(hero_world,last_heading,last_speed,run_color)
	if motion_mode == "idle" and prior_mode in ["runfast","sprint"] and last_speed >= 4.5 and not in_air:
		_emit_brake(hero_world,last_heading,last_speed,run_color)
	if motion_mode in ["sprint","air_boost"] and prior_mode != motion_mode:
		_emit_acceleration(hero_world,heading,run_color if ground_sprint else comet_color,in_air)
	if tier > 0 and wave_clock <= 0.0:
		match tier:
			1:
				wave_clock = rng.randf_range(0.29,0.37) if ground_soft else rng.randf_range(0.13,0.19) if ground_sprint else rng.randf_range(0.19,0.24)
				if ground_fast:
					var warm_tint := run_color.lerp(Color("ffe2a2"),0.46)
					_spawn_wave("FootCrescent", hero_world + Vector3.UP*0.060 - heading*0.35, heading, warm_tint, rng.randf_range(0.29,0.42), 0.50, 1.28 if ground_sprint else 1.05, 0.47 if ground_sprint else 0.29)
				elif speed>1.5:
					emit_dust(hero_world + Vector3.UP*0.025 - heading*0.38,heading,strength*0.8)
			2:
				wave_clock = rng.randf_range(0.32,0.42)
				_spawn_wave("ShockArcHalo", hero_world + Vector3.UP*0.92 - heading*0.62, heading, glide_color, rng.randf_range(0.47,0.59), 0.49, 1.14, 0.35)
			3:
				wave_clock = rng.randf_range(0.19,0.23)
				_spawn_wave("ShockRing", hero_world + Vector3.UP*0.94 - heading*0.86, heading, comet_color, rng.randf_range(0.43,0.54), 0.55, 1.52, 0.58)
				_spawn_wave("ShockArcHalo", hero_world + Vector3.UP*0.94 - heading*0.92, heading, glide_color, rng.randf_range(0.52,0.62), 0.58, 1.58, 0.49)
	if tier > 0 and not ground_walk and mote_clock <= 0.0:
		mote_clock = [0.0, 0.12 if ground_soft else (0.049 if ground_sprint else 0.078), 0.105, 0.046][tier]
		var count: int = [0, 1 if ground_soft else (3 if ground_sprint else 2), 2, 4][tier]
		for i in range(count):
			var sign_side := -1.0 if rng.randf() < 0.5 else 1.0
			var lateral := side*sign_side*rng.randf_range(0.48, 1.03 if in_air else 0.86)
			var lift := rng.randf_range(0.42, 1.40) if in_air else rng.randf_range(0.09, 0.35)
			var pos := hero_world + lateral + Vector3.UP * lift - heading*rng.randf_range(-0.16, 0.54)
			var drift := -heading*rng.randf_range(1.5, 3.6 if tier < 3 else 8.7) + lateral*rng.randf_range(0.3,0.95) + Vector3.UP*rng.randf_range(-0.05, 0.40)
			var base: Color = Color("ffe3a2") if tier == 1 and rng.randf()<(0.48 if ground_sprint else 0.25) else colors[tier-1]
			var color: Color = base.lerp(Color("f5fcff"),rng.randf_range(0.06, 0.38))
			var size := rng.randf_range(0.12,0.24) if ground_soft else rng.randf_range(0.20,0.60 if tier < 3 else 0.86)
			_spawn_mote(pos, drift, heading, color, rng.randf_range(0.18,0.30 if tier < 3 else 0.42), size, tier)
	# Air collects in faint, non-luminous billows behind the silhouette. Clouds
	# detach, drift and fade in world space instead of following a rigid torso.
	if (tier >= 2 or ground_fast) and mist_clock <= 0.0:
		mist_clock = rng.randf_range(0.12,0.17) if tier == 2 else (rng.randf_range(0.064,0.093) if ground_sprint or tier==3 else rng.randf_range(0.14,0.19))
		for i in range(1 if motion_mode=="runfast" else 2):
			var flank := -1.0 if i==0 else 1.0
			var lateral := side*flank*rng.randf_range(0.32,1.02 if in_air else 0.64)
			var pos := hero_world + lateral + Vector3.UP*rng.randf_range(0.48 if in_air else 0.12,1.08 if in_air else 0.30) - heading*rng.randf_range(0.40,1.12)
			var drift := -heading*rng.randf_range(2.0,4.8 if tier == 2 else (8.1 if tier==3 else 3.4)) + lateral*0.90 + Vector3.UP*rng.randf_range(-0.13,0.28)
			var tint := Color("c8e6ff").lerp(colors[tier-1],0.44) if in_air else Color("bcf5df").lerp(run_color,0.54)
			if ground_sprint and i==0:
				tint = Color("ffe2b7").lerp(run_color,0.24)
			var plume_size := rng.randf_range(0.64,1.00) if tier==2 else (rng.randf_range(0.84,1.26) if tier==3 else rng.randf_range(0.50,0.76))
			_spawn_cloud(pos,drift,tint,rng.randf_range(0.40,0.65),plume_size,0.37 if tier==2 else (0.46 if tier==3 else 0.30),in_air,0.90 if tier==3 else (0.38 if tier==2 else 0.26),heading,1.48 if tier==3 else 1.21)
	_update_waves(delta)
	_update_motes(delta)
	_update_dust(delta)
	if speed > 0.2:
		last_heading = heading
	last_speed = speed

func _emit_brake(point: Vector3, heading: Vector3, speed: float, color: Color) -> void:
	var side := Vector3.UP.cross(heading)
	var force := clampf(speed / 7.0, 0.35, 1.45)
	for i in range(7):
		var s := -1.0 if i%2==0 else 1.0
		var lateral := side*s*rng.randf_range(0.18,0.52)
		var drift := heading*rng.randf_range(0.65,2.15)*force + lateral*rng.randf_range(1.5,3.2)
		var tint := Color("d8c1a3").lerp(color,0.13 if i%3==0 else 0.04)
		_spawn_cloud(point+lateral+heading*rng.randf_range(0.04,0.36)+Vector3.UP*rng.randf_range(0.15,0.24),drift,tint,rng.randf_range(0.50,0.82),rng.randf_range(0.64,0.94)*clampf(force,0.73,1.15),0.74,false,0.02,heading,1.33)
	for i in range(6):
		var side_drift := side*rng.randf_range(-2.0,2.0)
		_spawn_mote(point+Vector3.UP*rng.randf_range(0.06,0.19),heading*rng.randf_range(1.4,3.3)*force+side_drift,heading,Color("ffe4b3"),rng.randf_range(0.20,0.42),rng.randf_range(0.13,0.27),1)

func _emit_acceleration(point: Vector3, heading: Vector3, color: Color, air: bool) -> void:
	var side := Vector3.UP.cross(heading)
	for i in range(4):
		var lateral := side*rng.randf_range(-0.8,0.8)
		var drift := -heading*rng.randf_range(2.8,5.4 if air else 3.9)+lateral*1.4
		_spawn_cloud(point+lateral-heading*0.35+Vector3.UP*(0.78 if air else 0.20),drift,color.lerp(Color("fff0ce"),0.45),rng.randf_range(0.30,0.52),rng.randf_range(0.65,1.08),0.48,air,0.85 if air else 0.45,heading,1.36)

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
	entry.phase = rng.randf_range(-0.80, 0.80)
	entry.stretch = Vector3(rng.randf_range(0.89,1.13),rng.randf_range(0.71,1.05),rng.randf_range(0.86,1.18))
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
			offset += Vector3.UP*float(entry.spin)*t*0.19
		var node: MeshInstance3D = entry.node
		node.global_transform = Transform3D(orientation * Basis.from_scale((entry.stretch as Vector3)*radius), (entry.pos as Vector3) + offset)
		_style(node, entry.color, float(entry.alpha)*pow(1.0-t,1.45)*smoothstep(0.0,0.12,t), 1.18 if ground else 1.54, 2.0)
		var mat := node.material_override as ShaderMaterial
		mat.set_shader_parameter("age",t)
		mat.set_shader_parameter("turbulence",0.84)
		mat.set_shader_parameter("flutter",0.032 if ground else 0.075)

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
	entry.curl = rng.randf_range(-0.65,0.65)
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
		var pos := (entry.pos as Vector3)+(entry.velocity as Vector3)*float(entry.age) + Vector3.UP.cross(heading)*float(entry.curl)*t*t*0.30
		pos.y += sin(t*PI)*float(entry.curl)*0.18
		var size := float(entry.size)*(1.0-t*0.52)
		var length := size*(1.40 if entry.tier == 3 else 0.64)
		var tangent := (-(entry.velocity as Vector3) + heading*0.5).normalized()
		if absf(tangent.dot(Vector3.UP)) > 0.97:
			tangent=heading
		var node: MeshInstance3D = entry.node
		node.global_transform = Transform3D(_heading_basis(tangent)*Basis.from_scale(Vector3(size,size,length)),pos)
		_style(node, entry.color, pow(1.0-t,1.24)*smoothstep(0.0,0.15,t)*0.92, 1.55 if entry.tier == 3 else 1.12, 1.7)
		(node.material_override as ShaderMaterial).set_shader_parameter("age",t)

func _spawn_cloud(pos: Vector3, drift: Vector3, tint: Color, life: float, size: float, alpha: float, air: bool, glow: float = 0.0, heading: Vector3 = Vector3.ZERO, stretch: float = 1.0) -> void:
	var entry: Dictionary = {}
	for candidate in dust_pool:
		if candidate.life <= 0.0 or entry.is_empty() or candidate.age > entry.age:
			entry = candidate
			if candidate.life <= 0.0:
				break
	if entry.is_empty():
		return
	entry.age = 0.0
	entry.life = life
	entry.pos = pos
	entry.drift = drift
	entry.size = size
	entry.alpha = alpha
	entry.air = air
	entry.roll = rng.randf_range(-0.25,0.25) if stretch>1.0 else rng.randf_range(-PI,PI)
	entry.spin = rng.randf_range(-0.66,0.66)
	entry.heading = heading
	entry.stretch = stretch
	entry.glow = glow
	var mat := entry.node.material_override as ShaderMaterial
	mat.set_shader_parameter("dust_color",tint)
	mat.set_shader_parameter("airborne",1.0 if air else 0.0)
	mat.set_shader_parameter("luminous",glow)
	entry.node.show()

func emit_dust(point: Vector3, heading: Vector3, strength: float) -> void:
	var side := Vector3.UP.cross(heading)
	for i in range(2):
		var scatter := side*float(-1 if i == 0 else 1)*rng.randf_range(0.10,0.31)
		var pos := point + scatter + Vector3.UP*rng.randf_range(0.07,0.12)
		var drift := -heading*rng.randf_range(0.55,1.55)*strength + scatter*1.8
		var tint := Color("bdb39c").lerp(Color("e3ccac"),rng.randf_range(0.06,0.64))
		_spawn_cloud(pos,drift,tint,rng.randf_range(0.40,0.62),rng.randf_range(0.30,0.48)*clampf(strength,0.65,1.25),0.57,false)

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
		var airborne: bool = entry.air
		var size := float(entry.size)*(1.0+t*(1.75 if airborne else 1.48))
		var heading: Vector3 = entry.heading
		var pos := (entry.pos as Vector3) + (entry.drift as Vector3)*float(entry.age) + Vector3.UP*(0.17 if airborne else 0.18)*t
		pos += Vector3.UP.cross(heading)*sin(t*PI)*float(entry.spin)*0.26
		var node: MeshInstance3D = entry.node
		var angle := float(entry.roll)+float(entry.spin)*t
		if heading.length_squared()>0.01:
			var projected := frame.inverse()*heading
			angle += atan2(projected.y,projected.x)
		var stretch := 1.0+(float(entry.stretch)-1.0)*(1.0-t*0.45)
		node.global_transform = Transform3D(frame*Basis(Vector3.BACK,angle)*Basis.from_scale(Vector3(size*stretch,size*(0.74 if airborne else 0.60),size)),pos)
		var mat := node.material_override as ShaderMaterial
		mat.set_shader_parameter("opacity",float(entry.alpha)*pow(1.0-t,1.18)*smoothstep(0.0,0.18,t))
		mat.set_shader_parameter("evolution",t)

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
	return {"tier":tier,"motion_mode":motion_mode,"mesh_count":mesh_bank.size(),"mesh_names":mesh_bank.keys(),"active_ribbons":active_ribbons,"active_waves":active_waves,"active_motes":active_motes,"active_dust":active_dust,"pool_nodes":ribbons.size()+wave_pool.size()+mote_pool.size()+dust_pool.size()}
