extends Control
## Preview of authenticated Meshy downloads only; internal poses stay private.
signal closed
signal skills_requested(class_id:int)
signal play_class_requested(class_id:int)
const MODEL=preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const AVATAR=preload("res://demo_avatar_display.gd")
const WARDROBE=preload("res://demo_wardrobe.gd")
const CLASSES=preload("res://demo_classes.gd")
const PIXEL=preload("res://arcade_pixel.gdshader")
const CHAR=preload("res://arcade_character.gdshader")
const OUTLINE=preload("res://arcade_outline.gdshader")
const MATERIALS=preload("res://isometric_materials.gd")
const SPRITE_PROTOTYPE=preload("res://sprite_prototype_display.gd")
const CATALOG=preload("res://meshy_animation_catalog.gd")
const FANTASY_PRESENTATION=preload("res://fantasy_combat_presentation.gd")
const FANTASY_HUD=preload("res://fantasy_combat_preview_hud.gd")
const SAVE_PATH="user://animation_lab_review.cfg"
const GROUPS=CATALOG.GROUPS
const STATES=["Pendiente", "En revisión", "Aprobada"]
const SPEEDS=[0.25,0.5,1.0,1.25]
var source:AnimationPlayer
var player:AnimationPlayer
var model:Node3D
var rig:Skeleton3D
var avatar=AVATAR.new()
var sprite_prototype=SPRITE_PROTOTYPE.new()
var stage:SubViewport
var camera:Camera3D
var view:TextureRect
var list:ItemList
var search:LineEdit
var groups:OptionButton
var status:OptionButton
var class_choices:OptionButton
var speed:OptionButton
var loop_button:CheckButton
var play_button:Button
var compare_button:Button
var pin_button:Button
var timeline:HSlider
var title_label:Label
var details:Label
var elapsed:Label
var coverage:Label
var compare_label:Label
var state_store=ConfigFile.new()
var clips:PackedStringArray
var selected_clip:="Idle"
var pinned_clip:=""
var comparison_a:=""
var class_index:=3
var initial_class:=3
var quality_msaa:=Viewport.MSAA_2X
var quality_scale:=1.0
var playing:=true
var phase:=0.0
var camera_angle:=35.0
var _updating:=false
var layout:MarginContainer
var stage_env:Environment
var stage_floor:StandardMaterial3D
var stage_disk:StandardMaterial3D
var backdrop:OptionButton
var zoom:OptionButton
var contrast_edge:CheckButton
var smooth_render:=true
var render_pairs:Array[Dictionary]=[]
var stage_backdrop_index:=1
var preview_fx:Node3D
var preview_hud:Control
var fx_toggle:CheckButton
var stage_base_color:=Color("5c6a70")
var stage_base_disk:=Color("415761")
var motion_controller
var assign_slot:OptionButton
var assign_button:Button
var assign_feedback:Label
var advanced_toggle:CheckButton
var advanced_nodes:Array[Control]=[]

func _ready():
	state_store.load(SAVE_PATH)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var skin=Theme.new()
	skin.default_font_size=15
	skin.set_color("font_color","Label",Color("dae4e8"))
	for type in ["Button","OptionButton","LineEdit","ItemList"]:
		skin.set_color("font_color",type,Color("e5eced"))
		for style in ["normal","panel","focus"]:
			skin.set_stylebox(style,type,_box(Color("1b2a38"),Color("45576a")))
		skin.set_stylebox("hover",type,_box(Color("324958"),Color("79c4c7")))
		skin.set_stylebox("pressed",type,_box(Color("314b55"),Color("79c4c7")))
	skin.set_stylebox("selected","ItemList",_box(Color("304f60"),Color("77c5c6")))
	skin.set_stylebox("selected_focus","ItemList",_box(Color("304f60"),Color("77c5c6")))
	theme=skin
	var bg=ColorRect.new();bg.color=Color("0b131e");add_child(bg);bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margins=MarginContainer.new();layout=margins;add_child(margins)
	for side in ["left","right","top","bottom"]: margins.add_theme_constant_override("margin_"+side,16)
	var outer=VBoxContainer.new();outer.add_theme_constant_override("separation",8);margins.add_child(outer)
	var header=HBoxContainer.new();outer.add_child(header)
	var heading=_label("LABORATORIO MESHY",23,Color("dfe8ef"));heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(heading)
	header.add_child(_button("Habilidades  [U]",func():skills_requested.emit(class_index)))
	advanced_toggle=CheckButton.new();advanced_toggle.text="Avanzado";header.add_child(advanced_toggle)
	advanced_toggle.toggled.connect(_set_advanced)
	var close=_button("Volver al juego  [L / Esc]",func():closed.emit());header.add_child(close)
	var intro=_label("1. Elige personaje  ·  2. Prueba una animación Meshy  ·  3. Asígnala",15,Color("8fb3bd"));outer.add_child(intro)
	var split=HBoxContainer.new();split.size_flags_vertical=Control.SIZE_EXPAND_FILL;split.add_theme_constant_override("separation",12);outer.add_child(split)
	var sidebar=VBoxContainer.new();sidebar.custom_minimum_size.x=292;sidebar.add_theme_constant_override("separation",6);split.add_child(sidebar)
	sidebar.add_child(_label("ANIMACIONES MESHY",17,Color("e1c79b")))
	groups=OptionButton.new();for_group(groups,GROUPS);sidebar.add_child(groups);groups.item_selected.connect(func(_i):_refresh_list())
	search=LineEdit.new();search.placeholder_text="Buscar (ej. carrera)";sidebar.add_child(search);search.text_changed.connect(func(_s):_refresh_list())
	list=ItemList.new();list.size_flags_vertical=Control.SIZE_EXPAND_FILL;list.add_theme_constant_override("v_separation",6);sidebar.add_child(list)
	var scrollbar=list.get_v_scroll_bar();scrollbar.custom_minimum_size.x=12;scrollbar.add_theme_stylebox_override("scroll",_box(Color("101b28"),Color("293c4c")));scrollbar.add_theme_stylebox_override("grabber",_box(Color("7697a4"),Color("9ebfc5")));scrollbar.add_theme_stylebox_override("grabber_highlight",_box(Color("9ec3ce"),Color("c7e0e3")))
	list.item_selected.connect(func(i):select_clip(String(list.get_item_metadata(i))))
	coverage=_label("",13,Color("95b6be"));sidebar.add_child(coverage)
	var right=VBoxContainer.new();right.size_flags_horizontal=Control.SIZE_EXPAND_FILL;right.add_theme_constant_override("separation",7);split.add_child(right)
	var toolbar=HBoxContainer.new();toolbar.add_theme_constant_override("separation",8);right.add_child(toolbar)
	toolbar.add_child(_label("Personaje",14,Color("e1c79b")))
	class_choices=OptionButton.new();for i in CLASSES.ACTIVE_IDS:class_choices.add_item(CLASSES.CLASSES[i].name,i)
	class_choices.item_selected.connect(func(i):select_class(class_choices.get_item_id(i)));toolbar.add_child(class_choices)
	toolbar.add_child(_button("Jugar con este personaje",func():play_class_requested.emit(class_index)))
	var angles:=HBoxContainer.new();angles.add_theme_constant_override("separation",6);right.add_child(angles)
	for p in [["Frente",0.0],["3/4",35.0],["Perfil",90.0],["Espalda",180.0]]:
		var angle:float=p[1];var angle_button:=_button(p[0],func():set_angle(angle));angles.add_child(angle_button)
		if angle==180.0:advanced_nodes.append(angle_button)
	backdrop=OptionButton.new();for_group(backdrop,["Fondo: auto","Fondo: claro","Fondo: oscuro","Fondo: pizarra"]);angles.add_child(backdrop);backdrop.item_selected.connect(set_backdrop);advanced_nodes.append(backdrop)
	zoom=OptionButton.new();for_group(zoom,["Zoom: normal","Zoom: cerca","Zoom: amplio"]);angles.add_child(zoom);zoom.item_selected.connect(func(_i):_update_fantasy_preview())
	var quick:=HBoxContainer.new();quick.add_theme_constant_override("separation",6);right.add_child(quick)
	quick.add_child(_label("Prueba rápida",13,Color("8fb3bd")))
	for p in [["Correr","v4_monk_run_normal"],["Sprint","style/runfast"],["Planear","monk_flight_glide"],["Combo 1-2","meshy_combat/combo_1_2"],["Patadas","meshy_combat/pata_combo_matrix"]]:
		var clip_id:String=p[1];quick.add_child(_button(p[0],func():groups.select(group_of(clip_id));search.text="";_refresh_list();select_clip(clip_id)))
	var viewport_frame=PanelContainer.new();viewport_frame.add_theme_stylebox_override("panel",_box(Color("162433"),Color("4c6575")));viewport_frame.size_flags_vertical=Control.SIZE_EXPAND_FILL;right.add_child(viewport_frame)
	view=TextureRect.new();view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;view.custom_minimum_size.y=220;view.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR;viewport_frame.add_child(view)
	view.resized.connect(_sync_lab_pixel_grid)
	preview_hud=FANTASY_HUD.new();view.add_child(preview_hud);preview_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var summary=HBoxContainer.new();right.add_child(summary)
	title_label=_label("",20,Color("e1c79b"));title_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title_label.clip_text=true;summary.add_child(title_label)
	status=OptionButton.new();for_group(status,STATES);summary.add_child(status);status.item_selected.connect(_set_status)
	advanced_nodes.append(status)
	details=_label("",13,Color("d1e0e5"));right.add_child(details)
	var assignment:=HBoxContainer.new();assignment.add_theme_constant_override("separation",6);right.add_child(assignment)
	assign_slot=OptionButton.new();assign_slot.size_flags_horizontal=Control.SIZE_EXPAND_FILL;assignment.add_child(assign_slot)
	assign_button=_button("Usar este movimiento",_save_motion);assignment.add_child(assign_button)
	assign_feedback=_label("",13,Color("9ce0c9"));assign_feedback.clip_text=true;right.add_child(assign_feedback)
	var seek_row=HBoxContainer.new();right.add_child(seek_row)
	play_button=_button("Pausa",_toggle_play);seek_row.add_child(play_button)
	seek_row.add_child(_button("|<",func():_seek(0.0)))
	var prev=_button("< 1f",func():_step_frame(-1));prev.tooltip_text="Retroceder un fotograma de revisión (60 fps)";seek_row.add_child(prev);advanced_nodes.append(prev)
	timeline=HSlider.new();timeline.min_value=0;timeline.max_value=1;timeline.step=0.001;timeline.size_flags_horizontal=Control.SIZE_EXPAND_FILL;seek_row.add_child(timeline)
	timeline.value_changed.connect(func(v):if not _updating:_seek(v))
	var next=_button("1f >",func():_step_frame(1));next.tooltip_text="Avanzar un fotograma de revisión (60 fps)";seek_row.add_child(next);advanced_nodes.append(next)
	elapsed=_label("",13,Color("bde5e5"));elapsed.custom_minimum_size.x=112;seek_row.add_child(elapsed)
	var options=HBoxContainer.new();right.add_child(options)
	speed=OptionButton.new();for_group(speed,["0.25×","0.50×","1.00×","1.25×"]);speed.select(2);options.add_child(speed)
	loop_button=CheckButton.new();loop_button.text="Repetir";loop_button.button_pressed=true;options.add_child(loop_button)
	fx_toggle=CheckButton.new();fx_toggle.text="VFX";fx_toggle.button_pressed=true;fx_toggle.tooltip_text="Mostrar u ocultar efectos de combate fantástico";options.add_child(fx_toggle);fx_toggle.toggled.connect(func(_on):_update_fantasy_preview());fx_toggle.hide()
	pin_button=_button("Fijar B",_pin);options.add_child(pin_button)
	compare_button=_button("Alternar A/B",_compare);compare_button.disabled=true;options.add_child(compare_button)
	compare_label=_label("B: sin referencia",13,Color("9dcacc"));compare_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;compare_label.clip_text=true;options.add_child(compare_label)
	advanced_nodes.append(pin_button);advanced_nodes.append(compare_button);advanced_nodes.append(compare_label)
	var tip=_label("Solo clips Meshy disponibles. Guarda el movimiento para el personaje elegido; las habilidades se editan por separado.",12,Color("b3c8cf"));outer.add_child(tip)
	_build_stage()
	set_backdrop(0)
	clips=CATALOG.available(player)
	_refresh_list()
	select_clip("Idle" if clips.has("Idle") else (clips[0] if not clips.is_empty() else ""))
	select_class(initial_class if CLASSES.is_active(initial_class) else CLASSES.DEFAULT_ID)
	_set_advanced(false)
	resized.connect(_fit_layout)
	_fit_layout()

func _fit_layout():
	if not is_instance_valid(layout):return
	var factor:=minf(1.0,minf(size.x/1280.0,size.y/720.0))
	if factor<=0.001:return
	layout.scale=Vector2.ONE*factor
	layout.position=Vector2.ZERO
	layout.size=size/factor
	_sync_lab_pixel_grid()

func _box(bg:Color,border:Color)->StyleBoxFlat:
	var s=StyleBoxFlat.new();s.bg_color=bg;s.border_color=border;s.set_border_width_all(1);s.set_corner_radius_all(5);s.content_margin_left=8;s.content_margin_right=8;s.content_margin_top=5;s.content_margin_bottom=5;return s
func _label(value:String,sz:int,tint:Color)->Label:
	var l=Label.new();l.text=value;l.add_theme_font_size_override("font_size",sz);l.add_theme_color_override("font_color",tint);return l
func _button(value:String,action:Callable)->Button:
	var b=Button.new();b.text=value;b.pressed.connect(action);return b
func for_group(option:OptionButton,values:Array):
	for value in values:option.add_item(value)
func _build_stage():
	stage=SubViewport.new();stage.size=Vector2i(roundi(960*quality_scale),roundi(540*quality_scale));stage.own_world_3d=true;stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(stage)
	view.texture=stage.get_texture();view.material=null
	stage.msaa_3d=quality_msaa
	var world=Node3D.new();stage.add_child(world)
	preview_fx=FANTASY_PRESENTATION.new();world.add_child(preview_fx)
	var env=WorldEnvironment.new();env.environment=Environment.new();stage_env=env.environment;env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("172331");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("c8d7df");env.environment.ambient_light_energy=0.39;world.add_child(env)
	for light_data in [[Vector3(-57,-38,0),Color("fff7ef"),1.02],[Vector3(-25,145,0),Color("a2c4e1"),0.32]]:
		var light=DirectionalLight3D.new();light.rotation_degrees=light_data[0];light.light_color=light_data[1];light.light_energy=light_data[2];light.shadow_enabled=light_data[2]>0.5;light.directional_shadow_max_distance=14.0;world.add_child(light)
	var floor_mesh=BoxMesh.new();floor_mesh.size=Vector3(14,0.12,14);var floor_obj=_mesh(world,floor_mesh,Vector3(0,-0.08,0),Color("18262f"));floor_obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;stage_floor=floor_obj.material_override;stage_floor.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var disk=CylinderMesh.new();disk.top_radius=1.38;disk.bottom_radius=1.38;disk.height=0.05;var disk_obj=_mesh(world,disk,Vector3(0,-0.025,0),Color("344b58"));disk_obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;stage_disk=disk_obj.material_override
	for radius in [0.69,1.36]:
		var ring=TorusMesh.new();ring.inner_radius=radius-0.012;ring.outer_radius=radius;_mesh(world,ring,Vector3(0,0.006,0),Color("8eaa9d"))
	model=MODEL.instantiate();world.add_child(model)
	rig=model.find_children("*","Skeleton3D",true,false)[0]
	player=model.find_children("*","AnimationPlayer",true,false)[0]
	CATALOG.copy_for_preview(source,player)
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	WARDROBE.apply(rig,3);avatar.bind(model,rig)
	for child in model.find_children("*","MeshInstance3D",true,false):
		var mesh:MeshInstance3D=child
		if not mesh.mesh:continue
		for s in range(mesh.mesh.get_surface_count()):
			var old=mesh.get_active_material(s)
			if old is BaseMaterial3D and old.albedo_texture:
				var pair:=MATERIALS.character_pair(old,{"wardrobe_cloth":WARDROBE.PALETTES[3][0],"wardrobe_trim":WARDROBE.PALETTES[3][2]})
				pair.mesh=mesh;pair.surface=s
				render_pairs.append(pair)
				mesh.set_surface_override_material(s,pair.smooth if smooth_render else pair.pixel)
	camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2.85;world.add_child(camera);camera.current=true;set_angle(camera_angle)
	set_render_style(smooth_render)
func _mesh(parent:Node3D,mesh:Mesh,pos:Vector3,tint:Color)->MeshInstance3D:
	var obj=MeshInstance3D.new();obj.mesh=mesh;var mat=StandardMaterial3D.new();mat.albedo_color=tint;mat.roughness=1.0;obj.material_override=mat;parent.add_child(obj);obj.position=pos;return obj
func set_backdrop(index:int):
	var actual=index
	if actual==0:actual=2 if class_index==3 else 3
	stage_backdrop_index=actual
	var color:Color=[Color("c2baaa"),Color("202733"),Color("536471")][actual-1]
	stage_base_color=color;stage_base_disk=[Color("586e78"),Color("303c47"),Color("40505b")][actual-1]
	# The automatic Monje backdrop is warm, low-chroma mid-dark stone.
	# The explicit dark backdrop remains available for the arcade-style test.
	if index==0 and class_index==3:
		color=Color("4e4b45");stage_base_color=color;stage_base_disk=Color("41484a")
	stage_env.background_color=color;stage_floor.albedo_color=color;stage_disk.albedo_color=stage_base_disk
	_apply_outline()
	_update_fantasy_preview()
func _apply_outline():
	if smooth_render or not is_instance_valid(model):return
	for child in model.find_children("*","MeshInstance3D",true,false):
		var mesh:MeshInstance3D=child
		if not mesh.mesh:continue
		for i in range(mesh.mesh.get_surface_count()):
			var mat=mesh.get_active_material(i)
			if mat is ShaderMaterial and mat.next_pass is ShaderMaterial and mat.next_pass.shader==OUTLINE:
				var edge:ShaderMaterial=mat.next_pass
				edge.set_shader_parameter("thickness",0.015 if not is_instance_valid(contrast_edge) or contrast_edge.button_pressed else 0.004)
				edge.set_shader_parameter("ink",Color("101722"))
func set_render_style(use_smooth:bool):
	smooth_render=use_smooth
	if not is_instance_valid(stage):return
	stage.msaa_3d=quality_msaa if smooth_render else Viewport.MSAA_DISABLED
	view.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR if smooth_render else CanvasItem.TEXTURE_FILTER_NEAREST
	view.material=null if smooth_render else _pixel_material()
	stage_env.ambient_light_energy=0.48 if smooth_render else 0.39
	MATERIALS.apply_pairs(render_pairs,smooth_render)
	MATERIALS.style_wardrobe(model,smooth_render)
	avatar.set_render_style(smooth_render)
	if smooth_render:sprite_prototype.deactivate()
	_apply_outline()

func _pixel_material()->ShaderMaterial:
	var mat=ShaderMaterial.new();mat.shader=PIXEL;mat.set_shader_parameter("source_texture",stage.get_texture());mat.set_shader_parameter("logical_size",_lab_pixel_size())
	if is_instance_valid(camera):sprite_prototype.apply_canvas_palette(mat,camera)
	return mat
func _lab_pixel_size()->Vector2:
	if not is_instance_valid(view) or view.size.y<100:return Vector2(360,202)
	var screen_scale=view.get_global_transform_with_canvas().get_scale().abs()
	var available=view.size*screen_scale
	var h=minf(available.y,available.x*9.0/16.0)
	# The fitted preview is drawn on a two-device-pixel grid instead of
	# squeezing 480 logical pixels into an uneven ~1.5x viewport.
	return Vector2(maxf(160.0,roundf(h*16.0/9.0*0.5)),maxf(90.0,roundf(h*0.5)))
func _sync_lab_pixel_grid():
	if is_instance_valid(view) and view.material is ShaderMaterial:view.material.set_shader_parameter("logical_size",_lab_pixel_size())
func set_angle(angle:float):
	camera_angle=angle
	var a=deg_to_rad(angle);camera.position=Vector3(sin(a)*5.0,3.1,cos(a)*5.0);camera.look_at(Vector3(0,0.98,0))
	_sync_sprite_prototype()
func group_of(clip:String)->int:
	return CATALOG.group_of(clip)
func _name(clip:String)->String:
	return CATALOG.label(clip)

func _refresh_list():
	list.clear();var approved:=0;var reviewed:=0;var visible_clips:=0
	for clip in clips:
		var state:int=state_store.get_value("clips",clip,0)
		approved+=int(state==2);reviewed+=int(state==1)
	for g in range(1,GROUPS.size()):
		if groups.selected>0 and g!=groups.selected:continue
		var matches:Array[String]=[]
		for clip in clips:
			if group_of(clip)!=g:continue
			if not search.text.is_empty() and not (_name(clip)+" "+clip).to_lower().contains(search.text.to_lower()):continue
			matches.append(clip)
		if matches.is_empty():continue
		if groups.selected==0:
			var header=list.add_item(GROUPS[g].to_upper()+" · %d"%matches.size());list.set_item_selectable(header,false);list.set_item_custom_fg_color(header,Color("d0b48c"))
		for clip in matches:
			var state:int=state_store.get_value("clips",clip,0)
			var prefix:String=["[--] ","[REV] ","[OK] "][state] if is_instance_valid(advanced_toggle) and advanced_toggle.button_pressed else ""
			var i=list.add_item(prefix+_name(clip));list.set_item_metadata(i,clip);list.set_item_tooltip(i,CATALOG.provenance(clip)+" | "+STATES[state]);if clip==selected_clip:list.select(i)
			if state!=0:list.set_item_custom_fg_color(i,Color("eac77d") if state==1 else Color("9de5af"))
			visible_clips+=1
	coverage.text="%d de %d clips Meshy"%[visible_clips,clips.size()]
	if is_instance_valid(advanced_toggle) and advanced_toggle.button_pressed:coverage.text+=" · %d aprobados"%approved
	if list.is_anything_selected():list.ensure_current_is_visible()
func select_clip(clip:String,keep_phase:=false):
	if not clips.has(clip) or not player.has_animation(clip):return
	var old_phase=phase if keep_phase else 0.0
	selected_clip=clip;player.stop();rig.reset_bone_poses();player.play(clip);player.advance(0.0)
	var a=player.get_animation(clip)
	loop_button.button_pressed=a.loop_mode!=Animation.LOOP_NONE
	title_label.text=_name(clip);details.text="%.2f s · %s · Meshy"%[a.length,"Se repite" if a.loop_mode!=Animation.LOOP_NONE else "Una vez"]
	if is_instance_valid(advanced_toggle) and advanced_toggle.button_pressed:details.text+=" · %s · %d pistas"%[clip,a.get_track_count()]
	status.select(int(state_store.get_value("clips",clip,0)))
	_style_review_status(status.selected)
	if not keep_phase:comparison_a=clip
	_seek(old_phase);_refresh_list();_refresh_compare_label()
	_refresh_assignment_controls()
func select_class(index:int):
	if not CLASSES.is_active(index):return
	sprite_prototype.deactivate()
	class_index=index
	WARDROBE.apply(rig,index)
	avatar.select(index)
	for row in render_pairs:
		for mat in [row.smooth,row.pixel]:
			mat.set_shader_parameter("demo_class_tint",CLASSES.CLASSES[index].tint)
			mat.set_shader_parameter("wardrobe_cloth",WARDROBE.PALETTES[index][0])
			mat.set_shader_parameter("wardrobe_trim",WARDROBE.PALETTES[index][2])
	MATERIALS.style_wardrobe(model,smooth_render)
	avatar.set_render_style(smooth_render)
	for i in range(class_choices.item_count):
		if class_choices.get_item_id(i)==index:class_choices.select(i)
	if backdrop.selected==0:set_backdrop(0)
	else:_apply_outline()
	_apply_pose()
	_refresh_assignment_controls()

func _set_advanced(enabled:bool)->void:
	for node in advanced_nodes:
		if is_instance_valid(node):node.visible=enabled
	if is_instance_valid(player) and player.has_animation(selected_clip):select_clip(selected_clip,true)

func _refresh_assignment_controls()->void:
	if not is_instance_valid(assign_slot):return
	assign_slot.clear();assign_feedback.text=""
	if motion_controller!=null:
		for slot in motion_controller.get_slot_choices():
			if selected_clip in slot.choices:
				assign_slot.add_item(String(slot.label));assign_slot.set_item_metadata(assign_slot.item_count-1,String(slot.id))
	assign_button.disabled=assign_slot.item_count==0
	assign_slot.disabled=assign_slot.item_count==0
	if assign_slot.item_count==0:
		assign_slot.add_item("Vista previa · sin acción compatible")
		assign_feedback.text="Puedes revisar este movimiento; no es una acción asignable."
	else:assign_slot.select(0)

func _save_motion()->void:
	if motion_controller==null or assign_button.disabled or assign_slot.selected<0:return
	var slot_id:=String(assign_slot.get_selected_metadata())
	if motion_controller.assign(class_index,slot_id,selected_clip):
		assign_feedback.text="Guardado para %s: %s"%[CLASSES.CLASSES[class_index].name,_name(selected_clip)]
	else:assign_feedback.text="No se pudo guardar."
func _step_frame(direction:int):
	if playing:_toggle_play()
	var duration:float=player.get_animation(selected_clip).length
	_seek(phase+float(direction)/maxf(duration*60.0,1.0))
func _seek(value:float):
	phase=clampf(value,0,1);_apply_pose()
func _apply_pose():
	if not is_instance_valid(player) or not player.has_animation(selected_clip):return
	var duration:float=player.get_animation(selected_clip).length
	player.seek(minf(phase*duration,maxf(duration-0.00001,0.0)),true)
	avatar.sync(selected_clip=="Idle", [], 0.0 if group_of(selected_clip)!=3 else NAN)
	_update_fantasy_preview()
	_updating=true;timeline.value=phase;_updating=false
	elapsed.text="%.2f / %.2f s"%[duration*phase,duration]

func set_sprite_enabled(on:bool)->void:
	if on and smooth_render:set_render_style(false)
	sprite_prototype.enabled=on;_sync_sprite_prototype()

func _sync_sprite_prototype()->void:
	if not is_instance_valid(player) or not is_instance_valid(camera) or not is_instance_valid(model):return
	if smooth_render:sprite_prototype.deactivate();return
	sprite_prototype.preserve_cast_shadows=true
	sprite_prototype.use_baked_shadow_v24=true
	sprite_prototype.sync(model,player,class_index,camera,selected_clip,phase)
	if is_instance_valid(view) and view.material is ShaderMaterial:sprite_prototype.apply_canvas_palette(view.material,camera)
func _update_fantasy_preview():
	if not is_instance_valid(preview_fx) or not is_instance_valid(stage_floor) or not is_instance_valid(camera):return
	var id=selected_clip if selected_clip.begins_with("class_impact/") else (selected_clip.get_file() if selected_clip.begins_with("fantasy_combat/") else "")
	var enabled=fx_toggle.button_pressed if is_instance_valid(fx_toggle) else true
	preview_fx.show_state(id if enabled else "",phase,FANTASY_HUD.charges_for_state(id,phase) if enabled else -1)
	preview_hud.set_state(id,phase,enabled)
	var amount:=0.0
	if enabled and id.begins_with("time_"):
		amount=0.65 if id in ["time_hold","time_frozen"] else (smoothstep(0.0,1.0,phase)*0.65 if id=="time_enter" else (1.0-smoothstep(0.0,1.0,phase))*0.65)
	var gray=stage_base_color.get_luminance()
	var tint=Color("6e6b8c") if id=="time_frozen" else Color("557e7e")
	var temporal_color=Color(gray,gray,gray).lerp(tint,0.34)
	stage_env.background_color=stage_base_color.lerp(temporal_color,amount)
	stage_floor.albedo_color=stage_env.background_color
	stage_disk.albedo_color=stage_base_disk.lerp(Color("596b82"),amount*0.5)
	camera.size=float([2.85,2.28,3.55][zoom.selected])*(1.0-0.075*amount)
	_sync_sprite_prototype()
func _toggle_play():
	playing=not playing
	if playing and phase>=1.0:_seek(0)
	play_button.text="Pausa" if playing else "Reproducir"
func _set_status(index:int):
	state_store.set_value("clips",selected_clip,index);state_store.save(SAVE_PATH);_style_review_status(index);_refresh_list()
func _style_review_status(index:int):
	status.add_theme_color_override("font_color",[Color("e9c986"),Color("9de5e9"),Color("a5e6b5")][clampi(index,0,2)])
func _pin():
	pinned_clip=selected_clip;compare_button.disabled=false;pin_button.text="Actualizar B";_refresh_compare_label()
func _refresh_compare_label():
	if pinned_clip.is_empty():
		compare_button.remove_theme_stylebox_override("normal");compare_button.remove_theme_color_override("font_color")
		compare_button.text="Alternar A/B";compare_label.text="B: sin referencia"
		return
	var showing_b=selected_clip==pinned_clip
	compare_label.text=("VISTA B  |  " if showing_b else "VISTA A  |  B: ")+_name(pinned_clip)
	var tint=Color("e9c978") if showing_b else Color("98dce7")
	compare_label.add_theme_color_override("font_color",tint)
	compare_button.add_theme_color_override("font_color",tint)
	compare_button.add_theme_stylebox_override("normal",_box(Color("3b3440") if showing_b else Color("203e4b"),tint))
	compare_button.text="Alternar A/B [B]" if showing_b else "Alternar A/B [A]"
func _compare():
	if pinned_clip.is_empty() or not player.has_animation(pinned_clip):return
	if selected_clip!=pinned_clip:
		comparison_a=selected_clip;select_clip(pinned_clip,true)
	else:select_clip(comparison_a,true)
func _process(delta:float):
	if not playing or not is_instance_valid(player):return
	var duration:float=player.get_animation(selected_clip).length
	var t=phase+delta*SPEEDS[speed.selected]/maxf(duration,0.001)
	if t>=1.0:
		if loop_button.button_pressed:t=fposmod(t,1.0)
		else:t=1.0;playing=false;play_button.text="Reproducir"
	_seek(t)
