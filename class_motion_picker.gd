extends Control
## Native, responsive movement assignment view. The controller owns compatibility,
## persistence and the actual runtime assignment; the view never rewrites clips.
signal close_requested
signal preview_requested(class_index:int, clip_id:String)
const ROSTER=preload("res://demo_classes.gd")

var controller
var selected_class:int=-1
var selected_slot:String=""
var selected_clip:String=""
var slots:Array=[]
var clips:Array=[]
var class_select:OptionButton
var slot_list:ItemList
var filter_edit:LineEdit
var clip_list:ItemList
var current_label:Label
var selected_label:Label
var description_label:Label
var feedback:Label
var clip_count:Label
var apply_button:Button
var preview_button:Button
var restore_button:Button
var restore_class_button:Button
var close_button:Button
var built:=false
var layout:MarginContainer

func configure(new_controller,initial_class:int)->void:
	controller=new_controller
	selected_class=initial_class if ROSTER.is_active(initial_class) else ROSTER.DEFAULT_ID
	if built:_load_classes()

func _ready()->void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	_build()
	if controller!=null:_load_classes()
	resized.connect(_fit_layout)
	_fit_layout()

func _fit_layout():
	if not is_instance_valid(layout):return
	var factor:=minf(1.0,minf(size.x/1280.0,size.y/720.0))
	if factor<0.01:return
	layout.scale=Vector2.ONE*factor
	layout.position=Vector2.ZERO
	layout.size=size/factor

func _style(fill:Color,border:Color,radius:int=6)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill;s.border_color=border
	s.set_corner_radius_all(radius);s.set_border_width_all(1)
	s.content_margin_left=10.0;s.content_margin_right=10.0
	s.content_margin_top=8.0;s.content_margin_bottom=8.0
	return s

func _label(content:String,points:int,tint:Color=Color("d9e8eb"))->Label:
	var l:=Label.new();l.text=content
	l.add_theme_font_size_override("font_size",points)
	l.add_theme_color_override("font_color",tint)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

func _button(content:String,primary:=false)->Button:
	var b:=Button.new();b.text=content
	b.custom_minimum_size.y=30
	b.add_theme_font_size_override("font_size",14)
	b.add_theme_color_override("font_color",Color("f2ead5") if primary else Color("d8e9eb"))
	b.add_theme_stylebox_override("normal",_style(Color("374337") if primary else Color("172a39"),Color("c7a66f") if primary else Color("44646c")))
	b.add_theme_stylebox_override("hover",_style(Color("4d5c43") if primary else Color("284454"),Color("e4ca93")))
	b.add_theme_stylebox_override("pressed",_style(Color("263943"),Color("e4ca93")))
	b.add_theme_stylebox_override("disabled",_style(Color("14212b"),Color("293c44")))
	return b

func _list()->ItemList:
	var l:=ItemList.new()
	l.size_flags_vertical=Control.SIZE_EXPAND_FILL
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size",13)
	l.add_theme_constant_override("v_separation",7)
	l.add_theme_stylebox_override("panel",_style(Color("0c1824"),Color("2e4655"),4))
	l.add_theme_stylebox_override("selected",_style(Color("234753"),Color("75c6ce"),3))
	l.add_theme_stylebox_override("selected_focus",_style(Color("2b5360"),Color("8fd9de"),3))
	l.add_theme_color_override("font_color",Color("d7e6ea"))
	l.add_theme_color_override("font_selected_color",Color("fff0cf"))
	return l

func _build()->void:
	built=true
	var background:=ColorRect.new();background.color=Color(0.025,0.048,0.079,0.98)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(background)
	var margin:=MarginContainer.new();layout=margin;margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	for edge in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+edge,18)
	add_child(margin)
	var panel:=PanelContainer.new();panel.add_theme_stylebox_override("panel",_style(Color("0f202e"),Color("456370"),9));margin.add_child(panel)
	var outer:=VBoxContainer.new();outer.add_theme_constant_override("separation",10);panel.add_child(outer)
	var header:=HBoxContainer.new();header.add_theme_constant_override("separation",14);outer.add_child(header)
	var titles:=VBoxContainer.new();titles.size_flags_horizontal=Control.SIZE_EXPAND_FILL;titles.add_theme_constant_override("separation",2);header.add_child(titles)
	titles.add_child(_label("NOSTONLINE  /  TALLER DEL ECLIPSE",11,Color("c7a66f")))
	titles.add_child(_label("Animaciones Meshy por clase",24,Color("f4e9d2")))
	close_button=_button("Volver · Esc");close_button.pressed.connect(func():close_requested.emit(),CONNECT_DEFERRED);header.add_child(close_button)
	var rule:=HSeparator.new();outer.add_child(rule)
	var class_row:=HBoxContainer.new();class_row.add_theme_constant_override("separation",12);outer.add_child(class_row)
	class_row.add_child(_label("CLASE",13,Color("83d5d8")))
	class_select=OptionButton.new();class_select.custom_minimum_size.x=270;class_select.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	class_select.add_theme_font_size_override("font_size",14)
	class_select.add_theme_stylebox_override("normal",_style(Color("162c3a"),Color("486974")))
	class_select.item_selected.connect(_on_class_selected);class_row.add_child(class_select)
	var class_note:=_label("Selección independiente por personaje",12,Color("9fb8c2"));class_row.add_child(class_note)
	var body:=HBoxContainer.new();body.add_theme_constant_override("separation",12);body.size_flags_vertical=Control.SIZE_EXPAND_FILL;outer.add_child(body)
	var a:=VBoxContainer.new();a.custom_minimum_size.x=200;a.size_flags_horizontal=Control.SIZE_EXPAND_FILL;a.size_flags_stretch_ratio=0.82;a.add_theme_constant_override("separation",5);body.add_child(a)
	a.add_child(_label("1  ·  ACCIÓN DEL JUEGO",13,Color("c7a66f")))
	slot_list=_list();slot_list.item_selected.connect(_on_slot_selected);a.add_child(slot_list)
	var b:=VBoxContainer.new();b.custom_minimum_size.x=260;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.size_flags_stretch_ratio=1.24;b.add_theme_constant_override("separation",5);body.add_child(b)
	b.add_child(_label("2  ·  CLIPS MESHY COMPATIBLES",13,Color("c7a66f")))
	filter_edit=LineEdit.new();filter_edit.placeholder_text="Buscar por nombre o ID…";filter_edit.clear_button_enabled=true
	filter_edit.add_theme_stylebox_override("normal",_style(Color("0a1823"),Color("345765")))
	filter_edit.add_theme_font_size_override("font_size",14);filter_edit.text_changed.connect(_filter_clips);b.add_child(filter_edit)
	clip_list=_list();clip_list.item_selected.connect(_on_clip_selected);b.add_child(clip_list)
	clip_count=_label("",11,Color("95b4be"));b.add_child(clip_count)
	var d:=VBoxContainer.new();d.custom_minimum_size.x=248;d.size_flags_horizontal=Control.SIZE_EXPAND_FILL;d.size_flags_stretch_ratio=1.00;d.add_theme_constant_override("separation",7);body.add_child(d)
	d.add_child(_label("3  ·  VINCULAR Y GUARDAR",13,Color("c7a66f")))
	var detail_panel:=PanelContainer.new();detail_panel.size_flags_vertical=Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel",_style(Color("152b37"),Color("41616b"),5));d.add_child(detail_panel)
	var scroll:=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;detail_panel.add_child(scroll)
	var detail:=VBoxContainer.new();detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL;detail.add_theme_constant_override("separation",7);scroll.add_child(detail)
	detail.add_child(_label("MOVIMIENTO EN USO",11,Color("90cbd2")))
	current_label=_label("Selecciona una acción",14,Color("f1ead8"));current_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;detail.add_child(current_label)
	detail.add_child(HSeparator.new())
	detail.add_child(_label("CANDIDATO SELECCIONADO",11,Color("90cbd2")))
	selected_label=_label("—",15,Color("fff0d1"));selected_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;detail.add_child(selected_label)
	description_label=_label("Elige un movimiento de la lista.",12,Color("bdd1d7"));description_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;detail.add_child(description_label)
	apply_button=_button("Aplicar y guardar",true);apply_button.pressed.connect(_assign_selected);d.add_child(apply_button)
	preview_button=_button("Vista previa");preview_button.pressed.connect(_preview_selected,CONNECT_DEFERRED);d.add_child(preview_button)
	var resets:=HBoxContainer.new();resets.add_theme_constant_override("separation",6);d.add_child(resets)
	restore_button=_button("Restaurar acción");restore_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;restore_button.pressed.connect(_restore_slot);resets.add_child(restore_button)
	restore_class_button=_button("Restaurar clase");restore_class_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;restore_class_button.pressed.connect(_restore_class);resets.add_child(restore_class_button)
	feedback=_label("Selecciona una acción y una animación Meshy.",12,Color("9ccbd1"));outer.add_child(feedback)
	_refresh_details()

func _load_classes()->void:
	class_select.clear()
	var values:Array=controller.get_class_choices()
	var pick:=0
	for item in values:
		var id:int=int(item.get("id",-1))
		if not ROSTER.is_active(id):continue
		class_select.add_item(str(item.get("label","Clase")),id)
		var i:=class_select.item_count-1
		class_select.set_item_metadata(i,id)
		if id==selected_class:pick=i
	if class_select.item_count>0:
		class_select.select(pick);selected_class=int(class_select.get_item_metadata(pick))
	else:selected_class=-1
	_load_slots()

func _on_class_selected(index:int)->void:
	selected_class=int(class_select.get_item_metadata(index))
	_feedback("Clase seleccionada: "+class_select.get_item_text(index)+".")
	_load_slots()

func _load_slots()->void:
	slot_list.clear();clips.clear()
	slots=controller.get_slot_choices() if controller!=null and selected_class>=0 else []
	var prior:=selected_slot
	selected_slot=""
	var section:="";var first:=-1;var pick:=-1
	for slot in slots:
		var next_section:=str(slot.get("section","Movimientos"))
		if next_section!=section:
			section=next_section
			var h:=slot_list.add_item(section.to_upper())
			slot_list.set_item_selectable(h,false);slot_list.set_item_custom_fg_color(h,Color("7aa5af"))
			# No metadata on a section row; it is not an assignable slot.
		var i:=slot_list.add_item(str(slot.get("label",slot.id)))
		slot_list.set_item_metadata(i,str(slot.id))
		var saved:String=controller.get_assignment(selected_class,str(slot.id)) if selected_class>=0 else ""
		if not saved.is_empty():slot_list.set_item_custom_fg_color(i,Color("d6bd83"))
		if first<0:first=i
		if str(slot.id)==prior:pick=i
	if pick<0:pick=first
	if pick>=0:
		slot_list.select(pick);_on_slot_selected(pick)
	else:_refresh_details()

func _on_slot_selected(index:int)->void:
	var data=slot_list.get_item_metadata(index)
	if data==null:return
	selected_slot=str(data)
	selected_clip=controller.get_effective_clip(selected_class,selected_slot)
	clips=controller.get_clip_choices(selected_slot)
	filter_edit.text=""
	_filter_clips("")

func _find_clip(id:String)->Dictionary:
	for item in clips:
		if str(item.get("id",""))==id:return item
	return {}

func _filter_clips(search:String)->void:
	clip_list.clear()
	var needle:=search.strip_edges().to_lower()
	var pick:=-1
	for item in clips:
		var id:=str(item.get("id",""))
		if id.is_empty():continue
		var label:=str(item.get("label",id))
		var description:=str(item.get("description",""))
		if not needle.is_empty() and not (needle in (label+" "+id+" "+description).to_lower()):continue
		var index:=clip_list.add_item(label)
		clip_list.set_item_metadata(index,id)
		clip_list.set_item_tooltip(index,id+"\n"+description)
		if id==selected_clip:pick=index
	clip_count.text="%d de %d clips Meshy · compatibles con esta acción"%[clip_list.item_count,clips.size()]
	if pick<0 and clip_list.item_count>0:pick=0
	if pick>=0:
		clip_list.select(pick);selected_clip=str(clip_list.get_item_metadata(pick))
	else:selected_clip=""
	_refresh_details()

func _on_clip_selected(index:int)->void:
	selected_clip=str(clip_list.get_item_metadata(index));_refresh_details()

func _refresh_details()->void:
	if not is_instance_valid(apply_button):return
	var valid:=controller!=null and selected_class>=0 and not selected_slot.is_empty()
	var candidate:=_find_clip(selected_clip)
	if valid:
		var effective:String=controller.get_effective_clip(selected_class,selected_slot)
		var assigned:String=controller.get_assignment(selected_class,selected_slot)
		var actual:=_find_clip(effective)
		if effective.is_empty():
			current_label.text="Según el combo J / K\n· Predeterminado"
		else:
			current_label.text=str(actual.get("label",effective))+"\n"+("· Predeterminado Meshy" if assigned.is_empty() else "· Personalizado Meshy")
		restore_button.disabled=assigned.is_empty()
		apply_button.disabled=candidate.is_empty() or effective==selected_clip
	else:
		current_label.text="Selecciona una acción";restore_button.disabled=true;apply_button.disabled=true
	selected_label.text=str(candidate.get("label","Sin selección"))
	description_label.text=str(candidate.get("id",""))+"\n"+str(candidate.get("description","Elige un movimiento compatible."))
	preview_button.disabled=not valid or candidate.is_empty()
	restore_class_button.disabled=selected_class<0

func _feedback(message:String,ok:=true)->void:
	feedback.text=message;feedback.add_theme_color_override("font_color",Color("92e2ca") if ok else Color("ffb6a5"))

func _assign_selected()->void:
	if not apply_button.disabled and controller.assign(selected_class,selected_slot,selected_clip):
		_feedback("Guardado para esta clase: "+str(_find_clip(selected_clip).get("label",selected_clip)))
		_load_slots()
	else:_feedback("La asignación no pudo guardarse.",false)

func _restore_slot()->void:
	if controller!=null and controller.assign(selected_class,selected_slot,""):
		_feedback("Acción restaurada a su selección Meshy predeterminada.");_load_slots()
	else:_feedback("No se pudo restaurar la acción.",false)

func _restore_class()->void:
	if controller!=null and controller.reset_class(selected_class):
		_feedback("Movimientos predeterminados restaurados para esta clase.");_load_slots()
	else:_feedback("No se pudo restaurar la clase.",false)

func _preview_selected()->void:
	if not preview_button.disabled:preview_requested.emit(selected_class,selected_clip)

func _unhandled_key_input(event:InputEvent)->void:
	if not is_visible_in_tree():return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE,KEY_V]:
			close_requested.emit()
