extends SceneTree
## Read-only, deterministic art QA. Captures identical world states before and after.
const VIEW=preload("res://arcade_view.tscn")
var folder: String
var capture:=false

func _initialize():
	call_deferred("run")

func run():
	var args:=OS.get_cmdline_user_args()
	capture=args.has("--capture")
	var phase:="after"
	for arg in args:
		if arg.begins_with("--phase="):phase=arg.get_slice("=",1)
	assert(phase in ["before","after"])
	folder=ProjectSettings.globalize_path("res://design/animation-lab/matrix-gameplay-capture/pilot-final/art/"+phase)
	if capture:DirAccess.make_dir_recursive_absolute(folder)
	root.size=Vector2i(1280,720)
	var v=VIEW.instantiate();root.add_child(v)
	await process_frame
	v.set_presentation_style(1,false) # historical comparison, not in the current player UI
	var a=v.arena
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	a.anim.play("Idle");a.anim.advance(0.0);a.anim.seek(0.45,true)
	a.health=100.0;a.message="Santuario del Eclipse"
	a.hud.text="%s  |  Base %d / Job %d"%[a.active_class_name.to_upper(),a.base_level,a.job_level]
	v._refresh_native_interface()
	assert(v.hud_card.visible)
	assert(v.buffer.size==Vector2i(1280,720))
	assert(v.hud_labels.life.text.begins_with("VIDA"))
	if phase=="after":assert_layout(v)
	await still("01-sanctuary.png")
	a.hero.position=Vector3(-13,0,-12)
	a.camera.position=a.hero.position+a.CAMERA_OFFSET
	a.camera.size=6.2
	await still("02-locomotion-stage.png")
	a.camera.size=4.8
	await still("03-portrait.png")
	root.size=Vector2i(640,360)
	await process_frame
	await still("04-compact-hud.png")
	assert(v.display.position.x>=0 and v.display.position.y>=0)
	assert(v.ui_panel.size.x<=v.display.size.x)
	if phase=="after":assert_layout(v)
	root.size=Vector2i(1280,720)
	await process_frame
	var key:=InputEventKey.new();key.physical_keycode=KEY_F4;key.pressed=true
	v.set_presentation_style(2,false)
	assert(v.buffer.size==Vector2i(640,360))
	assert(not v.stable_pixels)
	await still("05-f4-light.png")
	v.set_presentation_style(1,false)
	assert(v.buffer.size==Vector2i(1280,720))
	assert(v.stable_pixels)
	if phase=="after":
		key.physical_keycode=KEY_H
		v._unhandled_key_input(key)
		assert(v.controls_expanded and "F4: Pixel" not in v.ui_help.text)
		await still("06-controls-expanded.png")
		v._unhandled_key_input(key)
		assert(not v.controls_expanded and v.ui_help.text==v.COMPACT_HELP)
		assert_layout(v)
	print("ART_PILOT_PASS ",phase," | 1280/640 layout | F4 2x/1x")
	quit()

func assert_layout(v:Node):
	var stage:=Rect2(v.display.global_position,v.display.size)
	var hud:Rect2=v.hud_card.get_global_rect()
	var shortcut:Rect2=v.lab_shortcut.get_global_rect()
	var help:Rect2=v.ui_help.get_global_rect()
	assert(stage.encloses(hud) and stage.encloses(shortcut) and stage.encloses(help))
	assert(not shortcut.intersects(hud))
	assert(not shortcut.intersects(help))

func still(name:String):
	if not capture:return
	for i in range(3):await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join(name))==OK)
