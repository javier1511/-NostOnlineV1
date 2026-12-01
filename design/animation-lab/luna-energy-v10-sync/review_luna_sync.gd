extends SceneTree
## Live-physics & multi-heading verification + video recorder for Luna II V10 Sync.
const VIEW=preload("res://arcade_view.tscn")
const CATALOG=preload("res://meshy_animation_catalog.gd")
const FX=preload("res://fantasy_combat_presentation.gd")
const OUT="res://design/animation-lab/luna-energy-v10-sync"
const CLIP="meshy_skill/monje_luna_2"

func _initialize()->void:call_deferred("run")

func hand_position(rig:Skeleton3D,side:String)->Vector3:
	var hand:=rig.to_global(rig.get_bone_global_pose(rig.find_bone(side+"Hand")).origin)
	var forearm:=rig.to_global(rig.get_bone_global_pose(rig.find_bone(side+"ForeArm")).origin)
	return hand+(hand-forearm).normalized()*0.065

func capture(v:Viewport,name:String)->void:
	await RenderingServer.frame_post_draw
	assert(v.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT+"/"+name+".png"))==OK)

func run()->void:
	var render:=DisplayServer.get_name()!="headless"
	var record:=render and OS.get_cmdline_user_args().has("--record")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if record:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"/frames"))
	root.size=Vector2i(96,96) if render else Vector2i(1280,720)
	if render:
		root.borderless=true;root.set_flag(Window.FLAG_NO_FOCUS,true)
		root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
	var screen:=SubViewport.new();screen.size=Vector2i(1280,720);screen.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(screen)
	var view=VIEW.instantiate();screen.add_child(view);await process_frame
	var arena=view.arena
	assert(arena.is_physics_processing() and arena.anim.callback_mode_process!=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL)
	arena.skill_loadout.setup("user://luna_v10_sync_qa.cfg")
	assert(arena.anim.has_animation(CLIP) and is_equal_approx(arena.anim.get_animation(CLIP).length,7.2))
	assert(CATALOG.set_hidden(CLIP,false))
	assert(arena.skill_loadout.assign(3,0,"eclipse_luna_2"))

	# 1. Scrub determinism check (CODEX-LUNA-02)
	var probe=FX.new();screen.add_child(probe)
	probe.show_state(CLIP,0.05)
	var init_pos:Vector3=probe._lunar_light.position
	var init_col:Color=probe._lunar_light.light_color
	probe.show_state(CLIP,0.60);probe.show_state(CLIP,0.05)
	assert(init_pos.distance_to(probe._lunar_light.position)<0.0001)
	assert(init_col.is_equal_approx(probe._lunar_light.light_color))
	probe.queue_free()

	# 2. Laboratory paused rebind + reversible archive + skill editor (CODEX-LUNA-03)
	view._open_animation_lab();await process_frame
	var lab=view.animation_lab;lab.playing=false;lab.select_clip(CLIP)
	for phase:float in [0.26,0.48,0.60,0.68,0.85,1.0]:
		lab._seek(phase)
		if render and phase<0.99:
			for k in range(2):await process_frame
			await capture(lab.stage,"luna_%03d"%roundi(phase*100))
	lab._seek(0.60)
	if render:
		for k in range(2):await process_frame
		await capture(screen,"laboratorio_luna")
	var monk_glow:Vector3=lab.preview_fx._lunar_palm_glows[0].global_position
	lab.select_class(4)
	assert(lab.assign_button.disabled)
	var imp_glow:Vector3=lab.preview_fx._lunar_palm_glows[0].global_position
	assert(monk_glow.distance_to(imp_glow)>0.05)
	assert(imp_glow.distance_to(hand_position(lab.avatar.target,"Left"))<0.002)
	lab.select_class(3);lab.select_clip(CLIP)
	assert(not lab.assign_button.disabled)
	lab.remove_button.pressed.emit();assert(CATALOG.is_hidden(CLIP))
	assert(arena.skill_loadout.get_slot_status(3,0,100.0).archived)
	lab.archive_toggle.button_pressed=true;lab.select_clip(CLIP);lab.remove_button.pressed.emit()
	assert(not CATALOG.is_hidden(CLIP));lab.archive_toggle.button_pressed=false
	assert(arena.skill_loadout.get_slot_status(3,0,100.0).ready)
	lab.select_clip(CLIP);lab.assign_button.pressed.emit();await process_frame
	view.skill_panel.preview_elapsed=4.32;view.skill_panel._process(0.0)
	if render:
		for k in range(2):await process_frame
		await capture(screen,"habilidad_luna_editor")
	view._close_skill_panel();await process_frame

	# 3. Live Pass A: Default frontal spawn orientation (0 rad) — general-angle check
	if render and not record:
		arena.hero.position=Vector3(0.0,0.0,0.0);arena.hero.rotation.y=0.0
		arena.camera.position=arena.hero.position+arena.CAMERA_OFFSET
		arena.energy=100.0;arena.combo.meter=0.0;arena.skill_loadout.cooldowns.clear()
		assert(arena.request_class_skill(0))
		var frontal_snaps:Dictionary={}
		while arena.skill_loadout.is_lunar_casting():
			await RenderingServer.frame_post_draw
			var p:float=arena.skill_loadout.cast_phase()
			if arena.fantasy_presentation._lunar_palm_glows[0].visible:
				var err:=hand_position(arena.avatar_display.target,"Left").distance_to(arena.fantasy_presentation._lunar_palm_glows[0].global_position)
				assert(err<0.005)
			for m:float in [0.26,0.48,0.60]:
				if p>=m and not frontal_snaps.has(m):
					frontal_snaps[m]=true
					assert(screen.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT+"/santuario_frontal_%03d.png"%roundi(m*100)))==OK)
		for k in range(4):await RenderingServer.frame_post_draw

	# 4. Live Pass B: Real scene facing ECO 01 (full invariants + 145-frame live video)
	arena.skill_loadout.cooldowns.clear()
	arena.hero.position=Vector3(-1.35,0.0,0.55)
	var echo=arena.training_echoes[0]
	var toward:Vector3=echo.node.position-arena.hero.position
	arena.hero.rotation.y=atan2(toward.x,toward.z)
	arena.camera.position=arena.hero.position+arena.CAMERA_OFFSET
	var heading:float=arena.hero.rotation.y
	var echo_hp:float=float(echo.hp)
	arena.energy=100.0;arena.combo.meter=0.0;arena.health=100.0;arena.guard_charges=1;arena.guard_recovery=0.0
	assert(arena.request_class_skill(0))
	assert(is_equal_approx(arena.energy,75.0))
	arena.receive_practice_pulse(arena.hero.position+Vector3(1,0,0))
	assert(is_equal_approx(arena.health,98.0))
	var max_live_err:=0.0
	var step_idx:=0
	var frame_idx:=0
	var snaps_taken:Dictionary={}
	var snap_phases:={115:0.264,155:0.356,208:0.478,259:0.596,291:0.670,320:0.737}
	var old_p:=-1.0
	while arena.skill_loadout.is_lunar_casting():
		if render:await RenderingServer.frame_post_draw
		else:await process_frame
		var p:float=arena.skill_loadout.cast_phase()
		if is_equal_approx(p,old_p):continue
		old_p=p
		assert(is_equal_approx(arena.hero.rotation.y,heading))
		assert(arena.fantasy_presentation._lunar_light.light_energy<=1.80001)
		if arena.fantasy_presentation._lunar_palm_glows[0].visible:
			for s in ["Left","Right"]:
				var idx:=0 if s=="Left" else 1
				var err:=hand_position(arena.avatar_display.target,s).distance_to(arena.fantasy_presentation._lunar_palm_glows[idx].global_position)
				max_live_err=maxf(max_live_err,err)
				assert(err<0.005)
		if p>=0.605:
			assert(is_equal_approx(arena.combo.meter,30.0))
		if render:
			for key in snap_phases.keys():
				if p>=float(snap_phases[key]) and not snaps_taken.has(key):
					snaps_taken[key]=true
					assert(screen.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT+"/luna_en_juego_%03d.png"%int(key)))==OK)
			if record and step_idx%3==0:
				var img:Image=screen.get_texture().get_image()
				img.resize(960,540,Image.INTERPOLATE_LANCZOS)
				assert(img.save_png(ProjectSettings.globalize_path(OUT+"/frames/frame-%04d.png"%frame_idx))==OK)
				frame_idx+=1
		step_idx+=1
	for k in range(8):
		if render:await RenderingServer.frame_post_draw
		else:await process_frame
	assert(not arena.skill_loadout.is_casting())
	assert(is_equal_approx(arena.combo.meter,30.0))
	assert(is_equal_approx(float(echo.hp),echo_hp))
	assert(not arena.fantasy_presentation._lunar_energy_instance.visible and arena.fantasy_presentation._lunar_energy_mesh.get_surface_count()==0)
	assert(arena.fantasy_presentation._lunar_palm_glows.filter(func(n):return n.visible).is_empty())
	assert(arena.last_clip=="Idle")
	print("LUNA V10 SYNC PASS | max_live_err_m=%.8f | frames=%d"%[max_live_err,frame_idx])
	quit(0)
