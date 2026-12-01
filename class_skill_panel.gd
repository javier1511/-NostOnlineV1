extends Control
## Direct skill picker: select a class, preview a real magical visual and
## assign it to 4 / 5 / 6. The preview uses its own 3D rig and never casts in
## the running arena or starts a gameplay cooldown.
signal closed
signal preview_requested(class_id:int,skill_id:String)
signal class_play_requested(class_id:int)

const LOADOUT=preload("res://class_skill_loadout.gd")
const MODEL=preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const WARDROBE=preload("res://demo_wardrobe.gd")
const AVATAR=preload("res://demo_avatar_display.gd")
const MATERIALS=preload("res://isometric_materials.gd")
const FX=preload("res://fantasy_combat_presentation.gd")
const CLASSES=preload("res://demo_classes.gd")

var controller
var preview_camera:Camera3D
var initial_class:=3
var selected_class:=3
var selected_skill:=""
var quality_msaa:=Viewport.MSAA_2X
var layout:MarginContainer
var class_select:OptionButton
var catalogue_list:ItemList
var slot_labels:Array[Label]=[]
var slot_clear_buttons:Array[Button]=[]
var assign_buttons:Array[Button]=[]
var skill_title:Label
var skill_summary:Label
var skill_metrics:Label
var preview_status:Label
var feedback:Label
var preview_button:Button
var play_class_button:Button

var stage:SubViewport
var preview_model:Node3D
var preview_rig:Skeleton3D
var preview_anim:AnimationPlayer
var preview_fx:Node3D
var preview_avatar=AVATAR.new()
var render_pairs:Array[Dictionary]=[]
var preview_spec:Dictionary={}
var preview_clip:=""
var preview_elapsed:=0.0
var preview_playing:=false
var _updating:=false
var _fit_pending:=false

func _ready()->void:
	if controller==null:
		controller=LOADOUT.new();controller.setup("")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	_build_theme()
	var background:=ColorRect.new();background.color=Color("0b1622");add_child(background);background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout=MarginContainer.new();add_child(layout)
	for side in ["left","right","top","bottom"]:layout.add_theme_constant_override("margin_"+side,20)
	var outer:=VBoxContainer.new();outer.add_theme_constant_override("separation",10);layout.add_child(outer)
	var header:=HBoxContainer.new();header.add_theme_constant_override("separation",12);outer.add_child(header)
	var title:=_label("HABILIDADES DE CLASE",25,Color("ebcf9b"));title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title)
	class_select=OptionButton.new();class_select.custom_minimum_size.x=225;header.add_child(class_select)
	class_select.item_selected.connect(_on_class_choice)
	play_class_button=_button("Jugar con esta clase",func():class_play_requested.emit(selected_class));header.add_child(play_class_button)
	play_class_button.visible=not class_play_requested.get_connections().is_empty()
	var close:=_button("Volver   [Esc]",func():closed.emit());header.add_child(close)
	outer.add_child(_label("1. Elige tu clase   ·   2. Prueba una habilidad   ·   3. Asígnala a una tecla (4, 5 o 6).",16,Color("b0c5d0")))
	var body:=HBoxContainer.new();body.add_theme_constant_override("separation",14);body.size_flags_vertical=Control.SIZE_EXPAND_FILL;outer.add_child(body)
	var left_panel:=_panel();left_panel.custom_minimum_size.x=435;body.add_child(left_panel)
	var left:=VBoxContainer.new();left.add_theme_constant_override("separation",9);left_panel.add_child(left)
	left.add_child(_label("TUS TRES RANURAS",17,Color("e1c89a")))
	for slot in range(3):
		var index:=slot
		var row:=HBoxContainer.new();row.add_theme_constant_override("separation",8);left.add_child(row)
		var key:=_label(LOADOUT.SLOT_LABELS[slot],23,Color("9ee2e0"));key.custom_minimum_size.x=28;row.add_child(key)
		var current:=_label("Sin habilidad",17,Color("e2edf0"));current.clip_text=true;current.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(current);slot_labels.append(current)
		var see:=_button("Ver",func():_preview_slot(index));row.add_child(see)
		var remove:=_button("Quitar",func():_clear_slot(index));row.add_child(remove);slot_clear_buttons.append(remove)
	left.add_child(_button("Restaurar habilidades de esta clase",_restore_defaults))
	var divider:=HSeparator.new();left.add_child(divider)
	left.add_child(_label("CATÁLOGO DE LA CLASE",17,Color("e1c89a")))
	catalogue_list=ItemList.new();catalogue_list.size_flags_vertical=Control.SIZE_EXPAND_FILL;catalogue_list.custom_minimum_size.y=155;catalogue_list.add_theme_constant_override("v_separation",8);left.add_child(catalogue_list)
	catalogue_list.item_selected.connect(_on_catalogue_item)
	var note:=_label("Las elecciones se guardan por clase. Reasignar una habilidad ya equipada intercambia sus teclas.",14,Color("9eb9c4"));note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;note.custom_minimum_size.x=375;left.add_child(note)
	var right_panel:=_panel();right_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_child(right_panel)
	var right:=VBoxContainer.new();right.add_theme_constant_override("separation",8);right_panel.add_child(right)
	var preview_head:=HBoxContainer.new();right.add_child(preview_head)
	skill_title=_label("Elige una habilidad",22,Color("ebcf9b"));skill_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;skill_title.clip_text=true;preview_head.add_child(skill_title)
	preview_button=_button("Probar efecto",preview_selected);preview_head.add_child(preview_button)
	var viewport_frame:=PanelContainer.new();viewport_frame.add_theme_stylebox_override("panel",_box(Color("243745"),Color("52717e"),6));viewport_frame.size_flags_vertical=Control.SIZE_EXPAND_FILL;right.add_child(viewport_frame)
	var display:=TextureRect.new();display.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;display.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;display.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR;display.custom_minimum_size.y=245;viewport_frame.add_child(display)
	preview_status=_label("Vista de prueba: no consume Alma ni inicia recarga",13,Color("a9d8dc"));right.add_child(preview_status)
	skill_summary=_label("",17,Color("e4edf2"));skill_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;skill_summary.custom_minimum_size=Vector2(520,42);right.add_child(skill_summary)
	skill_metrics=_label("",15,Color("c5dbe0"));skill_metrics.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;skill_metrics.custom_minimum_size.x=520;right.add_child(skill_metrics)
	var action_row:=HBoxContainer.new();action_row.add_theme_constant_override("separation",10);right.add_child(action_row)
	for slot in range(3):
		var index:=slot
		var assign:=_button("Asignar a "+LOADOUT.SLOT_LABELS[slot],func():assign_selected(index));assign.size_flags_horizontal=Control.SIZE_EXPAND_FILL;action_row.add_child(assign);assign_buttons.append(assign)
	feedback=_label("",15,Color("a4dec8"));outer.add_child(feedback)
	_build_stage(display)
	_load_classes()
	resized.connect(_fit_layout)
	layout.minimum_size_changed.connect(_schedule_fit_layout)
	_fit_layout()
	_schedule_fit_layout()

func _build_theme()->void:
	var skin:=Theme.new();skin.default_font_size=16
	skin.set_color("font_color","Label",Color("e5eced"))
	for type in ["Button","OptionButton","ItemList"]:
		skin.set_color("font_color",type,Color("e5eced"))
		skin.set_color("font_disabled_color",type,Color("748992"))
		for name in ["normal","panel","focus"]:skin.set_stylebox(name,type,_box(Color("203442"),Color("476775"),6))
		skin.set_stylebox("hover",type,_box(Color("314d5b"),Color("7ac9ca"),6))
		skin.set_stylebox("pressed",type,_box(Color("335360"),Color("8ed8d4"),6))
		skin.set_stylebox("disabled",type,_box(Color("172631"),Color("354955"),6))
	skin.set_stylebox("selected","ItemList",_box(Color("375865"),Color("78c7c8"),6))
	skin.set_stylebox("selected_focus","ItemList",_box(Color("375865"),Color("78c7c8"),6))
	theme=skin

func _box(bg:Color,border:Color,padding:float)->StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=bg;s.border_color=border;s.set_border_width_all(1);s.set_corner_radius_all(6)
	s.content_margin_left=padding;s.content_margin_right=padding;s.content_margin_top=padding;s.content_margin_bottom=padding
	return s

func _panel()->PanelContainer:
	var p:=PanelContainer.new();p.add_theme_stylebox_override("panel",_box(Color("132636"),Color("3e5668"),12));return p

func _label(text:String,size_px:int,color:Color)->Label:
	var l:=Label.new();l.text=text;l.add_theme_font_size_override("font_size",size_px);l.add_theme_color_override("font_color",color);return l

func _button(text:String,fn:Callable)->Button:
	var b:=Button.new();b.text=text;b.pressed.connect(fn);return b

func _fit_layout()->void:
	if not is_instance_valid(layout):return
	var factor:=minf(1.0,minf(size.x/1280.0,size.y/720.0))
	if factor<=0.001:return
	layout.scale=Vector2.ONE*factor;layout.position=Vector2.ZERO;layout.size=size/factor

func _schedule_fit_layout()->void:
	# Wrapped labels may temporarily report a huge minimum height before
	# their Container's first horizontal sort. Refit when that real width is
	# known rather than waiting for a user-initiated resize.
	if _fit_pending:return
	_fit_pending=true
	call_deferred("_fit_settled_layout")

func _fit_settled_layout()->void:
	_fit_pending=false
	_fit_layout()

func _load_classes()->void:
	class_select.clear()
	for row in controller.get_class_choices():
		class_select.add_item(String(row.label),int(row.id))
	select_class(initial_class if LOADOUT.CLASS_IDS.has(initial_class) else 3)

func _on_class_choice(index:int)->void:
	if not _updating:select_class(class_select.get_item_id(index))

func select_class(class_id:int)->void:
	if not LOADOUT.CLASS_IDS.has(class_id):return
	selected_class=class_id
	_updating=true
	for i in range(class_select.item_count):
		if class_select.get_item_id(i)==class_id:class_select.select(i)
	_updating=false
	_show_preview_class(class_id)
	_refresh_slots()
	catalogue_list.clear()
	for skill in controller.get_catalogue(class_id):
		var idx:=catalogue_list.add_item(String(skill.label)+"   ·   "+("Sin costo" if float(skill.cost)==0.0 else "%d Alma"%int(skill.cost)))
		catalogue_list.set_item_metadata(idx,String(skill.id));catalogue_list.set_item_tooltip(idx,String(skill.summary))
	var first:String=controller.get_assignment(class_id,0)
	if not controller.is_skill_available(first):first=String(controller.get_catalogue(class_id)[0].id)
	select_skill(first)
	_feedback("Configurando %s. Las otras clases conservan sus propias ranuras."%CLASSES.CLASSES[class_id].name)

func _on_catalogue_item(index:int)->void:
	if not _updating:select_skill(String(catalogue_list.get_item_metadata(index)))

func select_skill(skill_id:String)->void:
	var spec:Dictionary=controller.get_skill(skill_id)
	if spec.is_empty() or int(spec.class_id)!=selected_class or not controller.is_skill_available(skill_id):return
	selected_skill=skill_id
	_updating=true
	for i in range(catalogue_list.item_count):
		if String(catalogue_list.get_item_metadata(i))==skill_id:catalogue_list.select(i);catalogue_list.ensure_current_is_visible();break
	_updating=false
	skill_title.text=String(spec.label)
	skill_summary.text=String(spec.summary)
	var duration_text:="Canalización 7,2 s" if String(spec.id)==LOADOUT.LUNAR_ID else ("Instantánea" if float(spec.duration)==0.0 else "%.1f s"%float(spec.duration))
	skill_metrics.text="Alma: %d   ·   Recarga: %.1f s   ·   Efecto: %s"%[int(spec.cost),float(spec.cooldown),duration_text]
	_refresh_slots()
	_start_preview(spec)

func _refresh_slots()->void:
	for slot in range(slot_labels.size()):
		var current:String=controller.get_assignment(selected_class,slot)
		var data:Dictionary=controller.get_skill(current)
		var archived:bool=not data.is_empty() and not controller.is_skill_available(current)
		slot_labels[slot].text=String(data.get("label","Sin habilidad"))+(" · Archivada" if archived else "")
		slot_labels[slot].tooltip_text="Movimiento archivado. Restáuralo en L." if archived else String(data.get("summary","Ranura libre"))
		slot_clear_buttons[slot].disabled=current.is_empty()
		if slot<assign_buttons.size():assign_buttons[slot].disabled=not controller.is_skill_available(selected_skill) or current==selected_skill

func _preview_slot(slot:int)->void:
	var id:String=controller.get_assignment(selected_class,slot)
	if not id.is_empty():select_skill(id)

func assign_selected(slot:int)->bool:
	if selected_skill.is_empty():return false
	var success:bool=controller.assign(selected_class,slot,selected_skill)
	_refresh_slots()
	if success:_feedback("Guardado: %s en tecla %s."%[controller.get_skill(selected_skill).label,LOADOUT.SLOT_LABELS[slot]])
	else:_feedback("No se pudo guardar esa asignación.",true)
	return success

func _clear_slot(slot:int)->void:
	var ok:bool=controller.clear_slot(selected_class,slot)
	_refresh_slots();_feedback("Ranura %s liberada."%LOADOUT.SLOT_LABELS[slot] if ok else "No se pudo guardar el cambio.",not ok)

func _restore_defaults()->void:
	var ok:bool=controller.reset_class(selected_class)
	_refresh_slots();_feedback("Habilidades iniciales restauradas para esta clase." if ok else "No se pudo guardar el cambio.",not ok)

func _feedback(text:String,problem:=false)->void:
	feedback.text=text;feedback.add_theme_color_override("font_color",Color("efb5a6") if problem else Color("a4dec8"))

func preview_selected()->void:
	var spec:Dictionary=controller.get_skill(selected_skill)
	if spec.is_empty():return
	_start_preview(spec)
	preview_requested.emit(selected_class,selected_skill)

func _build_stage(display:TextureRect)->void:
	stage=SubViewport.new();stage.size=Vector2i(768,432);stage.own_world_3d=true;stage.msaa_3d=quality_msaa;stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(stage)
	display.texture=stage.get_texture()
	var world:=Node3D.new();stage.add_child(world)
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("304451");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("c3d8e8");env.environment.ambient_light_energy=0.62;world.add_child(env)
	for spec in [[Vector3(-51,-39,0),Color("ffead3"),1.18],[Vector3(-22,148,0),Color("b2d7ed"),0.32]]:
		var light:=DirectionalLight3D.new();light.rotation_degrees=spec[0];light.light_color=spec[1];light.light_energy=spec[2];world.add_child(light)
	var disk:=CylinderMesh.new();disk.top_radius=1.63;disk.bottom_radius=1.63;disk.height=0.06
	_mesh(world,disk,Vector3(0,-0.03,0),Color("48606b"))
	var ring:=TorusMesh.new();ring.inner_radius=1.61;ring.outer_radius=1.63
	_mesh(world,ring,Vector3(0,0.004,0),Color("af9873"))
	preview_model=MODEL.instantiate() as Node3D;world.add_child(preview_model)
	preview_rig=preview_model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	preview_anim=preview_model.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	preview_anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	preview_avatar.bind(preview_model,preview_rig)
	for child in preview_model.find_children("*","MeshInstance3D",true,false):
		var mesh:=child as MeshInstance3D
		if not mesh.mesh:continue
		for surface in range(mesh.mesh.get_surface_count()):
			var old:=mesh.get_active_material(surface)
			if old is BaseMaterial3D and old.albedo_texture:
				var pair:=MATERIALS.character_pair(old)
				pair.mesh=mesh;pair.surface=surface;render_pairs.append(pair)
				mesh.set_surface_override_material(surface,pair.smooth)
	preview_fx=FX.new();world.add_child(preview_fx)
	var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=3.34;world.add_child(camera);camera.position=Vector3(2.9,3.1,4.8);camera.look_at(Vector3(0,0.93,0));camera.current=true
	preview_camera=camera
	preview_anim.play("Idle");preview_anim.advance(0.0)

func _mesh(parent:Node3D,mesh:Mesh,point:Vector3,tint:Color)->void:
	var m:=MeshInstance3D.new();m.mesh=mesh;m.position=point
	var mat:=StandardMaterial3D.new();mat.albedo_color=tint;mat.roughness=0.87;m.material_override=mat
	parent.add_child(m)

func _show_preview_class(id:int)->void:
	if not is_instance_valid(preview_rig):return
	preview_avatar.clear()
	WARDROBE.apply(preview_rig,id)
	preview_avatar.select(id)
	preview_avatar.set_render_style(true)
	for pair in render_pairs:
		pair.smooth.set_shader_parameter("demo_class_tint",CLASSES.CLASSES[id].tint)
		pair.smooth.set_shader_parameter("wardrobe_cloth",WARDROBE.PALETTES[id][0])
		pair.smooth.set_shader_parameter("wardrobe_trim",WARDROBE.PALETTES[id][2])
	MATERIALS.style_wardrobe(preview_model,true)
	preview_avatar.sync(true)

func _start_preview(spec:Dictionary)->void:
	if not is_instance_valid(preview_anim):return
	preview_spec=spec.duplicate(true)
	preview_clip=controller.resolve_animation(preview_anim,String(spec.id))
	preview_playing=not preview_clip.is_empty()
	preview_elapsed=0.0
	if is_instance_valid(preview_camera):preview_camera.size=3.34
	preview_fx.scale=Vector3.ONE*(0.65 if String(spec.id)==LOADOUT.LUNAR_ID else 1.0)
	preview_fx.clear()
	if preview_playing:
		preview_anim.stop();preview_anim.play(preview_clip);preview_anim.advance(0.0)
		preview_avatar.sync(false)
		preview_status.text="Probando %s · sin gasto ni recarga real"%spec.label
	else:preview_status.text="Vista previa no disponible para esta habilidad."

func _process(delta:float)->void:
	if not is_instance_valid(preview_anim):return
	if preview_playing:
		preview_elapsed+=maxf(0.0,delta)
		var duration:=maxf(0.001,float(preview_spec.cast_time))
		var phase:=clampf(preview_elapsed/duration,0.0,1.0)
		preview_anim.seek(minf(preview_elapsed,duration-0.00001),true)
		preview_avatar.sync(false)
		if String(preview_spec.visual)=="meshy_skill/monje_luna_2":
			preview_fx.bind_lunar_rig(preview_avatar.target if is_instance_valid(preview_avatar.target) else preview_rig)
		preview_fx.show_state(String(preview_spec.visual),phase,2 if String(preview_spec.effect)=="guard" else -1)
		if String(preview_spec.visual)=="meshy_skill/monje_luna_2" and is_instance_valid(preview_camera):preview_camera.size=lerpf(3.34,4.2,smoothstep(0.12,0.72,phase))
		if phase>=1.0:
			if is_instance_valid(preview_camera):preview_camera.size=3.34
			preview_playing=false;preview_fx.clear();preview_anim.play("Idle",0.12);preview_anim.advance(0.12);preview_avatar.sync(true)
			preview_status.text="Vista de prueba terminada · puedes repetirla"
	else:
		preview_anim.advance(delta);preview_avatar.sync(true)
