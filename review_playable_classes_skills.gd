extends SceneTree
## Integration QA for the actual game view, menus, assignment persistence and
## virtual fantasy abilities. Saves only disposable profiles, never user data.
const VIEW=preload("res://arcade_view.tscn")
const CLASSES=preload("res://demo_classes.gd")
const SKILLS=preload("res://class_skill_loadout.gd")
var view
var a
var out:=""
var capture:=false
var skill_profile:=""
var motion_profile:=""
var tested:Array[Dictionary]=[]

func _initialize()->void:call_deferred("run")

func key(code:Key)->void:
	var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=true;view._unhandled_key_input(e)

func still(filename:String)->void:
	if not capture:return
	for i in range(5):await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(out.path_join(filename))==OK)

func wait_skill()->void:
	for i in range(maxi(120,ceili(a.skill_loadout.cast_remaining*60.0)+2)):
		a.advance_combo(1.0/60.0);a.anim.advance(1.0/60.0)
	assert(not a.skill_loadout.is_casting())
	a.step_mobility(1.0/60.0,Vector3.ZERO,false,0.0)

func test_effect(class_id:int,spec:Dictionary)->void:
	a.skill_loadout.setup(skill_profile)
	assert(a.switch_demo_class(class_id))
	assert(a.skill_loadout.assign(class_id,0,String(spec.id)))
	a.energy=55.0;a.health=45.0;a.guard_charges=0;a.combo.meter=40.0
	var before_energy:float=a.energy;var before_health:float=a.health;var before_meter:float=a.combo.meter
	key(KEY_4)
	assert(a.skill_loadout.is_casting(),"Key did not cast "+String(spec.id))
	assert(a.anim.assigned_animation.begins_with("class_skill_visual/"))
	assert(a.anim.get_animation(a.anim.assigned_animation).length>0.1)
	assert(a.fantasy_visual_event==String(spec.visual))
	assert(a.skill_loadout.get_cooldown(String(spec.id))>0.0)
	assert(not a.request_class_skill(0),"A cast must not stack")
	match spec.effect:
		"heal":assert(is_equal_approx(a.health,before_health+float(spec.amount)))
		"guard":assert(a.guard_charges==int(spec.amount))
		"soul":assert(is_equal_approx(a.energy,before_energy+float(spec.amount)-float(spec.cost)))
		"meter":assert(is_equal_approx(a.combo.meter,before_meter+(0.0 if spec.id==SKILLS.LUNAR_ID else float(spec.amount))))
		"speed":assert(a.skill_loadout.get_speed_multiplier(class_id)>1.0)
		"heal_flow":
			a.advance_combo(0.5);assert(a.health>=before_health+float(spec.amount)*0.49)
		"soul_flow":
			var spent:float=a.energy;a.advance_combo(0.5);assert(a.energy>=spent+float(spec.amount)*0.49)
	tested.append({"class":class_id,"skill":spec.id,"effect":spec.effect,"clip":a.anim.assigned_animation})
	wait_skill()
	if spec.id==SKILLS.LUNAR_ID:assert(is_equal_approx(a.combo.meter,before_meter+float(spec.amount)))

func run()->void:
	root.size=Vector2i(1280,720)
	out=ProjectSettings.globalize_path("res://design/animation-lab/meshy-roster-v7-qa/playable")
	DirAccess.make_dir_recursive_absolute(out)
	capture=OS.get_cmdline_user_args().has("--capture")
	skill_profile="user://playable_skill_qa_%d.cfg"%OS.get_process_id()
	motion_profile="user://playable_motion_qa_%d.cfg"%OS.get_process_id()
	view=VIEW.instantiate();root.add_child(view);await process_frame
	a=view.arena;a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	a.skill_loadout.setup(skill_profile);a.motion_assignments.setup(a.anim,motion_profile)
	assert(a.active_class_index==3 and a.avatar_display.active and a.avatar_display.current_class==3)
	assert(view.skill_bar.visible and view.skill_bar.slots.size()==3)
	assert(view.skill_bar.get_global_rect().end.y<=view.ui_help.get_global_rect().position.y-2.0)
	await still("01-juego-monje.png")
	# Test restoration away from the independently pulsing practice targets.
	a.hero.position=Vector3(0,0,-10);a.camera.position=a.hero.position+a.CAMERA_OFFSET
	# Actual hotkeys, movement effects, and virtual skill animation aliases.
	for id in CLASSES.ACTIVE_IDS:
		for spec in a.skill_loadout.get_catalogue(id):test_effect(id,spec)
	assert(tested.size()==21)
	a.skill_loadout.setup(skill_profile);assert(a.switch_demo_class(4));a.energy=100.0
	assert(a.skill_loadout.assign(4,0,"spark_aurora"));assert(a.request_class_skill(0));wait_skill()
	var peak:=0.0
	for i in range(85):
		a.advance_combo(1.0/60.0);a.step_mobility(1.0/60.0,Vector3.FORWARD,true,0.0);a.anim.advance(1.0/60.0)
		peak=maxf(peak,a.actual_horizontal_speed)
	assert(peak>12.3,"Speed boon must affect actual game movement")
	# Restored idle before opening all three menus.
	a.skill_loadout.setup(skill_profile)
	for i in range(90):a.advance_combo(1.0/60.0);a.step_mobility(1.0/60.0,Vector3.ZERO,false,0.0);a.anim.advance(1.0/60.0)
	key(KEY_C);assert(view.class_picker.visible and view.class_cards.size()==5)
	assert(view.class_portraits[0].texture.resource_path.ends_with("roster_v7/monje_eclipse_portrait.png"))
	await still("02-selector-personajes.png")
	key(KEY_1);assert(a.active_class_index==3)
	key(KEY_U);assert(is_instance_valid(view.skill_panel) and not view.skill_bar.visible)
	var panel=view.skill_panel
	assert(panel.preview_avatar.active and panel.preview_avatar.current_class==3)
	await still("02-habilidades-monje.png")
	panel.select_class(6);panel.select_skill("arc_lumen");assert(panel.assign_selected(0))
	assert(a.skill_loadout.get_assignment(6,0)=="arc_lumen")
	await still("02-editor-habilidades.png")
	root.size=Vector2i(960,540);await process_frame;await still("03-editor-habilidades-960.png")
	panel.class_play_requested.emit(6);assert(not is_instance_valid(view.skill_panel) and a.active_class_index==6)
	a.health=45.0;a.energy=100.0;view.skill_bar.slots[0].pressed.emit();assert(a.health>45.0);wait_skill()
	root.size=Vector2i(1280,720);await process_frame
	await still("04-juego-arcanista.png")
	key(KEY_L);assert(is_instance_valid(view.animation_lab))
	var lab=view.animation_lab
	assert(lab.class_choices.item_count==5 and lab.clips.size()==23 and not lab.advanced_toggle.button_pressed and not lab.status.visible)
	assert(lab.clips.has("style/runfast") and lab.player.get_animation("style/runfast").get_meta("source_fps")==60)
	lab.select_clip("style/runfast");assert(not lab.assign_button.disabled)
	lab.assign_button.pressed.emit();assert(a.motion_assignments.get_assignment(6,"ground")=="style/runfast")
	lab.select_clip("v4_monk_run_normal");assert(not lab.assign_button.disabled)
	lab.assign_button.pressed.emit();assert(a.motion_assignments.get_assignment(6,"ground")=="v4_monk_run_normal")
	lab.select_clip("meshy_combat/combo_1_2");assert(lab.assign_slot.item_count==3 and not lab.assign_button.disabled)
	lab.assign_button.pressed.emit();assert(a.motion_assignments.get_assignment(6,"light")=="meshy_combat/combo_1_2")
	await still("05-laboratorio-simple.png")
	lab.select_class(7);lab.play_class_requested.emit(7)
	assert(not is_instance_valid(view.animation_lab) and a.active_class_index==7 and view.skill_bar.visible)
	var f:=FileAccess.open(out.path_join("qa.json"),FileAccess.WRITE);f.store_string(JSON.stringify({"effects":tested,"peak_speed":peak,"classes":CLASSES.ACTIVE_IDS,"clips":22,"meshy_only":true,"runfast_catalogue":true,"hotbar":true,"lab_assignment":true,"actual_skill_panel":true},"  "));f.close()
	for path in [skill_profile,motion_profile]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PLAYABLE V7 PASS | five selectable classes, 21 actual fantasy skills, real movement boon, clickable bar, simplified lab and persisted assignments")
	quit(0)
