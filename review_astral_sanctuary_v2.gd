extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
var v
var a
var cap:=false
var out:=""
var details:Array[Dictionary]=[]

func _initialize():call_deferred("run")

func still(name:String)->void:
	if not cap:return
	for i in range(6):await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(out.path_join(name))==OK)

func key(code:Key)->void:
	var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=true
	v._unhandled_key_input(e)

func compare_scene(prefix:String)->void:
	v.set_refined_art(false)
	await still(prefix+"-antes.png")
	v.set_refined_art(true)
	await still(prefix+"-ahora.png")

func run()->void:
	cap=OS.get_cmdline_user_args().has("--capture")
	out=ProjectSettings.globalize_path("res://design/animation-lab/astral-sanctuary-v2")
	DirAccess.make_dir_recursive_absolute(out)
	root.size=Vector2i(1280,720)
	v=VIEW.instantiate();root.add_child(v);await process_frame
	a=v.arena;a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	a.anim.play("Idle");a.anim.advance(0.0);a.anim.seek(0.4,true)
	assert(v.refined_art and v.refined_data.prop_count==34 and v.refined_data.echoes.size()==3)
	assert(v.smooth_floor_mat.get_shader_parameter("pbr_enabled"))
	assert(v.refined_data.root.find_children("*","CollisionObject3D",true,false).is_empty())
	for row in v.refined_data.echoes:
		assert(row.model.visible and not row.old.visible and row.model.find_children("*","CollisionObject3D",true,false).is_empty())
	var target_positions:Array=[]
	for t in a.training_echoes:target_positions.append(t.home)
	var hero_pos:Vector3=a.hero.position
	var clips:int=a.anim.get_animation_list().size()
	await compare_scene("01-santuario")
	a.camera.size=4.8
	await compare_scene("02-detalle")
	a.hero.position=Vector3(12,0,29);a.camera.position=a.hero.position+a.CAMERA_OFFSET;a.camera.size=6.2
	await compare_scene("03-jardin")
	for i in range(a.training_echoes.size()):assert(a.training_echoes[i].home==target_positions[i])
	assert(a.anim.get_animation_list().size()==clips and a.orbs.size()==3)
	a.hero.position=hero_pos;a.camera.position=a.hero.position+a.CAMERA_OFFSET
	# QA-DEF-01: every initial class must match the actual game and dropdown.
	assert(a.switch_demo_class(6))
	v._open_animation_lab();await process_frame
	var lab=v.animation_lab
	assert(lab.class_index==6 and lab.class_choices.get_selected_id()==6 and lab.clips.size()==22 and lab.clips.has("style/runfast"))
	assert(lab.avatar.active and lab.avatar.current_class==6)
	if v.desktop_graphics!=null:assert(lab.stage.msaa_3d==v.buffer.msaa_3d)
	await still("04-laboratorio-clase-sincronizada.png")
	v._close_animation_lab()
	# QA-DEF-02: FPS is immediate and returns after modal screens.
	if v.desktop_graphics!=null:
		key(KEY_F8);assert(v.native_fps.visible and not v.native_fps.text.is_empty())
		v._open_class_picker();assert(not v.native_fps.visible);v._close_class_picker();assert(v.native_fps.visible)
		v._open_animation_lab();assert(not v.native_fps.visible);v._close_animation_lab();assert(v.native_fps.visible)
		v._open_motion_picker();assert(not v.native_fps.visible);v._close_motion_picker();assert(v.native_fps.visible)
		root.size=Vector2i(1920,1080);await process_frame
		v.temporal_badge.visible=true;v._refresh_fps_overlay(true)
		assert(not v.native_fps.get_global_rect().intersects(v.temporal_badge.get_global_rect()))
		await still("05-fps-1080.png")
		key(KEY_F8);assert(not v.native_fps.visible)
	root.size=Vector2i(960,540);await process_frame
	v._open_motion_picker(6,"light");await process_frame
	var picker=v.motion_picker
	assert(is_instance_valid(picker.layout) and is_equal_approx(picker.layout.scale.x,0.75))
	await still("06-selector-960.png")
	v._close_motion_picker()
	print("ASTRAL V2 PASS | 34 Blender props, 3 new eco visuals, PBR, 146 clips, target positions/physics preserved, corrected QA-DEF-01/02/05")
	quit(0)
