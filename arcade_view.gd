extends Control
const ARENA = preload("res://arena.tscn")
const DEMO_CLASSES = preload("res://demo_classes.gd")
const PIXEL = preload("res://arcade_pixel.gdshader")
const CHARACTER = preload("res://arcade_character.gdshader")
const OUTLINE = preload("res://arcade_outline.gdshader")
const STONE = preload("res://arcade_stone.gdshader")
const SMOOTH_STONE = preload("res://isometric_stone.gdshader")
const SMOOTH_PRESENT = preload("res://isometric_present.gdshader")
const MATERIALS = preload("res://isometric_materials.gd")
const STAGE_DETAIL = preload("res://isometric_stage_detail.gd")
const BESTIARY_3D = preload("res://isometric_bestiary.gd")
const CONTACT_SHADOW = preload("res://isometric_contact_shadow.gdshader")
const DESKTOP_GRAPHICS = preload("res://desktop_graphics.gd")
const SANCTUARY_V2 = preload("res://astral_sanctuary_v2.gd")
const SANCTUARY_LIGHT = preload("res://astral_sanctuary_lighting.gd")
const ANIMATION_LAB = preload("res://animation_lab.gd")
const CLASS_MOTION_PICKER = preload("res://class_motion_picker.gd")
const SKILL_PANEL = preload("res://class_skill_panel.gd")
const SKILL_BAR = preload("res://class_skill_bar.gd")
const SPRITE_PROTOTYPE = preload("res://sprite_prototype_display.gd")
const INTERNAL_SIZE := Vector2i(640,360)
var arena: Node
var buffer: SubViewport
var display: TextureRect
var ui_hud: Label
var ui_help: Label
var ui_panel: ColorRect
var hud_card: Panel
var help_card: Panel
var hud_labels: Dictionary = {}
var hud_bars: Dictionary = {}
var hud_accent: ColorRect
var hud_heading: ColorRect
var hud_last_readout := ""
var interface_scale := 1.0
const HUD_SIZE := Vector2(352,192)
const COMPACT_HELP := "WASD  Mover · Shift  Sprint · Espacio/F  Planeo · J/K  Combo · C  Personaje · U  Habilidades · H  Controles"
var full_help_text := ""
var controls_expanded := false
var chain_slots: Array[Panel] = []
var chain_glyphs: Array[Label] = []
var chain_styles: Array[StyleBoxFlat] = []
var chain_progress: ProgressBar
var guard_pips:Array[Panel]=[]
var guard_pip_styles:Array[StyleBoxFlat]=[]
var temporal_bar:ProgressBar
var temporal_fill:StyleBoxFlat
var temporal_badge:Panel
var temporal_badge_style:StyleBoxFlat
var temporal_badge_title:Label
var temporal_badge_detail:Label
var floor_tile_sources: Array[MeshInstance3D] = []
var floor_tile_batches: Array[MultiMeshInstance3D] = []
var sanctuary_floor_mat: ShaderMaterial
var sentinel_titles: Array[Label3D] = []
var class_picker: Control
var stable_pixels:=true
# 0 = native 3D, 1 = retained high-quality pixel, 2 = retained light pixel.
var presentation_style:=0
var isometric_mode:=true
var pixel_screen_mat:ShaderMaterial
var smooth_screen_mat:ShaderMaterial
var motion_accent:=0.0
var pixel_floor_mat:ShaderMaterial
var smooth_floor_mat:ShaderMaterial
var stone_pairs:Array[Dictionary]=[]
var character_pairs:Array[Dictionary]=[]
var art_sun:DirectionalLight3D
var art_environment:Environment
var art_fill:DirectionalLight3D
var detail_root:Node3D
var refined_art:=true
var refined_data:Dictionary={}
var legacy_detail_root:Node3D
var lighting_baseline:Dictionary={}
var bestiary_3d:Dictionary={}
var old_stage_art:Node3D
var _last_render_class:=-1
var ground_shadow:MeshInstance3D
var ground_shadow_material:ShaderMaterial
var continuous_floor:MeshInstance3D
var orb_pairs:Array[Dictionary]=[]
var echo_visual_rows:Array[Dictionary]=[]
var class_cards:Array[Button]=[]
var class_portraits:Array[TextureRect]=[]
var class_card_labels:Array[Label]=[]
var class_shortcut: Button
var skill_bar:Control
var skill_panel:Control
var _skill_arena_mode:Node.ProcessMode
var _skill_buffer_mode:int
var _skill_canvas_state:Dictionary={}
var _picker_was_processing := true
var _picker_ui_visibility := [true,true,true]
var class_materials: Array[ShaderMaterial] = []
var _last_focus_weight := -1.0
var animation_lab: Control
var sprite_prototype=SPRITE_PROTOTYPE.new()
var _lab_arena_mode: Node.ProcessMode
var _lab_buffer_mode: int
var lab_shortcut: Button
var motion_shortcut: Button
var graphics_shortcut:Button
var desktop_graphics
var native_fps:Label
var graphics_info_clock:=0.0
var show_fps_overlay:=false
var motion_picker: Control
var _motion_arena_mode: Node.ProcessMode
var _motion_buffer_mode: int
var _motion_preview_return := false
var _motion_preview_class := 3
var _motion_preview_slot := ""
var _lab_canvas_state: Dictionary = {}
var _motion_canvas_state: Dictionary = {}

func _ready() -> void:
	buffer = SubViewport.new()
	buffer.size = INTERNAL_SIZE*2
	buffer.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	buffer.msaa_3d = Viewport.MSAA_DISABLED
	buffer.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	add_child(buffer)
	arena = ARENA.instantiate()
	buffer.add_child(arena)
	_apply_original_art_direction()
	old_stage_art=arena.get_node_or_null("SantuarioArteOriginal")
	detail_root=STAGE_DETAIL.install(arena,true)
	refined_data=SANCTUARY_V2.install(arena)
	SANCTUARY_V2.configure_floor(smooth_floor_mat)
	bestiary_3d=BESTIARY_3D.install(arena)
	_build_ground_shadow()
	sprite_prototype.preserve_cast_shadows=true
	sprite_prototype.use_baked_shadow_v24=true
	var letterbox := ColorRect.new()
	letterbox.color = Color("111826")
	letterbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(letterbox)
	letterbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	display = TextureRect.new()
	display.texture = buffer.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(display)
	var mat := ShaderMaterial.new()
	mat.shader = PIXEL
	mat.set_shader_parameter("source_texture",buffer.get_texture())
	mat.set_shader_parameter("logical_size",Vector2(INTERNAL_SIZE))
	mat.set_shader_parameter("stage_vignette",0.12)
	pixel_screen_mat=mat
	smooth_screen_mat=ShaderMaterial.new()
	smooth_screen_mat.shader=SMOOTH_PRESENT
	smooth_screen_mat.set_shader_parameter("source_texture",buffer.get_texture())
	display.material = smooth_screen_mat
	# Keep text at native resolution outside of the pixel buffer.
	for node in arena.get_children():
		if node is CanvasLayer:
			node.reparent(self)
			for control in node.get_children():
				if control is ColorRect and ui_panel == null:
					ui_panel = control
				elif control is Label:
					if ui_hud == null:
						ui_hud = control
					else:
						ui_help = control
	_build_native_interface()
	_build_class_picker()
	lab_shortcut=Button.new()
	lab_shortcut.text="L   LABORATORIO"
	var lab_normal:=_card_style()
	lab_normal.bg_color=Color("172837")
	lab_normal.border_color=Color("46666a")
	lab_normal.content_margin_left=10.0;lab_normal.content_margin_right=10.0
	lab_normal.content_margin_top=4.0;lab_normal.content_margin_bottom=4.0
	var lab_hover:=lab_normal.duplicate() as StyleBoxFlat
	lab_hover.bg_color=Color("253d4a");lab_hover.border_color=Color("c6b184")
	lab_shortcut.add_theme_stylebox_override("normal",lab_normal)
	lab_shortcut.add_theme_stylebox_override("hover",lab_hover)
	lab_shortcut.add_theme_stylebox_override("pressed",lab_hover)
	lab_shortcut.add_theme_color_override("font_color",Color("dce7e5"))
	lab_shortcut.pressed.connect(_open_animation_lab)
	add_child(lab_shortcut)
	motion_shortcut=Button.new()
	motion_shortcut.text="V   MOVIMIENTOS"
	motion_shortcut.add_theme_stylebox_override("normal",lab_normal.duplicate())
	motion_shortcut.add_theme_stylebox_override("hover",lab_hover.duplicate())
	motion_shortcut.add_theme_stylebox_override("pressed",lab_hover.duplicate())
	motion_shortcut.add_theme_color_override("font_color",Color("e7cf98"))
	motion_shortcut.pressed.connect(func():_open_motion_picker())
	add_child(motion_shortcut)
	class_shortcut=Button.new()
	class_shortcut.name="CambiarPersonaje"
	class_shortcut.text="C   CAMBIAR PERSONAJE"
	var class_normal:=lab_normal.duplicate() as StyleBoxFlat
	class_normal.bg_color=Color("3a3025")
	class_normal.border_color=Color("c5a16e")
	class_shortcut.add_theme_stylebox_override("normal",class_normal)
	class_shortcut.add_theme_stylebox_override("hover",lab_hover.duplicate())
	class_shortcut.add_theme_stylebox_override("pressed",lab_hover.duplicate())
	class_shortcut.add_theme_color_override("font_color",Color("fff0ce"))
	class_shortcut.tooltip_text="Elige uno de los cinco personajes (C)"
	class_shortcut.pressed.connect(_open_class_picker)
	add_child(class_shortcut)
	skill_bar=SKILL_BAR.new();skill_bar.controller=arena.skill_loadout
	skill_bar.cast_requested.connect(_cast_skill_from_bar)
	skill_bar.edit_requested.connect(func():_open_skill_panel())
	add_child(skill_bar)
	# All shipped builds are desktop. Keep the visual controls out of the
	# archival comparison harness when no real GPU renderer is available.
	if not OS.has_feature("web") and DisplayServer.get_name()!="headless":
		desktop_graphics=DESKTOP_GRAPHICS.new()
		desktop_graphics.setup()
		graphics_shortcut=Button.new()
		graphics_shortcut.add_theme_stylebox_override("normal",lab_normal.duplicate())
		graphics_shortcut.add_theme_stylebox_override("hover",lab_hover.duplicate())
		graphics_shortcut.add_theme_stylebox_override("pressed",lab_hover.duplicate())
		graphics_shortcut.add_theme_color_override("font_color",Color("aadae8"))
		graphics_shortcut.pressed.connect(_cycle_graphics)
		graphics_shortcut.tooltip_text="F9 cambia calidad · F11 pantalla completa · F8 FPS"
		add_child(graphics_shortcut)
		native_fps=Label.new();native_fps.mouse_filter=Control.MOUSE_FILTER_IGNORE
		native_fps.add_theme_font_size_override("font_size",13)
		native_fps.add_theme_color_override("font_color",Color("f1f4e7"))
		native_fps.add_theme_color_override("font_outline_color",Color("151b24"))
		native_fps.add_theme_constant_override("outline_size",5)
		native_fps.hide();add_child(native_fps)
	resized.connect(_update_presentation)
	set_presentation_style(0,false)
	_refresh_native_interface()

func _update_presentation() -> void:
	if not is_instance_valid(display):
		return
	var available := size
	if available.x < 1.0 or available.y < 1.0:
		available = get_viewport_rect().size
	var fit := minf(available.x/INTERNAL_SIZE.x,available.y/INTERNAL_SIZE.y)
	# Prefer an integer multiplier so each logical pixel is a uniform square.
	var magnification := fit if isometric_mode else (floorf(fit) if fit >= 1.0 else fit)
	display.size = Vector2(INTERNAL_SIZE)*magnification
	display.position = ((available-display.size)*0.5).round()
	if isometric_mode:
		# Render at the actual fitted screen resolution, not a logical pixel
		# grid. Limit oversized desktop windows to a 1080p render budget.
		var target:=Vector2i(display.size.round()) if display.size.x<=1920 else Vector2i(1920,1080)
		if desktop_graphics!=null:target=desktop_graphics.render_size(display.size)
		target.x=maxi(target.x,320);target.y=maxi(target.y,180)
		if buffer.size!=target:buffer.size=target
	var origin := display.position
	interface_scale = clampf(display.size.x/1280.0,0.59,1.22)
	var padding := roundf(16.0*interface_scale)
	if is_instance_valid(ui_panel):
		ui_panel.position = origin+Vector2.ONE*padding
	if is_instance_valid(ui_hud):
		ui_hud.position = origin+Vector2.ONE*(padding+roundf(12.0*interface_scale))
		ui_hud.add_theme_font_size_override("font_size",maxi(11,roundi(16*interface_scale)))
		ui_hud.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ui_hud.size.x = minf(510.0*interface_scale,display.size.x-padding*4.0)
	_layout_native_interface()
	if is_instance_valid(lab_shortcut):
		lab_shortcut.add_theme_font_size_override("font_size",maxi(11,roundi(13*interface_scale)))
		lab_shortcut.size=Vector2(roundf(150*interface_scale),roundf(28*interface_scale))
	if is_instance_valid(motion_shortcut):
		motion_shortcut.add_theme_font_size_override("font_size",maxi(11,roundi(13*interface_scale)))
		motion_shortcut.size=Vector2(roundf(160*interface_scale),roundf(28*interface_scale))
		motion_shortcut.position=lab_shortcut.position+Vector2(lab_shortcut.size.x+roundf(8*interface_scale),0)
	if is_instance_valid(graphics_shortcut):
		graphics_shortcut.size=Vector2(roundf(185*interface_scale),roundf(28*interface_scale))
		graphics_shortcut.position=motion_shortcut.position+Vector2(motion_shortcut.size.x+roundf(8*interface_scale),0)
		graphics_shortcut.add_theme_font_size_override("font_size",maxi(10,roundi(12*interface_scale)))
	_layout_class_shortcut()
	_layout_skill_bar()
	if is_instance_valid(native_fps):
		_layout_fps_overlay()
	if is_instance_valid(ui_help):
		var help_pad := maxf(6.0,roundf(9.0*interface_scale))
		ui_help.size.x = minf(1100.0*interface_scale,maxf(220,display.size.x-padding*2-help_pad*2))
		ui_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ui_help.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		ui_help.add_theme_font_size_override("font_size",maxi(11,roundi(13*interface_scale)))
		ui_help.size.y = ui_help.get_minimum_size().y
		ui_help.position = origin+Vector2((display.size.x-ui_help.size.x)*0.5,display.size.y-ui_help.size.y-padding-help_pad)
		if is_instance_valid(help_card):
			help_card.position = Vector2.ONE*-help_pad
			help_card.size = ui_help.size+Vector2.ONE*help_pad*2

func _card_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.037,0.061,0.092,0.94)
	style.border_color = Color(0.32,0.43,0.46,0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.shadow_color = Color(0.015,0.025,0.048,0.42)
	style.shadow_size = 5
	style.shadow_offset=Vector2(0,2)
	return style

func _bar_style(tint: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.set_corner_radius_all(1)
	return style

func _build_native_interface() -> void:
	if not is_instance_valid(ui_panel) or not is_instance_valid(ui_hud):
		return
	# Keep the existing Label object and its raw text for diagnostics and accessibility.
	# The card mirrors live state, while the original remains available in custom reviews.
	hud_card = Panel.new()
	hud_card.name = "EclipseStatusCard"
	hud_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_card.add_theme_stylebox_override("panel",_card_style())
	ui_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_panel.add_child(hud_card)
	hud_heading=ColorRect.new()
	hud_heading.color=Color("192b38")
	hud_heading.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud_card.add_child(hud_heading)
	hud_accent = ColorRect.new()
	hud_accent.color = Color("c7a66f")
	hud_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_card.add_child(hud_accent)
	_make_label("title",Color("f2e7d1"))
	_make_label("levels",Color("b4c3c8"),HORIZONTAL_ALIGNMENT_RIGHT)
	_make_label("life",Color("ffb2a6"))
	_make_label("energy",Color("8cdae0"))
	_make_label("progress",Color("cbd7df"))
	_make_label("chain",Color("93e8e5"))
	_make_label("guard",Color("9ebef6"))
	_make_label("time",Color("d0c0f7"))
	_make_label("message",Color("f8d9a5"))
	_make_bar("life",Color("ce695d"))
	_make_bar("energy",Color("4ca8aa"))
	_build_chain_widget()
	_build_fantasy_status_widgets()
	if is_instance_valid(ui_help):
		full_help_text=ui_help.text+"\nL: Laboratorio | V: Movimientos | U: Editar habilidades | 4/5/6: Habilidades asignadas | 1/2/3: Alma"
		ui_help.text=COMPACT_HELP
		help_card = Panel.new()
		help_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		help_card.show_behind_parent = true
		help_card.add_theme_stylebox_override("panel",_card_style())
		ui_help.add_child(help_card)
		ui_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_help.add_theme_color_override("font_color",Color("e1e8e8"))

func _toggle_help() -> void:
	if not is_instance_valid(ui_help):return
	controls_expanded=not controls_expanded
	ui_help.text=(full_help_text+"\nH: Ocultar controles") if controls_expanded else COMPACT_HELP
	_update_presentation()

func _build_chain_widget() -> void:
	for i in range(3):
		var panel := Panel.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.set_border_width_all(1)
		style.set_corner_radius_all(2)
		style.bg_color=Color("1a2736")
		style.border_color=Color("354858")
		panel.add_theme_stylebox_override("panel",style)
		hud_card.add_child(panel)
		var glyph := Label.new()
		glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
		glyph.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		glyph.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel.add_child(glyph)
		chain_slots.append(panel)
		chain_glyphs.append(glyph)
		chain_styles.append(style)
	chain_progress = ProgressBar.new()
	chain_progress.max_value=1.0
	chain_progress.show_percentage=false
	chain_progress.mouse_filter=Control.MOUSE_FILTER_IGNORE
	chain_progress.add_theme_stylebox_override("background",_bar_style(Color("202f42")))
	chain_progress.add_theme_stylebox_override("fill",_bar_style(Color("69c7d6")))
	hud_card.add_child(chain_progress)

func _build_fantasy_status_widgets()->void:
	for i in range(2):
		var pip:=Panel.new();pip.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var style:=StyleBoxFlat.new();style.bg_color=Color("76bfc9");style.border_color=Color("91e4e8");style.set_border_width_all(1);style.set_corner_radius_all(2)
		pip.add_theme_stylebox_override("panel",style);hud_card.add_child(pip);guard_pips.append(pip);guard_pip_styles.append(style)
	temporal_bar=ProgressBar.new();temporal_bar.max_value=1.0;temporal_bar.show_percentage=false;temporal_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	temporal_bar.add_theme_stylebox_override("background",_bar_style(Color("243541")))
	temporal_fill=_bar_style(Color("8ae8cd"));temporal_bar.add_theme_stylebox_override("fill",temporal_fill);hud_card.add_child(temporal_bar);temporal_bar.hide()
	# Native text above the pixel viewport replaces the old low-resolution
	# duplicate temporal title while preserving its world tint and edge effect.
	temporal_badge=Panel.new();temporal_badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	temporal_badge_style=StyleBoxFlat.new();temporal_badge_style.bg_color=Color("111e2b");temporal_badge_style.border_color=Color("82e5ca");temporal_badge_style.set_border_width_all(1);temporal_badge_style.set_corner_radius_all(4)
	temporal_badge.add_theme_stylebox_override("panel",temporal_badge_style);display.add_child(temporal_badge);temporal_badge.hide()
	temporal_badge_title=Label.new();temporal_badge_title.mouse_filter=Control.MOUSE_FILTER_IGNORE;temporal_badge.add_child(temporal_badge_title)
	temporal_badge_detail=Label.new();temporal_badge_detail.mouse_filter=Control.MOUSE_FILTER_IGNORE;temporal_badge_detail.add_theme_color_override("font_color",Color("dce9ed"));temporal_badge.add_child(temporal_badge_detail)

func _refresh_fantasy_status_widgets()->void:
	if not is_instance_valid(arena) or not is_instance_valid(temporal_bar) or arena.combo==null:return
	var charges:int=arena.guard_charges
	hud_labels.guard.add_theme_color_override("font_color",Color("ffc5ec") if charges==0 else Color("9edee8"))
	for i in range(guard_pip_styles.size()):
		var style=guard_pip_styles[i]
		style.bg_color=Color("82e6e7") if i<charges else Color("293745")
		style.border_color=Color("a6f5ed") if i<charges else Color("546377")
		var flash=clampf(arena.fantasy_visual_remaining/maxf(arena.fantasy_visual_duration,0.001),0.0,1.0)
		if arena.fantasy_visual_state in ["guard_confirm","guard_depleted"] and i==charges:
			style.border_color=style.border_color.lerp(Color("ffe9ff"),flash*flash)
		elif arena.fantasy_visual_state=="guard_recharge" and i<charges:
			style.bg_color=style.bg_color.lerp(Color("c6f3ae"),flash)
			style.border_color=Color("e6ffd8")
		guard_pips[i].queue_redraw()
	var frozen:bool=arena.combo.time_stop_remaining>0.0
	var slow:bool=arena.combo.slow_remaining>0.0
	hud_labels.time.add_theme_color_override("font_color",Color("d4b4ff") if frozen else (Color("95efce") if slow else Color("d0c0f7")))
	var exiting:bool=arena.fantasy_visual_state in ["time_exit","time_frozen_exit"]
	if is_instance_valid(temporal_badge):
		temporal_badge.visible=frozen or slow or exiting
		temporal_badge.modulate.a=0.78 if exiting else 1.0
		if temporal_badge.visible:
			var violet=frozen or arena.fantasy_visual_state=="time_frozen_exit"
			var accent=Color("dfd1be") if exiting else (Color("d4b1ff") if violet else Color("a0f0d5"))
			temporal_badge_style.border_color=accent
			temporal_badge_title.add_theme_color_override("font_color",accent)
			if exiting:
				temporal_badge_title.text="RESTAURANDO TIEMPO";temporal_badge_detail.text="DISIPACIÓN DEL SELLO"
			elif frozen:
				temporal_badge_title.text="INSTANTE DETENIDO";temporal_badge_detail.text="MUNDO 0%%  |  %.1f s"%arena.combo.time_stop_remaining
			else:
				temporal_badge_title.text="FOCO TEMPORAL";temporal_badge_detail.text="MUNDO 28%%  |  %.1f s"%arena.combo.slow_remaining
			temporal_badge.queue_redraw()
	temporal_bar.visible=frozen or slow
	if frozen:
		temporal_fill.bg_color=Color("be9af5");temporal_bar.value=arena.combo.time_stop_remaining/arena.combo.TIME_STOP_DURATION
	elif slow:
		temporal_fill.bg_color=Color("8be5bb");temporal_bar.value=arena.combo.slow_remaining/arena.combo.SLOW_DURATION
	else:temporal_bar.value=0.0

func _refresh_chain_widget() -> void:
	if chain_slots.size()!=3 or not is_instance_valid(arena):
		return
	var state: Dictionary = arena.combo_ui_state()
	var pattern: String = state.pattern
	for i in range(3):
		var style := chain_styles[i]
		var glyph := chain_glyphs[i]
		var symbol := pattern.substr(i,1) if i<pattern.length() else "-"
		var status: String = state.states[i] if i<state.states.size() else "empty"
		var tint := Color("ffc66d") if symbol=="K" else Color("81e6e8") if symbol=="J" else Color("728397")
		style.bg_color = Color("1a2736")
		style.border_color = Color("344758")
		glyph.text=symbol
		match status:
			"confirmed":
				style.bg_color=tint.darkened(0.66)
				style.border_color=tint
				glyph.text=symbol+"+"
			"active":
				style.bg_color=tint.darkened(0.75)
				style.border_color=tint
			"queued":
				style.bg_color=Color("252c3c")
				style.border_color=tint.darkened(0.4)
				tint=tint.darkened(0.24)
			"miss":
				style.bg_color=Color("44303b")
				style.border_color=Color("ed928c")
				tint=Color("ed928c")
				glyph.text=symbol+"-"
		glyph.add_theme_color_override("font_color",tint)
	chain_progress.value = float(state.progress) if state.phase!="idle" else (1.0 if state.result else 0.0)
	chain_progress.modulate.a = 1.0 if state.phase!="idle" or state.result else 0.45

func _make_label(key: String, tint: Color, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var label := Label.new()
	label.name = key.capitalize()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color",tint)
	label.horizontal_alignment = alignment
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_card.add_child(label)
	hud_labels[key] = label

func _make_bar(key: String, tint: Color) -> void:
	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background",_bar_style(Color("202f42")))
	bar.add_theme_stylebox_override("fill",_bar_style(tint))
	hud_card.add_child(bar)
	hud_bars[key] = bar

func _place_card_item(item: Control, x: float, y: float, w: float, h: float, text_size: int = 0) -> void:
	item.position = (Vector2(x,y)*interface_scale).round()
	item.size = (Vector2(w,h)*interface_scale).round()
	if text_size > 0:
		item.add_theme_font_size_override("font_size",maxi(10,roundi(text_size*interface_scale)))

func _layout_native_interface() -> void:
	if not is_instance_valid(hud_card):
		return
	hud_card.size = (HUD_SIZE*interface_scale).round()
	_place_card_item(hud_heading,5,5,HUD_SIZE.x-10,27)
	_place_card_item(hud_accent,10,2,HUD_SIZE.x-20,2)
	_place_card_item(hud_labels.title,13,8,205,22,16)
	_place_card_item(hud_labels.levels,214,10,125,19,12)
	_place_card_item(hud_labels.life,13,34,156,18,13)
	_place_card_item(hud_labels.energy,183,34,156,18,13)
	_place_card_item(hud_bars.life,13,53,156,7)
	_place_card_item(hud_bars.energy,183,53,156,7)
	_place_card_item(hud_labels.progress,13,65,326,18,11)
	for i in range(chain_slots.size()):
		_place_card_item(chain_slots[i],13+i*31,84,27,22)
		chain_glyphs[i].add_theme_font_size_override("font_size",maxi(10,roundi(14*interface_scale)))
	_place_card_item(hud_labels.chain,112,84,227,22,13)
	_place_card_item(chain_progress,13,109,89,4)
	_place_card_item(hud_labels.guard,13,116,270,19,13)
	for i in range(guard_pips.size()):_place_card_item(guard_pips[i],292+i*25,119,22,12)
	_place_card_item(hud_labels.time,13,135,326,18,13)
	if is_instance_valid(temporal_bar):_place_card_item(temporal_bar,13,155,326,4)
	if is_instance_valid(temporal_badge):
		temporal_badge.size=(Vector2(252,57)*interface_scale).round()
		temporal_badge.position=Vector2(display.size.x-temporal_badge.size.x-roundf(16*interface_scale),roundf(16*interface_scale))
		_place_card_item(temporal_badge_title,12,7,233,22,16)
		_place_card_item(temporal_badge_detail,12,32,233,17,12)
	_place_card_item(hud_labels.message,13,164,326,20,13)
	if hud_card.visible:
		ui_panel.size = hud_card.size
	else:
		ui_panel.size = Vector2(ui_hud.size.x+24*interface_scale, maxf(88.0*interface_scale,ui_hud.get_minimum_size().y+24*interface_scale))
	if is_instance_valid(lab_shortcut):
		lab_shortcut.position=ui_panel.position+Vector2(0,ui_panel.size.y+roundf(8*interface_scale))
		if is_instance_valid(motion_shortcut):motion_shortcut.position=lab_shortcut.position+Vector2(lab_shortcut.size.x+roundf(8*interface_scale),0)
		if is_instance_valid(graphics_shortcut):graphics_shortcut.position=motion_shortcut.position+Vector2(motion_shortcut.size.x+roundf(8*interface_scale),0)
	_layout_class_shortcut()
	_layout_skill_bar()

func _refresh_native_interface() -> void:
	if not is_instance_valid(hud_card):
		return
	var readout := ui_hud.text
	_refresh_chain_widget()
	_refresh_fantasy_status_widgets()
	if readout == hud_last_readout and not readout.is_empty():
		return
	hud_last_readout = readout
	var normal := readout.is_empty() or readout.begins_with(arena.active_class_name.to_upper()+"  |")
	hud_card.visible = normal
	ui_panel.color = Color.TRANSPARENT if normal else Color(0.042,0.065,0.105,0.91)
	ui_hud.modulate.a = 0.0 if normal else 1.0
	if not normal:
		_layout_native_interface()
		return
	ui_panel.size = hud_card.size
	hud_labels.title.text = arena.active_class_name.to_upper()
	hud_labels.levels.text = "BASE %d  /  JOB %d" % [arena.base_level,arena.job_level]
	hud_labels.life.text = "VIDA  %d / 100" % int(arena.health)
	hud_labels.energy.text = "ALMA  %d / 100" % int(arena.energy)
	hud_bars.life.value = arena.health
	hud_bars.energy.value = arena.energy
	hud_labels.progress.text = "Esencias %d/3  |  XP %d  |  SP %d  |  %.1f m" % [arena.scores,arena.xp,arena.skill_points,arena.flight_height]
	var info: PackedStringArray = arena.combo_status_text().split("\n")
	hud_labels.chain.text = "Ritmo %d%% | Golpes %d" % [int(round(arena.combo.meter)),arena.practice_hits]
	hud_labels.guard.text = info[1] if info.size() > 1 else ""
	hud_labels.time.text = info[2] if info.size() > 2 else ""
	hud_labels.message.text = str(arena.message)+(" | VUELO" if arena.flying else "")

func _art_stone(tone_a: Color, tone_b: Color, grout: Color, block_size: float, shader:Shader=STONE) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("tone_a",tone_a)
	mat.set_shader_parameter("tone_b",tone_b)
	mat.set_shader_parameter("grout",grout)
	mat.set_shader_parameter("block_size",block_size)
	return mat

func _apply_original_art_direction() -> void:
	# The retained 3D scene, navigation and skeleton are untouched. Rendering materials
	# are replaced after the arena initializes, and only in the presentation wrapper.
	var floor_mat := _art_stone(Color("3f4d52"),Color("596361"),Color("2e3d44"),1.02)
	pixel_floor_mat=floor_mat
	smooth_floor_mat=_art_stone(Color("283940"),Color("48585d"),Color("223039"),1.02,SMOOTH_STONE)
	sanctuary_floor_mat=floor_mat
	for material in [pixel_floor_mat,smooth_floor_mat]:
		material.set_shader_parameter("sanctuary_inlays",true)
		material.set_shader_parameter("use_floor_texture",true)
		material.set_shader_parameter("floor_texture",preload("res://assets/demo-almas/sanctuary_floor_256.png"))
		material.set_shader_parameter("soul_mandala_texture",preload("res://assets/demo-almas/soul_mandala.svg"))
		material.set_shader_parameter("detail_strength",0.12 if material==smooth_floor_mat else 0.055)
	var architecture_mat := _art_stone(Color("394d5a"),Color("667e7d"),Color("25343f"),0.60)
	var smooth_architecture_mat:=_art_stone(Color("354755"),Color("61737a"),Color("27343f"),0.60,SMOOTH_STONE)
	var hero_model: Node3D = arena.hero_visual
	for child in hero_model.find_children("*","MeshInstance3D",true,false):
		var visual := child as MeshInstance3D
		if not visual.mesh:
			continue
		for surface in range(visual.mesh.get_surface_count()):
			var previous := visual.get_active_material(surface)
			if previous is BaseMaterial3D and previous.albedo_texture:
				var pair:=MATERIALS.character_pair(previous,{"wardrobe_cloth":arena.DEMO_WARDROBE.PALETTES[arena.active_class_index][0],"wardrobe_trim":arena.DEMO_WARDROBE.PALETTES[arena.active_class_index][2]})
				pair.mesh=visual;pair.surface=surface
				character_pairs.append(pair)
				class_materials.append(pair.pixel)
				class_materials.append(pair.smooth)
				visual.set_surface_override_material(surface,pair.pixel)
	for child in arena.find_children("*","MeshInstance3D",true,false):
		var visual := child as MeshInstance3D
		if not visual.mesh or hero_model.is_ancestor_of(visual):
			continue
		if visual.has_meta("preserve_arcade_material"):
			_tone_emission(visual)
			continue
		if visual.mesh is BoxMesh:
			var dimensions: Vector3 = visual.mesh.size
			if dimensions.x >= 3.8 and dimensions.z >= 3.8 and dimensions.y < 0.5:
				visual.material_override = floor_mat
				stone_pairs.append({"mesh":visual,"pixel":pixel_floor_mat,"smooth":smooth_floor_mat})
				if dimensions.x < 4.0 and dimensions.z < 4.0 and dimensions.y < 0.1:
					floor_tile_sources.append(visual)
			elif dimensions.y > 1.5:
				visual.material_override = architecture_mat
				stone_pairs.append({"mesh":visual,"pixel":architecture_mat,"smooth":smooth_architecture_mat})
		elif visual.mesh is CylinderMesh:
			visual.material_override = architecture_mat
			stone_pairs.append({"mesh":visual,"pixel":architecture_mat,"smooth":smooth_architecture_mat})
		else:
			_tone_emission(visual)
	_batch_floor_tiles(floor_mat)
	# One continuous native surface removes subpixel seams between the
	# former tiled ornaments. Height/collision remains the arena's own.
	continuous_floor=MeshInstance3D.new()
	continuous_floor.name="Continuous3DSanctuary"
	var ground:=PlaneMesh.new();ground.size=Vector2(96,96)
	continuous_floor.mesh=ground
	continuous_floor.material_override=smooth_floor_mat
	continuous_floor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	continuous_floor.position=Vector3(0,0.016,0)
	arena.add_child(continuous_floor)
	_prepare_orb_materials()
	_prepare_training_constructs()
	for child in arena.get_children():
		if child is DirectionalLight3D:
			art_sun=child
			child.light_energy = 0.74
			child.light_color=Color("f9ead7")
			child.shadow_opacity=0.74
			child.shadow_blur=1.40
			child.directional_shadow_max_distance=32.0
		elif child is WorldEnvironment and child.environment:
			art_environment=child.environment
			child.environment.ambient_light_color = Color("a9c0cd")
			child.environment.ambient_light_energy = 0.40
	art_fill=DirectionalLight3D.new()
	art_fill.name="IsometricSkyRim"
	art_fill.rotation_degrees=Vector3(-23,146,0)
	art_fill.light_color=Color("a5d2e5")
	art_fill.light_energy=0.35
	art_fill.shadow_enabled=false
	art_fill.visible=false
	arena.add_child(art_fill)
	# The large sentinel stays identifiable without dominating the pixel stage.
	if is_instance_valid(arena.sentinel):
		for child in arena.sentinel.find_children("*","Label3D",true,false):
			var title := child as Label3D
			title.font_size = 36
			title.pixel_size = 0.0054
			title.outline_size = 6
			sentinel_titles.append(title)
	# Higher-density world glyphs survive the supersampled pixel buffer while
	# remaining subordinate to the hero. The existing labels and values stay live.
	for target in arena.training_echoes:
		var title:Label3D=target.label
		if is_instance_valid(title):
			title.font_size=34
			title.pixel_size=0.0053
			title.outline_size=8
			title.outline_modulate=Color("101820")

func _batch_floor_tiles(floor_mat: ShaderMaterial) -> void:
	# The tiles are static ornaments, not gameplay surfaces. Batch equal boxes
	# in 16 m zones so WebGL submits a handful of visible meshes instead of one
	# per tile. The original nodes remain intact for diagnostics and rollback.
	var chunks: Dictionary = {}
	for visual in floor_tile_sources:
		var p := visual.global_position
		var zone := Vector2i(floori(p.x/16.0),floori(p.z/16.0))
		if not chunks.has(zone):
			chunks[zone] = []
		chunks[zone].append(visual)
	for zone in chunks:
		var members: Array = chunks[zone]
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = members[0].mesh
		mesh.instance_count = members.size()
		for index in range(members.size()):
			var tile: MeshInstance3D = members[index]
			mesh.set_instance_transform(index,arena.global_transform.affine_inverse()*tile.global_transform)
			tile.visible = false
		var batch := MultiMeshInstance3D.new()
		batch.name = "StoneTileZone%d_%d" % [zone.x,zone.y]
		batch.multimesh = mesh
		batch.material_override = floor_mat
		arena.add_child(batch)
		floor_tile_batches.append(batch)
		stone_pairs.append({"mesh":batch,"pixel":pixel_floor_mat,"smooth":smooth_floor_mat})

func _tone_emission(visual: MeshInstance3D) -> void:
	if not visual.mesh or visual.mesh.get_surface_count() == 0:
		return
	var active := visual.get_active_material(0)
	if active is BaseMaterial3D and active.emission_enabled:
		var restrained := active.duplicate() as BaseMaterial3D
		restrained.emission_energy_multiplier = 0.16
		restrained.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		restrained.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		visual.material_override = restrained

func set_presentation_style(style:int, announce:=true) -> void:
	presentation_style=clampi(style,0,2)
	isometric_mode=presentation_style==0
	stable_pixels=presentation_style!=2
	if not is_instance_valid(display):return
	if not lighting_baseline.is_empty():
		SANCTUARY_LIGHT.restore(arena,art_environment,art_sun,art_fill,lighting_baseline)
		lighting_baseline.clear()
	if is_instance_valid(ground_shadow):ground_shadow.visible=isometric_mode
	if is_instance_valid(arena.combat_echo):arena.combat_echo.set_render_style(isometric_mode)
	sanctuary_floor_mat=smooth_floor_mat if isometric_mode else pixel_floor_mat
	display.material=smooth_screen_mat if isometric_mode else pixel_screen_mat
	display.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR if isometric_mode else CanvasItem.TEXTURE_FILTER_NEAREST
	buffer.msaa_3d=Viewport.MSAA_2X if isometric_mode else Viewport.MSAA_DISABLED
	if not isometric_mode:buffer.size=INTERNAL_SIZE*(2 if stable_pixels else 1)
	for row in stone_pairs:
		if is_instance_valid(row.mesh):row.mesh.material_override=row.smooth if isometric_mode else row.pixel
	MATERIALS.apply_pairs(character_pairs,isometric_mode)
	_refresh_character_presentation()
	if is_instance_valid(art_sun):
		art_sun.light_energy=1.03 if isometric_mode else 0.74
		art_sun.light_color=Color("fff0d7") if isometric_mode else Color("f9ead7")
		art_sun.shadow_opacity=0.87 if isometric_mode else 0.74
		art_sun.shadow_blur=1.8 if isometric_mode else 1.40
		art_sun.directional_shadow_max_distance=32.0
	if is_instance_valid(art_environment):
		art_environment.ambient_light_color=Color("b4c8de") if isometric_mode else Color("a9c0cd")
		art_environment.ambient_light_energy=0.46 if isometric_mode else 0.40
	if is_instance_valid(art_fill):art_fill.visible=isometric_mode
	if is_instance_valid(detail_root):detail_root.visible=isometric_mode and refined_art
	if is_instance_valid(legacy_detail_root):legacy_detail_root.visible=isometric_mode and not refined_art
	BESTIARY_3D.set_active(arena,bestiary_3d,isometric_mode)
	if is_instance_valid(bestiary_3d.get("sentinel")):bestiary_3d.sentinel.visible=isometric_mode and not refined_art
	if is_instance_valid(continuous_floor):continuous_floor.visible=isometric_mode
	for batch in floor_tile_batches:
		if is_instance_valid(batch):batch.visible=not isometric_mode
	for row in orb_pairs:
		if is_instance_valid(row.mesh):row.mesh.material_override=row.smooth if isometric_mode else row.pixel
	_update_training_constructs()
	SANCTUARY_V2.set_active(refined_data,isometric_mode and refined_art,isometric_mode)
	smooth_floor_mat.set_shader_parameter("pbr_enabled",isometric_mode and refined_art)
	smooth_floor_mat.set_shader_parameter("nature_blend_enabled",isometric_mode and refined_art)
	for target in arena.training_echoes:
		var label:Label3D=target.label
		label.font_size=30 if isometric_mode else 34
		label.pixel_size=0.0046 if isometric_mode else 0.0053
		label.outline_size=4 if isometric_mode else 8
	for title in sentinel_titles:
		title.pixel_size=0.0048 if isometric_mode else 0.0054
		title.outline_size=4 if isometric_mode else 6
	if is_instance_valid(old_stage_art):old_stage_art.visible=not isometric_mode
	if isometric_mode:_apply_desktop_graphics()
	_last_focus_weight=-1.0
	if isometric_mode:
		arena.camera.h_offset=0.0
		arena.camera.v_offset=0.0
		sprite_prototype.deactivate()
	if announce:arena.message=["Vista 3D estilizada","Píxel estable 2×","Píxel ligero 1×"][presentation_style]
	_update_presentation()
	_sync_sprite_prototype()

func set_refined_art(enabled:bool) -> void:
	# Private A/B test; player always enters the refined 3D direction.
	refined_art=enabled
	if not enabled and not is_instance_valid(legacy_detail_root):
		legacy_detail_root=STAGE_DETAIL.install(arena,false,"SantuarioDetalleLegado3D")
	set_presentation_style(presentation_style,false)

func _apply_desktop_graphics() -> void:
	if desktop_graphics==null:return
	if not lighting_baseline.is_empty():
		SANCTUARY_LIGHT.restore(arena,art_environment,art_sun,art_fill,lighting_baseline)
		lighting_baseline.clear()
	desktop_graphics.apply(buffer,art_environment,art_sun)
	if refined_art and isometric_mode:
		lighting_baseline=SANCTUARY_LIGHT.snapshot(arena,art_environment,art_sun,art_fill)
		SANCTUARY_LIGHT.apply(arena,art_environment,art_sun,art_fill,desktop_graphics.preset)
	SANCTUARY_V2.configure_emission(refined_data,desktop_graphics.advanced and refined_art,desktop_graphics.preset)
	for row in orb_pairs:
		if row.mesh.mesh is CylinderMesh:
			row.smooth.emission_energy_multiplier=(1.5 if desktop_graphics.preset>0 else 0.7) if refined_art and desktop_graphics.advanced else 0.20
	if is_instance_valid(graphics_shortcut):
		graphics_shortcut.text="F9   "+desktop_graphics.label().to_upper()
		graphics_shortcut.tooltip_text="%s | F9: calidad | F11: pantalla completa | F8: FPS"%desktop_graphics.renderer_name()

func _cycle_graphics() -> void:
	if desktop_graphics==null:return
	var saved:bool=desktop_graphics.choose((desktop_graphics.preset+1)%3)
	_apply_desktop_graphics()
	_update_presentation()
	arena.message="Calidad: "+desktop_graphics.label()+("" if saved else " (no se pudo guardar)")
	_refresh_native_interface()

func _toggle_fullscreen() -> void:
	var mode:=DisplayServer.window_get_mode()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _prepare_orb_materials() -> void:
	for orb in arena.orbs:
		var i:=0
		for mesh in orb.find_children("*","MeshInstance3D",true,false):
			var old=mesh.material_override
			if not old is BaseMaterial3D:continue
			var crystal:=old.duplicate() as BaseMaterial3D
			crystal.albedo_color=[Color("9e7ce4"),Color("6456be"),Color("8c70c0")][mini(i,2)]
			crystal.emission_enabled=true
			crystal.emission=crystal.albedo_color
			crystal.emission_energy_multiplier=0.20 if i<2 else 0.16
			crystal.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT
			crystal.specular_mode=BaseMaterial3D.SPECULAR_SCHLICK_GGX
			crystal.roughness=0.30 if i<2 else 0.63
			crystal.metallic=0.08
			orb_pairs.append({"mesh":mesh,"pixel":old,"smooth":crystal})
			i+=1

func _prepare_training_constructs() -> void:
	for target in arena.training_echoes:
		if target.has("monster_index"):continue
		var body:Node3D=target.body
		var construct:=body.get_node_or_null("RelicConstruct") as MeshInstance3D
		var sprite:=body.get_node_or_null("EcoVisualAprobado") as Sprite3D
		if not is_instance_valid(construct) or not is_instance_valid(sprite):continue
		var old:=construct.get_active_material(0) as BaseMaterial3D
		var lit:=old.duplicate() as BaseMaterial3D
		lit.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT
		lit.specular_mode=BaseMaterial3D.SPECULAR_SCHLICK_GGX
		lit.roughness=0.62;lit.metallic=0.12
		echo_visual_rows.append({"construct":construct,"sprite":sprite,"gem":target.gem,"halo":target.halo,"pixel":old,"smooth":lit})

func _update_training_constructs() -> void:
	for row in echo_visual_rows:
		row.construct.visible=isometric_mode
		row.construct.set_surface_override_material(0,row.smooth if isometric_mode else row.pixel)
		row.gem.visible=isometric_mode
		row.halo.visible=isometric_mode
		row.sprite.visible=not isometric_mode

func _build_ground_shadow() -> void:
	ground_shadow=MeshInstance3D.new()
	ground_shadow.name="IsometricSoftContactShadow"
	var plane:=PlaneMesh.new();plane.size=Vector2(1.30,1.03)
	ground_shadow.mesh=plane
	ground_shadow_material=ShaderMaterial.new()
	ground_shadow_material.shader=CONTACT_SHADOW
	ground_shadow.material_override=ground_shadow_material
	ground_shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena.add_child(ground_shadow)

func _update_ground_shadow() -> void:
	if not is_instance_valid(ground_shadow):return
	var height:float=maxf(0.0,arena.flight_height-arena.ground_level)
	ground_shadow.visible=isometric_mode
	ground_shadow.position=Vector3(arena.hero.position.x,arena.ground_level+0.025,arena.hero.position.z)
	var expansion:=1.0+clampf(height/1.35,0.0,1.0)*0.32
	ground_shadow.scale=Vector3(expansion,1.0,expansion)
	ground_shadow_material.set_shader_parameter("opacity",lerpf(0.30,0.49,clampf(height/1.35,0,1)))

func _refresh_character_presentation() -> void:
	if not is_instance_valid(arena):return
	var index:int=arena.active_class_index
	_last_render_class=index
	for mat in class_materials:
		mat.set_shader_parameter("demo_class_tint",DEMO_CLASSES.CLASSES[index].tint)
		mat.set_shader_parameter("wardrobe_cloth",arena.DEMO_WARDROBE.PALETTES[index][0])
		mat.set_shader_parameter("wardrobe_trim",arena.DEMO_WARDROBE.PALETTES[index][2])
	arena.avatar_display.set_render_style(isometric_mode)
	MATERIALS.style_wardrobe(arena.hero_visual,isometric_mode)

func _layout_fps_overlay() -> void:
	if not is_instance_valid(native_fps) or not is_instance_valid(display):return
	var y:=86.0*interface_scale
	if is_instance_valid(temporal_badge):
		y=maxf(y,temporal_badge.position.y+temporal_badge.size.y+roundf(10.0*interface_scale))
	native_fps.position=display.position+Vector2(display.size.x-native_fps.size.x-roundf(16.0*interface_scale),y)

func _refresh_fps_overlay(force:=false,delta:=0.0) -> void:
	if not is_instance_valid(native_fps):return
	var modal:=is_instance_valid(animation_lab) or is_instance_valid(motion_picker) or is_instance_valid(skill_panel) or (is_instance_valid(class_picker) and class_picker.visible)
	native_fps.visible=show_fps_overlay and not modal
	if not native_fps.visible:return
	graphics_info_clock+=delta
	if force or graphics_info_clock>=0.25 or native_fps.text.is_empty():
		graphics_info_clock=0.0
		native_fps.text="%d FPS  |  %d × %d  |  %s" % [Engine.get_frames_per_second(),buffer.size.x,buffer.size.y,desktop_graphics.label()]
		native_fps.size=native_fps.get_minimum_size()
	_layout_fps_overlay()

func _process(delta: float) -> void:
	_refresh_fps_overlay(false,delta)
	var target_accent:=0.0
	if isometric_mode and is_instance_valid(arena) and is_instance_valid(class_picker) and not class_picker.visible and not is_instance_valid(animation_lab) and not is_instance_valid(motion_picker) and not is_instance_valid(skill_panel):
		if not arena.combo or not arena.combo.is_executing():target_accent=smoothstep(5.7,12.5,arena.actual_horizontal_speed)*0.82
	motion_accent=lerpf(motion_accent,target_accent,1.0-exp(-delta*8.0))
	if is_instance_valid(smooth_screen_mat):smooth_screen_mat.set_shader_parameter("motion_accent",motion_accent)
	if is_instance_valid(animation_lab) or is_instance_valid(motion_picker) or is_instance_valid(skill_panel):return
	if is_instance_valid(lab_shortcut):lab_shortcut.visible=not class_picker.visible
	if is_instance_valid(motion_shortcut):motion_shortcut.visible=not class_picker.visible
	if is_instance_valid(graphics_shortcut):graphics_shortcut.visible=not class_picker.visible
	if is_instance_valid(class_shortcut):class_shortcut.visible=not class_picker.visible
	if is_instance_valid(skill_bar):
		skill_bar.visible=not class_picker.visible
		skill_bar.refresh(arena.active_class_index,arena.energy,arena.active_class_name)
	if is_instance_valid(arena) and _last_render_class!=arena.active_class_index:_refresh_character_presentation()
	_update_ground_shadow()
	if isometric_mode:BESTIARY_3D.sync(bestiary_3d)
	SANCTUARY_V2.sync(refined_data,isometric_mode and refined_art)
	_refresh_native_interface()
	if is_instance_valid(arena) and is_instance_valid(ui_help):
		var help_alpha := 0.58 if arena.combo and arena.combo.is_executing() else 1.0
		ui_help.modulate.a = lerpf(ui_help.modulate.a,help_alpha,1.0-exp(-delta*12.0))
		var focus_weight: float = arena.combo_camera_focus.weight
		if absf(focus_weight-_last_focus_weight)>0.005:
			_last_focus_weight=focus_weight
			if is_instance_valid(sanctuary_floor_mat):
				sanctuary_floor_mat.set_shader_parameter("focus_weight",focus_weight)
		for title in sentinel_titles:
			if is_instance_valid(title):
				title.modulate.a=lerpf(title.modulate.a,1.0-smoothstep(0.25,0.75,focus_weight),1.0-exp(-delta*8.0))
	# The D mandala is engraved by the actual terrain material on ground level;
	# no overlapping surface can float above it or produce z-fighting.
	if is_instance_valid(arena) and is_instance_valid(sanctuary_floor_mat) and is_instance_valid(arena.soul_cast_fx):
		var projected:bool=arena.soul_cast_remaining>0.0 and arena.ground_level<0.06
		sanctuary_floor_mat.set_shader_parameter("soul_ground_active",projected)
		if projected:
			sanctuary_floor_mat.set_shader_parameter("soul_ground_center",Vector2(arena.hero.position.x,arena.hero.position.z))
			sanctuary_floor_mat.set_shader_parameter("soul_ground_y",arena.ground_level)
			sanctuary_floor_mat.set_shader_parameter("soul_ground_opacity",0.96)
		arena.soul_cast_fx.set_ground_projection(projected)
	# Snap the presentation offset to its orthographic pixel lattice. The logical
	# camera and its smoothing are not changed; only the sampled view is aligned.
	if not is_instance_valid(arena) or not is_instance_valid(arena.camera):
		return
	var camera: Camera3D = arena.camera
	if camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		return
	if isometric_mode:
		camera.h_offset=0.0;camera.v_offset=0.0
		return
	var pixels_to_world := camera.size / float(INTERNAL_SIZE.y)
	var right := camera.global_basis.x.normalized()
	var up := camera.global_basis.y.normalized()
	var x := camera.global_position.dot(right)
	var y := camera.global_position.dot(up)
	camera.h_offset = roundf(x/pixels_to_world)*pixels_to_world-x
	camera.v_offset = roundf(y/pixels_to_world)*pixels_to_world-y
	_sync_sprite_prototype()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if is_instance_valid(skill_panel):
			if event.physical_keycode in [KEY_ESCAPE,KEY_U]:_close_skill_panel()
			get_viewport().set_input_as_handled();return
		if is_instance_valid(motion_picker):
			if event.physical_keycode==KEY_ESCAPE or event.physical_keycode==KEY_V:_close_motion_picker()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(animation_lab):
			if event.physical_keycode==KEY_U:_open_skills_from_lab(animation_lab.class_index)
			elif event.physical_keycode==KEY_L or event.physical_keycode==KEY_ESCAPE:
				_close_animation_lab()
			get_viewport().set_input_as_handled()
			return
		if desktop_graphics!=null and not class_picker.visible:
			if event.physical_keycode==KEY_F9:
				_cycle_graphics();get_viewport().set_input_as_handled();return
			if event.physical_keycode==KEY_F11:
				_toggle_fullscreen();get_viewport().set_input_as_handled();return
			if event.physical_keycode==KEY_F8:
				show_fps_overlay=not show_fps_overlay;_refresh_fps_overlay(true);get_viewport().set_input_as_handled();return
		if event.physical_keycode==KEY_H and not class_picker.visible:
			_toggle_help()
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode==KEY_L and not class_picker.visible:
			_open_animation_lab()
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode==KEY_V and not class_picker.visible:
			_open_motion_picker()
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode==KEY_U and not class_picker.visible:
			_open_skill_panel();get_viewport().set_input_as_handled();return
		if class_picker.visible:
			if event.physical_keycode==KEY_ESCAPE or event.physical_keycode==KEY_C:
				_close_class_picker()
			elif event.physical_keycode>=KEY_1 and event.physical_keycode<=KEY_5:
				_select_class(DEMO_CLASSES.ACTIVE_IDS[int(event.physical_keycode-KEY_1)])
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode==KEY_C:
			_open_class_picker()
			get_viewport().set_input_as_handled()
			return
	if is_instance_valid(arena):
		arena._unhandled_key_input(event)

func set_sprite_enabled(on:bool)->void:
	if on and isometric_mode:set_presentation_style(1,false)
	sprite_prototype.enabled=on
	_sync_sprite_prototype()

func _sync_sprite_prototype()->void:
	if not is_instance_valid(arena):return
	if isometric_mode:sprite_prototype.deactivate();return
	sprite_prototype.sync(arena.hero_visual,arena.anim,arena.active_class_index,arena.camera,"",-1.0,arena.hero)
	if is_instance_valid(display) and display.material is ShaderMaterial:sprite_prototype.apply_canvas_palette(display.material,arena.camera)

func _open_animation_lab() -> void:
	if is_instance_valid(animation_lab) or is_instance_valid(motion_picker) or is_instance_valid(skill_panel) or class_picker.visible:return
	_lab_arena_mode=arena.process_mode
	_lab_buffer_mode=buffer.render_target_update_mode
	arena.process_mode=Node.PROCESS_MODE_DISABLED
	buffer.render_target_update_mode=SubViewport.UPDATE_DISABLED
	_lab_canvas_state.clear()
	for node in get_children():
		if node is CanvasLayer:
			_lab_canvas_state[node]=node.visible
			node.hide()
	lab_shortcut.hide()
	if is_instance_valid(motion_shortcut):motion_shortcut.hide()
	if is_instance_valid(graphics_shortcut):graphics_shortcut.hide()
	if is_instance_valid(class_shortcut):class_shortcut.hide()
	if is_instance_valid(skill_bar):skill_bar.hide()
	if is_instance_valid(native_fps):native_fps.hide()
	animation_lab=ANIMATION_LAB.new()
	animation_lab.smooth_render=isometric_mode
	animation_lab.initial_class=arena.active_class_index
	if desktop_graphics!=null:
		animation_lab.quality_msaa=buffer.msaa_3d
		animation_lab.quality_scale=desktop_graphics.PROFILES[desktop_graphics.preset].scale
	animation_lab.source=arena.anim
	animation_lab.motion_controller=arena.motion_assignments
	animation_lab.sprite_prototype.enabled=sprite_prototype.enabled and not isometric_mode
	animation_lab.closed.connect(_close_animation_lab)
	animation_lab.skills_requested.connect(_open_skills_from_lab)
	animation_lab.play_class_requested.connect(_play_class_from_lab)
	add_child(animation_lab)

func _close_animation_lab() -> void:
	if not is_instance_valid(animation_lab):return
	remove_child(animation_lab)
	animation_lab.queue_free()
	animation_lab=null
	arena.process_mode=_lab_arena_mode
	buffer.render_target_update_mode=_lab_buffer_mode
	for node in _lab_canvas_state:
		if is_instance_valid(node):node.visible=_lab_canvas_state[node]
	_lab_canvas_state.clear()
	lab_shortcut.show()
	if is_instance_valid(motion_shortcut):motion_shortcut.show()
	if is_instance_valid(graphics_shortcut):graphics_shortcut.show()
	if is_instance_valid(class_shortcut):class_shortcut.show()
	if is_instance_valid(skill_bar):skill_bar.show()
	_refresh_fps_overlay(true)
	if _motion_preview_return:
		_motion_preview_return=false
		_open_motion_picker.call_deferred(_motion_preview_class,_motion_preview_slot)

func _open_motion_picker(class_id: int = -1, slot_id: String = "") -> void:
	if is_instance_valid(motion_picker) or is_instance_valid(animation_lab) or is_instance_valid(skill_panel) or class_picker.visible:return
	if not is_instance_valid(arena) or arena.motion_assignments==null:return
	_motion_arena_mode=arena.process_mode
	_motion_buffer_mode=buffer.render_target_update_mode
	arena.process_mode=Node.PROCESS_MODE_DISABLED
	buffer.render_target_update_mode=SubViewport.UPDATE_DISABLED
	_motion_canvas_state.clear()
	for node in get_children():
		if node is CanvasLayer:
			_motion_canvas_state[node]=node.visible
			node.hide()
	lab_shortcut.hide()
	motion_shortcut.hide()
	if is_instance_valid(graphics_shortcut):graphics_shortcut.hide()
	if is_instance_valid(class_shortcut):class_shortcut.hide()
	if is_instance_valid(skill_bar):skill_bar.hide()
	if is_instance_valid(native_fps):native_fps.hide()
	motion_picker=CLASS_MOTION_PICKER.new()
	motion_picker.configure(arena.motion_assignments,arena.active_class_index if class_id<0 else class_id)
	motion_picker.selected_slot=slot_id
	motion_picker.close_requested.connect(_close_motion_picker)
	motion_picker.preview_requested.connect(_preview_assigned_motion)
	add_child(motion_picker)

func _close_motion_picker() -> void:
	if not is_instance_valid(motion_picker):return
	remove_child(motion_picker)
	motion_picker.queue_free()
	motion_picker=null
	arena.process_mode=_motion_arena_mode
	buffer.render_target_update_mode=_motion_buffer_mode
	for node in _motion_canvas_state:
		if is_instance_valid(node):node.visible=_motion_canvas_state[node]
	_motion_canvas_state.clear()
	lab_shortcut.show()
	motion_shortcut.show()
	if is_instance_valid(graphics_shortcut):graphics_shortcut.show()
	if is_instance_valid(class_shortcut):class_shortcut.show()
	if is_instance_valid(skill_bar):skill_bar.show()
	_refresh_fps_overlay(true)

func _preview_assigned_motion(class_id:int,clip_id:String) -> void:
	if not is_instance_valid(motion_picker) or clip_id.is_empty():return
	_motion_preview_class=class_id
	_motion_preview_slot=motion_picker.selected_slot
	_motion_preview_return=true
	_close_motion_picker()
	_open_animation_lab()
	if is_instance_valid(animation_lab):
		animation_lab.select_class(class_id)
		animation_lab.select_clip(clip_id)

func _layout_skill_bar()->void:
	if not is_instance_valid(skill_bar) or not is_instance_valid(display):return
	var natural:Vector2=skill_bar.get_combined_minimum_size().max(Vector2(566,82))
	var f:=clampf(interface_scale,0.55,1.30)
	f=minf(f,maxf(0.50,(display.size.x-24.0)/natural.x))
	skill_bar.scale=Vector2.ONE*f;skill_bar.size=natural
	# Keep a clear gap above the separate control hint strip.
	var bottom:=display.position.y+display.size.y-64.0*f
	skill_bar.position=Vector2(display.position.x+(display.size.x-natural.x*f)*0.5,bottom-natural.y*f)

func _cast_skill_from_bar(slot:int)->void:
	if not is_instance_valid(arena) or is_instance_valid(skill_panel) or is_instance_valid(animation_lab) or is_instance_valid(motion_picker) or class_picker.visible:return
	if arena.skill_loadout.get_assignment(arena.active_class_index,slot).is_empty():_open_skill_panel()
	else:arena.request_class_skill(slot)
	skill_bar.refresh(arena.active_class_index,arena.energy,arena.active_class_name)

func _play_selected_class(class_id:int)->void:
	if arena.switch_demo_class(class_id):
		_refresh_character_presentation();hud_last_readout=""
		if is_instance_valid(skill_bar):skill_bar.refresh(arena.active_class_index,arena.energy,arena.active_class_name)
	else:arena.message="Aterriza y termina la acción antes de cambiar de personaje"

func _play_class_from_lab(class_id:int)->void:
	_motion_preview_return=false
	_close_animation_lab()
	_play_selected_class(class_id)

func _open_skills_from_lab(class_id:int)->void:
	_motion_preview_return=false
	_close_animation_lab()
	_open_skill_panel(class_id)

func _open_skill_panel(class_id:int=-1)->void:
	if is_instance_valid(skill_panel) or is_instance_valid(animation_lab) or is_instance_valid(motion_picker) or class_picker.visible:return
	_skill_arena_mode=arena.process_mode;_skill_buffer_mode=buffer.render_target_update_mode
	arena.process_mode=Node.PROCESS_MODE_DISABLED;buffer.render_target_update_mode=SubViewport.UPDATE_DISABLED
	_skill_canvas_state.clear()
	for node in get_children():
		if node is CanvasLayer:_skill_canvas_state[node]=node.visible;node.hide()
	for control in [lab_shortcut,motion_shortcut,class_shortcut,graphics_shortcut,skill_bar,native_fps]:
		if is_instance_valid(control):control.hide()
	skill_panel=SKILL_PANEL.new()
	skill_panel.controller=arena.skill_loadout
	skill_panel.initial_class=class_id if DEMO_CLASSES.is_active(class_id) else arena.active_class_index
	skill_panel.quality_msaa=buffer.msaa_3d
	skill_panel.closed.connect(_close_skill_panel)
	skill_panel.class_play_requested.connect(_play_class_from_skills)
	add_child(skill_panel)

func _close_skill_panel()->void:
	if not is_instance_valid(skill_panel):return
	remove_child(skill_panel);skill_panel.queue_free();skill_panel=null
	arena.process_mode=_skill_arena_mode;buffer.render_target_update_mode=_skill_buffer_mode
	for node in _skill_canvas_state:
		if is_instance_valid(node):node.visible=_skill_canvas_state[node]
	_skill_canvas_state.clear()
	for control in [lab_shortcut,motion_shortcut,class_shortcut,graphics_shortcut,skill_bar]:
		if is_instance_valid(control):control.show()
	_layout_skill_bar();_refresh_fps_overlay(true)

func _play_class_from_skills(class_id:int)->void:
	_close_skill_panel();_play_selected_class(class_id)

func _build_class_picker() -> void:
	class_picker=Control.new()
	class_picker.name="SelectorDeAlmas"
	class_picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	class_picker.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(class_picker)
	var shade:=ColorRect.new()
	shade.color=Color("111b29")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	class_picker.add_child(shade)
	var center:=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	class_picker.add_child(center)
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",6)
	center.add_child(box)
	var heading:=Label.new()
	heading.text="CAMBIAR PERSONAJE"
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size",26)
	box.add_child(heading)
	var caption:=Label.new()
	caption.text="Cinco personajes · Pulsa 1–5 o elige una tarjeta"
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size",15)
	box.add_child(caption)
	var grid:=GridContainer.new()
	grid.columns=5
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",6)
	box.add_child(grid)
	for i in DEMO_CLASSES.ACTIVE_IDS:
		var item: Dictionary = DEMO_CLASSES.CLASSES[i]
		var btn:=Button.new()
		btn.custom_minimum_size=Vector2(190,256)
		btn.set_meta("class_id",i)
		btn.tooltip_text=item.role
		var normal:=StyleBoxFlat.new()
		normal.bg_color=Color("1c2836")
		normal.border_color=Color("526375")
		normal.set_border_width_all(1)
		normal.set_corner_radius_all(4)
		btn.add_theme_stylebox_override("normal",normal)
		var hover:StyleBoxFlat=normal.duplicate()
		hover.bg_color=Color("354052")
		hover.border_color=Color("e4c884")
		btn.add_theme_stylebox_override("hover",hover)
		btn.add_theme_stylebox_override("pressed",hover)
		btn.pressed.connect(_select_class.bind(i))
		grid.add_child(btn)
		class_cards.append(btn)
		var column:=VBoxContainer.new()
		column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		column.offset_left=4
		column.offset_right=-4
		column.offset_top=4
		column.offset_bottom=-4
		column.mouse_filter=Control.MOUSE_FILTER_IGNORE
		column.add_theme_constant_override("separation",2)
		btn.add_child(column)
		var portrait:=TextureRect.new()
		var portrait_path:="res://assets/demo-almas/class_models/monje_eclipse_nuevo_portrait.png" if i==3 else "res://assets/demo-almas/meshy_previews/class_%02d.png"%(i+1)
		var v7_names:={3:"monje_eclipse",4:"impulso",5:"espectro",6:"arcanista",7:"centinela"}
		var new_portrait:="res://assets/demo-almas/class_models/roster_v7/%s_portrait.png"%v7_names.get(i,"")
		var registered_model:String=preload("res://demo_avatar_display.gd").MODEL_PATHS.get(i,"")
		if registered_model.contains("/roster_v7/") and ResourceLoader.exists(new_portrait):portrait_path=new_portrait
		if not ResourceLoader.exists(portrait_path):portrait_path="res://assets/demo-almas/meshy_previews/class_%02d.png"%(i+1)
		portrait.texture=load(portrait_path)
		portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.size_flags_vertical=Control.SIZE_EXPAND_FILL
		portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
		column.add_child(portrait)
		class_portraits.append(portrait)
		var title:=Label.new()
		title.text="%d · %s" % [DEMO_CLASSES.ACTIVE_IDS.find(i)+1,item.name]
		title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_color_override("font_color",Color("fff0cf"))
		title.add_theme_color_override("font_outline_color",Color("070d15"))
		title.add_theme_constant_override("outline_size",2)
		title.mouse_filter=Control.MOUSE_FILTER_IGNORE
		column.add_child(title)
		class_card_labels.append(title)
		var soul:=Label.new()
		soul.text=item.soul
		soul.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		soul.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		soul.add_theme_color_override("font_color",item.tint.lightened(0.12))
		soul.add_theme_color_override("font_outline_color",Color("070d15"))
		soul.add_theme_constant_override("outline_size",2)
		soul.mouse_filter=Control.MOUSE_FILTER_IGNORE
		column.add_child(soul)
		class_card_labels.append(soul)
	var cancel:=Button.new()
	cancel.text="Volver al juego (C / Esc)"
	cancel.pressed.connect(_close_class_picker)
	box.add_child(cancel)
	class_picker.resized.connect(_layout_class_cards)
	_layout_class_cards()
	class_picker.hide()

func _layout_class_cards():
	var available:=class_picker.size if class_picker.size.x>1.0 else size
	var factor:=clampf(minf(available.x/1280.0,available.y/720.0),0.48,1.45)
	var width:=minf(210.0*factor,maxf(86.0,(available.x-52.0-8.0*4.0)/5.0))
	var height:=minf(288.0*factor,available.y*0.54)
	for button in class_cards:
		button.custom_minimum_size=Vector2(width,height)
	for i in range(class_card_labels.size()):
		class_card_labels[i].add_theme_font_size_override("font_size",maxi(10,roundi((17.0 if i%2==0 else 12.0)*factor)))

func _layout_class_shortcut()->void:
	if not is_instance_valid(class_shortcut):return
	class_shortcut.add_theme_font_size_override("font_size",maxi(11,roundi(13*interface_scale)))
	class_shortcut.size=Vector2(roundf(208*interface_scale),roundf(28*interface_scale))
	var previous:Button=graphics_shortcut if is_instance_valid(graphics_shortcut) else motion_shortcut
	if is_instance_valid(previous):class_shortcut.position=previous.position+Vector2(previous.size.x+roundf(8*interface_scale),0)

func _open_class_picker() -> void:
	if class_picker.visible or is_instance_valid(animation_lab) or is_instance_valid(motion_picker) or is_instance_valid(skill_panel):return
	if not arena.can_switch_class():
		arena.message="Termina la acción y aterriza para cambiar de clase"
		return
	_picker_was_processing=arena.is_physics_processing()
	arena.set_physics_process(false)
	_picker_ui_visibility=[ui_panel.visible,ui_hud.visible,ui_help.visible]
	ui_panel.hide()
	ui_hud.hide()
	ui_help.hide()
	for j in range(class_cards.size()):
		var btn:Button=class_cards[j]
		var active:bool=int(btn.get_meta("class_id"))==arena.active_class_index
		var normal:=btn.get_theme_stylebox("normal") as StyleBoxFlat
		normal.border_color=Color("e8c886") if active else Color("526375")
		normal.bg_color=Color("344251") if active else Color("1c2836")
		normal.set_border_width_all(2 if active else 1)
		var title:Label=class_card_labels[j*2]
		title.text="%d · %s%s" % [j+1,DEMO_CLASSES.CLASSES[int(btn.get_meta("class_id"))].name,"\nACTUAL" if active else ""]
	class_picker.show()
	if is_instance_valid(class_shortcut):class_shortcut.hide()
	if is_instance_valid(skill_bar):skill_bar.hide()
	_refresh_fps_overlay(true)

func _close_class_picker() -> void:
	class_picker.hide()
	ui_panel.visible=_picker_ui_visibility[0]
	ui_hud.visible=_picker_ui_visibility[1]
	ui_help.visible=_picker_ui_visibility[2]
	if is_instance_valid(class_shortcut):class_shortcut.show()
	if is_instance_valid(skill_bar):skill_bar.show()
	arena.set_physics_process(_picker_was_processing)
	_refresh_fps_overlay(true)

func _select_class(index: int) -> void:
	if not DEMO_CLASSES.is_active(index):return
	sprite_prototype.deactivate()
	if arena.switch_demo_class(index):
		_refresh_character_presentation()
		hud_labels.title.text=arena.active_class_name.to_upper()
		hud_last_readout=""
		_close_class_picker()
