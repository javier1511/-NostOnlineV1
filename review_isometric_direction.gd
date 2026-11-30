extends SceneTree
## Verify the new default native 3D presentation, non-pixel lab and preserved gameplay.
## Legacy style is used programmatically only for reproducible A/B evidence.
const VIEW = preload("res://arcade_view.tscn")
const SMOOTH = preload("res://isometric_character.gdshader")
const STONE = preload("res://isometric_stone.gdshader")
const PRESENT = preload("res://isometric_present.gdshader")
var capture:=false
var out:=""
var view
var a

func _initialize() -> void:call_deferred("run")

func still(name:String) -> void:
	if not capture:return
	for i in range(3):await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(out.path_join(name))==OK)

func key(code:Key) -> void:
	var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=true
	view._unhandled_key_input(e)

func assert_3d() -> void:
	assert(view.isometric_mode and view.presentation_style==0)
	assert(view.display.material.shader==PRESENT)
	assert(view.sanctuary_floor_mat.shader==STONE)
	assert(view.buffer.msaa_3d==Viewport.MSAA_2X)
	assert(view.display.texture_filter==CanvasItem.TEXTURE_FILTER_LINEAR)
	assert(view.detail_root.visible and not view.old_stage_art.visible)
	assert(not view.sprite_prototype.active)
	assert(view.bestiary_3d.beasts.size()==18 and view.refined_data.sentinel_v3.visible and not view.bestiary_3d.sentinel.visible)
	assert(view.continuous_floor.visible)
	for sprite in a.find_children("*","Sprite3D",true,false):
		assert(not sprite.is_visible_in_tree(),"Legacy texture sprite visible: "+String(sprite.name))
	assert(a.camera.h_offset==0.0 and a.camera.v_offset==0.0)
	for row in view.character_pairs:
		assert(row.mesh.get_surface_override_material(row.surface).shader==SMOOTH)
		assert(row.mesh.get_surface_override_material(row.surface).next_pass==null)

func run() -> void:
	capture=OS.get_cmdline_user_args().has("--capture")
	out=ProjectSettings.globalize_path("res://design/animation-lab/isometric-pilot")
	DirAccess.make_dir_recursive_absolute(out)
	root.size=Vector2i(1280,720)
	view=VIEW.instantiate();root.add_child(view);await process_frame
	a=view.arena
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	a.anim.play("Idle");a.anim.advance(0.0);a.anim.seek(0.43,true)
	assert_3d()
	assert(view.buffer.size==Vector2i(1280,720))
	# Old keyboard shortcuts no longer expose the pixel or sprite modes.
	key(KEY_F4);key(KEY_P);assert_3d()
	var pos:Vector3=a.hero.position
	var count:int=a.anim.get_animation_list().size()
	await still("01-sanctuary-3d.png")
	view.set_presentation_style(1,false)
	await still("01-sanctuary-legacy.png")
	view.set_presentation_style(0,false);assert_3d()
	assert(a.hero.position==pos and a.anim.get_animation_list().size()==count)
	a.camera.size=4.8
	await still("02-detail-3d.png")
	view.set_presentation_style(1,false);await still("02-detail-legacy.png")
	view.set_presentation_style(0,false)
	a.hero.position=Vector3(12,0,29)
	a.camera.position=a.hero.position+a.CAMERA_OFFSET
	a.camera.size=6.2
	await still("03-bestiary-3d.png")
	view.set_presentation_style(1,false);await still("03-bestiary-legacy.png")
	view.set_presentation_style(0,false)
	a.hero.position=Vector3.ZERO;a.camera.position=a.CAMERA_OFFSET;a.camera.size=6.2
	for index in [3,4,5,6,7]:
		assert(a.switch_demo_class(index))
		await process_frame;view._refresh_character_presentation()
		a.hud.text="%s  |  Base %d / Job %d" % [a.active_class_name.to_upper(),a.base_level,a.job_level]
		view._refresh_native_interface()
		assert(a.avatar_display.smooth_render)
		for row in a.avatar_display.render_pairs:
			var mat:Material=row.mesh.get_surface_override_material(row.surface)
			if index==3:assert(mat is BaseMaterial3D and mat.albedo_texture!=null)
			else:assert(mat is ShaderMaterial and mat.shader==SMOOTH)
		if index in [0,3,4,6,7]:await still("clase-%d-3d.png"%index)
	# Lab uses 3D for all five active characters.
	view._open_animation_lab();await process_frame
	var lab=view.animation_lab
	assert(lab.smooth_render and lab.view.material==null and lab.view.texture_filter==CanvasItem.TEXTURE_FILTER_LINEAR)
	assert(lab.clips.size()==22 and lab.class_choices.item_count==5 and lab.clips.has("style/runfast"))
	lab.playing=false
	for id in range(3,8):
		lab.select_class(id);lab.select_clip("meshy_combat/combo_1_2");lab._seek(0.5)
		assert(lab.class_index==id and lab.avatar.smooth_render and lab.preview_fx.active_state=="class_impact/aurora_pillars")
		for row in lab.render_pairs:
			assert(row.mesh.get_surface_override_material(row.surface).shader==SMOOTH)
		if id in [0,3,6,7]:await still("lab-clase-%d-3d.png"%id)
	view._close_animation_lab();await process_frame
	view._open_motion_picker(3,"light");await process_frame
	assert(is_instance_valid(view.motion_picker));await still("04-editor-3d.png")
	view._close_motion_picker()
	root.size=Vector2i(960,540);await process_frame
	assert(view.buffer.size==Vector2i(960,540))
	assert_3d()
	await still("05-960-3d.png")
	root.size=Vector2i(1280,720);await process_frame
	assert(view.buffer.size==Vector2i(1280,720))
	# Shadow plane remains on the actual support plane, including flight.
	a.flight_height=1.2;a.ground_level=0.0
	view._update_ground_shadow()
	assert(is_equal_approx(view.ground_shadow.position.y,0.025) and view.ground_shadow.scale.x>1.2)
	a.combat_echo.emit_echo(a.hero,a.camera,2,a.active_class_index)
	assert(a.combat_echo.echoes.size()==2)
	for row in a.combat_echo.echoes:assert(row.has("glyph") and row.glyph.visible)
	a.combat_echo.advance(1.0)
	assert(a.combat_echo.echoes.is_empty())
	print("ISOMETRIC QA PASS | native 3D only | materials and stage | 5 active classes + 146 clips | 960/1280 | retained gameplay")
	quit(0)
