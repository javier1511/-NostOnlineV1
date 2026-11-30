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
# Original arcade-only spell accents. These are decorative geometry around
# the avatar, not physical attack sequences or game-state changes.
const IMPACTS := {
	"class_impact/lumen_spark": {"mode":0,"color":Color("f8ca72"),"glint":Color("fff0bb"),"radius":0.65},
	"class_impact/prism_ripple": {"mode":1,"color":Color("70dee6"),"glint":Color("e4ffed"),"radius":0.90},
	"class_impact/moon_shards": {"mode":2,"color":Color("b8b4f7"),"glint":Color("f6e9ff"),"radius":0.82},
	"class_impact/eclipse_flower": {"mode":3,"color":Color("e1a064"),"glint":Color("fff0bb"),"radius":1.15},
	"class_impact/aurora_pillars": {"mode":4,"color":Color("7bdd9c"),"glint":Color("d5ffbc"),"radius":1.15},
	"class_impact/gravity_chime": {"mode":5,"color":Color("d696e6"),"glint":Color("f9dfff"),"radius":1.14},
	"class_impact/nebula_wreath": {"mode":6,"color":Color("91b7ff"),"glint":Color("f1dbff"),"radius":1.45},
	"class_impact/celestial_gate": {"mode":7,"color":Color("e7c27d"),"glint":Color("e0fff6"),"radius":1.42},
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


func _ready() -> void:
	_initialize_mesh()


func show_state(state: String, phase: float, charges: int = -1) -> void:
	_initialize_mesh()
	var resolved: String = ALIASES.get(state, state)
	var p := clampf(phase, 0.0, 1.0)
	if resolved == active_state and is_equal_approx(p, active_phase) and charges == active_charges:
		return
	active_state = resolved
	active_phase = p
	active_charges = charges
	_mesh.clear_surfaces()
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
	var r: float = spec.radius * lerpf(0.58, 1.02, _smooth(p))
	var a := opacity * 0.76
	var spin := TAU * p * 0.28
	var mode: int = spec.mode
	var floor_center := Vector3(0, FLOOR_Y, 0)
	# A clear contact glyph grounds every effect; the remainder of each
	# silhouette is differentiated by spatially separate ornamental motifs.
	_etched_ring(floor_center, r, 0.023, tint, glint, a * 0.72)
	match mode:
		0: # lucero: small gold stars in a compact crown
			for i in range(5):
				var angle := TAU * float(i) / 5.0 + spin
				_crystal(_radial(angle, r * 0.78, 0.48 + 0.53 * opacity), 0.09 * opacity + 0.024, _ink(glint, a), 1.5)
				_ground_diamond(_radial(angle, r, FLOOR_Y + 0.009), angle, 0.07, _ink(tint, a))
		1: # prisma: three cyan concentric segmented echoes
			for i in range(3):
				_etched_arc(floor_center + Vector3.UP * (0.14 + 0.18 * i), r * (0.56 + 0.20 * i), 0.025, spin + TAU * i / 3.0, TAU * 0.71, tint, glint, a, 32)
			for i in range(6):
				var angle := TAU * i / 6.0 - spin
				_ground_diamond(_radial(angle, r * 1.03, FLOOR_Y + 0.012), angle, 0.11, _ink(glint,a))
		2: # luna: pale half-moons and luminous crystal fragments
			for i in range(2):
				_arc(Vector3(0, 0.83 + i * 0.29, 0), Vector3.RIGHT, Vector3.BACK, r, 0.045, spin + PI * i, PI * 0.81, _ink(tint,a), 24)
			for i in range(5):
				var angle := TAU * i / 5.0 + spin
				_hollow_crystal(_radial(angle, r * 1.0, 0.60 + 0.34 * sin(angle + p * TAU)), 0.12, _ink(glint,a))
		3: # eclipse: gold petal rosette around the platform
			for i in range(6):
				var angle := TAU * i / 6.0 + spin * 0.4
				var c := _radial(angle, r * 0.63, FLOOR_Y + 0.025)
				_etched_arc(c, r * 0.29, 0.033, angle - PI/2.0, TAU * 0.80, tint, glint, a, 24)
				_crystal(_radial(angle, r, 0.30 + 0.48 * opacity), 0.095, _ink(tint,a*0.82), 1.7)
			_etched_ring(floor_center, r*0.42,0.035,tint,glint,a)
		4: # aurora: four translucent vertical pillars and high green halo
			for i in range(4):
				var angle := TAU * i / 4.0 + PI/4.0 + spin*0.25
				var bottom := _radial(angle, r * 0.94, FLOOR_Y + 0.02)
				var top := bottom + Vector3.UP * (0.45 + 0.87 * opacity)
				var tangent := Vector3(-sin(angle),0,cos(angle))
				_ribbon(bottom,top,0.12,tangent,_ink(tint,a*0.33))
				_ribbon(bottom,top,0.025,tangent,_ink(glint,a))
				_hollow_crystal(top,0.10,_ink(glint,a))
			_arc(Vector3(0,1.23,0),Vector3.RIGHT,Vector3.BACK,r,0.026,spin,TAU,_ink(tint,a),48)
		5: # campanas: three suspended violet circles, different sizes
			for i in range(3):
				var h := 0.26 + 0.38*i + 0.17*opacity
				_arc(Vector3(0,h,0),Vector3.RIGHT,Vector3.BACK,r*(1.0-0.22*i),0.048,spin,TAU,_ink(tint,a),40)
			for i in range(3):
				var angle := TAU*i/3.0+spin
				_hollow_crystal(_radial(angle,r*0.82,0.96),0.12,_ink(glint,a))
		6: # nebulosa: a ring of floating stars and two tilted celestial traces
			for i in range(10):
				var angle := TAU*i/10.0+spin
				var h := 0.62 + 0.42 * sin(angle*2.0+p*TAU)
				_crystal(_radial(angle,r*0.93,h),0.075+0.03*opacity,_ink(glint if i%2==0 else tint,a),1.15)
			_arc(Vector3(0,0.74,0),Vector3.RIGHT,Vector3(0,0.38,0.925).normalized(),r*0.86,0.038,0,TAU,_ink(tint,a),48)
			_arc(Vector3(0,0.74,0),Vector3.RIGHT,Vector3(0,-0.38,0.925).normalized(),r*0.86,0.025,0,TAU,_ink(glint,a*0.76),48)
		7: # portal: a wide gold arch and four orbiting teal sigils
			for i in range(2):
				_arc(Vector3(0,0.65,0),Vector3.RIGHT if i==0 else Vector3.BACK,Vector3.UP,r*0.73,0.042,0,PI,_ink(tint,a),32)
			for i in range(4):
				var angle := TAU*i/4.0+PI/4.0+spin
				var center := _radial(angle,r*0.80,0.63+0.38*opacity)
				_hollow_crystal(center,0.16,_ink(glint,a))
				_ground_diamond(_radial(angle,r, FLOOR_Y+0.014),angle,0.13,_ink(tint,a))
			_etched_ring(floor_center,r*0.74,0.035,tint,glint,a*0.9)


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


func _soul(strength: float, p: float, gathering: bool) -> void:
	var wave := p * TAU
	var ground := Vector3(0, FLOOR_Y, 0)
	var radius := 0.74 + 0.09 * strength
	var alpha := 0.55 + 0.26 * strength
	_floor_glyph(radius, wave / 6.0, GOLD, alpha)
	_ring(ground, radius * 0.68, 0.017, _ink(OCHRE, alpha * 0.85))
	for i in range(6):
		var angle := TAU * float(i) / 6.0 + wave / 6.0
		var center := _radial(angle, radius * 0.83, FLOOR_Y + 0.003)
		_ground_diamond(center, angle, 0.058, _ink(IVORY, alpha))
	for i in range(18):
		var f := fposmod(float(i) / 18.0 + p * (0.74 if gathering else 1.0), 1.0)
		var angle := float(i) * 2.399963 + wave * (0.4 if gathering else 1.0)
		var distance := lerpf(1.08, 0.50, f) if gathering else 0.68 + 0.12 * sin(angle + wave)
		var height := 0.10 + f * 1.35
		var life := sin(PI * f)
		var tint := IVORY if i % 4 == 0 else GOLD
		_crystal(_radial(angle, distance, height), 0.020 + 0.012 * strength * life, _ink(tint, alpha * life), 1.8)
	# Opposed ribbons remain sparse, preserving the face and garment detail.
	for side in [-1.0, 1.0]:
		var center_y: float = 0.88 + float(side) * 0.20
		_arc(Vector3(0, center_y, 0), Vector3.RIGHT, Vector3.BACK, 0.71, 0.021, sin(wave) * side * 0.38 + side * PI, PI * 0.64, _ink(GOLD, 0.63 * strength), 14)


func _release(p: float) -> void:
	var strength := 1.0 - _smooth(p)
	var radius := lerpf(0.43, 1.31, _smooth(p))
	var ground := Vector3(0, FLOOR_Y, 0)
	# A small gilded medallion reads against both bright and dark terrain.
	# Its interior stays open; the dimensional edge survives pixel sampling.
	_etched_ring(ground, radius, 0.048, GOLD, IVORY, strength)
	_etched_ring(ground + Vector3.UP * 0.008, radius * 0.78, 0.030, OCHRE, GOLD, 0.82 * strength)
	for i in range(6):
		var a := TAU * float(i) / 6.0
		_etched_arc(ground + Vector3.UP * 0.012, radius * 0.90, 0.072, a - 0.21, 0.42, GOLD, IVORY, 0.86 * strength, 7)
		var mark := _radial(a, radius, FLOOR_Y + 0.018)
		_ground_diamond(mark, a, 0.072, _ink(INK, 0.91 * strength))
		_ground_diamond(mark + Vector3.UP * 0.006, a, 0.050, _ink(IVORY, 0.98 * strength))
	for i in range(12):
		var angle := TAU * float(i) / 12.0 + 0.10
		var start := _radial(angle, maxf(0.27, radius - 0.17 - 0.07 * strength), FLOOR_Y + 0.006)
		var finish := _radial(angle, radius, FLOOR_Y + 0.006)
		_ribbon(start, finish, 0.041, Vector3.UP, _ink(INK, 0.78 * strength))
		_ribbon(start, finish, 0.024, Vector3.UP, _ink(GOLD, 0.95 * strength))
	for i in range(16):
		var angle := float(i) * 2.399963
		var r := 0.57 + _smooth(p) * (0.62 + 0.13 * sin(float(i)))
		var h := 0.30 + 0.52 * (0.5 + 0.5 * sin(float(i) * 2.7)) + sin(PI * p) * 0.30
		var size := (0.039 + 0.012 * float(i % 3)) * maxf(0.30, strength)
		_crystal(_radial(angle, r, h), size, _ink(IVORY if i % 3 == 0 else GOLD, 0.91 * strength), 1.7 + float(i % 2) * 0.6)


func _seal_bloom(p: float) -> void:
	var open := _smooth(p)
	var strength := pow(maxf(0.0,sin(PI*p)),0.72)
	var radius := 0.55 + 0.76 * open
	var vivid=Color("ad7fff")
	var gleam=Color("e4cbff")
	var core=Color("fff2ff")
	_floor_glyph(radius, 0.28 * p, vivid, 0.86 * strength)
	var center := Vector3(0, FLOOR_Y + 0.005, 0)
	# The larger seal uses eight angular facets instead of the echo's circular
	# gold medallion. The empty middle and selective raised tips keep it airy.
	_etched_ring(center, radius * 1.17, 0.069, vivid, gleam, 0.90 * strength)
	_etched_ring(center + Vector3.UP * 0.010, radius * 0.86, 0.039, VIOLET, gleam, 0.96 * strength)
	_etched_ring(center + Vector3.UP * 0.016, radius * 0.37, 0.045, LILAC, core, 0.77 * strength)
	# The high-intensity seal has an angular luminous core, unlike the shield's cage.
	for i in range(4):
		var a=TAU*float(i)/4.0+PI*0.25
		_ground_diamond(_radial(a,radius*0.29,FLOOR_Y+0.010),a,0.20,_ink(core,0.54*strength))
	for i in range(8):
		var angle := TAU * float(i) / 8.0
		var petal := _radial(angle, radius * 0.68, FLOOR_Y + 0.007)
		var facet := 0.16 + 0.05 * open
		_ground_diamond(petal, angle, facet, _ink(INK, 0.84 * strength))
		_ground_diamond(petal + Vector3.UP * 0.004, angle, facet * 0.76, _ink(LILAC, 0.94 * strength))
		_ground_diamond(petal + Vector3.UP * 0.008, angle, facet * 0.34, _ink(core, 0.93 * strength))
		_etched_arc(center + Vector3.UP * 0.013, radius * 1.04, 0.064, angle - 0.19, 0.38, vivid, gleam, 0.88 * strength, 6)
		_arc(center + Vector3.UP * 0.002, Vector3.RIGHT, Vector3.BACK, radius * 0.46, 0.013, angle - 0.19, 0.38, _ink(VIOLET, 0.9 * strength), 6)
		_crystal(_radial(angle + p * 0.18, radius * (0.78 + 0.10 * p), 0.20 + 0.70 * open), 0.040, _ink(LILAC, 0.82 * strength), 2.0)
		if i%2==0:
			var glyph_top=_radial(angle,radius*1.03,0.35+0.55*open)
			var glyph_base=_radial(angle,radius*1.03,FLOOR_Y+0.012)
			_ribbon(glyph_base,glyph_top,0.022,Vector3.RIGHT,_ink(VIOLET,0.55*strength))
			_crystal(glyph_top,0.048,_ink(LILAC,0.88*strength),1.7)


func _shield(strength: float, p: float, charges: int, dissolving: bool,recharging:bool=false) -> void:
	var alpha := clampf(0.94 * strength, 0.06, 0.94)
	var radius := 0.90 + 0.09 * (1.0 - strength)
	var ground := Vector3(0, FLOOR_Y, 0)
	var base_tint=Color("b9eea0") if recharging else CYAN
	var inner_tint=Color("72b98a") if recharging else TEAL
	var bright_tint=Color("e0ffd2") if recharging else ICE
	if charges>=2:_etched_ring(ground, radius, 0.040, base_tint, bright_tint, alpha * 0.93)
	else:
		for i in range(4 if charges==1 else 2):
			var count=4 if charges==1 else 2
			var start=TAU*float(i)/float(count)+0.18
			_etched_arc(ground, radius, 0.040, start, TAU/float(count)*0.71, base_tint if charges==1 or recharging else INDIGO, bright_tint, alpha*0.89, 12)
	_etched_ring(ground + Vector3.UP * 0.009, radius * 0.83, 0.022, inner_tint, base_tint, alpha * 0.84)
	# Open faceted shell. The spaces between lines preserve the silhouette.
	var rotation := p * TAU * 0.25
	for i in range(8):
		if charges==1 and i%4==1:continue
		if charges==0 and i%4!=0:continue
		var angle := TAU * float(i) / 8.0 + rotation
		var next := angle + TAU / 8.0
		var middle := (angle + next) * 0.5
		var low := _radial(angle, radius * 0.86, 0.27)
		var equator := _radial(middle, radius, 0.86)
		var high := _radial(next, radius * 0.74, 1.51)
		var surface_normal := _radial(middle, 1.0, 0.0)
		if dissolving:
			low.y += 0.12 * p
			high.y -= 0.19 * p
		var shell=base_tint if charges>=2 or recharging else base_tint.lerp(inner_tint,0.34) if charges==1 else INDIGO
		# Narrow, softly tinted facets and the thicker luminous seams give the
		# open shell dimensionality; the figure remains visible through it.
		var facet_in := _radial(middle, radius * 0.84, 0.55)
		if charges > 0 and not dissolving:
			_triangle(low, equator, facet_in, _ink(shell, alpha * 0.09))
			_triangle(facet_in, equator, high, _ink(shell, alpha * 0.07))
		_ribbon(low, equator, 0.043, surface_normal, _ink(INK, alpha * 0.65))
		_ribbon(equator, high, 0.043, surface_normal, _ink(INK, alpha * 0.65))
		_ribbon(low, equator, 0.026, surface_normal, _ink(shell, alpha * 0.90))
		_ribbon(equator, high, 0.026, surface_normal, _ink(shell, alpha * 0.90))
		_arc(Vector3(0, 0.86, 0), Vector3.RIGHT, Vector3.BACK, radius, 0.018, angle + 0.05, 0.36, _ink(bright_tint, alpha * 0.75), 5)
		if i % 2 == 0:
			_crystal(equator, 0.027, _ink(bright_tint, alpha * 0.88), 1.4)
	# Two discrete, stable pips read at a glance. Empty pips are hollow.
	for i in range(2):
		var angle := -PI * 0.25 + float(i) * PI * 0.50
		var pip := _radial(angle, radius * 1.16, 0.10)
		var filled := i < charges
		var base := Vector3(pip.x, FLOOR_Y + 0.016, pip.z)
		_ground_diamond(base, angle, 0.124, _ink(INK, 0.92 * alpha))
		_ground_diamond(base + Vector3.UP * 0.004, angle, 0.095, _ink(base_tint, 0.81 * alpha))
		_ground_diamond(base + Vector3.UP * 0.008, angle, 0.061, _ink(bright_tint if filled else INK, 0.92 * alpha))
		if filled:
			_crystal(pip + Vector3.UP * (0.035 + 0.018 * sin(TAU * p + float(i))), 0.073, _ink(bright_tint, minf(1.0, alpha + 0.17)), 1.6)
		else:
			_hollow_crystal(pip, 0.065, _ink(CYAN, maxf(0.32, alpha * 0.72)))


func _guard_ripple(p: float, tint: Color) -> void:
	var open := _smooth(p)
	var falloff := 1.0 - open
	var radius := 0.81 + 0.40 * open
	_ring(Vector3(0, 0.80, 0), radius, 0.027, _ink(tint, 0.90 * falloff))
	for i in range(12):
		var angle := TAU * float(i) / 12.0 + 0.06
		_crystal(_radial(angle, radius, 0.80 + 0.16 * sin(float(i)) + 0.14 * open), 0.028 * maxf(0.30, falloff), _ink(ICE, 0.83 * falloff), 1.5)

func _guard_confirmation_flash(p:float)->void:
	if p>=0.56:return
	var f=1.0-_smooth(p/0.56)
	var radius=0.91+0.20*(p/0.56)
	_ring(Vector3(0,0.86,0),radius,0.038,_ink(ICE,0.94*f))
	for i in range(6):
		var angle=TAU*float(i)/6.0
		_crystal(_radial(angle,radius,0.82),0.040*_smooth(f),_ink(ICE,0.90*f),1.8)

func _time_exit_flash(p:float,frozen:bool)->void:
	# A brief, localized release pulse; unlike a screen strobe, it leaves
	# the character's colors and the HUD readable.
	if p>=0.68 and p<0.97:
		var close=clampf((p-0.68)/0.29,0.0,1.0)
		var fade=sin(PI*close)
		_ring(Vector3(0,FLOOR_Y+0.018,0),lerpf(0.89,0.34,close),0.027,_ink(IVORY if frozen else ICE,0.80*fade))
		for i in range(6):
			var angle=TAU*float(i)/6.0
			_crystal(_radial(angle,0.92+0.33*close,0.10+0.22*close),0.025*(1.0-close),_ink(LILAC if frozen else ICE,0.66*fade),1.6)
		return
	if p<=0.08 or p>=0.66:return
	var t=clampf((p-0.08)/0.58,0.0,1.0)
	var amp=pow(sin(PI*t),0.62)
	var tint=LILAC if frozen else ICE
	var radius=0.67+0.60*_smooth(t)
	_ring(Vector3(0,FLOOR_Y+0.016,0),radius,0.048 if frozen else 0.031,_ink(tint,0.94*amp))
	for i in range(8 if frozen else 6):
		var angle=TAU*float(i)/float(8 if frozen else 6)
		_crystal(_radial(angle,radius,0.16+0.40*t),0.042*amp,_ink(tint,0.90*amp),1.8)


func _time(strength: float, p: float, expansion: float, frozen: bool = false,opacity_scale:float=1.0) -> void:
	var radius := 0.88 + expansion
	var alpha := clampf(strength * 0.90, 0.0, 0.90)*clampf(opacity_scale,0.0,1.0)
	var center := Vector3(0, FLOOR_Y, 0)
	var turn := 0.0 if frozen else p * TAU
	var primary := LILAC if frozen else CYAN
	var secondary := VIOLET if frozen else TEAL
	var muted := INDIGO if frozen else Color("4a9f9e")
	_etched_ring(center, radius + 0.16, 0.035, muted, primary, alpha * 0.80)
	_etched_ring(center + Vector3.UP * 0.009, radius, 0.047, primary, PEARL, alpha)
	_etched_ring(center + Vector3.UP * 0.014, radius * 0.73, 0.023, secondary, primary, alpha * 0.78)
	for i in range(12):
		var angle := TAU * float(i) / 12.0
		var outer := _radial(angle, radius + 0.125, FLOOR_Y + 0.009)
		var inner := _radial(angle, radius - (0.10 if i % 3 == 0 else 0.055), FLOOR_Y + 0.009)
		_ribbon(inner, outer, 0.044 if i % 3 == 0 else 0.032, Vector3.UP, _ink(INK, alpha * 0.74))
		_ribbon(inner, outer, 0.028 if i % 3 == 0 else 0.016, Vector3.UP, _ink(PEARL if i % 3 == 0 else primary, alpha * 0.96))
		if i % 3 == 0:
			_ground_diamond(_radial(angle, radius + 0.16, FLOOR_Y + 0.018), angle, 0.080, _ink(INK, alpha))
			_ground_diamond(_radial(angle, radius + 0.16, FLOOR_Y + 0.022), angle, 0.055, _ink(primary, alpha))
	for i in range(3):
		var angle := turn + float(i) * TAU / 3.0
		_arc(center + Vector3.UP * 0.012, Vector3.RIGHT, Vector3.BACK, radius * 0.84, 0.028, angle, 0.48, _ink(PEARL, alpha * 0.90), 10)
	# Short offset traces suggest a delayed magical field.
	for k in range(3):
		var phase_offset := turn + float(k) * 0.50
		var r := 0.72 + float(k) * 0.12 + expansion * 0.40
		for j in range(2):
			var angle := phase_offset + float(j) * PI
			_arc(Vector3(0, 0.65 + float(k) * 0.21, 0), Vector3.RIGHT, Vector3.BACK, r, 0.016, angle, 0.65, _ink(primary, alpha * (0.53 - float(k) * 0.08)), 10)
	for i in range(10):
		var angle := turn * -1.0 + float(i) * TAU / 10.0
		var r := radius * (0.88 + 0.06 * sin(turn + float(i)))
		var height := 0.40 + 0.52 * (0.5 + 0.5 * sin(turn + float(i) * 1.43))
		_crystal(_radial(angle, r, height), 0.025, _ink(primary, alpha * 0.78), 2.0)
	if frozen:
		# Four fixed temporal anchors make the violet suspended field distinct.
		for i in range(4):
			var angle := TAU * float(i) / 4.0 + PI * 0.25
			var base := _radial(angle, radius * 1.02, FLOOR_Y + 0.016)
			var tip := base + Vector3.UP * 0.52
			var tangent := Vector3(-sin(angle), 0, cos(angle))
			_ribbon(base, tip, 0.019, tangent, _ink(VIOLET, alpha * 0.56))
			_crystal(tip, 0.054, _ink(LILAC, alpha * 0.95), 2.1)
			_ground_diamond(base, angle, 0.10, _ink(LILAC, alpha * 0.72))


func _reaction(p: float) -> void:
	var alpha := 1.0 - _smooth(p)
	var ring_radius := 0.56 + 0.64 * _smooth(p)
	_ring(Vector3(0, FLOOR_Y, 0), ring_radius, 0.030, _ink(PEARL, maxf(0.08, alpha * 0.94)))
	for i in range(10):
		var angle := TAU * float(i) / 10.0
		var distance := 0.50 + 0.56 * p
		var center := _radial(angle, distance, 0.58 + 0.18 * cos(float(i) * 1.94))
		_crystal(center, 0.025 + 0.018 * alpha, _ink(LILAC if i % 3 == 0 else PEARL, alpha * 0.88), 1.7)
		_ribbon(_radial(angle, ring_radius - 0.10, FLOOR_Y + 0.005), _radial(angle, ring_radius, FLOOR_Y + 0.005), 0.021, Vector3.UP, _ink(VIOLET, alpha * 0.75))
		if i % 2 == 0:
			_ground_diamond(_radial(angle, ring_radius + 0.025, FLOOR_Y + 0.008), angle, 0.075 * maxf(0.32, alpha), _ink(PEARL, alpha * 0.82))


func _fade(p: float, restoring: bool) -> void:
	var intensity := _smooth(p) if restoring else 1.0 - _smooth(p)
	var palette := GOLD if restoring else LILAC
	var accent := IVORY if restoring else PEARL
	var ground := Vector3(0, FLOOR_Y, 0)
	_floor_glyph(0.68 + intensity * 0.20, p * 0.15, palette, 0.20 + intensity * 0.65)
	_ring(ground + Vector3.UP * 0.003, 0.42 + 0.19 * intensity, 0.012, _ink(accent, 0.30 + intensity * 0.47))
	for i in range(18):
		var angle := float(i) * 2.399963 + p * 0.38
		var stagger := float(i) / 18.0
		var progress := fposmod(stagger + p, 1.0)
		var height := 0.11 + (progress if restoring else 1.0 - progress) * (0.52 + intensity * 0.80)
		var r := 0.48 + 0.38 * (1.0 - intensity) + 0.11 * sin(float(i))
		_crystal(_radial(angle, r, height), 0.026, _ink(accent if i % 4 == 0 else palette, sin(PI * progress) * (0.22 + 0.68 * intensity)), 1.8)


func _floor_glyph(radius: float, rotation: float, tint: Color, alpha: float) -> void:
	var center := Vector3(0, FLOOR_Y, 0)
	_etched_ring(center, radius, 0.038, tint, tint.lerp(PEARL, 0.53), alpha)
	for i in range(6):
		var a := TAU * float(i) / 6.0 + rotation
		_etched_arc(center + Vector3.UP * 0.010, radius + 0.07, 0.026, a + 0.12, 0.52, tint, tint.lerp(PEARL, 0.35), alpha * 0.84, 8)
		var first := _radial(a - 0.27, radius * 0.79, FLOOR_Y + 0.006)
		var crest := _radial(a, radius + 0.10, FLOOR_Y + 0.006)
		var last := _radial(a + 0.27, radius * 0.79, FLOOR_Y + 0.006)
		_ribbon(first, crest, 0.015, Vector3.UP, _ink(tint, alpha * 0.91))
		_ribbon(crest, last, 0.015, Vector3.UP, _ink(tint, alpha * 0.91))


## Layered inlays use a dark foil edge and a pale narrow bevel. Keeping
## the outer radius unchanged makes the improvement purely illustrative.
func _etched_ring(center: Vector3, radius: float, width: float, tint: Color, glint: Color, alpha: float) -> void:
	_etched_arc(center, radius, width, 0.0, TAU, tint, glint, alpha, 48)


func _etched_arc(center: Vector3, radius: float, width: float, start: float, sweep: float, tint: Color, glint: Color, alpha: float, steps: int) -> void:
	_arc(center, Vector3.RIGHT, Vector3.BACK, radius, width + 0.029, start, sweep, _ink(INK.lerp(tint, 0.16), alpha * 0.86), steps)
	_arc(center + Vector3.UP * 0.003, Vector3.RIGHT, Vector3.BACK, radius, width, start, sweep, _ink(tint, alpha), steps)
	_arc(center + Vector3.UP * 0.006, Vector3.RIGHT, Vector3.BACK, radius - width * 0.19, maxf(0.010, width * 0.34), start, sweep, _ink(glint, alpha * 0.94), steps)


func _ring(center: Vector3, radius: float, width: float, color: Color) -> void:
	_arc(center, Vector3.RIGHT, Vector3.BACK, radius, width, 0.0, TAU, color, 48)


func _arc(center: Vector3, u: Vector3, v: Vector3, radius: float, width: float, start: float, angle: float, tint: Color, steps: int) -> void:
	if tint.a < 0.015:
		return
	var inner := maxf(0.005, radius - width * 0.5)
	var outer := radius + width * 0.5
	for i in range(steps):
		var a := start + angle * float(i) / float(steps)
		var b := start + angle * float(i + 1) / float(steps)
		var first := u * cos(a) + v * sin(a)
		var second := u * cos(b) + v * sin(b)
		_quad(center + first * inner, center + first * outer, center + second * outer, center + second * inner, tint)


func _ribbon(a: Vector3, b: Vector3, width: float, normal: Vector3, tint: Color) -> void:
	if tint.a < 0.015 or a.distance_squared_to(b) < 0.000001:
		return
	var perpendicular := (b - a).cross(normal).normalized() * (width * 0.5)
	if perpendicular.length_squared() < 0.00000001:
		perpendicular = (b - a).cross(Vector3.RIGHT).normalized() * (width * 0.5)
	_quad(a - perpendicular, a + perpendicular, b + perpendicular, b - perpendicular, tint)


func _ground_diamond(center: Vector3, angle: float, size: float, tint: Color) -> void:
	var radial := Vector3(cos(angle), 0, sin(angle))
	var tangent := Vector3(-sin(angle), 0, cos(angle))
	_quad(center + radial * size, center + tangent * size * 0.51, center - radial * size, center - tangent * size * 0.51, tint)


func _crystal(center: Vector3, size: float, tint: Color, aspect: float) -> void:
	if tint.a < 0.015:
		return
	var tip := center + Vector3.UP * size * aspect
	var bottom := center - Vector3.UP * size * aspect
	for i in range(4):
		var a := TAU * float(i) / 4.0 + PI * 0.25
		var b := a + TAU / 4.0
		var first := center + Vector3(cos(a), 0, sin(a)) * size
		var second := center + Vector3(cos(b), 0, sin(b)) * size
		var face := tint.lerp(Color.WHITE, 0.15) if i % 2 == 0 else tint.darkened(0.14)
		face.a = tint.a
		_triangle(tip, first, second, face)
		_triangle(bottom, second, first, _ink(tint.darkened(0.10), tint.a))


func _hollow_crystal(center: Vector3, size: float, tint: Color) -> void:
	var high := center + Vector3.UP * size * 1.55
	var low := center - Vector3.UP * size * 1.55
	for i in range(4):
		var angle := TAU * float(i) / 4.0 + PI * 0.25
		var corner := center + Vector3(cos(angle), 0, sin(angle)) * size
		var normal := Vector3(cos(angle), 0, sin(angle))
		var tangent := Vector3(-normal.z, 0, normal.x)
		_ribbon(high, corner, 0.011, tangent, tint)
		_ribbon(corner, low, 0.011, tangent, tint)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_triangle(a, b, c, tint)
	_triangle(a, c, d, tint)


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
