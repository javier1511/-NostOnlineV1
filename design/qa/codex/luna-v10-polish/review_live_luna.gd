extends SceneTree
## Codex QA only: real scene with automatic animation and physics enabled.
const VIEW=preload("res://arcade_view.tscn")
const CATALOG=preload("res://meshy_animation_catalog.gd")
const FX=preload("res://fantasy_combat_presentation.gd")
const OUT="res://design/qa/codex/luna-v10-polish/"
const CLIP="meshy_skill/monje_luna_2"
var failures:Array[String]=[]

func _initialize()->void:call_deferred("run")

func check(condition:bool,what:String)->void:
	if not condition and not failures.has(what):failures.append(what);push_error("QA: "+what)

func hand_position(rig:Skeleton3D,side:String)->Vector3:
	var hand:=rig.to_global(rig.get_bone_global_pose(rig.find_bone(side+"Hand")).origin)
	var forearm:=rig.to_global(rig.get_bone_global_pose(rig.find_bone(side+"ForeArm")).origin)
	return hand+(hand-forearm).normalized()*0.065

func run()->void:
	var native:=DisplayServer.get_name()!="headless"
	root.size=Vector2i(96,96) if native else Vector2i(1280,720)
	if native:
		root.borderless=true;root.set_flag(Window.FLAG_NO_FOCUS,true)
		root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
	var screen:=SubViewport.new();screen.size=Vector2i(1280,720);screen.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(screen)
	var game=VIEW.instantiate();screen.add_child(game)
	await process_frame
	var arena=game.arena
	check(arena.is_physics_processing(),"Arena physics disabled")
	check(arena.active_class_index==3,"Expected Monje as test class")
	check(arena.anim.callback_mode_process!=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL,"Animation is not automatic")
	var profile="user://codex_qa_luna_live.cfg"
	arena.skill_loadout.setup(profile)
	CATALOG.set_hidden(CLIP,false)
	check(arena.skill_loadout.assign(3,0,"eclipse_luna_2"),"Unable to assign test skill")
	# Start with a local test figure's heading, not runtime auto-targeting.
	arena.hero.position=Vector3(-1.35,0.0,0.55)
	var echo=arena.training_echoes[0]
	var toward:Vector3=echo.node.position-arena.hero.position
	arena.hero.rotation.y=atan2(toward.x,toward.z)
	arena.camera.position=arena.hero.position+arena.CAMERA_OFFSET
	var heading:float=arena.hero.rotation.y
	var old_hp:float=echo.hp
	arena.energy=100.0;arena.combo.meter=0.0
	check(arena.request_class_skill(0),"Real activation refused")
	check(is_equal_approx(arena.energy,75.0),"Wrong activation cost")
	var fx=arena.fantasy_presentation
	var sampled:Array[Dictionary]=[]
	var milestones:=[0.26,0.48,0.53,0.55,0.567,0.60,0.68,0.85]
	var captured:Dictionary={}
	var meter_on_phase:=-1.0
	var carry_count:=0
	var worst:=0.0
	var max_hand_center:=0.0
	var sum_error:=0.0
	var count:=0
	var over_4cm:=0
	var max_anim_delta:=0.0
	var old_p:=-1.0
	var tag:=OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "native"
	for i in range(1500):
		if native:await RenderingServer.frame_post_draw
		else:await process_frame
		var p:float=arena.skill_loadout.cast_phase()
		if arena.combo.meter>0.0 and meter_on_phase<0.0:meter_on_phase=p
		if not arena.skill_loadout.is_lunar_casting():break
		if is_equal_approx(p,old_p):continue
		old_p=p
		check(is_equal_approx(arena.hero.rotation.y,heading),"Unexpected change in manual heading")
		check(fx.active_state==CLIP or p<0.01,"Lunar presentation overwritten")
		check(fx._lunar_light.light_energy<=1.80001,"Light exceeds QA cap")
		if p>=0.43 and p<=0.53:
			carry_count+=1
			check(fx._lunar_palm_glows[0].visible and fx._lunar_palm_glows[1].visible,"Ember absent during bridge")
			check(fx._lunar_palm_mat.albedo_color.a>0.10,"Ember effectively invisible during bridge")
		if arena.anim.current_animation==CLIP:
			max_anim_delta=maxf(max_anim_delta,absf(arena.anim.current_animation_position-p*7.2))
		if fx._lunar_palm_glows[0].visible and fx._lunar_palm_glows[1].visible:
			var rig:Skeleton3D=arena.avatar_display.target
			check(is_instance_valid(rig),"Visible avatar rig missing")
			if is_instance_valid(rig):
				for j in range(2):
					var side:String="Left" if j==0 else "Right"
					var expected:=hand_position(rig,side)
					var actual:Vector3=fx._lunar_palm_glows[j].global_position
					var error:=expected.distance_to(actual)
					var center:=rig.to_global(rig.get_bone_global_pose(rig.find_bone(side+"Hand")).origin)
					max_hand_center=maxf(max_hand_center,center.distance_to(actual))
					worst=maxf(worst,error);sum_error+=error;count+=1
					if error>0.04:over_4cm+=1
					sampled.append({"phase":p,"hand":side,"error_m":error,"current_anim_s":arena.anim.current_animation_position,"alpha":fx._lunar_palm_mat.albedo_color.a})
		if p>=0.605:
			check(is_equal_approx(arena.combo.meter,30.0),"Ritmo not +30 after climax")
		if native:
			for m in milestones:
				if p>=m and not captured.has(m):
					captured[m]=true
					var path:=OUT+"live_"+tag+"_%03d.png"%roundi(m*100)
					check(screen.get_texture().get_image().save_png(path)==OK,"Could not save QA screenshot")
					if m>=0.68:check(game.hud_labels.chain.text.begins_with("Ritmo 30%"),"Live HUD did not refresh Ritmo")
	for i in range(8):
		if native:await RenderingServer.frame_post_draw
		else:await process_frame
	check(not arena.skill_loadout.is_casting(),"Cast did not finish")
	check(is_equal_approx(arena.combo.meter,30.0),"Ritmo incorrect after cast")
	check(meter_on_phase>=0.595 and meter_on_phase<=0.61,"Ritmo timing outside tolerance")
	check(is_equal_approx(float(echo.hp),old_hp),"Lunar cast damages target")
	check(not fx._lunar_energy_instance.visible and fx._lunar_energy_mesh.get_surface_count()==0,"Residual plasma")
	check(fx._lunar_palm_glows.filter(func(n):return n.visible).is_empty(),"Residual hand glow")
	check(fx._lunar_stream_motes.filter(func(n):return n.visible).is_empty(),"Residual motes")
	check(arena.last_clip=="Idle","Not returned to Idle")
	check(count>0 and carry_count>0,"Insufficient sampling")
	# Scrub consistency: compare early floor-only phase before and after peak.
	var probe=FX.new();screen.add_child(probe)
	probe.show_state(CLIP,0.05)
	var initial_pos:Vector3=probe._lunar_light.position
	var initial_tint:Color=probe._lunar_light.light_color
	probe.show_state(CLIP,0.60);probe.show_state(CLIP,0.05)
	var light_position_drift:=initial_pos.distance_to(probe._lunar_light.position)
	var light_color_changed:=not initial_tint.is_equal_approx(probe._lunar_light.light_color)
	var physics_active:bool=arena.is_physics_processing()
	game._open_animation_lab();await process_frame
	var lab=game.animation_lab
	var paused_rebind:Dictionary={}
	if is_instance_valid(lab):
		lab.select_clip(CLIP);lab.playing=false;lab._seek(0.60)
		var old_glow:Vector3=lab.preview_fx._lunar_palm_glows[0].global_position
		lab.select_class(4)
		var new_rig:Skeleton3D=lab.avatar.target
		var new_glow:Vector3=lab.preview_fx._lunar_palm_glows[0].global_position
		if is_instance_valid(new_rig):
			paused_rebind={"phase":lab.phase,"glow_moved_m":old_glow.distance_to(new_glow),"new_hand_offset_error_m":new_glow.distance_to(hand_position(new_rig,"Left")),"assignment_disabled":lab.assign_button.disabled}
		game._close_animation_lab()
	var result:Dictionary={"tag":tag,"physics_active":physics_active,"renderer":RenderingServer.get_current_rendering_method(),"samples":count,"bridge_samples":carry_count,"meter_first_phase":meter_on_phase,"max_abs_anim_phase_error_s":max_anim_delta,"max_palm_offset_error_m":worst,"mean_palm_offset_error_m":sum_error/maxf(count,1),"max_hand_center_distance_m":max_hand_center,"samples_over_4cm":over_4cm,"scrub_light_position_drift_m":light_position_drift,"scrub_light_color_changed":light_color_changed,"paused_class_rebind":paused_rebind,"failures":failures,"samples_detail":sampled}
	var file:=FileAccess.open(OUT+"live_"+tag+".json",FileAccess.WRITE);file.store_string(JSON.stringify(result,"  "));file.close()
	result.erase("samples_detail")
	print("CODEX LIVE LUNA QA | ",JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
