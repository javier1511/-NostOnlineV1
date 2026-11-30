extends PanelContainer
## Always-visible, clickable loadout; keys and status are shown on each card.
signal cast_requested(slot:int)
signal edit_requested

var controller
var slots:Array[Button]=[]
var class_label:Label
var edit_button:Button
var cached:Array[String]=["","",""]

func _panel(bg:Color,border:Color,radius:=8)->StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=bg;s.border_color=border
	s.set_border_width_all(1);s.set_corner_radius_all(radius)
	s.content_margin_left=8;s.content_margin_right=8;s.content_margin_top=5;s.content_margin_bottom=5
	return s

func _ready()->void:
	name="BarraHabilidades"
	mouse_filter=Control.MOUSE_FILTER_STOP
	var backdrop:=_panel(Color("10202efa"),Color("a28b64"))
	backdrop.shadow_color=Color(0.015,0.025,0.045,0.75)
	backdrop.shadow_size=7;backdrop.shadow_offset=Vector2(0,3)
	add_theme_stylebox_override("panel",backdrop)
	var content:=VBoxContainer.new();content.add_theme_constant_override("separation",3);add_child(content)
	var header:=HBoxContainer.new();content.add_child(header)
	class_label=Label.new();class_label.text="HABILIDADES";class_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	class_label.add_theme_font_size_override("font_size",12);class_label.add_theme_color_override("font_color",Color("e7d3a4"));header.add_child(class_label)
	edit_button=Button.new();edit_button.text="Editar habilidades  [U]";edit_button.add_theme_font_size_override("font_size",12)
	edit_button.add_theme_stylebox_override("normal",_panel(Color("243b4d"),Color("7997a1"),5))
	edit_button.add_theme_stylebox_override("hover",_panel(Color("395869"),Color("d3bd8b"),5))
	edit_button.pressed.connect(func():edit_requested.emit());header.add_child(edit_button)
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",7);content.add_child(row)
	for i in range(3):
		var b:=Button.new();b.custom_minimum_size=Vector2(178,47);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.clip_text=true
		b.add_theme_font_size_override("font_size",13);b.add_theme_color_override("font_color",Color("f1e8d9"))
		b.add_theme_stylebox_override("normal",_panel(Color("223a4a"),Color("748f96"),6))
		b.add_theme_stylebox_override("hover",_panel(Color("3c5b69"),Color("ebd39b"),6))
		b.add_theme_stylebox_override("pressed",_panel(Color("355362"),Color("ccba92"),6))
		b.add_theme_stylebox_override("disabled",_panel(Color("192630"),Color("4c575d"),6))
		b.add_theme_color_override("font_disabled_color",Color("a3b0b8"))
		b.pressed.connect(func():cast_requested.emit(i));slots.append(b);row.add_child(b)
	set_meta("natural_size",Vector2(566,82))

func refresh(class_id:int,soul:float,display_name:String)->void:
	if controller==null or slots.size()!=3:return
	class_label.text="HABILIDADES · "+display_name
	for i in range(3):
		var status:Dictionary=controller.get_slot_status(class_id,i,soul)
		var id:=String(status.get("id",""));var title:=String(status.get("label","Sin asignar"))
		if title.is_empty():title="Sin asignar"
		var remaining:=float(status.get("remaining",0.0));var cost:=float(status.get("cost",0.0))
		var state:="Sin asignar" if id.is_empty() else ("Archivada · restaurar en L" if bool(status.get("archived",false)) else ("%.1f s de recarga"%remaining if remaining>0.01 else ("Alma insuficiente" if soul<cost else "Alma %d · Lista"%roundi(cost))))
		var value:="[%d]  %s\n%s"%[4+i,title,state]
		if cached[i]!=value:slots[i].text=value;cached[i]=value
		var ready:=bool(status.get("ready",false))
		slots[i].disabled=not ready and not id.is_empty()
		slots[i].tooltip_text="Pulsa %d o haz clic para usar. Cambia la habilidad con Editar habilidades."%(4+i) if not id.is_empty() else "Haz clic para asignar una habilidad a esta ranura."
