extends SceneTree
## Deterministic catalogue, saving, resource clocks and real isolated panel QA.
## Never opens or writes the actual user's skill, class or graphics settings.
const SYSTEM=preload("res://class_skill_loadout.gd")
const PANEL=preload("res://class_skill_panel.gd")
const FX=preload("res://fantasy_combat_presentation.gd")
const MODEL=preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const OUT:="res://design/animation-lab/class-skills-v1/"
var capture:=false
var captures:Array[String]=[]
var events:Array[Dictionary]=[]

func _initialize()->void:call_deferred("run")

func run()->void:
	capture=OS.get_cmdline_user_args().has("--capture")
	root.size=Vector2i(96,96) if capture else Vector2i(1280,720)
	if capture:
		root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112);root.borderless=true;root.set_flag(Window.FLAG_NO_FOCUS,true)
	var real_settings:=_real_prefs()
	var path:="user://skill_qa_%d.cfg"%OS.get_process_id()
	var system:=SYSTEM.new();system.setup(path)
	assert(system.get_class_choices().size()==5 and SYSTEM.SLOT_KEYS==[KEY_4,KEY_5,KEY_6])
	assert(system.slot_for_key(KEY_1)==-1 and system.slot_for_key(KEY_4)==0 and system.slot_for_key(KEY_6)==2)
	var ids:Dictionary={}
	for class_id in SYSTEM.CLASS_IDS:
		assert(system.get_slots(class_id).size()==3)
		var candidates:=system.get_catalogue(class_id)
		assert(candidates.size()==(5 if class_id==3 else 4))
		for spec in candidates:
			assert(not ids.has(spec.id));ids[spec.id]=true
			assert(spec.cast_time>0.0 and spec.cooldown>spec.cast_time and spec.cooldown>spec.duration and spec.cost>=0.0)
			assert(FX.STATES.has(spec.visual) or FX.IMPACTS.has(spec.visual) or spec.visual==FX.LUNAR_SKILL)
	assert(ids.size()==21)
	var spark_defaults:=system.get_slots(4)
	var original:=system.get_slots(3)
	assert(system.assign(3,0,"eclipse_orbita"))
	assert(system.get_assignment(3,0)=="eclipse_orbita" and system.get_slots(4)==spark_defaults)
	assert(system.assign(3,1,"eclipse_orbita"))
	assert(system.get_assignment(3,1)=="eclipse_orbita" and system.get_assignment(3,0)==original[1])
	assert(not system.assign(3,0,"spark_aurora") and not system.assign(0,0,"eclipse_lucero"))
	assert(system.clear_slot(3,2))
	var recovered:=SYSTEM.new();recovered.setup(path)
	assert(recovered.get_slots(3)==system.get_slots(3) and recovered.get_assignment(3,2).is_empty())
	assert(recovered.get_slots(4)==spark_defaults and recovered.reset_class(3))
	assert(recovered.get_slots(3)==original)
	# Skill-specific cooldowns cannot be evaded by reassigning, restoring a
	# loadout or switching classes. Permission/energy rejection consumes none.
	var run_system:=SYSTEM.new();run_system.setup("")
	var heal:=run_system.activate(3,0,50.0)
	assert(heal.ok and heal.soul_delta==-18.0 and heal.health_delta==16.0)
	assert(run_system.is_casting() and run_system.activate(3,1,100.0).reason=="busy")
	run_system.advance(heal.cast_time,3)
	assert(not run_system.is_casting())
	assert(run_system.activate(3,0,100.0).reason=="cooldown")
	assert(run_system.assign(3,2,"eclipse_lucero"))
	assert(run_system.activate(3,2,100.0).reason=="cooldown")
	assert(run_system.reset_class(3) and run_system.activate(3,0,100.0).reason=="cooldown")
	assert(run_system.activate(3,1,5.0).reason=="soul")
	assert(run_system.activate(3,1,100.0,false).reason=="busy")
	assert(run_system.get_cooldown("eclipse_mandala")==0.0)
	run_system.advance(7.0,4)
	assert(run_system.get_cooldown("eclipse_lucero")==0.0)
	# Every one of the twenty skills actually resolves numeric deltas or a
	# timed boon. Fine and coarse stepping must integrate the same total.
	for class_id in SYSTEM.CLASS_IDS:
		for spec in run_system.get_catalogue(class_id):
			var one:=SYSTEM.new();one.setup("")
			assert(one.assign(class_id,0,spec.id))
			var event:=one.activate(class_id,0,100.0)
			assert(event.ok and event.id==spec.id and event.visual==spec.visual and one.is_casting())
			match String(spec.effect):
				"heal":assert(event.health_delta==spec.amount and event.soul_delta==-spec.cost)
				"guard":assert(event.guard_delta==int(spec.amount))
				"meter":assert(event.meter_delta==(0.0 if spec.id==SYSTEM.LUNAR_ID else spec.amount))
				"soul":assert(event.soul_delta==spec.amount-spec.cost)
				"speed":assert(is_equal_approx(one.get_speed_multiplier(class_id),float(spec.amount)))
				"heal_flow","soul_flow":assert(event.health_delta==0.0 and event.soul_delta==-spec.cost)
			var healed:=0.0;var charged:=0.0;var timed_meter:=0.0
			for i in range(ceili(maxf(float(spec.duration),float(spec.cast_time))*60.0)+2):
				var d:=one.advance(1.0/60.0,class_id);healed+=float(d.health_delta);charged+=float(d.soul_delta);timed_meter+=float(d.meter_delta)
			if spec.id==SYSTEM.LUNAR_ID:assert(is_equal_approx(timed_meter,float(spec.amount)))
			if spec.effect=="heal_flow":assert(absf(healed-float(spec.amount)*float(spec.duration))<0.01)
			if spec.effect=="soul_flow":assert(absf(charged-float(spec.amount)*float(spec.duration))<0.01)
			assert(is_equal_approx(one.get_speed_multiplier(class_id),1.0) and not one.is_casting())
			events.append({"class":class_id,"id":spec.id,"effect":spec.effect,"resource_delta":event.soul_delta,"timed_health":healed,"timed_soul":charged})
	var flow:=SYSTEM.new();flow.setup("");assert(flow.activate(4,1,100.0).ok)
	assert(flow.advance(2.0,5).soul_delta==0.0)
	assert(is_equal_approx(float(flow.advance(4.0,4).soul_delta),10.0))
	# Private retimed visual aliases on the original rig. They neither change
	# runtime clips nor retain temporary candidate banks.
	var model:=MODEL.instantiate();root.add_child(model);model.hide()
	var animator:=model.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	var old_count:=animator.get_animation_list().size()
	for id in ids:
		var alias:=system.resolve_animation(animator,id)
		assert(alias==SYSTEM.VISUAL_LIBRARY+"/"+id)
		var clip:=animator.get_animation(alias)
		assert(clip.loop_mode==Animation.LOOP_NONE and is_equal_approx(clip.length,float(system.get_skill(id).cast_time)))
		assert(clip.get_track_count()>=20)
		assert(system.resolve_animation(animator,id)==alias)
	assert(animator.get_animation_list().size()==old_count+21)
	model.free()
	# Real simple UI and its own 3D preview, rendered into an offscreen canvas.
	var screen:=SubViewport.new();screen.size=Vector2i(1280,720);screen.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(screen)
	var panel:=PANEL.new();panel.controller=recovered;panel.initial_class=3
	var played:Array[int]=[];var previewed:Array[String]=[]
	panel.class_play_requested.connect(func(id:int):played.append(id))
	panel.preview_requested.connect(func(_id:int,skill:String):previewed.append(skill))
	screen.add_child(panel)
	await process_frame
	panel.set_process(false)
	print("SKILL PANEL INITIAL ",panel.size," layout ",panel.layout.size," scale ",panel.layout.scale," footer ",panel.feedback.get_global_rect())
	assert(panel.feedback.get_global_rect().end.y<=721.0,"Skill panel overflows initial 1280 viewport")
	assert(panel.catalogue_list.item_count==5 and panel.class_select.item_count==5 and panel.slot_labels.size()==3)
	assert(panel.play_class_button.visible)
	var out:=ProjectSettings.globalize_path(OUT);assert(DirAccess.make_dir_recursive_absolute(out)==OK)
	for class_id in SYSTEM.CLASS_IDS:
		panel.select_class(class_id)
		assert(panel.selected_class==class_id and panel.catalogue_list.item_count==(5 if class_id==3 else 4))
		var spec:Dictionary=recovered.get_catalogue(class_id)[0]
		panel.select_skill(spec.id);panel.preview_selected()
		assert(panel.preview_playing and panel.preview_anim.assigned_animation==SYSTEM.VISUAL_LIBRARY+"/"+spec.id)
		panel._process(float(spec.cast_time)*0.48)
		assert(panel.preview_fx.active_state==spec.visual and recovered.cooldowns.is_empty())
		if capture:await _still(screen,out,"clase-%d.png"%class_id)
		panel._process(float(spec.cast_time))
		assert(not panel.preview_playing and panel.preview_fx.active_state.is_empty())
	assert(previewed.size()==5)
	panel.select_class(6)
	panel.select_skill("arc_lumen")
	assert(panel.assign_selected(0) and recovered.get_assignment(6,0)=="arc_lumen")
	panel._clear_slot(1);assert(recovered.get_assignment(6,1).is_empty())
	panel.play_class_button.pressed.emit();assert(played==[6])
	panel._restore_defaults();assert(recovered.get_assignment(6,0)=="arc_constellation")
	var on_disk:=SYSTEM.new();on_disk.setup(path)
	assert(on_disk.get_slots(6)==recovered.get_slots(6))
	screen.size=Vector2i(960,540)
	await process_frame;await process_frame
	assert(is_equal_approx(panel.layout.scale.x,0.75))
	panel.select_class(7);panel.preview_selected();panel._process(0.63)
	if capture:await _still(screen,out,"panel-960.png")
	assert(panel.feedback.get_global_rect().end.y<=541.0,"Skill panel overflows compact viewport")
	assert(_real_prefs()==real_settings)
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK)
	var report:=FileAccess.open(out.path_join("qa-class-skills.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify({"classes":5,"skills":20,"keys":[4,5,6],"effects":events,"persistence":true,"no_cooldown_bypass":true,"private_visual_aliases":20,"preview_classes":5,"compact_960":true,"actual_preferences_untouched":true,"captures":captures},"  "));report.close()
	print("SKILLS QA PASS | 5 classes / 21 skills / 3 assignable slots | deterministic effects | persistence / cooldown | native 3D previews | compact UI")
	quit(0)

func _real_prefs()->Dictionary:
	var d:Dictionary={}
	for path in [SYSTEM.DEFAULT_PATH,"user://animation_lab_review.cfg","user://class_motion_assignments_v1.cfg","user://desktop_graphics_v1.cfg"]:
		d[path]=FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
	return d

func _still(screen:SubViewport,out:String,name:String)->void:
	await process_frame;await RenderingServer.frame_post_draw
	var shot:=screen.get_texture().get_image();assert(not shot.is_empty() and shot.save_png(out.path_join(name))==OK)
	captures.append(name)
