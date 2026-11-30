extends Control
## Native-resolution, non-gameplay status preview for the fantasy presentation lab.
## A separate layer keeps text, charge pips and time cues above the pixelated scene.
var state:=""
var phase:=0.0
var effects_enabled:=true
const LABELS={
	"class_impact/lumen_spark":"GOLPE / CHISPA DE LUCERO",
	"class_impact/prism_ripple":"GOLPE / ONDA PRISMÁTICA",
	"class_impact/moon_shards":"GOLPE / DESTELLO LUNAR",
	"class_impact/eclipse_flower":"GOLPE / FLOR DEL ECLIPSE",
	"class_impact/aurora_pillars":"GOLPE / PILARES DE AURORA",
	"class_impact/gravity_chime":"GOLPE / CAMPANAS DE GRAVEDAD",
	"class_impact/nebula_wreath":"CIERRE / CORONA DE NEBULOSA",
	"class_impact/celestial_gate":"CIERRE / PORTAL CELESTE",
	"soul_gather":"ALMA / CANALIZACIÓN", "soul_hold":"ALMA / RESONANCIA",
	"soul_release":"ALMA / ECO LUMINOSO", "seal_bloom":"ALMA / SELLO ASTRAL",
	"shield_appear":"PROTECCIÓN / APARICIÓN", "shield_hold":"PROTECCIÓN / ACTIVA",
	"shield_dissolve":"PROTECCIÓN / DISOLUCIÓN", "guard_confirm":"PROTECCIÓN / CONFIRMACIÓN",
	"guard_depleted":"PROTECCIÓN / AGOTADA", "guard_recharge":"PROTECCIÓN / RECONSTITUCIÓN",
	"time_enter":"TIEMPO / ENTRADA", "time_hold":"FOCO TEMPORAL / 28%",
	"time_frozen":"INSTANTE DETENIDO / 0%", "time_exit":"TIEMPO / REGRESO",
	"light_reaction":"RESONANCIA / REACCIÓN", "soul_fade":"ALMA / AGOTAMIENTO", "soul_restore":"ALMA / RECOMPOSICIÓN"
}
func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
func set_state(id:String,normalized_phase:float,enabled:bool):
	state=id;phase=clampf(normalized_phase,0.0,1.0);effects_enabled=enabled;queue_redraw()
static func charges_for_state(id:String,p:float)->int:
	if id=="guard_confirm":return 1
	if id=="guard_depleted":return 0
	if id=="guard_recharge":return 0 if p<0.72 else 2
	if id.begins_with("guard_") or id.begins_with("shield_"):return 2
	return -1
func _draw():
	if state.is_empty() or not LABELS.has(state):return
	var height=minf(size.y,size.x*9.0/16.0)
	var rect=Rect2(Vector2((size.x-height*16/9)*0.5,(size.y-height)*0.5),Vector2(height*16/9,height))
	if rect.size.y<40:return
	var is_guard=state.begins_with("shield_") or state.begins_with("guard_")
	var is_time=state.begins_with("time_")
	var accent=Color("ffd27a")
	if is_guard:accent=Color("78e4ec") if state!="guard_depleted" else Color("f0c5ff")
	if state=="guard_recharge":accent=Color("c6f3ae")
	elif is_time:accent=Color("c4a8ff") if state=="time_frozen" else Color("82ebce")
	elif state in ["light_reaction","soul_fade","seal_bloom"]:accent=Color("ddadf1")
	if state=="soul_fade":accent=Color("f3d0ff")
	if state=="time_exit":accent=Color("dfd1be")
	if is_time and effects_enabled:
		# Restrained edge tint preserves the figure and the rest of the UI.
		var strength=sin(phase*PI)*0.7 if state in ["time_enter","time_exit"] else 0.55
		var edge_color=accent;edge_color.a=0.14*strength
		var outer=rect.grow(-2.0)
		draw_rect(outer,edge_color,false,4.0)
		var corner=accent;corner.a=0.77*strength
		for i in range(4):
			var x=outer.position.x if i%2==0 else outer.end.x
			var y=outer.position.y if i<2 else outer.end.y
			var sx=1.0 if i%2==0 else -1.0
			var sy=1.0 if i<2 else -1.0
			draw_line(Vector2(x,y),Vector2(x+30*sx,y),corner,2.0)
			draw_line(Vector2(x,y),Vector2(x,y+30*sy),corner,2.0)
	var origin=rect.position+Vector2(12,12)
	var card=Rect2(origin,Vector2(minf(274.0,rect.size.x-24.0),74.0 if is_guard else 63.0))
	draw_rect(card,Color(0.033,0.065,0.105,0.92));draw_rect(card,Color(accent,0.72),false,1.0)
	var font=ThemeDB.fallback_font
	draw_string(font,origin+Vector2(10,20),LABELS[state],HORIZONTAL_ALIGNMENT_LEFT,-1,13,accent)
	var subtitle="VISTA DE EFECTOS" if effects_enabled else "SOLO ESQUELETO"
	if state=="guard_depleted":subtitle+=" · AGOTADA"
	if state=="soul_fade":subtitle+=" · SIN RESONANCIA"
	draw_string(font,origin+Vector2(10,38),subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("f2f3f5"))
	var progress_rect=Rect2(origin+Vector2(10,48),Vector2(card.size.x-20,5))
	draw_rect(progress_rect,Color("263746"));draw_rect(Rect2(progress_rect.position,Vector2(progress_rect.size.x*phase,5)),accent)
	if is_guard:
		var count=charges_for_state(state,phase)
		for i in range(2):
			var pip=Rect2(origin+Vector2(10+i*27,58),Vector2(22,9))
			draw_rect(pip,accent if i<count else Color("293746"));draw_rect(pip,Color(accent,0.67),false,1.0)
		draw_string(font,origin+Vector2(73,67),"CARGAS %d / 2"%count,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("dce8ea"))
