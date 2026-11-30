extends Control
## Optional UI-only award stamp for confirmed virtual finishers.
## Nothing is rendered until observe_contact receives an actual, new stage-3
## contact. There is no dependency on arena or gameplay scripts.

const NAMES := {
	"JJJ":"ECO TRIPLE", "JJK":"ECLIPSE ASCENDENTE",
	"JKJ":"CONTRAECO", "JKK":"DOBLE RESONANCIA",
	"KJJ":"OLEADA LIGERA", "KJK":"RITMO QUEBRADO",
	"KKJ":"RUPTURA Y ECO", "KKK":"ECLIPSE TRIPLE"
}
const CYAN := Color("78e4e6")
const GOLD := Color("f5c776")
const INK := Color("121d2e")
const LIFESPAN := 0.88
const BASE_SIZE := Vector2(308,76)
var _pattern := ""
var _age := 0.0
var _last_serial := 0
var _view_rect := Rect2(Vector2.ZERO,Vector2(1280,720))
var _scale := 1.0
var _headline: Label
var _eyebrow: Label
var _pattern_labels: Array[Label] = []
var _font := ThemeDB.fallback_font

func _ready() -> void:
	name = "EclipseFinishBadge"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	z_index = 20
	_eyebrow = _make_label(Color("a8bbc9"))
	_headline = _make_label(Color("ecf3f6"))
	for i in range(3):
		var item := _make_label(CYAN)
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_pattern_labels.append(item)
	_layout()
	hide()
	set_process(false)

## Receives the visible game rect (already aspect-fit by the host view).
## The award sits away from central action: top-right at every resolution.
func set_presentation_rect(rect: Rect2) -> void:
	_view_rect = rect
	_layout()

## FX event + monotonic confirmed contact count. Polling once per process is
## safe: repeated frames and non-final/missed cues never recreate the badge.
func observe_contact(event: Dictionary, serial: int) -> bool:
	if serial<=_last_serial:
		return false
	_last_serial=serial
	if String(event.get("kind",""))!="combat" or int(event.get("stage",0))!=3:
		return false
	var pattern := String(event.get("pattern","")).to_upper()
	if not NAMES.has(pattern):
		return false
	_pattern=pattern
	_age=0.0
	_eyebrow.text="REMATE CONFIRMADO"
	_headline.text=NAMES[pattern]
	for i in range(3):
		_pattern_labels[i].text=_pattern[i]
		_pattern_labels[i].add_theme_color_override("font_color",_color(_pattern[i]))
	_layout()
	modulate.a=1.0
	show()
	set_process(true)
	queue_redraw()
	return true

func reset_contact_serial() -> void:
	_last_serial=0
	dismiss_result()

## Optional host hook when a fresh chain misses or the view changes. It does
## not reset the observed serial, so the old confirmed contact cannot replay.
func dismiss_result() -> void:
	_pattern=""
	_age=0.0
	hide()
	set_process(false)

func _make_label(tint: Color) -> Label:
	var item := Label.new()
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	item.focus_mode=Control.FOCUS_NONE
	item.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	item.add_theme_color_override("font_color",tint)
	add_child(item)
	return item

func _layout() -> void:
	if not is_instance_valid(_headline):
		return
	_scale=clampf(_view_rect.size.x/1280.0,0.68,1.22)
	size=(BASE_SIZE*_scale).round()
	var margin := maxf(8.0,16.0*_scale)
	position=(_view_rect.position+Vector2(_view_rect.size.x-size.x-margin,margin)).round()
	_place(_eyebrow,64,6,234,19,maxi(10,roundi(11*_scale)))
	var title_size := maxi(12,roundi(17*_scale))
	var max_title_width:=234.0*_scale
	while title_size>10 and _font.get_string_size(_headline.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x>max_title_width:
		title_size-=1
	_place(_headline,64,23,234,26,title_size)
	for i in range(3):
		_place(_pattern_labels[i],65+i*27,50,23,19,maxi(10,roundi(12*_scale)))
	queue_redraw()

func _place(label:Label,x:float,y:float,w:float,h:float,font_size:int) -> void:
	label.position=(Vector2(x,y)*_scale).round()
	label.size=(Vector2(w,h)*_scale).round()
	label.add_theme_font_size_override("font_size",font_size)

func _process(delta: float) -> void:
	_age+=maxf(0.0,delta)
	if _age>=LIFESPAN:
		hide()
		set_process(false)
		return
	# Immediate state confirmation, then a gentle entrance/exit independent
	# of frame rate. The effect does not block input or camera.
	var entrance := lerpf(0.76,1.0,smoothstep(0.0,0.075,_age))
	var exit := 1.0-smoothstep(0.69,LIFESPAN,_age)
	modulate.a=entrance*exit
	queue_redraw()

func _color(letter:String) -> Color:
	return GOLD if letter=="K" else CYAN

func _draw() -> void:
	if _pattern.is_empty():
		return
	var accent := _color(_pattern[2])
	var alt := GOLD if accent==CYAN else CYAN
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE*_scale)
	# Cut-corner identity card. Native vector primitives; no external sprites.
	var plate := PackedVector2Array([Vector2(0,8),Vector2(8,0),Vector2(298,0),Vector2(308,10),Vector2(308,66),Vector2(298,76),Vector2(8,76),Vector2(0,68)])
	draw_colored_polygon(plate,Color(INK.r,INK.g,INK.b,0.94))
	var border := plate.duplicate()
	border.append(border[0])
	draw_polyline(border,accent.darkened(0.30),1.5)
	draw_line(Vector2(8,1),Vector2(58,1),accent,2)
	draw_line(Vector2(55,9),Vector2(55,66),Color("425363"),1)
	_render_glyph(Vector2(28,38),accent,alt)
	for i in range(3):
		var rect:=Rect2(Vector2(65+i*27,50),Vector2(23,19))
		var c:=_color(_pattern[i])
		draw_rect(rect,Color(c.r,c.g,c.b,0.12))
		draw_rect(rect,c.darkened(0.33),false,1.5)
	# Lifetime is a subtle underline, not a new gameplay indicator.
	var remaining := clampf(1.0-_age/LIFESPAN,0.0,1.0)
	draw_line(Vector2(151,64),Vector2(151+144*remaining,64),Color(accent.r,accent.g,accent.b,0.66),1.5)
	draw_set_transform(Vector2.ZERO)

func _render_glyph(c: Vector2,accent:Color,alt:Color) -> void:
	match _pattern:
		"JJJ":
			# Three offset concentric ribbons.
			for i in range(3):
				_diamond(c+Vector2(float(i-1)*7.0,float(1-i)*4.0),13.0-float(i)*3.0,accent,2.0)
		"JJK":
			# Stepped prism and tip.
			_poly(c,[Vector2(-13,11),Vector2(-5,11),Vector2(-5,2),Vector2(4,2),Vector2(4,-7),Vector2(13,-7)],alt,2.2)
			_diamond(c+Vector2(10,-12),5,accent,2.1)
		"JKJ":
			# Two crossing crescents, visually unlike the prism.
			draw_arc(c+Vector2(-5,0),13,-1.48,1.48,13,accent,2.2)
			draw_arc(c+Vector2(5,0),13,1.65,4.63,13,alt,2.2)
			_diamond(c,4,accent,1.8)
		"JKK":
			# Paired resonance chambers with a shared center mark.
			draw_circle(c+Vector2(-8,-3),10,accent,false,2)
			draw_circle(c+Vector2(8,3),10,accent,false,2)
			_diamond(c,4,alt,1.8)
		"KJJ":
			# Two flowing abstract wave lines and one gold point.
			var wave:=PackedVector2Array()
			for i in range(9):
				wave.append(c+Vector2(-15+float(i)*3.75,sin(float(i)*PI/4.0)*5.2))
			draw_polyline(wave,accent,2.5)
			var lower:=PackedVector2Array()
			for p in wave:
				lower.append(p+Vector2(0,7))
			draw_polyline(lower,accent.darkened(0.15),1.7)
			draw_circle(c+Vector2(14,-11),2.5,alt)
		"KJK":
			# Broken staggered cadence: three separated luminous strokes.
			for i in range(3):
				var p:=c+Vector2((i-1)*10,(1-i)*7)
				draw_line(p+Vector2(-5,6),p+Vector2(5,-6),accent if i!=1 else alt,3.2)
		"KKJ":
			# A broken orbit and an offset returning diamond.
			draw_arc(c,14,0.24,2.66,15,alt,2.7)
			draw_arc(c,14,3.36,5.76,15,alt,2.7)
			_diamond(c+Vector2(5,-3),7,accent,2.1)
			draw_circle(c+Vector2(-5,3),2.2,accent)
		"KKK":
			# Three orbital arcs around a dark eclipse center.
			for i in range(3):
				var start:=float(i)*TAU/3.0-PI*0.5
				draw_arc(c,15,start,start+1.72,10,accent,2.5)
			draw_circle(c,7,accent,false,2.1)
			draw_circle(c+Vector2(-3,3),3.0,accent)

func _diamond(c:Vector2,r:float,tint:Color,width:float) -> void:
	_poly(c,[Vector2(0,-r),Vector2(r,0),Vector2(0,r),Vector2(-r,0),Vector2(0,-r)],tint,width)

func _poly(c:Vector2,points:Array,tint:Color,width:float) -> void:
	var line:=PackedVector2Array()
	for p in points:
		line.append(c+Vector2(p))
	draw_polyline(line,tint,width)
