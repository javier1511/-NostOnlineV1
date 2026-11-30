extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
const LUNA="meshy_skill/monje_luna_2"

func _initialize()->void:
	call_deferred("run")

func settle(count:int=4)->void:
	for i in range(count):await process_frame

func bounds(c:Control)->Rect2:
	return Rect2(c.global_position,c.size*c.scale)

func check(view:Control,label:String)->void:
	var skill:=bounds(view.skill_bar)
	var help:=bounds(view.help_card)
	var overlap:=skill.intersection(help).get_area()
	assert(overlap<0.01,"Overlap %s: %s / %s / %s"%[label,skill,help,overlap])
	var max_right:=0.0
	for button in [view.lab_shortcut,view.motion_shortcut,view.class_shortcut,view.graphics_shortcut]:
		if is_instance_valid(button):
			max_right=maxf(max_right,bounds(button).end.x)
			assert(bounds(button).end.x<=view.ui_panel.position.x+view.ui_panel.size.x+1.0)
	assert(max_right<=420.0)
	print("HUD ",label,": skill ",skill," help ",help," overlap=",overlap," shortcuts_right=",max_right)

func run()->void:
	var render:=DisplayServer.get_name()!="headless"
	if render:
		root.size=Vector2i(96,96);root.borderless=true;root.set_flag(Window.FLAG_NO_FOCUS,true)
		root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
	var stage:=SubViewport.new()
	stage.size=Vector2i(1280,720)
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var view:Control=VIEW.instantiate()
	stage.add_child(view)
	view.arena.set_physics_process(false)
	await settle()
	for res:Vector2i in [Vector2i(1280,720),Vector2i(960,540)]:
		stage.size=res;view.size=Vector2(res);view._update_presentation()
		await settle()
		check(view,str(res)+" compact")
		view._toggle_help()
		await settle()
		check(view,str(res)+" expanded")
		view._toggle_help()
		await settle()
		check(view,str(res)+" restored")
	view._open_class_picker()
	assert(view.class_picker.visible)
	for button in [view.lab_shortcut,view.motion_shortcut,view.graphics_shortcut,view.class_shortcut,view.skill_bar]:
		if is_instance_valid(button):assert(not button.visible,"Modal leaked "+button.name)
	view._close_class_picker()
	for button in [view.lab_shortcut,view.motion_shortcut,view.graphics_shortcut,view.class_shortcut,view.skill_bar]:
		if is_instance_valid(button):assert(button.visible,"Modal failed to restore "+button.name)
	print("PICKER immediate hide/restore PASS")
	if render:
		var env:Environment=view.arena.get_world_3d().environment
		var brightness:=env.adjustment_brightness
		view.arena._update_lunar_cinematic(LUNA,0.45)
		assert(env.adjustment_brightness<brightness,"Eclipse not active")
		view._cycle_graphics()
		assert(not is_instance_valid(view.arena._lunar_environment),"F9 retained stale capture")
		var new_brightness:=env.adjustment_brightness
		var new_saturation:=env.adjustment_saturation
		view.arena._update_lunar_cinematic(LUNA,0.45)
		assert(env.adjustment_brightness<new_brightness)
		view.arena._update_lunar_cinematic("",0.0)
		assert(is_equal_approx(new_brightness,env.adjustment_brightness))
		assert(is_equal_approx(new_saturation,env.adjustment_saturation))
		print("F9 new baseline brightness=",new_brightness," saturation=",new_saturation," restored PASS")
	print("ARCADE HUD QA PASS")
	quit()
