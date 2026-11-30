extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
var out:=""
var view
var a
var cap:=false

func _initialize():call_deferred("run")

func still(name:String):
	if not cap:return
	for i in range(4):await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(out.path_join(name))==OK)

func run():
	root.size=Vector2i(1280,720)
	cap=OS.get_cmdline_user_args().has("--capture")
	out=ProjectSettings.globalize_path("res://design/animation-lab/native-desktop")
	DirAccess.make_dir_recursive_absolute(out)
	view=VIEW.instantiate();root.add_child(view);await process_frame
	assert(view.desktop_graphics!=null,"Use a native windowed renderer for this test")
	a=view.arena;a.set_physics_process(false)
	var graphics=view.desktop_graphics
	var store:="user://desktop_qa_%d.cfg"%OS.get_process_id()
	graphics.storage_path=store
	var rows:Array[Dictionary]=[]
	for profile in [0,1,2]:
		assert(graphics.choose(profile,false))
		view._apply_desktop_graphics();view._update_presentation()
		await process_frame
		var expected_size:=Vector2i(1050,590) if profile==0 else Vector2i(1280,720)
		assert(view.buffer.size==expected_size,"Unexpected viewport size "+str(view.buffer.size))
		assert(view.buffer.msaa_3d==[Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][profile])
		assert(view.art_environment.ssao_enabled==(graphics.advanced and profile>0))
		assert(view.art_environment.glow_enabled==(graphics.advanced and profile>0))
		assert(view.isometric_mode and not view.sprite_prototype.active)
		rows.append({"preset":profile,"nombre":graphics.label(),"resolution":str(view.buffer.size),"msaa":view.buffer.msaa_3d,"ao":view.art_environment.ssao_enabled,"glow":view.art_environment.glow_enabled,"gpu":String(RenderingServer.get_video_adapter_name())})
		await still("perfil-%d-%s.png"%[profile,graphics.renderer])
	assert(graphics.choose(1,true))
	view._apply_desktop_graphics();view._update_presentation()
	var reloaded=preload("res://desktop_graphics.gd").new()
	reloaded.storage_path=store;reloaded.setup()
	assert(reloaded.preset==1)
	var e:=InputEventKey.new();e.physical_keycode=KEY_F9;e.pressed=true
	view._unhandled_key_input(e)
	assert(graphics.preset==2)
	e.physical_keycode=KEY_F8
	view._unhandled_key_input(e);assert(view.native_fps.visible)
	e.physical_keycode=KEY_F8
	view._unhandled_key_input(e);assert(not view.native_fps.visible)
	view._open_animation_lab();await process_frame
	assert(not view.graphics_shortcut.visible and view.animation_lab.smooth_render and view.animation_lab.clips.size()==22 and view.animation_lab.clips.has("style/runfast"))
	view._close_animation_lab()
	view._open_motion_picker(3,"light");await process_frame
	assert(not view.graphics_shortcut.visible and is_instance_valid(view.motion_picker))
	view._close_motion_picker()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store))
	var file:=FileAccess.open(out.path_join("qa-"+graphics.renderer+".json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"renderer":graphics.renderer,"profiles":rows,"persistence":true,"ui":true,"catalogue":22},"  "));file.close()
	print("DESKTOP QA PASS | ",graphics.renderer," | three profiles, config, F9/F8, lab and assignments")
	quit(0)
