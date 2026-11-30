extends Node3D
## World-space original arcade hit and time-stop effects. The arena advances this using real delta.
## Geometry is procedural and uses one transparent, unshaded surface per frame.

const MAX_BURSTS := 8
const MAX_PARTICLES := 100
const CREAM := Color("fff2ce")
const GOLD := Color("ffc65c")
const AMBER := Color("ffe0a2")
const WHITE := Color("f5f2ff")
const CYAN := Color("52f5ff")
const AQUA := Color("1bd5df")
const BLUE := Color("659bff")
const ICE := Color("c3e8ff")
const VIOLET := Color("bd92ff")
const TIME_VIOLET := Color("a591ff")
const GREEN := Color("82ed9d")
const INK := Color("132331")

var effect_mesh := ImmediateMesh.new()
var bursts: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var overlay: Control
var overlay_tint: ColorRect
var overlay_title: Label
var overlay_edges: Array[ColorRect] = []
var freeze_active := false
var freeze_amount := 0.0
var freeze_age := 0.0
var slow_active := false
var slow_amount := 0.0
var slow_age := 0.0
var slow_pattern: ColorRect
var guard_active := false
var guard_origin := Vector3.ZERO
var guard_heading := Vector3.FORWARD
var guard_charges := 2
var external_guard_visual:=false
var external_temporal_visual:=false
var guard_age := 0.0
var last_visual_event: Dictionary = {}
var _render_basis := Basis.IDENTITY
var _is_redrawing := false

func _ready() -> void:
	rng.seed = 128451
	var visual := MeshInstance3D.new()
	visual.mesh = effect_mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.set_meta("preserve_arcade_material",true)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	visual.material_override = material
	add_child(visual)
	_build_overlay()

func _build_overlay() -> void:
	# Keeping the layer nested under the 3D effects lets the presentation
	# wrapper draw the effect in the game buffer while the regular HUD stays sharp.
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_tint = ColorRect.new()
	overlay_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_tint.color = Color(0.18,0.26,0.72,0.0)
	overlay.add_child(overlay_tint)
	overlay_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slow_pattern = ColorRect.new()
	slow_pattern.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(slow_pattern)
	slow_pattern.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var temporal_shader := Shader.new()
	temporal_shader.code = """shader_type canvas_item;
uniform float amount = 0.0;
uniform float frozen_amount = 0.0;
uniform float visual_age = 0.0;
float hash(vec2 p){p=fract(p*vec2(127.1,311.7));p+=dot(p,p+21.19);return fract(p.x*p.y);}
float n2(vec2 p){vec2 i=floor(p),f=fract(p),u=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x),u.y);}
void fragment(){
  vec2 p=UV-vec2(0.5);float edge=smoothstep(0.34,0.72,length(p));
  vec2 q=p*vec2(7.0,5.0);float motion=n2(q+vec2(visual_age*0.63,-visual_age*0.28));
  float wisps=n2(q*2.3+vec2(motion*2.1,visual_age*0.17));
  float flowing=amount*edge*(0.04+smoothstep(0.42,0.88,motion*0.63+wisps*0.37)*0.19);
  float still=frozen_amount*edge*(0.057+smoothstep(0.30,0.85,n2(q*1.8))*0.107);
  COLOR=vec4(mix(vec3(0.32,0.88,0.72),vec3(0.68,0.60,0.98),clamp(frozen_amount,0.0,1.0)),max(flowing,still));
}"""
	var temporal_mat := ShaderMaterial.new()
	temporal_mat.shader = temporal_shader
	slow_pattern.material = temporal_mat
	for index in range(4):
		var edge := ColorRect.new()
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		edge.color = Color(0.62,0.83,1.0,0.0)
		overlay.add_child(edge)
		if index == 0:
			edge.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			edge.offset_bottom = 2.0
		elif index == 1:
			edge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			edge.offset_top = -2.0
		elif index == 2:
			edge.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
			edge.offset_right = 2.0
		else:
			edge.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
			edge.offset_left = -2.0
		overlay_edges.append(edge)
	overlay_title = Label.new()
	overlay_title.text = "TIEMPO DETENIDO"
	overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	overlay_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_title.add_theme_font_size_override("font_size",13)
	overlay_title.add_theme_color_override("font_color",Color("d6eaff"))
	overlay_title.add_theme_color_override("font_outline_color",Color("151b3c"))
	overlay_title.add_theme_constant_override("outline_size",3)
	overlay.add_child(overlay_title)
	overlay_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	overlay_title.offset_left = -170.0
	overlay_title.offset_right = -14.0
	overlay_title.offset_top = 12.0
	overlay_title.offset_bottom = 32.0
	overlay.visible = false

## Historical API: stage is 1, 2 or 3, and special invokes a temporal seal.
func trigger(stage: int, origin: Vector3, direction: Vector3, special: bool = false) -> void:
	if special:
		trigger_time(origin,direction,slow_active)
		return
	var level := clampi(stage,1,3)
	var tint := CREAM if level == 1 else (AMBER if level == 2 else GOLD)
	_start_burst("legacy",level,origin,direction,tint,0.18+float(level)*0.02,false,"",0)
	_emit_sparks(origin,direction,tint,5+level*5,0.10,1.7+level*0.4,false)
	_redraw()

## A small floor glyph acknowledges the start of a virtual animation. It is
## intentionally not an impact and must never overwrite a contact event.
func trigger_cue(stage: int, origin: Vector3, direction: Vector3, heavy: bool) -> void:
	var level := clampi(stage,1,3)
	_start_burst("cue",level,origin,direction,GOLD if heavy else CYAN,0.22 if heavy else 0.18,heavy,"",0,false)
	_redraw()

## Contact FX share the chain's J/K palette. All origins are world coordinates.
## A short bright pop is followed by a lean, translucent signature; the
## brighter glyphs are centered on the target rather than on the avatar.
func trigger_combat(stage: int, origin: Vector3, direction: Vector3, heavy: bool, pattern: String) -> void:
	var level := clampi(stage,1,3)
	var tint := GOLD if heavy else CYAN
	var life := (0.34 if heavy else 0.26)+float(level-1)*0.025
	if level == 3:
		life += 0.12
	_start_burst("combat",level,origin,direction,tint,life,heavy,pattern.to_upper(),0)
	_emit_contact_motes(origin,direction,tint,level,heavy)
	_redraw()

## The barrier follows the hero's base transform and grows with its charge count.
func set_guard_visual(active: bool, origin: Vector3, heading: Vector3, charges: int) -> void:
	var changed := guard_active != (active and charges>0) or guard_charges != clampi(charges,0,2)
	guard_active = active and charges>0
	guard_origin = to_local(origin)
	guard_heading = _local_heading(heading)
	guard_charges = clampi(charges,0,2)
	if changed:
		_redraw()

## origin is the hero's feet. kind is "block", "break", or "recharge".
func trigger_guard(origin: Vector3, heading: Vector3, kind: String, charges: int) -> void:
	var remaining := clampi(charges,0,2)
	match kind:
		"block":
			_start_burst("guard_block",1,origin,heading,ICE,0.39,false,"",remaining)
			_emit_sparks(origin+Vector3.UP*0.95+_horizontal_heading(heading)*0.60,heading,BLUE,16,0.25,2.10,true)
		"break":
			guard_active = false
			_start_burst("guard_break",3,origin,heading,VIOLET,0.65,false,"",remaining)
			_emit_sparks(origin+Vector3.UP*0.95,heading,ICE,32,0.54,2.85,true)
		"recharge":
			_start_burst("guard_recharge",2,origin,heading,BLUE,0.70,false,"",remaining)
			_emit_sparks(origin+Vector3.UP*0.55,heading,ICE,18,0.38,1.5,true)
	_redraw()

## The two time abilities use distinct colors and seal geometry.
func trigger_time(origin: Vector3, heading: Vector3, slow: bool) -> void:
	var tint := GREEN if slow else TIME_VIOLET
	_start_burst("time_slow" if slow else "time_stop",3,origin,heading,tint,0.38 if external_temporal_visual else 0.92,false,"",0)
	_emit_sparks(origin+Vector3.UP*0.5,heading,tint,32,0.5,2.9,true)
	_redraw()

func _horizontal_heading(direction: Vector3) -> Vector3:
	var heading := Vector3(direction.x,0.0,direction.z).normalized()
	return Vector3.FORWARD if heading.length_squared()<0.001 else heading

func _local_heading(direction: Vector3) -> Vector3:
	return (global_basis.inverse()*_horizontal_heading(direction)).normalized()

func _start_burst(kind: String, stage: int, origin: Vector3, direction: Vector3, tint: Color, lifespan: float, heavy: bool, pattern: String, charges: int, announce: bool = true) -> void:
	bursts.append({"kind":kind,"stage":stage,"center":to_local(origin),"heading":_local_heading(direction),"special":kind.begins_with("time"),"age":0.0,"life":lifespan,"tint":tint,"heavy":heavy,"pattern":pattern,"charges":charges})
	if announce:
		last_visual_event = {"kind":kind,"stage":stage,"heavy":heavy,"pattern":pattern,"charges":charges,"tint":tint}
	if bursts.size()>MAX_BURSTS:
		bursts.pop_front()

func _emit_sparks(origin: Vector3, direction: Vector3, tint: Color, count: int, spread: float, speed: float, radial_distribution: bool) -> void:
	var heading := _horizontal_heading(direction)
	for index in range(count):
		var angle := rng.randf_range(-1.25,1.25)
		if radial_distribution:
			angle = TAU*float(index)/float(count)+rng.randf_range(-0.18,0.18)
		var radial := heading.rotated(Vector3.UP,angle)
		var start := origin+radial*rng.randf_range(0.04,spread)+Vector3.UP*rng.randf_range(-spread*0.5,spread)
		var velocity := radial*rng.randf_range(speed*0.35,speed)+Vector3.UP*rng.randf_range(-0.65,1.45)
		var life := rng.randf_range(0.18,0.42)
		var size := rng.randf_range(0.025,0.061)*(1.2 if radial_distribution else 1.0)
		particles.append({"point":to_local(start),"velocity":global_basis.inverse()*velocity,"age":0.0,"life":life,"size":size,"tint":tint.lerp(WHITE,0.5 if index%3==0 else 0.08)})
	while particles.size()>MAX_PARTICLES:
		particles.pop_front()

## Fantasy motes share the confirmation glyph's visible origin and leave
## brief tapered optical trails. They do not spawn independently behind the
## scenery. Guard and Q/T keep their own broader radial particles.
func _emit_contact_motes(origin: Vector3, direction: Vector3, tint: Color, level: int, heavy: bool) -> void:
	var heading := _local_heading(direction)
	var view := _view_basis()
	var face := view.z.normalized()
	var travel := _screen_direction(heading,view.x.normalized(),view.y.normalized())
	var rise := face.cross(travel).normalized()
	var anchor := _visible_contact(to_local(origin),heading,face)
	var count := 3+level+(2 if heavy else 0)
	for index in range(count):
		var angle := lerpf(-1.25,1.25,float(index)/maxf(1.0,float(count-1)))+rng.randf_range(-0.09,0.09)
		var radial := travel*cos(angle)+rise*sin(angle)
		var start := anchor+radial*rng.randf_range(0.015,0.035)
		var velocity := radial*rng.randf_range(0.72,1.55 if heavy else 1.22)
		var life := rng.randf_range(0.13,0.25 if heavy else 0.22)
		var size := rng.randf_range(0.025,0.042)
		particles.append({"point":start,"velocity":velocity,"age":0.0,"life":life,"size":size,"tint":tint.lerp(WHITE,0.48 if index%3==0 else 0.14),"trail":true})
	while particles.size()>MAX_PARTICLES:
		particles.pop_front()

func set_time_stop(active: bool) -> void:
	if active and not freeze_active:
		freeze_age = 0.0
	freeze_active = active
	if active:
		freeze_amount = 1.0
	_update_overlay()

func set_slow_motion(active: bool) -> void:
	if active and not slow_active:
		slow_age = 0.0
	slow_active = active
	_update_overlay()

## Advance once per frame using wall-clock delta, including during time-stop.
func advance(delta: float) -> void:
	var elapsed := maxf(0.0,delta)
	guard_age += elapsed
	var motion_elapsed := elapsed*(0.55 if slow_active else 1.0)
	for i in range(bursts.size()-1,-1,-1):
		bursts[i]["age"] += motion_elapsed
		if float(bursts[i]["age"]) >= float(bursts[i]["life"]):
			bursts.remove_at(i)
	for i in range(particles.size()-1,-1,-1):
		particles[i]["age"] += motion_elapsed
		if float(particles[i]["age"]) >= float(particles[i]["life"]):
			particles.remove_at(i)
	if freeze_active:
		freeze_age += elapsed
	else:
		freeze_amount = move_toward(freeze_amount,0.0,elapsed*5.5)
	slow_amount = move_toward(slow_amount,1.0 if slow_active else 0.0,elapsed*5.0)
	if slow_active:
		slow_age += elapsed
	_update_overlay()
	_redraw()

func _update_overlay() -> void:
	if not is_instance_valid(overlay):
		return
	var showing := maxf(freeze_amount,slow_amount) > 0.003
	# In ordinary play the hidden temporal layer has no per-frame work.
	# Update once when fading out, then keep all its draw state untouched.
	if not showing and not overlay.visible:
		return
	overlay.visible = showing
	overlay_title.visible=not external_temporal_visual
	if is_instance_valid(slow_pattern):
		slow_pattern.material.set_shader_parameter("amount",slow_amount*(1.0-freeze_amount))
		slow_pattern.material.set_shader_parameter("frozen_amount",freeze_amount)
		slow_pattern.material.set_shader_parameter("visual_age",slow_age)
	if freeze_amount < 0.003 and slow_amount > 0.003:
		overlay_title.text = "FOCO TEMPORAL | 28%"
		overlay_tint.color = Color(0.10,0.33,0.24,slow_amount*0.12)
		for edge in overlay_edges:
			edge.color = Color(0.65,0.96,0.80,slow_amount*0.12)
		overlay_title.modulate.a = slow_amount
		return
	overlay_title.text = "TIEMPO DETENIDO"
	var pulse := exp(-freeze_age*8.0)
	overlay_tint.color = Color(0.25,0.19,0.62,freeze_amount*(0.094+0.066*pulse))
	for edge in overlay_edges:
		edge.color = Color(0.77,0.72,1.0,freeze_amount*(0.15+0.105*pulse))
	overlay_title.modulate.a = freeze_amount

func _redraw() -> void:
	if bursts.is_empty() and particles.is_empty() and (not guard_active or external_guard_visual):
		if effect_mesh.get_surface_count()>0:
			effect_mesh.clear_surfaces()
		return
	if effect_mesh.get_surface_count()>0:
		effect_mesh.clear_surfaces()
	# Query the isometric camera transform once, not for each little glyph.
	_render_basis = _view_basis()
	_is_redrawing = true
	effect_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if guard_active and not external_guard_visual:
		_draw_barrier(guard_origin,guard_heading,guard_charges,0.70+0.12*sin(guard_age*4.0),0.0)
	for burst in bursts:
		_draw_burst(burst)
	var view := _view_basis()
	for spark in particles:
		_draw_particle(spark,view.x.normalized(),view.y.normalized())
	effect_mesh.surface_end()
	_is_redrawing = false

func _view_basis() -> Basis:
	if _is_redrawing:
		return _render_basis
	var camera := get_viewport().get_camera_3d()
	if camera:
		return global_basis.inverse()*camera.global_basis
	return Basis.IDENTITY

func _draw_burst(burst: Dictionary) -> void:
	var age := float(burst["age"])/float(burst["life"])
	var center: Vector3 = burst["center"]
	var heading: Vector3 = burst["heading"]
	var tint: Color = burst["tint"]
	var level := int(burst["stage"])
	match String(burst["kind"]):
		"combat":
			_draw_combat(center,heading,level,tint,age,float(burst["age"]),bool(burst["heavy"]),String(burst["pattern"]))
		"cue":
			_draw_cue(center,heading,level,tint,age)
		"guard_block":
			var fade := pow(1.0-age,1.3)
			_draw_barrier(center,heading,maxi(1,int(burst["charges"])),fade,age*0.24)
			_draw_contact_flash(center+Vector3.UP*1.04+heading*0.7,heading,2,ICE,age,1.05)
		"guard_break":
			_draw_guard_break(center,heading,age)
		"guard_recharge":
			_draw_guard_recharge(center,heading,age)
		"time_slow", "time_stop":
			if external_temporal_visual:
				# One short, restrained onset ripple complements the new persistent
				# time sigil instead of duplicating it with a screen-filling ring.
				var p:=clampf(age,0.0,1.0)
				_ring(center+Vector3.UP*0.03,Vector3.RIGHT,Vector3.BACK,lerpf(0.64,1.60,p),0.035,0.0,TAU,tint,maxf(0.01,(1.0-p)*0.44),40,true)
			else:_draw_time_seal(center,heading,age,String(burst["kind"])=="time_slow")
		_:
			_draw_contact_flash(center,heading,level,tint,age)

func _draw_cue(origin: Vector3, heading: Vector3, level: int, tint: Color, age: float) -> void:
	var side := Vector3.UP.cross(heading).normalized()
	var floor := origin+Vector3.UP*0.045
	var opacity := sin(age*PI)*0.40
	var radius := 0.36+age*0.12
	# Broken, small floor glyph under the avatar, independent of contact.
	_ring(floor,heading,side,radius,0.048,-0.72,1.42,INK,opacity*0.80,8,true)
	_ring(floor+Vector3.UP*0.004,heading,side,radius,0.027,-0.72,1.42,tint,opacity*1.25,8,true)
	_ring(floor,heading,side,radius,0.039,PI-0.72,1.42,INK,opacity*0.62,8,true)
	_ring(floor+Vector3.UP*0.004,heading,side,radius,0.022,PI-0.72,1.42,tint,opacity*0.85,8,true)
	for index in range(level):
		var p := floor-heading*0.33+side*float(index-(level-1)*0.5)*0.12
		_diamond(p+Vector3.UP*0.008,side,heading,0.035,0.06,tint,opacity)

func _draw_combat(center: Vector3, heading: Vector3, level: int, tint: Color, age: float, elapsed: float, heavy: bool, pattern: String) -> void:
	var view := _view_basis()
	var right := view.x.normalized()
	var up := view.y.normalized()
	var face := view.z.normalized()
	var side := Vector3.UP.cross(heading).normalized()
	var visual := _visible_contact(center,heading,face)
	var floor := center-Vector3.UP*1.04+heading*0.12+Vector3(face.x,0.0,face.z).normalized()*0.10+Vector3.UP*0.04
	var decay := pow(1.0-age,1.05)
	var radius := (0.38 if heavy else 0.30)+float(level-1)*0.080+age*0.09
	var scale := (1.0+0.10*float(level-1))*(1.0 if heavy else 0.91)
	# The core bloom is intentionally smaller than a hand and dissipates first.
	# It remains on a pixel-scale contact point, not a screen-wide white flash.
	var snap_life := 0.165 if heavy else 0.132
	if elapsed < snap_life:
		# Make the focus legible during the game's brief audiovisual hold,
		# without turning it into a prolonged screen flash.
		var hold := 0.068 if heavy else 0.052
		var snap := clampf((elapsed-hold)/(snap_life-hold),0.0,1.0)
		# Finishers receive a stronger, brief organic punctuation; ordinary
		# contacts remain compact and never obscure the full silhouette.
		_draw_contact_flash(visual,heading,level,tint,snap,scale*(1.18 if level==3 else 1.12),0.92 if level==3 else 0.98)
	# A fine outline travels outward at confirmation; the core never becomes
	# an opaque disc. The floor accent is a small second pulse at stronger levels.
	if age < 0.64 and level<3:
		var pulse := age/0.64
		var ring_width := (0.026 if heavy else 0.019)+0.010*(1.0-pulse)
		_ring(visual,right,up,0.13+radius*pulse,ring_width*1.8,0.38+age*2.0,2.2,tint.lerp(VIOLET,0.28),decay*0.50,15,true)
		_ring(visual+face*0.014,right,up,0.10+radius*pulse,ring_width*0.85,3.42+age*2.0,1.65,tint,decay*0.47,12,true)
	if level == 3:
		_draw_finisher(visual,floor,heading,radius,age,pattern,tint)
		_draw_floor_signature(floor,heading,view,pattern,age)
		return
	var travel := _screen_direction(heading,right,up)
	var rise := face.cross(travel).normalized()
	var spin := -1.0 if level==1 else 1.0
	# Two-tone tapered ribbons, localized on the target side of the avatar.
	# Only one visual accent survives near the hand line after the micro-pulse.
	var turn := spin*(age*0.80)
	_sweep_ribbon(visual+heading*0.14,travel,rise,minf(radius,0.39),-1.4+turn,spin*2.48,age,0.057 if heavy else 0.036,tint,decay*0.83)
	if level==2:
		_sweep_ribbon(visual+heading*0.21+face*0.018,travel,rise,radius*0.78,1.1+turn,-spin*1.52,age,0.027,CREAM if heavy else ICE,decay*0.65)
	if heavy:
		_ring(floor,heading,side,0.23+age*0.20,0.022,-0.65,1.45,GOLD,decay*0.60,11,true)

func _visible_contact(center: Vector3, heading: Vector3, face: Vector3) -> Vector3:
	# Depth-only camera separation prevents the small confirmation from
	# disappearing behind the stylized relic art. No gameplay position changes.
	return center-heading*0.075+face*0.48

func _draw_floor_signature(floor: Vector3,heading: Vector3,view: Basis,pattern: String,age: float) -> void:
	if pattern.length()!=3:
		return
	# A tiny, camera-readable astral triad reinforces the eight final
	# signatures apart from both characters. It is in the existing mesh,
	# not a UI overlay or a second emitter. J/K differ in color and shape.
	var right := Vector3(view.x.x,0.0,view.x.z).normalized()
	var toward_camera := Vector3(view.z.x,0.0,view.z.z).normalized()
	var center := floor+heading*0.20+toward_camera*0.52+Vector3.UP*0.018
	var fade := minf(1.0,age*10.0)*pow(1.0-age,0.94)
	for i in range(3):
		var p := center+right*(float(i)-1.0)*0.17
		# Compact luminous residues communicate the J/K colors in world space
		# without hard squares or diamonds. The HUD retains exact input order.
		if pattern[i]=="J":
			_soft_glow(p,right,toward_camera,0.063,0.073,CYAN,fade*0.85,9)
		else:
			_soft_glow(p,right,toward_camera,0.092,0.051,GOLD,fade*0.92,9)

func _screen_direction(heading: Vector3, right: Vector3, up: Vector3) -> Vector3:
	var travel := right*heading.dot(right)+up*heading.dot(up)
	return travel.normalized() if travel.length_squared()>0.01 else right

## A curve that grows then leaves its beginning behind. It has a colored edge,
## translucent body, and a single thin pale feather. At no point does it fill
## its interior; all eight finishers share this compact silhouette language.
func _sweep_ribbon(center: Vector3, axis_x: Vector3, axis_y: Vector3, radius: float, start: float, turn: float, age: float, thickness: float, tint: Color, opacity: float) -> void:
	var lead := minf(1.0,0.34+age*2.45)
	var follow := maxf(0.0,(age-0.26)*0.82)
	if lead <= follow:
		return
	var start_angle := start+turn*follow
	var sweep := turn*(lead-follow)
	var grown := radius*(0.86+age*0.24)
	# Translucent, turbulent outer flow, a narrower luminous core and a drifting
	# filament. The silhouette is never surrounded by a hard black contour.
	_ring(center,axis_x,axis_y,grown,thickness*2.1,start_angle,sweep,tint.lerp(VIOLET,0.24),opacity*0.27,18,true)
	_ring(center,axis_x,axis_y,grown,thickness*0.95,start_angle,sweep,tint,opacity*0.88,20,true)
	_ring(center,axis_x,axis_y,grown+thickness*0.47,maxf(0.009,thickness*0.24),start_angle+sweep*0.15,sweep*0.71,tint.lerp(WHITE,0.76),opacity*0.80,13,true)

func _draw_finisher(center: Vector3, floor: Vector3, heading: Vector3, radius: float, age: float, pattern: String, tint: Color) -> void:
	var view := _view_basis()
	var right := view.x.normalized()
	var up := view.y.normalized()
	var face := view.z.normalized()
	var side := Vector3.UP.cross(heading).normalized()
	var fade := pow(1.0-age,1.08)
	var r := radius+0.06
	var travel := _screen_direction(heading,right,up)
	var rise := face.cross(travel).normalized()
	# Abstract seals and comet-like flourishes. Each design is localized mainly
	# to the target's outward side; none of them encloses the avatar or the target.
	match pattern:
		"JJJ":
			# Triple cyan feathers, each successively thinner and later.
			for i in range(3):
				var p := center+heading*(0.08+float(i)*0.12)+up*(0.19-float(i)*0.17)
				_sweep_ribbon(p,travel,rise,r*(0.98-float(i)*0.12),-1.22+float(i)*0.12,2.1,age,0.040-float(i)*0.008,CYAN,fade*(0.94-float(i)*0.15))
			_ring(floor,heading,side,0.28+age*0.23,0.019,-0.9,1.8,AQUA,fade*0.57,12,true)
		"JJK":
			# Golden filament splitting into a pair of offset luminous eddies.
			var p := center+heading*0.13
			_sweep_ribbon(p+rise*0.10,travel,rise,r*0.70,-1.35,2.20,age,0.055,GOLD,fade)
			_sweep_ribbon(p+travel*0.20-rise*0.08,travel,rise,r*0.48,1.1,-1.80,age,0.029,CREAM,fade*0.84)
			for i in range(4):
				var angle := TAU*float(i)/4.0+PI*0.25+sin(float(i)*8.31)*0.32
				var mote := p+(right*cos(angle)+up*sin(angle))*r*(0.73+age*0.21+0.08*sin(float(i)))
				_soft_glow(mote,right,up,0.045,0.065,CYAN,fade*0.70,8)
			_sweep_ribbon(p,travel,rise,r*0.93,-1.5,1.75,age,0.028,CREAM,fade*0.78)
		"JKJ":
			# Interleaved cyan/gold crossing paths, not concentric rings.
			var p := center+heading*0.10
			_sweep_ribbon(p+up*0.13,travel,rise,r*0.95,-1.65,2.6,age,0.045,CYAN,fade)
			_sweep_ribbon(p-up*0.12,travel,rise,r*0.88,0.95,-2.6,age,0.042,GOLD,fade*0.91)
			_soft_glow(p+travel*r*0.73,right,up,0.075,0.10,ICE,fade*0.64,8)
		"JKK":
			# Three floating golden chimes; the first is bordered in cyan.
			for i in range(3):
				var p := floor+heading*0.16+Vector3.UP*(0.20+float(i)*0.34+age*0.20)
				var c := CYAN if i==0 else GOLD
				_ring(p,heading,side,0.30+float(i)*0.035+age*0.09,0.032,-1.08+age,2.16,c,fade*(0.74+float(i)*0.08),13,true)
				_soft_glow(p+heading*0.31,right,up,0.032,0.070,c,fade*0.8,8)
		"KJJ":
			# Two asymmetrical aquamarine comets with a single gold fleck.
			var p := center+heading*0.13
			_sweep_ribbon(p+rise*0.09,travel,rise,r*0.84,-0.62,-2.16,age,0.046,CYAN,fade)
			_sweep_ribbon(p+rise*0.11+travel*0.22,travel,rise,r*0.72,-1.35,1.86,age,0.030,AQUA,fade*0.90)
			_soft_glow(p+travel*(0.30+age*0.16)+rise*0.16,right,up,0.070,0.085,GOLD,fade*0.82,8)
		"KJK":
			# Four alternating constellation shards fan away from the point.
			var p := center+heading*0.12
			for i in range(4):
				var angle := -0.96+float(i)*0.64
				var dir := travel*cos(angle)+rise*sin(angle)
				var tip := p+dir*(r*0.65+0.12+age*0.12)
				var c := GOLD if i%2==0 else CYAN
				_soft_glow(tip,right,up,0.067,0.12,c,fade*0.82,8)
				_sweep_ribbon(p+dir*r*0.14,dir,rise,r*0.30,angle-0.45,0.91,age,0.016,c,fade*0.63)
		"KKJ":
			# Compact gold floor seal with rising aqua points.
			var p := floor+heading*0.23
			for i in range(4):
				var angle := TAU*float(i)/4.0+PI*0.25
				_ring(p,heading,side,0.39+age*0.15,0.022,angle-0.48,0.96,GOLD,fade*0.81,9,true)
			for i in range(3):
				var point := p+side*(float(i)-1.0)*0.24+Vector3.UP*(0.28+age*0.55)
				_soft_glow(point,right,up,0.049,0.115,CYAN,fade*0.82,8)
			_sweep_ribbon(center+heading*0.24,travel,rise,r*0.84,-1.05,1.8,age,0.035,ICE,fade*0.83)
		"KKK":
			# A miniature golden eclipse, flanked by violet orbital fragments.
			# Keep its inner space empty and leave the character unobscured.
			var p := center+heading*0.18
			_ring(p,right,up,r*0.74,0.043,-2.16+age,3.48,GOLD,fade*0.88,18,true)
			_ring(p+face*0.012,right,up,r*0.65,0.015,-1.93+age,3.02,CREAM,fade*0.91,15,true)
			_ring(p,right,up,r*0.78,0.033,1.22+age,1.72,TIME_VIOLET,fade*0.84,10,true)
			for i in range(3):
				var a := -0.9+float(i)*0.82
				var point := p+r*(1.03+age*0.13)*(travel*cos(a)+rise*sin(a))
				_soft_glow(point,right,up,0.060,0.092,VIOLET,fade*0.83,8)
			_ring(floor,heading,side,0.34+age*0.24,0.025,-0.88,1.76,GOLD,fade*0.67,13,true)
		_:
			_sweep_ribbon(center,travel,rise,r,0.1,2.22,age,0.04,tint,fade)

func _outline_prism(center: Vector3,right: Vector3,up: Vector3,width: float,height: float,angle: float,tint: Color,opacity: float,normal: Vector3) -> void:
	var x := right.rotated(normal,angle)
	var y := up.rotated(normal,angle)
	var corners := [center+y*height,center+x*width,center-y*height,center-x*width]
	for i in range(4):
		_line(corners[i],corners[(i+1)%4],0.027,tint,opacity*0.94,normal)
	for i in range(2):
		var p: Vector3 = corners[i*2]
		_diamond(p,x,y,0.030,0.045,CREAM,opacity)

func _draw_barrier(origin: Vector3, heading: Vector3, charges: int, opacity: float, expansion: float) -> void:
	var center := origin+Vector3.UP*0.94
	var side := Vector3.UP.cross(heading).normalized()
	var radius := (0.95 if charges==2 else 0.78)+expansion
	var edge_angle := 1.49 if charges==2 else 1.16
	var normal := _view_basis().z.normalized()
	# The bowed shield has a sparse lattice, leaving the hero silhouette readable.
	for row in range(4):
		var low := -1.0+float(row)*0.5
		var high := low+0.5
		for column in range(6):
			var left := -edge_angle+float(column)*edge_angle/3.0
			var right := left+edge_angle/3.0
			var a := _shield_point(center,heading,side,left,low,radius)
			var b := _shield_point(center,heading,side,right,low,radius)
			var c := _shield_point(center,heading,side,left,high,radius)
			var d := _shield_point(center,heading,side,right,high,radius)
			var fill := BLUE
			fill.a = opacity*(0.06 if (row+column)%2==0 else 0.10)
			_triangle(a,b,c,fill)
			_triangle(b,d,c,fill)
			_line(a,b,0.022 if row==0 else 0.012,ICE,opacity*(0.85 if row==0 else 0.35),normal)
			_line(a,c,0.024 if column==0 else 0.012,BLUE,opacity*(1.0 if column==0 else 0.5),normal)
			if column==5:
				_line(b,d,0.024,ICE,opacity,normal)
			if row==3:
				_line(c,d,0.026,ICE,opacity,normal)
	var crest := center+heading*(radius+0.025)
	_ring(crest,side,Vector3.UP,0.25+expansion*0.5,0.023,0.0,TAU,ICE,opacity*0.95,18,false)
	_diamond(crest+normal*0.025,side,Vector3.UP,0.076,0.126,WHITE,opacity)
	_ring(origin+Vector3.UP*0.06,heading,side,radius*0.96,0.037,-edge_angle,edge_angle*2.0,BLUE,opacity,22,true)
	if charges==2:
		_ring(origin+Vector3.UP*0.12,heading,side,radius*1.08,0.020,-edge_angle,edge_angle*2.0,ICE,opacity*0.74,22,true)

func _shield_point(center: Vector3, heading: Vector3, side: Vector3, angle: float, height: float, radius: float) -> Vector3:
	var curve := cos(height*1.06)
	return center+(heading*cos(angle)+side*sin(angle))*radius*curve+Vector3.UP*sin(height*1.10)*radius

func _draw_guard_break(origin: Vector3, heading: Vector3, age: float) -> void:
	var center := origin+Vector3.UP*0.93
	var side := Vector3.UP.cross(heading).normalized()
	var view := _view_basis()
	var right := view.x.normalized()
	var up := view.y.normalized()
	var normal := view.z.normalized()
	var fade := pow(1.0-age,1.2)
	var travel := 0.76+age*1.15
	for index in range(10):
		var angle := -1.6+float(index)*0.34
		var shard_height := -0.9+float(index%4)*0.6
		var shard := _shield_point(center,heading,side,angle,shard_height,travel)+Vector3.UP*(age*0.25-float(index%3)*age*0.24)
		_diamond(shard,right.rotated(normal,angle+age*2.5),up.rotated(normal,angle+age*2.5),0.10,0.20,ICE if index%2==0 else BLUE,fade)
		var arc := _shield_point(center,heading,side,angle,shard_height+0.25,travel)
		_line(shard,arc,0.026,VIOLET,fade*0.95,normal)
	_ring(origin+Vector3.UP*0.07,heading,side,travel*1.10,0.05,-1.5-age,3.0+age*1.4,VIOLET,fade,22,true)
	_draw_contact_flash(center+heading*0.67,heading,3,ICE,age,1.48)

func _draw_guard_recharge(origin: Vector3, heading: Vector3, age: float) -> void:
	var side := Vector3.UP.cross(heading).normalized()
	var view := _view_basis()
	var fade := pow(1.0-age,1.0)
	var radius := 0.35+age*1.0
	for index in range(2):
		var center := origin+Vector3.UP*(0.07+float(index)*0.25+age*0.9)
		_ring(center,heading,side,radius,0.046,age*2.0,TAU,BLUE if index==0 else ICE,fade,28,false)
	for index in range(6):
		var angle := TAU*float(index)/6.0+age*0.65
		var point := origin+heading.rotated(Vector3.UP,angle)*radius+Vector3.UP*(0.5+age*0.9)
		_diamond(point,view.x.normalized(),view.y.normalized(),0.045,0.10,ICE,fade)

func _draw_time_seal(origin: Vector3, heading: Vector3, age: float, slow: bool) -> void:
	var side := Vector3.UP.cross(heading).normalized()
	var view := _view_basis()
	var right := view.x.normalized()
	var up := view.y.normalized()
	var normal := view.z.normalized()
	var fade := pow(1.0-age,1.35)
	var expand := 1.0-pow(1.0-age,2.2)
	var radius := 0.55+expand*3.12
	var color := GREEN if slow else TIME_VIOLET
	var floor := origin+Vector3.UP*0.08
	_ring(floor,heading,side,radius,0.073,0.0,TAU,color,fade,40,false)
	_ring(floor+Vector3.UP*0.025,heading,side,radius*0.73,0.032,0.0,TAU,WHITE,fade*0.78,32,false)
	if slow:
		for index in range(3):
			var center := origin+Vector3.UP*(0.33+float(index)*0.43)
			_ring(center,heading,side,radius*(0.42+float(index)*0.13),0.059,age*1.3+float(index)*0.4,3.8,GREEN,fade*(0.91-float(index)*0.14),20,true)
		for index in range(8):
			var point := floor+heading.rotated(Vector3.UP,TAU*float(index)/8.0+age*0.65)*radius*0.85
			_diamond(point+Vector3.UP*0.15,right,up,0.038,0.13,GREEN,fade)
	else:
		var center := origin+Vector3.UP*1.2+normal*0.12
		var clock_radius := 0.66+expand*1.08
		_ring(center,right,up,clock_radius,0.062,0.0,TAU,TIME_VIOLET,fade,40,false)
		_ring(center+normal*0.025,right,up,clock_radius*0.89,0.026,0.0,TAU,ICE,fade,34,false)
		for index in range(12):
			var angle := TAU*float(index)/12.0
			var radial := right*cos(angle)+up*sin(angle)
			_line(center+radial*clock_radius*0.73,center+radial*clock_radius*0.92,0.036 if index%3==0 else 0.019,ICE,fade,normal)
		_line(center,center+up*clock_radius*0.69,0.035,ICE,fade,normal)
		_line(center,center+right*clock_radius*0.45,0.052,WHITE,fade,normal)
		_diamond(center,right,up,0.06,0.06,WHITE,fade)

func _line(a: Vector3, b: Vector3, width: float, tint: Color, opacity: float, normal: Vector3) -> void:
	var axis := b-a
	var lateral := axis.cross(normal).normalized()
	if lateral.length_squared()<0.01:
		lateral = axis.cross(Vector3.RIGHT).normalized()
	var edge := tint
	edge.a = opacity
	var offset := lateral*width
	_triangle(a-offset,a+offset,b+offset,edge)
	_triangle(a-offset,b+offset,b-offset,edge)

func _flat_diamond(center: Vector3, right: Vector3, up: Vector3, width: float, height: float, tint: Color, opacity: float) -> void:
	var edge := tint
	edge.a = opacity
	_triangle(center+up*height,center+right*width,center-up*height*0.65,edge)
	_triangle(center+up*height,center-up*height*0.65,center-right*width,edge)

func _diamond(center: Vector3, right: Vector3, up: Vector3, width: float, height: float, tint: Color, opacity: float) -> void:
	_flat_diamond(center,right,up,width,height,tint,opacity)
	var core := tint.lerp(WHITE,0.7)
	core.a = opacity
	_triangle(center+up*height*0.66,center+right*width*0.35,center-up*height*0.40,core)

func _draw_contact_flash(center: Vector3, heading: Vector3, level: int, tint: Color, age: float, scale: float = 1.0, opacity: float = 1.0) -> void:
	# Bright micro-core plus a soft, layered eruption and irregular short sparks.
	# The aura has deliberately non-uniform lobes, not a polygonal icon.
	var view := _view_basis()
	var normal := view.z.normalized()
	var up := view.y.normalized()
	var right := view.x.normalized()
	var travel_on_screen := (heading-normal*heading.dot(normal)).normalized()
	if travel_on_screen.length_squared()>0.01:
		right = travel_on_screen
		up = normal.cross(right).normalized()
	# Pull the flash a fraction toward the view so its center isn't hidden by the prop.
	center += normal*0.035
	var fade := pow(1.0-age,1.45)*opacity
	var growth := 0.82+0.42*(1.0-exp(-age*8.0))
	var radius := (0.22 if level==1 else (0.30 if level==2 else 0.47))*growth*scale
	var rays := 5 if level==1 else (8 if level==2 else 12)
	var core := radius*0.23*(1.0-age*0.55)
	_soft_glow(center-normal*0.009,right,up,radius*0.81,radius*0.64,tint.lerp(VIOLET,0.18),fade*0.48,16)
	_soft_glow(center,right,up,core*1.9,core*1.47,tint.lerp(WHITE,0.55),fade*0.78,12)
	_soft_glow(center+normal*0.012,right,up,core*0.74,core*0.68,WHITE,fade,10)
	for i in range(rays):
		var a := TAU*float(i)/float(rays)+0.17+float(level)*0.11+sin(float(i)*17.17)*0.23
		var radial := right*cos(a)+up*sin(a)
		var tangent := up*cos(a)-right*sin(a)
		var reach := radius*(0.55+0.65*(0.5+0.5*sin(float(i)*2.73+1.14)))
		var start := center+radial*core*0.44
		var mid := center+radial*reach*0.52+tangent*sin(float(i)*3.11)*radius*0.06
		var tip := center+radial*reach+tangent*sin(float(i)*1.81)*radius*0.10
		var color:=tint.lerp(WHITE,0.48 if i%3==0 else 0.13)
		var bright:=color;bright.a=fade*0.86
		var soft:=color;soft.a=0.0
		var width:=radius*(0.048+0.024*sin(float(i)*1.43+0.7))
		_vertex(start,soft);_vertex(mid-tangent*width,soft);_vertex(mid,bright)
		_vertex(start,soft);_vertex(mid,bright);_vertex(mid+tangent*width,soft)
		_vertex(mid-tangent*width,soft);_vertex(tip,soft);_vertex(mid,bright)
		_vertex(mid,bright);_vertex(tip,soft);_vertex(mid+tangent*width,soft)

func _soft_glow(center:Vector3,right:Vector3,up:Vector3,width:float,height:float,tint:Color,opacity:float,segments:int)->void:
	var bright:=tint;bright.a=opacity
	var middle:=tint;middle.a=opacity*0.48
	var edge:=tint;edge.a=0.0
	for i in range(segments):
		var a:=TAU*float(i)/float(segments)
		var b:=TAU*float(i+1)/float(segments)
		var d0:=(right*cos(a)*width+up*sin(a)*height)*(1.0+0.10*sin(a*3.0+0.9)+0.06*cos(a*5.0))
		var d1:=(right*cos(b)*width+up*sin(b)*height)*(1.0+0.10*sin(b*3.0+0.9)+0.06*cos(b*5.0))
		var p0:=center+d0*0.44;var p1:=center+d1*0.44
		_vertex(center,bright);_vertex(p0,middle);_vertex(p1,middle)
		_vertex(p0,middle);_vertex(center+d0,edge);_vertex(center+d1,edge)
		_vertex(p0,middle);_vertex(center+d1,edge);_vertex(p1,middle)

func _triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	_vertex(a,tint)
	_vertex(b,tint)
	_vertex(c,tint)

func _ring(center: Vector3, axis_x: Vector3, axis_y: Vector3, radius: float, width: float, start: float, arc: float, tint: Color, opacity: float, segments: int, tapered: bool) -> void:
	var atmospheric:=segments>5
	for i in range(segments):
		var f0 := float(i)/float(segments)
		var f1 := float(i+1)/float(segments)
		var p0 := start + arc*f0
		var p1 := start + arc*f1
		var radial0 := axis_x*cos(p0)+axis_y*sin(p0)
		var radial1 := axis_x*cos(p1)+axis_y*sin(p1)
		var w0 := width*(maxf(0.10,sin(f0*PI)) if tapered else 1.0)
		var w1 := width*(maxf(0.10,sin(f1*PI)) if tapered else 1.0)
		var c0 := tint
		var c1 := tint
		c0.a = opacity*(0.20+0.80*sin(f0*PI) if tapered else 1.0)
		c1.a = opacity*(0.20+0.80*sin(f1*PI) if tapered else 1.0)
		var r0:=radius;var r1:=radius
		if atmospheric:
			# Perturb globally by angle so neighbouring layers share a flowing
			# silhouette, with narrow transparent gaps instead of a perfect ring.
			r0+=radius*(0.047*sin(p0*3.0+0.52)+0.028*cos(p0*7.0))
			r1+=radius*(0.047*sin(p1*3.0+0.52)+0.028*cos(p1*7.0))
			w0*=0.73+0.27*cos(p0*5.1+0.8);w1*=0.73+0.27*cos(p1*5.1+0.8)
			c0.a*=0.54+0.46*pow(0.5+0.5*sin(p0*6.0+1.3),1.6)
			c1.a*=0.54+0.46*pow(0.5+0.5*sin(p1*6.0+1.3),1.6)
		var inner0 := center+radial0*(r0-w0)
		var outer0 := center+radial0*(r0+w0)
		var inner1 := center+radial1*(r1-w1)
		var outer1 := center+radial1*(r1+w1)
		if atmospheric:
			var mid0:=center+radial0*r0;var mid1:=center+radial1*r1
			var transparent:=tint;transparent.a=0.0
			_vertex(inner0,transparent);_vertex(mid0,c0);_vertex(mid1,c1)
			_vertex(inner0,transparent);_vertex(mid1,c1);_vertex(inner1,transparent)
			_vertex(mid0,c0);_vertex(outer0,transparent);_vertex(outer1,transparent)
			_vertex(mid0,c0);_vertex(outer1,transparent);_vertex(mid1,c1)
			continue
		_vertex(inner0,c0)
		_vertex(outer0,c0)
		_vertex(outer1,c1)
		_vertex(inner0,c0)
		_vertex(outer1,c1)
		_vertex(inner1,c1)

func _draw_particle(spark: Dictionary, right: Vector3, up: Vector3) -> void:
	var elapsed := float(spark["age"])
	var progress := elapsed/float(spark["life"])
	var connected := bool(spark.get("trail",false))
	var center: Vector3 = spark["point"]+spark["velocity"]*elapsed
	if not connected:
		center -= Vector3.UP*elapsed*elapsed*1.4
	var size := float(spark["size"])*pow(1.0-progress,0.65)
	var color: Color = spark["tint"]
	color.a = (1.0-progress)*0.95
	if connected:
		var velocity: Vector3 = spark["velocity"]
		var travel := (right*velocity.dot(right)+up*velocity.dot(up)).normalized()
		if travel.length_squared()<0.01:
			travel = up
		# An optical taper follows the small moving mote back along its actual
		# path; three gradient vertices are cheaper than an individual ribbon.
		var lateral := right.cross(up).cross(travel).normalized()
		var trail := minf(0.14,velocity.length()*elapsed*0.72)
		var tail_color := color
		tail_color.a *= 0.12
		_vertex(center-travel*trail,tail_color)
		_vertex(center+lateral*size*0.60,color)
		_vertex(center-lateral*size*0.60,color)
		_soft_glow(center+travel*size*0.30,right,up,size*0.95,size*0.70,color,color.a,7)
		return

	_soft_glow(center,right,up,size*0.90,size*1.2,color,color.a,7)

func _vertex(point: Vector3,color: Color) -> void:
	effect_mesh.surface_set_color(color)
	effect_mesh.surface_add_vertex(point)
