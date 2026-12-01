extends Node3D
## Phase-driven, deterministic presentation of original fantasy states.
## The owner's game state and character animation remain independent.

const STATES := [
	"soul_gather", "soul_hold", "soul_release", "seal_bloom",
	"shield_appear", "shield_hold", "shield_dissolve", "guard_confirm",
	"guard_depleted", "guard_recharge", "time_enter", "time_hold", "time_exit",
	"time_frozen", "time_frozen_enter", "time_frozen_exit",
	"light_reaction", "soul_fade", "soul_restore"
]
# Original spell accents, each with a different colour, flow and silhouette.
# Presentation only: this script never changes timing, hit rules or stats.
const IMPACTS := {
	"class_impact/lumen_spark": {"mode":0,"color":Color("f8ca72"),"glint":Color("fff0bb"),"radius":0.65},
	"class_impact/prism_ripple": {"mode":1,"color":Color("70dee6"),"glint":Color("e4ffed"),"radius":0.90},
	"class_impact/moon_shards": {"mode":2,"color":Color("b8b4f7"),"glint":Color("f6e9ff"),"radius":0.82},
	"class_impact/eclipse_flower": {"mode":3,"color":Color("ef9650"),"glint":Color("ffedb2"),"radius":1.34},
	"class_impact/aurora_pillars": {"mode":4,"color":Color("7bdd9c"),"glint":Color("d5ffbc"),"radius":1.15},
	"class_impact/gravity_chime": {"mode":5,"color":Color("c47be9"),"glint":Color("f9dcff"),"radius":1.23},
	"class_impact/nebula_wreath": {"mode":6,"color":Color("91b7ff"),"glint":Color("f1dbff"),"radius":1.45},
	"class_impact/celestial_gate": {"mode":7,"color":Color("f3c46e"),"glint":Color("fff4c6"),"radius":1.42},
}
const ALIASES := {
	"soul_charge": "soul_gather", "guard_ready": "shield_hold",
	"time_active": "time_hold", "reaction_echo": "light_reaction"
}

const GOLD := Color("e3b967")
const IVORY := Color("fff0bb")
const OCHRE := Color("b6844c")
const CYAN := Color("72d9cf")
const ICE := Color("d9f9ef")
const TEAL := Color("388b94")
const VIOLET := Color("9f9ae8")
const LILAC := Color("d7c9f5")
const INDIGO := Color("6c75b6")
const PEARL := Color("e2e8ed")
const INK := Color("14212d")
const FLOOR_Y := 0.034

var active_state := ""
var active_phase := -1.0
var active_charges := -1
var _mesh: ImmediateMesh
var _instance: MeshInstance3D
var _material: StandardMaterial3D
var _lunar_light: OmniLight3D
var _lunar_floor:MeshInstance3D
var _lunar_floor_mat:ShaderMaterial
var _lunar_flare:MeshInstance3D
var _lunar_flare_mat:StandardMaterial3D
var _lunar_motes:Array[MeshInstance3D]=[]
var _lunar_mote_mat:StandardMaterial3D
var _lunar_rig: Skeleton3D
var _active_rig_id: int = 0
var _active_palm_sig := Vector3.INF
var _lunar_palm_glows: Array[MeshInstance3D] = []
var _lunar_stream_motes: Array[MeshInstance3D] = []
var _lunar_palm_mat: StandardMaterial3D
var _lunar_stream_mats: Array[StandardMaterial3D] = []
var _lunar_energy_mesh: ImmediateMesh
var _lunar_energy_instance: MeshInstance3D
var _lunar_energy_material: StandardMaterial3D
var _organic_floor: MeshInstance3D
var _organic_floor_mat: ShaderMaterial
var _organic_shell: MeshInstance3D
var _organic_shell_mat: ShaderMaterial
var _mist: MultiMeshInstance3D
var _sparks: MultiMeshInstance3D
var _organic_light: OmniLight3D
var _organic_flash: MeshInstance3D
var _organic_flash_mat: StandardMaterial3D
const SPARK_LIMIT := 38
const MIST_LIMIT := 16
const LUNAR_SKILL := "meshy_skill/monje_luna_2"

func bind_lunar_rig(rig: Skeleton3D) -> void:
	if _lunar_rig != rig:
		_lunar_rig = rig
		active_phase = -1.0
		_active_palm_sig = Vector3.INF


func _ready() -> void:
	_initialize_mesh()


func show_state(state: String, phase: float, charges: int = -1) -> void:
	_initialize_mesh()
	var resolved: String = ALIASES.get(state, state)
	var p := clampf(phase, 0.0, 1.0)
	var rig_id := _lunar_rig.get_instance_id() if is_instance_valid(_lunar_rig) else 0
	var palm_sig := Vector3.ZERO
	if resolved == LUNAR_SKILL and is_instance_valid(_lunar_rig):
		palm_sig = _lunar_bone("LeftHand", Vector3.ZERO) + _lunar_bone("RightHand", Vector3.ZERO) * 0.73
	if resolved == active_state and is_equal_approx(p, active_phase) and charges == active_charges and rig_id == _active_rig_id and (resolved != LUNAR_SKILL or palm_sig.distance_squared_to(_active_palm_sig) < 0.00000025):
		return
	active_state = resolved
	active_phase = p
	active_charges = charges
	_active_rig_id = rig_id
	_active_palm_sig = palm_sig
	_mesh.clear_surfaces()
	_lunar_energy_mesh.clear_surfaces();_lunar_energy_instance.hide()
	_lunar_light.visible=false
	_lunar_floor.hide();_lunar_flare.hide()
	for mote in _lunar_motes:mote.hide()
	for glow in _lunar_palm_glows:glow.hide()
	for mote in _lunar_stream_motes:mote.hide()
	_organic_floor.hide()
	_organic_shell.hide()
	_mist.hide()
	_sparks.hide()
	_organic_light.hide()
	_organic_flash.hide()
	if resolved==LUNAR_SKILL:
		if p<=0.001 or p>=0.995:
			_instance.hide();return
		_instance.show()
		_lunar_light.position=Vector3(0,1.35,0)
		_lunar_light.light_color=Color("b2a5ff")
		_lunar_light.visible=true
		_lunar_light.light_energy=0.42*sin(PI*p)+1.32*exp(-pow((p-0.60)/0.065,2.0))
		_update_lunar_glow(p)
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_material)
		_lunar_skill(p)
		_mesh.surface_end()
		return
	if not resolved in STATES and not IMPACTS.has(resolved):
		_instance.hide()
		return
	if IMPACTS.has(resolved):
		# At exact endpoints the spell is absent. No invisible geometry or
		# lingering glyph is retained after a finished animation.
		var opacity := sin(PI * p)
		if opacity < 0.06:
			_instance.hide()
			return
		_instance.show()
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material)
		_impact_glyph(resolved, p, opacity)
		_mesh.surface_end()
		return
	# The fading release stops emitting when all primitive alphas would be
	# below the renderer's 0.015 cutoff. Never begin an empty mesh surface.
	if resolved=="soul_release" and 1.0-_smooth(p)<0.020:
		_instance.hide()
		return
	if p>=0.995 and resolved in ["soul_release","seal_bloom","shield_dissolve","guard_depleted","time_exit","time_frozen_exit","light_reaction","soul_fade"]:
		_instance.hide()
		return
	_instance.show()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material)
	match resolved:
		"soul_gather":
			_soul(0.22 + 0.78 * _smooth(p), p, true)
		"soul_hold":
			_soul(0.82 + 0.12 * sin(TAU * p), p, false)
		"soul_release":
			_release(p)
		"seal_bloom":
			_seal_bloom(p)
		"shield_appear":
			_shield(0.17 + 0.83 * _smooth(p), p, _charges(charges, 2), false)
		"shield_hold":
			_shield(0.86 + 0.08 * sin(TAU * p), p, _charges(charges, 2), false)
		"shield_dissolve":
			_shield(1.0 - 0.87 * _smooth(p), p, _charges(charges, 2), true)
		"guard_confirm":
			_shield(0.90 - 0.35 * _smooth(p), p, _charges(charges, 1), false)
			_guard_ripple(p, CYAN)
			_guard_confirmation_flash(p)
		"guard_depleted":
			_shield(0.35 * (1.0 - _smooth(p)) + 0.12, p, _charges(charges, 0), true)
			_guard_ripple(p, INDIGO)
		"guard_recharge":
			_shield(0.32 + 0.60 * _smooth(p), p, _charges(charges, 2 if p > 0.64 else 1), false,true)
			_guard_ripple(p, Color("c6f3ae"))
		"time_enter":
			_time(0.20 + 0.80 * _smooth(p), p, 0.20 * (1.0 - p))
		"time_hold":
			_time(0.82 + 0.05 * sin(TAU * p), p, 0.0)
		"time_exit":
			_time(1.0 - 0.86 * _smooth(p), p, 0.26 * _smooth(p),false,1.0-_smooth(clampf((p-0.55)/0.45,0.0,1.0)))
			_time_exit_flash(p,false)
		"time_frozen_enter":
			_time(0.20 + 0.80 * _smooth(p), p, 0.20 * (1.0 - p), true)
		"time_frozen":
			_time(0.89 + 0.04 * sin(TAU * p), p, 0.0, true)
		"time_frozen_exit":
			_time(1.0 - 0.86 * _smooth(p), p, 0.26 * _smooth(p), true,1.0-_smooth(clampf((p-0.55)/0.45,0.0,1.0)))
			_time_exit_flash(p,true)
		"light_reaction":
			_reaction(p)
		"soul_fade":
			_fade(p, false)
		"soul_restore":
			_fade(p, true)
	_mesh.surface_end()


func _impact_glyph(id: String, p: float, opacity: float) -> void:
	var spec: Dictionary = IMPACTS[id]
	var tint: Color = spec.color
	var glint: Color = spec.glint
	var r: float = spec.radius
	var mode: int = spec.mode
	var burst := pow(maxf(0.0, sin(PI * p)), 0.62)
	var opening := _smooth(p)
	var spin := p * 1.75
	# All effects have a soft, irregular contact light. Their silhouette and
	# motion differ by family, rather than stacking ornamental rings.
	_ground_flow(p, burst, r * (0.66 + opening * 0.36), tint, glint, opening, 1.0)
	_contact_light(p, r, tint, 0.52 if mode == 0 else 0.77 if mode < 3 else 1.0)
	match mode:
		0: # A compact cluster of warm embers, rising from two broken sweeps.
			_organic_particles(Motion.ASCEND, p, burst, r, tint, glint, 0.90, 22, 7)
			for i in range(3):
				_energy_filament(_seed(i, 4.0) * TAU + spin, 0.45 + _seed(i, 5.0), r * 0.42, r * 0.92, 0.20, 0.73 + 0.35 * _seed(i, 2.0), 0.16, 0.088, tint, glint, burst * 0.87, float(i) + 0.2)
		1: # Cyan refraction: thin moving wakes of different lengths.
			_organic_particles(Motion.BURST, p, burst, r, tint, glint, 0.74, 30, 10)
			for i in range(4):
				var a := _seed(i, 4.0) * TAU + spin
				_energy_filament(a, 1.19 + _seed(i, 3.0), r * (0.40 + 0.26 * opening), r * (0.89 + 0.33 * opening), FLOOR_Y + 0.015 + i * 0.035, 0.21 + 0.24 * _seed(i, 1.0), 0.03, 0.123, tint, glint, burst * 0.85, float(i) + 2.1)
		2: # Moon fragments: cool, sweeping trails with a drifting luminous mist.
			_organic_particles(Motion.DRIFT, p, burst, r, tint, glint, 1.27, 26, 12)
			for i in range(3):
				_energy_filament(_seed(i, 6.0) * TAU + spin, -1.55 + _seed(i, 4.0) * 0.48, r * 1.02, r * 0.62, 0.27 + _seed(i, 3.0) * 0.20, 1.11 + 0.25 * _seed(i, 2.0), 0.22, 0.12, tint, glint, burst * 0.86, float(i) + 4.5)
		3: # Eclipse bloom: sparks and asymmetric orange tongues expand and cool.
			_organic_particles(Motion.BURST, p, burst, r * 1.25, tint, glint, 1.15, 38, 15)
			for i in range(6):
				_energy_filament(_seed(i, 4.0) * TAU + spin * 0.3, 0.19 + 0.49 * _seed(i, 3.0), r * 0.34, r * (0.86 + 0.43 * opening), 0.11, 0.12 + _seed(i, 5.0) * 0.42, 0.20 + 0.60 * _seed(i, 1.0), 0.12 + _seed(i, 0.0) * 0.07, tint, glint, burst * 0.94, float(i) + 5.9)
		4: # Aurora: climbing green veils, not straight architectural columns.
			_organic_particles(Motion.ASCEND, p, burst, r, tint, glint, 1.95, 34, 15)
			for i in range(4):
				var a := _seed(i, 7.0) * TAU + spin * 0.4
				_energy_filament(a, -0.38 + _seed(i, 5.0) * 0.84, r * 1.04, r * 0.86, 0.06, 1.30 + 0.78 * _seed(i, 3.0), 0.24, 0.19, tint, glint, burst * 0.86, float(i) + 6.7)
		5: # Gravity: violet wisps fold inward and dissolve downward.
			_organic_particles(Motion.GATHER, p, burst, r, tint, glint, 0.65, 30, 12)
			for i in range(4):
				_energy_filament(_seed(i, 5.0) * TAU - spin, -1.37 - _seed(i, 4.0) * 0.69, r * 1.21, r * 0.43, 0.19 + 0.24 * _seed(i, 6.0), 0.08, 0.19 + 0.08 * _seed(i, 1.0), 0.14, tint, glint, burst * 0.95, float(i) + 7.2)
		6: # Nebula: spacious blue clouds and bent current lines, no full halo.
			_organic_particles(Motion.DRIFT, p, burst, r * 0.98, tint, glint, 1.23, 38, 16)
			for i in range(5):
				var color := Color("7bd9f5") if i % 2 == 0 else Color("a18cff")
				_energy_filament(_seed(i, 5.0) * TAU + spin, 1.36 + _seed(i, 6.0) * 1.26, r * 0.44, r * (0.84 + 0.30 * _seed(i, 1.0)), 0.26 + _seed(i, 2.0) * 0.34, 0.46 + 0.59 * _seed(i, 3.0), 0.24 * sin(float(i) * 2.2), 0.14, color, glint, burst * 0.90, float(i) + 9.1)
		7: # Celestial threshold: two unequal golden and ivory currents converge.
			_organic_particles(Motion.GATHER, p, burst, r * 0.96, tint, glint, 1.80, 37, 14)
			for i in range(4):
				_energy_filament(-1.20 + float(i) * 1.42 + spin * 0.2, (1.0 if i % 2 == 0 else -1.0) * (0.76 + 0.48 * _seed(i, 5.0)), r * 1.08, r * 0.67, 0.05 + 0.05 * i, 1.52 + 0.57 * _seed(i, 6.0), 0.37, 0.13 + 0.04 * _seed(i, 2.0), tint, glint, burst * 0.92, float(i) + 10.3)


func clear() -> void:
	show_state("", 0.0)


func _charges(override_value: int, default_value: int) -> int:
	return clampi(override_value, 0, 2) if override_value >= 0 else default_value


func _initialize_mesh() -> void:
	if is_instance_valid(_instance):
		return
	_mesh = ImmediateMesh.new()
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_instance = MeshInstance3D.new()
	_instance.name = "FantasyGlyphs"
	_instance.mesh = _mesh
	_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_instance.hide()
	add_child(_instance)
	_lunar_light=OmniLight3D.new()
	_lunar_light.name="LunarSurgeLight";_lunar_light.position=Vector3(0,1.35,0)
	_lunar_light.light_color=Color("b2a5ff");_lunar_light.omni_range=3.45
	_lunar_light.shadow_enabled=false;_lunar_light.hide();add_child(_lunar_light)
	_lunar_floor=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(6.45,6.45);_lunar_floor.mesh=plane
	_lunar_floor.position=Vector3(0,FLOOR_Y+0.012,0);_lunar_floor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lunar_floor_mat=ShaderMaterial.new();_lunar_floor_mat.shader=preload("res://lunar_skill_floor.gdshader");_lunar_floor.material_override=_lunar_floor_mat
	add_child(_lunar_floor);_lunar_floor.hide()
	var image:=Image.create(128,128,false,Image.FORMAT_RGBA8)
	for yy in range(128):
		for xx in range(128):
			var uv:=Vector2(float(xx)/63.5-1.0,float(yy)/63.5-1.0)
			var r:=uv.length();var core:=exp(-r*r*18.0);var halo:=exp(-r*r*4.5)*(1.0-smoothstep(0.72,1.0,r))
			image.set_pixel(xx,yy,Color(1,1,1,clampf(core+halo*0.32,0.0,1.0)))
	var tex:=ImageTexture.create_from_image(image)
	_lunar_flare_mat=_lunar_sprite_material(tex,Color("ffe1a1"))
	_lunar_mote_mat=_lunar_sprite_material(tex,Color("b5b6ff"))
	_lunar_flare=_lunar_sprite(_lunar_flare_mat)
	for i in range(24):_lunar_motes.append(_lunar_sprite(_lunar_mote_mat))
	_lunar_palm_mat=_lunar_sprite_material(tex,Color("eae4ff"))
	for i in range(2):_lunar_palm_glows.append(_lunar_sprite(_lunar_palm_mat))
	for tint in [Color("9a75fa"),Color("ffc47c"),Color("ecf4ff")]:
		_lunar_stream_mats.append(_lunar_sprite_material(_soft_particle_texture(true),tint))
	for i in range(36):_lunar_stream_motes.append(_lunar_sprite(_lunar_stream_mats[i%3]))
	_lunar_energy_mesh=ImmediateMesh.new()
	_lunar_energy_material=StandardMaterial3D.new()
	_lunar_energy_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	_lunar_energy_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	_lunar_energy_material.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	_lunar_energy_material.vertex_color_use_as_albedo=true
	_lunar_energy_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	_lunar_energy_material.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	_lunar_energy_instance=MeshInstance3D.new();_lunar_energy_instance.name="LunarPalmPlasma"
	_lunar_energy_instance.mesh=_lunar_energy_mesh;_lunar_energy_instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lunar_energy_instance);_lunar_energy_instance.hide()
	# One reusable floor surface, one optional shield, and two particle batches.
	# All are phase-driven; no timers, spawning/deleting or screen-space passes.
	_organic_floor = MeshInstance3D.new()
	_organic_floor.name = "FlowingAstralResidue"
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(3.2, 3.2)
	_organic_floor.mesh = ground_mesh
	_organic_floor.position.y = FLOOR_Y + 0.007
	_organic_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_organic_floor_mat = ShaderMaterial.new()
	_organic_floor_mat.shader = preload("res://organic_combat_ground.gdshader")
	_organic_floor.material_override = _organic_floor_mat
	add_child(_organic_floor)
	_organic_floor.hide()
	_organic_shell = MeshInstance3D.new()
	_organic_shell.name = "ShieldMembrane"
	var globe := SphereMesh.new()
	globe.radius = 1.0
	globe.height = 2.0
	globe.radial_segments = 48
	globe.rings = 24
	_organic_shell.mesh = globe
	_organic_shell.position.y = 0.86
	_organic_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_organic_shell_mat = ShaderMaterial.new()
	_organic_shell_mat.shader = preload("res://organic_combat_shell.gdshader")
	_organic_shell.material_override = _organic_shell_mat
	add_child(_organic_shell)
	_organic_shell.hide()
	_mist = _particle_batch("AstralVeil", MIST_LIMIT, true)
	_sparks = _particle_batch("AstralEmbers", SPARK_LIMIT, false)
	_organic_light = OmniLight3D.new()
	_organic_light.name = "TransientContactLight"
	_organic_light.position = Vector3(0, 0.20, 0)
	_organic_light.shadow_enabled = false
	add_child(_organic_light)
	_organic_light.hide()
	_organic_flash_mat = _lunar_sprite_material(_soft_particle_texture(false), Color.WHITE)
	_organic_flash = _lunar_sprite(_organic_flash_mat)
	_organic_flash.name = "TransientGroundGlow"

func _lunar_sprite_material(tex:Texture2D,tint:Color)->StandardMaterial3D:
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED;mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	# Required in Godot: otherwise a one-metre billboard ignores every mote's scale.
	mat.billboard_keep_scale=true
	mat.albedo_texture=tex;mat.albedo_color=tint
	mat.emission_enabled=false
	return mat

func _lunar_sprite(mat:Material)->MeshInstance3D:
	var node:=MeshInstance3D.new();var quad:=QuadMesh.new();quad.size=Vector2(1,1);node.mesh=quad
	node.material_override=mat;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node);node.hide();return node


enum Motion { GATHER, BURST, DRIFT, ASCEND, SUSPEND, SHELL }


func _particle_batch(label: String, limit: int, cloud: bool) -> MultiMeshInstance3D:
	var batch := MultiMeshInstance3D.new()
	batch.name = label
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multi.mesh = quad
	multi.instance_count = limit
	multi.visible_instance_count = 0
	batch.multimesh = multi
	batch.custom_aabb = AABB(Vector3(-4.4, -0.12, -4.4), Vector3(8.8, 4.4, 8.8))
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _lunar_sprite_material(_soft_particle_texture(cloud), Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	batch.material_override = mat
	add_child(batch)
	batch.hide()
	return batch


func _soft_particle_texture(cloud: bool) -> Texture2D:
	var bitmap := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	# A soft, irregular luminance mask, not a geometric decal or sprite asset.
	for yy in range(96):
		for xx in range(96):
			var uv := Vector2(float(xx) / 47.5 - 1.0, float(yy) / 47.5 - 1.0)
			var radial := uv.length()
			var azimuth := atan2(uv.y, uv.x)
			# Irregular domain warp prevents the fine nebula mask from reading as
			# a repeating dot lattice at close laboratory distances.
			var bent:=uv+Vector2(0.17*sin(uv.y*5.1+uv.x*1.7),0.15*sin(uv.x*4.9-uv.y*2.3))
			var turbulent := 0.72 + 0.12*sin(bent.x*10.7+bent.y*7.8+radial*3.2) + 0.065*sin(bent.x*17.1-bent.y*13.4+azimuth) + 0.04*cos(bent.y*8.2-bent.x*3.3)
			var opacity: float
			if cloud:
				var warped := radial * (1.0 + 0.15 * sin(azimuth * 3.0 + radial * 5.2) + 0.08 * sin(azimuth * 6.0 - radial * 4.7))
				opacity = exp(-warped * warped * 3.7) * turbulent * (1.0 - smoothstep(0.59, 0.99, radial))
			else:
				var core := exp(-uv.x * uv.x * 21.0 - uv.y * uv.y * 13.8)
				var halo := exp(-uv.x * uv.x * 5.2 - uv.y * uv.y * 3.0) * 0.29
				opacity = (core + halo) * (1.0 - smoothstep(0.62, 1.0, radial))
			bitmap.set_pixel(xx, yy, Color(1, 1, 1, clampf(opacity, 0.0, 1.0)))
	return ImageTexture.create_from_image(bitmap)


func _ground_flow(p: float, strength: float, radius: float, tint: Color, glint: Color, opening: float, mode: float) -> void:
	_organic_floor.scale = Vector3(maxf(0.20, radius), 1.0, maxf(0.20, radius))
	_organic_floor_mat.set_shader_parameter("phase", p)
	_organic_floor_mat.set_shader_parameter("intensity", clampf(strength, 0.0, 1.0))
	_organic_floor_mat.set_shader_parameter("tint", tint)
	_organic_floor_mat.set_shader_parameter("glint", glint)
	_organic_floor_mat.set_shader_parameter("opening", clampf(opening, 0.0, 1.0))
	_organic_floor_mat.set_shader_parameter("flow_mode", mode)
	_organic_floor.visible = strength > 0.015


func _shield_veil(p: float, strength: float, radius: float, tint: Color, glint: Color, cohesion: float) -> void:
	_organic_shell.scale = Vector3(radius, 0.80, radius)
	_organic_shell_mat.set_shader_parameter("phase", p)
	_organic_shell_mat.set_shader_parameter("intensity", clampf(strength, 0.0, 1.0))
	_organic_shell_mat.set_shader_parameter("tint", tint)
	_organic_shell_mat.set_shader_parameter("glint", glint)
	_organic_shell_mat.set_shader_parameter("cohesion", cohesion)
	_organic_shell.visible = strength > 0.025


func _contact_light(phase: float, radius: float, tint: Color, peak_strength: float) -> void:
	# A finite luminous peak lights the local floor/clothing. No global exposure
	# change and never the full duration of an effect.
	var peak := exp(-pow((phase - 0.48) / 0.145, 2.0)) * peak_strength
	if peak < 0.045:
		return
	_organic_light.light_color = tint
	_organic_light.omni_range = 1.25 + radius * 1.15
	_organic_light.light_energy = peak * 0.85
	_organic_light.show()
	_organic_flash.position = Vector3(0, 0.09, 0)
	_organic_flash.scale = Vector3.ONE * (radius * (0.46 + peak * 0.68))
	_organic_flash_mat.albedo_color = _ink(tint.lerp(Color.WHITE, 0.45), peak * 0.33)
	_organic_flash.show()


func _seed(i: int, channel: float) -> float:
	return fposmod(sin(float(i + 1) * 37.71 + channel * 79.93) * 43758.5453, 1.0)


func _organic_particles(profile: int, p: float, strength: float, radius: float, tint: Color, glint: Color, height: float, count: int, clouds: int) -> void:
	_particles_for(_mist, profile, p, strength, radius, tint, glint, height, mini(clouds, MIST_LIMIT), true)
	_particles_for(_sparks, profile, p, strength, radius, tint, glint, height, mini(count, SPARK_LIMIT), false)


func _particles_for(batch: MultiMeshInstance3D, profile: int, p: float, strength: float, radius: float, tint: Color, glint: Color, height: float, count: int, cloud: bool) -> void:
	var multi := batch.multimesh
	multi.visible_instance_count = count
	batch.visible = count > 0 and strength > 0.02
	if not batch.visible:
		return
	for i in range(count):
		# Stable seeds make scrubbing/replay reproducible; different ages, radii
		# and pitches avoid the old chain of equally spaced rotating diamonds.
		var seed := i + (23 if cloud else 0)
		var s := _seed(seed, 0.0)
		var t := _seed(seed, 1.0)
		var u := _seed(seed, 2.0)
		var age := fposmod(s + p * (0.79 + 0.27 * t), 1.0)
		var a := TAU * t + (p * TAU * (0.34 + 0.42 * u) if profile != Motion.SUSPEND else 0.0)
		var dist := radius * (0.73 + s * 0.40)
		var y := 0.16 + height * u
		var life := sin(PI * age)
		match profile:
			Motion.GATHER:
				dist = radius * lerpf(1.12 + 0.18 * t, 0.58, age)
				y = 0.10 + height * age * (0.45 + 0.55 * u)
			Motion.BURST:
				age = clampf((p - s * 0.16) / 0.84, 0.0, 1.0)
				dist = radius * (0.40 + _smooth(age) * (0.68 + t * 0.31))
				y = 0.08 + height * (0.15 + 0.85 * u) * sin(PI * pow(age, 0.70))
				life = pow(maxf(0.0, sin(PI * age)), 0.63)
			Motion.ASCEND:
				y = 0.08 + height * age
				dist = radius * (0.76 + 0.12 * sin(age * TAU + t * 5.0) + u * 0.18)
			Motion.SUSPEND:
				dist = radius * (0.82 + s * 0.25)
				life = 0.66 + 0.23 * sin(TAU * p + s * 6.0)
			Motion.SHELL:
				y = 0.30 + height * u
				dist = radius * (0.80 + 0.16 * sin(PI * u))
			_:
				y = 0.19 + height * fposmod(age * 0.65 + u * 0.38, 1.0)
		# Smoke and embers use different scales and opacity, and keep most
		# coverage around the outer half of the silhouette, not across the face.
		if cloud:
			dist = maxf(dist, radius * 0.66)
			y = minf(y, 0.20 + height * 0.69)
		var size := ((0.36 + 0.32 * u) if cloud else (0.065 + 0.072 * u)) * (0.64 + 0.36 * life)
		var opacity := strength * life * (0.14 + 0.07 * t if cloud else 0.53 + 0.33 * t)
		var particle_color := tint.lerp(glint, t * (0.32 if cloud else 0.72))
		particle_color.a = clampf(opacity, 0.0, 1.0)
		var local_position := _radial(a + 0.16 * sin(age * TAU * 1.3 + u * 2.0), dist, y)
		var basis := Basis.from_scale(Vector3(size, size * (0.85 + u * 0.88), size))
		multi.set_instance_transform(i, Transform3D(basis, local_position))
		multi.set_instance_color(i, particle_color)


func _filament_point(t: float, seed: float, start: float, sweep: float, r0: float, r1: float, h0: float, h1: float, bend: float) -> Vector3:
	var bulb := sin(PI * t)
	var angle := start + sweep * t + 0.12 * sin(t * TAU * 1.7 + seed * 2.0) * bulb
	var radius := lerpf(r0, r1, t) + (0.057 * sin(t * TAU * 1.4 + seed) + 0.018 * sin(t * TAU * 2.7 + seed * 1.8)) * bulb
	var h := lerpf(h0, h1, t) + bend * bulb + sin(t * TAU * 1.1 + seed) * 0.023 * bulb
	return _radial(angle, maxf(0.05, radius), h)


func _energy_filament(start: float, sweep: float, r0: float, r1: float, h0: float, h1: float, bend: float, width: float, tint: Color, glint: Color, opacity: float, seed: float) -> void:
	# Smooth, tapered 3D ribbon with a transparent halo on each edge. Its
	# radius, pitch, width and density vary continuously along the path.
	if opacity < 0.014:
		return
	var count := 28
	var previous := PackedVector3Array()
	var previous_colors := PackedColorArray()
	var last_side := Vector3.ZERO
	var camera_normal := Vector3(0.45, 0.68, 0.57).normalized()
	var camera := get_viewport().get_camera_3d()
	if is_instance_valid(camera):
		camera_normal = (global_transform.basis.inverse() * camera.global_transform.basis.z).normalized()
	for i in range(count + 1):
		var t := float(i) / float(count)
		var p := _filament_point(t, seed, start, sweep, r0, r1, h0, h1, bend)
		var tangent := _filament_point(minf(1.0, t + 0.025), seed, start, sweep, r0, r1, h0, h1, bend) - _filament_point(maxf(0.0, t - 0.025), seed, start, sweep, r0, r1, h0, h1, bend)
		var normal := Vector3.UP if maxf(h0, h1) + absf(bend) < 0.35 else camera_normal
		var side := tangent.cross(normal).normalized()
		if side.length_squared() < 0.01:
			side = last_side if last_side.length_squared() > 0.01 else tangent.cross(Vector3.BACK).normalized()
		if i > 0:
			if side.dot(last_side) < 0.0:
				side = -side
			side = last_side.lerp(side, 0.58).normalized()
		last_side = side
		var end_fade := pow(maxf(0.0, sin(PI * t)), 0.55)
		var density := opacity * end_fade * (0.60 + 0.40 * (0.5 + 0.5 * sin(t * TAU * 2.3 + seed * 3.4)))
		var w := width * (0.12 + 0.88 * end_fade) * (0.84 + 0.16 * sin(t * TAU * 1.2 + seed))
		var points := PackedVector3Array([p - side * w, p - side * w * 0.42, p - side * w * 0.13, p, p + side * w * 0.13, p + side * w * 0.42, p + side * w])
		var colors := PackedColorArray([_ink(tint, 0.0), _ink(tint, density * 0.20), _ink(tint.lerp(glint, 0.48), density * 0.59), _ink(tint.lerp(glint, 0.88), density * 0.96), _ink(tint.lerp(glint, 0.48), density * 0.59), _ink(tint, density * 0.20), _ink(tint, 0.0)])
		if i > 0:
			for lane in range(6):
				_quad_gradient(previous[lane], previous[lane + 1], points[lane + 1], points[lane], previous_colors[lane], previous_colors[lane + 1], colors[lane + 1], colors[lane])
		previous = points
		previous_colors = colors


func _quad_gradient(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	_vertex(a, ca); _vertex(b, cb); _vertex(c, cc)
	_vertex(a, ca); _vertex(c, cc); _vertex(d, cd)


func _vertex(point: Vector3, color: Color) -> void:
	_mesh.surface_set_color(color)
	_mesh.surface_add_vertex(point)

func _update_lunar_glow(p: float) -> void:
	var opacity := minf(smoothstep(0.0, 0.13, p), 1.0 - smoothstep(0.83, 1.0, p))
	var burst := exp(-pow((p - 0.60) / 0.055, 2.0))
	var charge := smoothstep(0.08, 0.54, p)
	var wave := smoothstep(0.59, 0.95, p)
	_lunar_floor.show()
	_lunar_floor_mat.set_shader_parameter("phase", p)
	_lunar_floor_mat.set_shader_parameter("opacity", opacity)
	# The single diffuse flare catches the lower body and terrain, not the face.
	_lunar_flare.position = Vector3(0, 0.34, -0.12)
	_lunar_flare.scale = Vector3.ONE * (0.34 + 1.08 * burst)
	_lunar_flare_mat.albedo_color = Color(1.0, 0.72, 0.32, opacity * (0.10 * charge + 0.22 * burst))
	_lunar_flare.visible = charge > 0.03
	_lunar_mote_mat.albedo_color = Color(0.62, 0.50, 1.0, opacity * 0.64)
	for i in range(_lunar_motes.size()):
		var seed := _seed(i, 0.0)
		var jitter := _seed(i, 1.0)
		var age := fposmod(seed + p * (0.56 + 0.34 * jitter), 1.0)
		var angle := TAU * jitter + p * (1.7 + 2.5 * _seed(i, 2.0))
		var life := sin(PI * age)
		var r := lerpf(1.88, 0.77 + 0.26 * seed, charge) + wave * (1.08 + 0.80 * _seed(i, 3.0))
		var h := 0.12 + 1.55 * age * (0.63 + 0.37 * _seed(i, 4.0))
		h += wave * (0.60 * life - 0.37 * age)
		var node := _lunar_motes[i]
		node.position = _radial(angle + 0.25 * sin(age * TAU), r, h)
		node.scale = Vector3.ONE * ((0.038 + 0.086 * jitter + 0.027 * burst) * (0.23 + 0.77 * life))
		node.show()


# A palm-space source is shared by gameplay, the lab and the skill preview.
# Only visual coordinates are sampled; no bone, target or combat state is changed.
func _lunar_bone(name: String, fallback: Vector3) -> Vector3:
	if not is_instance_valid(_lunar_rig):return fallback
	var id := _lunar_rig.find_bone(name)
	if id < 0:return fallback
	return to_local(_lunar_rig.to_global(_lunar_rig.get_bone_global_pose(id).origin))


func _lunar_stream_point(origin: Vector3, axis: Vector3, side: Vector3, up: Vector3, t: float, length: float, spread: float, seed: float, phase: float) -> Vector3:
	var bloom := pow(t,0.74)
	var twist := seed*TAU+t*4.6+phase*15.0
	var curl := sin(t*9.0+seed*7.0-phase*19.0)*0.10*sin(t*PI)
	return origin+axis*(length*t)+side*(cos(twist)*spread*bloom+curl)+up*(sin(twist)*spread*bloom*0.77+0.24*t*t)

func _lunar_energy_vertex(point:Vector3,color:Color)->void:
	_lunar_energy_mesh.surface_set_color(color);_lunar_energy_mesh.surface_add_vertex(point)

func _lunar_energy_quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,ca:Color,cb:Color,cc:Color,cd:Color)->void:
	_lunar_energy_vertex(a,ca);_lunar_energy_vertex(b,cb);_lunar_energy_vertex(c,cc)
	_lunar_energy_vertex(a,ca);_lunar_energy_vertex(c,cc);_lunar_energy_vertex(d,cd)


func _lunar_stream(origin: Vector3, axis: Vector3, length: float, spread: float, width: float, tint: Color, strength: float, seed: float, phase: float) -> void:
	if strength<0.012:return
	var side:=axis.cross(Vector3.UP).normalized()
	if side.length_squared()<0.01:side=Vector3.RIGHT
	var up:=side.cross(axis).normalized()
	var normal:=Vector3(0.45,0.68,0.57).normalized()
	var camera:=get_viewport().get_camera_3d()
	if is_instance_valid(camera):normal=(global_basis.inverse()*camera.global_basis.z).normalized()
	var previous:=PackedVector3Array();var previous_colors:=PackedColorArray()
	for i in range(29):
		var t:=float(i)/28.0
		var center:=_lunar_stream_point(origin,axis,side,up,t,length,spread,seed,phase)
		var tangent:=_lunar_stream_point(origin,axis,side,up,minf(t+0.035,1.0),length,spread,seed,phase)-_lunar_stream_point(origin,axis,side,up,maxf(t-0.035,0.0),length,spread,seed,phase)
		var cross:=tangent.cross(normal).normalized()
		if cross.length_squared()<0.01:cross=side
		var taper:=1.0-smoothstep(0.63,1.0,t)
		var veil:=strength*taper*(0.34+0.66*smoothstep(0.0,0.13,t))*(0.84+0.16*sin(t*19.0+seed*7.0+phase*31.0))
		var w:=width*(0.48+0.52*sin(t*PI))*taper*(0.78+0.22*sin(t*13.0+seed*8.0))
		var points:=PackedVector3Array([center-cross*w,center-cross*w*0.38,center,center+cross*w*0.38,center+cross*w])
		# Preserve saturated plasma sheaths against light paving instead of letting
		# overlapping additive ribbons cancel complementary hues into grey-white.
		var core_highlight:=Color("ffd06b") if tint.r>tint.b else Color("b985ff")
		var colors:=PackedColorArray([_ink(tint,0.0),_ink(tint,veil*0.48),_ink(tint.lerp(core_highlight,0.16),veil*0.72),_ink(tint,veil*0.48),_ink(tint,0.0)])
		if i>0:
			for lane in range(4):_lunar_energy_quad(previous[lane],previous[lane+1],points[lane+1],points[lane],previous_colors[lane],previous_colors[lane+1],colors[lane+1],colors[lane])
		previous=points;previous_colors=colors


func _lunar_palm_energy(p: float) -> void:
	var charge:=smoothstep(0.10,0.21,p)*(1.0-smoothstep(0.34,0.53,p))
	var carry:=0.42*smoothstep(0.20,0.30,p)*(1.0-smoothstep(0.54,0.60,p))
	var palm_charge:=maxf(charge,carry)
	var ignition:=exp(-pow((p-0.265)/0.052,2.0))
	var release:=smoothstep(0.535,0.593,p)*(1.0-smoothstep(0.645,0.83,p))
	var strength:=maxf(palm_charge,release)
	if strength<0.026:return
	var left:=_lunar_bone("LeftHand",Vector3(-0.28,1.20,0.35))
	var right:=_lunar_bone("RightHand",Vector3(0.28,1.20,0.35))
	var left_dir:=(left-_lunar_bone("LeftForeArm",left-Vector3.BACK*0.20)).normalized()
	var right_dir:=(right-_lunar_bone("RightForeArm",right-Vector3.BACK*0.20)).normalized()
	left+=left_dir*0.065;right+=right_dir*0.065
	var lead:=left if left.z>right.z else right
	var lead_dir:=left_dir if left.z>right.z else right_dir
	var axis:=(Vector3.BACK*0.85+Vector3(lead_dir.x,0.0,lead_dir.z)*0.35+Vector3.UP*0.12).normalized()
	var charge_palette:Array[Color]=[Color("6a24ff"),Color("ffa024"),Color("8c32ff"),Color("ffba42")]
	var release_sheaths:Array[Color]=[Color("5b1fff"),Color("7b26ff"),Color("461ee8"),Color("8e2eff"),Color("6822ff"),Color("4f28f0")]
	var gold_accent:=Color("ff9d1c")
	_lunar_energy_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_lunar_energy_material)
	var bridge_warmth:=clampf(carry*1.4*(1.0-release),0.0,1.0)
	_lunar_palm_mat.albedo_color=Color(0.76,0.58,1.0,1.0).lerp(Color(1.0,0.76,0.42,1.0),bridge_warmth*0.42)
	_lunar_palm_mat.albedo_color.a=minf(0.84,palm_charge*0.72+release*0.74+ignition*0.14)
	for i in range(2):
		var palm:=left if i==0 else right
		var glow:=_lunar_palm_glows[i]
		glow.position=palm;glow.scale=Vector3.ONE*(0.25+palm_charge*0.20+ignition*0.18+release*0.22);glow.show()
		var side_sign:=-1.0 if i==0 else 1.0
		for j in range(4):
			var seed:=float(i*4+j)*0.137
			# Sweep gathering wisps forward and outward below chin level across any
			# heading, then hold vivid violet-gold palm embers until release.
			var rise:=(Vector3.UP*0.72+Vector3.BACK*0.60+Vector3.RIGHT*(side_sign*0.36)+Vector3(cos(seed*TAU),0.0,sin(seed*TAU))*0.24).normalized()
			var reach:=smoothstep(0.22,0.85,charge)
			_lunar_stream(palm,rise,lerpf(0.24,0.46+ignition*0.36,reach),lerpf(0.065,0.16+ignition*0.09,reach),lerpf(0.058,0.084,reach),charge_palette[j%4],palm_charge*0.92,seed,p)
	# Spatially separated royal-violet sheaths and outer-braided golden arcs avoid
	# additive R+G+B pastel cancellation over grey Sanctuary stone.
	if release>0.015:
		var travel:=smoothstep(0.55,0.70,p)
		for i in range(6):
			var seed:=_seed(i,22.6)
			_lunar_stream(lead,axis,(1.14+travel*2.44)*(0.72+seed*0.36),0.26+travel*(0.48+seed*0.34),0.132+seed*0.058,release_sheaths[i],release*(0.66+seed*0.16),seed,p)
		for i in range(2):
			var seed:=_seed(i+6,29.4)
			var braid_origin:=lead+Vector3((-1.0 if i==0 else 1.0)*0.09,0.04*(1.0 if i==0 else -1.0),0.0)
			_lunar_stream(braid_origin,axis,(1.06+travel*2.32)*(0.74+seed*0.28),0.32+travel*(0.42+seed*0.22),0.076+seed*0.030,gold_accent,release*(0.84+seed*0.12),seed+0.47,p)
	_lunar_energy_mesh.surface_end();_lunar_energy_instance.show()
	var side:=axis.cross(Vector3.UP).normalized()
	var up:=side.cross(axis).normalized()
	for i in range(_lunar_stream_motes.size()):
		var seed:=_seed(i,34.0)
		var age:=fposmod(p*9.6+seed,1.0)
		var mote:=_lunar_stream_motes[i]
		var fade:=sin(age*PI)*strength
		var origin:=left if i%2==0 else right
		if release>palm_charge:
			mote.position=_lunar_stream_point(lead,axis,side,up,age,1.25+smoothstep(0.55,0.70,p)*2.3,0.45+seed*0.52,seed,p)
		else:
			mote.position=origin+Vector3(cos(age*TAU+seed*TAU)*0.27,age*(0.18+charge*(0.28+ignition*0.68)),sin(age*TAU+seed*TAU)*0.23+age*charge*0.24)
		mote.scale=Vector3.ONE*((0.11+seed*0.24)*fade)
		mote.visible=fade>0.07
	var mote_tints:Array[Color]=[Color("7d52ff"),Color("ffb04a"),Color("9f78ff")]
	for i in range(3):
		var color:=mote_tints[i];color.a=strength*(0.66 if i==1 else 0.56)
		_lunar_stream_mats[i].albedo_color=color
	_lunar_light.position=lead if release>palm_charge else (left+right)*0.5
	_lunar_light.light_color=Color("ffcf9c") if release>palm_charge else Color("b5a0ff")
	# Keep the V8 lighting ceiling so the bright plasma does not bleach skin,
	# armor or the environment; the visible filaments carry the extra energy.
	_lunar_light.light_energy=minf(1.8,_lunar_light.light_energy+charge*0.55+ignition*0.7+release*0.85)


# Original three-act invocation, locked to the supplied 7.2-second clip.
# The visual arc is an inward draw, a single luminous release, and drifting ash.
# No permanent sigil, rigid crown, or across-the-face strobe is required.
func _lunar_skill(p: float) -> void:
	_lunar_palm_energy(p)
	var alpha := minf(smoothstep(0.0, 0.13, p), 1.0 - smoothstep(0.83, 1.0, p))
	var charge := smoothstep(0.08, 0.54, p)
	var burst := exp(-pow((p - 0.60) / 0.065, 2.0))
	var wave := smoothstep(0.56, 0.94, p)
	var dusk := Color("8864ed")
	var moon := Color("d9e9ff")
	var amber := Color("f8ce83")
	var opening := 1.0 - wave
	for i in range(4):
		var a := TAU * _seed(i, 7.0) + p * 2.10
		var r0 := lerpf(1.80, 1.13, charge) + wave * (0.58 + _seed(i, 1.0) * 0.42)
		var r1 := lerpf(0.97, 0.72 + 0.15 * _seed(i, 2.0), charge) + wave * (0.82 + _seed(i, 3.0) * 0.65)
		var h0 := 0.07 + 0.08 * _seed(i, 5.0)
		var h1 := 0.40 + charge * (0.54 + 0.34 * _seed(i, 6.0)) - wave * 0.37
		var tint := dusk if i % 3 != 0 else amber
		_energy_filament(a, 0.76 + _seed(i, 4.0) * 1.42, r0, r1, h0, h1, 0.11 + 0.34 * charge * opening, 0.055 + 0.054 * charge, tint, moon, maxf(0.018, alpha * opening * (0.61 + 0.20 * charge)), float(i) + 16.0)
	if p < 0.57:
		_organic_particles(Motion.GATHER, p, alpha * (0.45 + 0.45 * charge), 1.48 - 0.39 * charge, dusk, moon, 1.04, 18, 11)
	else:
		var release := clampf((p - 0.56) / 0.43, 0.0, 1.0)
		_organic_particles(Motion.BURST, release, alpha * (0.72 + 0.25 * burst), 1.82 + 0.74 * wave, dusk, moon, 1.42, 32, 13)
	# Broad, curved, asymmetric pulses rather than concentric geometric loops.
	if burst > 0.04 or wave > 0.01:
		for i in range(6):
			var seed := _seed(i, 9.0)
			var angle := TAU * _seed(i, 3.0) + wave * 0.66
			var fade := alpha * (0.45 * burst + 0.72 * pow(maxf(0.0, 1.0 - wave), 1.6))
			var r0 := 0.55 + wave * (1.13 + 0.31 * seed)
			var r1 := 1.35 + wave * (1.48 + 0.39 * _seed(i, 5.0))
			_energy_filament(angle, (0.46 + 0.72 * seed) * (1.0 if i % 2 == 0 else -1.0), r0, r1, 0.35 + 0.67 * burst * seed, 0.08 + 0.28 * burst * seed, 0.16 + 0.26 * burst, 0.055 + 0.08 * burst, dusk if i % 2 == 0 else amber, moon, fade, float(i) + 20.0)


func _soul(strength: float, p: float, gathering: bool) -> void:
	var radius := 0.87
	var intensity := 0.39 + 0.52 * strength
	_ground_flow(p, intensity, radius, GOLD, IVORY, 0.37 - 0.25 * strength, 0.0)
	_organic_particles(Motion.GATHER if gathering else Motion.ASCEND, p, intensity, radius, GOLD, IVORY, 1.28, 28, 11)
	for i in range(3):
		var a := _seed(i, 1.0) * TAU + p * 1.4
		_energy_filament(a, 0.82 + 0.78 * _seed(i, 0.0), radius * 1.12, radius * 0.62, 0.13, 0.60 + 0.44 * _seed(i, 3.0), 0.27, 0.088, GOLD, IVORY, intensity * 0.78, float(i) + 0.4)


func _release(p: float) -> void:
	var progress := _smooth(p)
	var strength := 1.0 - progress
	var radius := lerpf(0.62, 1.43, progress)
	_ground_flow(p, strength, radius, GOLD, IVORY, progress, 1.0)
	_contact_light(p, radius, GOLD, 0.73)
	_organic_particles(Motion.BURST, p, strength, 1.32, GOLD, IVORY, 1.20, 33, 15)
	for i in range(5):
		var a := TAU * _seed(i, 2.0) + 0.28 * progress
		_energy_filament(a, 0.55 + 0.9 * _seed(i, 5.0), radius * 0.39, radius * (0.97 + 0.14 * _seed(i, 4.0)), 0.12, 0.07 + 0.26 * _seed(i, 1.0) * strength, 0.35 * strength * _seed(i, 3.0), 0.064 + 0.072 * strength, GOLD, IVORY, maxf(0.015, strength * 0.84), float(i) + 2.3)


func _seal_bloom(p: float) -> void:
	var opening := _smooth(p)
	var strength := maxf(0.021, pow(maxf(0.0, sin(PI * p)), 0.72))
	var vivid := Color("ab78f7")
	var gleam := Color("edd5ff")
	var radius := 0.60 + 0.78 * opening
	_ground_flow(p, strength, radius, vivid, gleam, opening, 1.0)
	_contact_light(p, radius, vivid, 0.90)
	_organic_particles(Motion.BURST, p, strength, 1.47, vivid, gleam, 1.48, 38, 16)
	for i in range(6):
		var seed := _seed(i, 3.0)
		var a := TAU * _seed(i, 5.0) + p * 0.85
		_energy_filament(a, 0.52 + 0.93 * seed, radius * 0.34, radius * (0.83 + 0.23 * seed), 0.10 + 0.23 * _seed(i, 4.0), 0.12 + strength * 0.48 * _seed(i, 1.0), 0.20 + 0.48 * strength * seed, 0.09 + 0.052 * strength, vivid, gleam, strength * 0.88, float(i) + 3.0)


func _shield(strength: float, p: float, charges: int, dissolving: bool, recharging: bool = false) -> void:
	var a := clampf(strength * 0.90, 0.05, 0.90)
	var radius := 0.92 + 0.10 * (1.0 - strength)
	var base_tint := Color("b9eea0") if recharging else CYAN if charges > 0 else INDIGO
	var bright_tint := Color("e0ffd2") if recharging else ICE if charges > 0 else LILAC
	var cohesion := float(charges) / 2.0
	var shell_strength := a * (0.38 + 0.62 * cohesion)
	if dissolving:
		shell_strength *= 0.58 + 0.42 * (1.0 - p)
	_ground_flow(p, shell_strength * 0.95, radius, base_tint, bright_tint, 0.57, 2.0)
	_shield_veil(p, shell_strength, radius, base_tint, bright_tint, cohesion)
	_organic_particles(Motion.SHELL, p, shell_strength, radius, base_tint, bright_tint, 0.91, 18 if charges > 0 else 7, 8 if charges > 0 else 3)
	# The surface has a few curved specular currents, not a cage of edges.
	for i in range(3 if charges >= 2 else 2 if charges == 1 else 1):
		var angle := TAU * _seed(i, 1.0) + p * 0.75
		_energy_filament(angle, 0.88 + 0.76 * _seed(i, 2.0), radius * 0.95, radius * 0.81, 0.27 + 0.11 * _seed(i, 0.0), 0.93 + 0.37 * _seed(i, 3.0), 0.19, 0.075, base_tint, bright_tint, maxf(0.015, shell_strength * 0.62), float(i) + 6.0)
	# Preserve two stable, independently readable charges as small floor pips.
	for i in range(2):
		var angle := -PI * 0.25 + float(i) * PI * 0.50
		var point := _radial(angle, radius * 1.13, FLOOR_Y + 0.028)
		_charge_pip(point, 0.082, bright_tint if i < charges else base_tint, maxf(0.34, a), i < charges)


func _charge_pip(center: Vector3, radius: float, tint: Color, alpha: float, filled: bool) -> void:
	# A deliberate small status symbol, not part of the energy geometry.
	for i in range(24):
		var a := TAU * float(i) / 24.0
		var b := TAU * float(i + 1) / 24.0
		var d1 := Vector3(cos(a), 0, sin(a))
		var d2 := Vector3(cos(b), 0, sin(b))
		var outer1 := center + d1 * radius * 1.55
		var outer2 := center + d2 * radius * 1.55
		var middle1 := center + d1 * radius * 0.75
		var middle2 := center + d2 * radius * 0.75
		var inner1 := center + d1 * radius * 0.40
		var inner2 := center + d2 * radius * 0.40
		var clear_color := _ink(tint, 0.0)
		var edge_color := _ink(tint, alpha * 0.88)
		_quad_gradient(middle1, outer1, outer2, middle2, edge_color, clear_color, clear_color, edge_color)
		_quad_gradient(inner1, middle1, middle2, inner2, _ink(tint, alpha if filled else 0.0), edge_color, edge_color, _ink(tint, alpha if filled else 0.0))
		if filled:
			_triangle(center, inner1, inner2, _ink(tint.lerp(Color.WHITE, 0.45), alpha))


func _guard_ripple(p: float, tint: Color) -> void:
	var opening := _smooth(p)
	var strength := 1.0 - opening
	var radius := 0.82 + 0.40 * opening
	_contact_light(p, radius, tint, 0.45)
	_organic_particles(Motion.BURST, p, strength * 0.88, radius, tint, ICE, 1.13, 26, 11)
	for i in range(3):
		var angle := TAU * _seed(i, 3.0) + 0.12 * p
		_energy_filament(angle, 1.19 + _seed(i, 1.0) * 0.73, radius * 0.89, radius * 1.10, 0.36 + 0.43 * _seed(i, 2.0), 0.20 + 0.56 * _seed(i, 0.0), 0.20 * strength, 0.09, tint, ICE, strength, float(i) + 9.1)


func _guard_confirmation_flash(p: float) -> void:
	if p >= 0.56:
		return
	var f := 1.0 - _smooth(p / 0.56)
	var radius := 0.91 + 0.20 * (p / 0.56)
	for i in range(2):
		_energy_filament(TAU * _seed(i, 1.0), 0.83 + 0.41 * _seed(i, 2.0), radius, radius * 1.09, 0.48, 0.72, 0.18, 0.095, CYAN, ICE, 0.76 * f, float(i) + 11.1)


func _time_exit_flash(p: float, frozen: bool) -> void:
	var amp := maxf(0.0, sin(PI * p))
	var tint := LILAC if frozen else ICE
	var radius := 0.70 + 0.70 * _smooth(p)
	for i in range(3):
		_energy_filament(TAU * _seed(i, 1.0) + p * 0.4, 0.51 + 0.90 * _seed(i, 2.0), radius * 0.69, radius * 1.15, 0.10, 0.18 + 0.41 * _seed(i, 3.0), 0.26 * amp, 0.07, tint, PEARL, amp * 0.64, float(i) + 13.0)


func _time(strength: float, p: float, expansion: float, frozen: bool = false, opacity_scale: float = 1.0) -> void:
	var radius := 0.99 + expansion
	var alpha := clampf(strength * opacity_scale * 0.90, 0.0, 0.90)
	var primary := VIOLET if frozen else CYAN
	var secondary := LILAC if frozen else ICE
	var turn := 0.0 if frozen else p * 1.28
	_ground_flow(p, alpha, radius, primary, secondary, 0.60, 3.0 if frozen else 2.0)
	_organic_particles(Motion.SUSPEND if frozen else Motion.DRIFT, p, alpha, radius, primary, secondary, 1.25, 28, 13)
	# Moving cyan wakes indicate a slow field. The violet field has still,
	# vertically suspended flickering currents and sparse motes instead.
	for i in range(4):
		var a := TAU * _seed(i, 1.0) + turn
		var r0 := radius * (0.76 + 0.18 * _seed(i, 3.0))
		var r1 := radius * (0.86 + 0.17 * _seed(i, 4.0))
		var h0 := 0.20 + 0.24 * _seed(i, 5.0)
		var h1 := 0.91 + 0.26 * _seed(i, 2.0) if frozen else 0.40 + 0.31 * _seed(i, 2.0)
		_energy_filament(a, 0.30 + 0.48 * _seed(i, 0.0) if frozen else 0.92 + 0.81 * _seed(i, 0.0), r0, r1, h0, h1, 0.12 + 0.14 * _seed(i, 6.0), 0.080 if frozen else 0.11, primary, secondary, maxf(0.015, alpha * 0.80), float(i) + 14.1)


func _reaction(p: float) -> void:
	var alpha := 1.0 - _smooth(p)
	var radius := 0.57 + 0.63 * _smooth(p)
	_ground_flow(p, alpha * 0.79, radius, VIOLET, PEARL, p, 1.0)
	_contact_light(p, radius, LILAC, 0.32)
	_organic_particles(Motion.BURST, p, alpha, radius, VIOLET, PEARL, 0.97, 25, 8)
	for i in range(3):
		_energy_filament(TAU * _seed(i, 1.0), 0.42 + 0.73 * _seed(i, 2.0), radius * 0.62, radius, 0.34 + _seed(i, 3.0) * 0.31, 0.11 + 0.28 * _seed(i, 4.0), 0.14 * alpha, 0.065, VIOLET, PEARL, maxf(0.015, alpha), float(i) + 12.0)


func _fade(p: float, restoring: bool) -> void:
	var intensity := _smooth(p) if restoring else 1.0 - _smooth(p)
	var palette := GOLD if restoring else LILAC
	var accent := IVORY if restoring else PEARL
	var a := maxf(0.021, intensity)
	var radius := 0.74 + 0.28 * (1.0 - intensity)
	_ground_flow(p, a, radius, palette, accent, 0.22 if restoring else p, 0.0 if restoring else 1.0)
	_organic_particles(Motion.GATHER if restoring else Motion.BURST, p, a, radius, palette, accent, 1.12, 24, 10)
	for i in range(3):
		_energy_filament(TAU * _seed(i, 3.0) + p * 0.85, 0.84 + _seed(i, 2.0), radius * (1.0 if restoring else 0.56), radius * (0.56 if restoring else 1.09), 0.12, 0.37 + 0.54 * _seed(i, 4.0), 0.18, 0.075, palette, accent, maxf(0.015, a * 0.77), float(i) + 17.0)




func _triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	_mesh.surface_set_color(tint)
	_mesh.surface_add_vertex(a)
	_mesh.surface_set_color(tint)
	_mesh.surface_add_vertex(b)
	_mesh.surface_set_color(tint)
	_mesh.surface_add_vertex(c)


func _radial(angle: float, radius: float, height: float) -> Vector3:
	return Vector3(cos(angle) * radius, height, sin(angle) * radius)


func _ink(tint: Color, alpha: float) -> Color:
	var result := tint
	result.a = clampf(alpha, 0.0, 1.0)
	return result


func _smooth(p: float) -> float:
	return p * p * (3.0 - 2.0 * p)
