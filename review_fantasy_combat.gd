extends SceneTree
## Review state presentation only. The existing arcade mechanics are unchanged.
const VIEW=preload("res://arcade_view.tscn")
const FPS:=24.0
const ORDER=["soul_gather","soul_hold","soul_release","seal_bloom","shield_appear","shield_hold","guard_confirm","guard_depleted","guard_recharge","shield_dissolve","time_enter","time_hold","time_exit","time_frozen","light_reaction","soul_fade","soul_restore"]
var out:String
var live_frame:=0
var capture:=false
var live_timeline:Array=[]
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(1280,720);capture=OS.get_cmdline_user_args().has("--capture")
	out=ProjectSettings.globalize_path("res://design/animation-lab/combat-presentation")
	if capture:
		for folder in ["shots","lab-frames","live-frames"]:DirAccess.make_dir_recursive_absolute(out.path_join(folder))
	var view=VIEW.instantiate();root.add_child(view);await process_frame
	var a=view.arena;a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var prior_count:int=a.anim.get_animation_list().size();var old_position:Vector3=a.hero.position;var old_health:float=a.health
	for id in ["guard","guard1","guard2","time_stop"]:
		var clip:Animation=a.anim.get_animation("combo/"+id)
		assert(clip.has_meta("fantasy_source") and is_equal_approx(clip.length,float(clip.get_meta("previous_duration"))))
	a.set_combat_animation_set(false);assert(not a.anim.get_animation("combo/guard").has_meta("fantasy_source"))
	a.set_combat_animation_set(true);assert(a.anim.get_animation("combo/guard").has_meta("fantasy_source"))
	view._open_animation_lab();await process_frame
	var lab=view.animation_lab;lab.playing=false;lab.play_button.text="Reproducir";lab.groups.select(10);lab._refresh_list()
	# The retained runtime catalogue can grow independently (currently 68).
	# The 55 original candidates and 11 class-style candidates are distinct
	# from this exactly 17-state fantasy VFX category.
	var runtime_public_count:=prior_count
	if a.anim.has_animation_library("class_motion"):
		runtime_public_count-=a.anim.get_animation_library("class_motion").get_animation_list().size()
	assert(runtime_public_count>=67 and lab.clips.size()==runtime_public_count+74 and lab.list.item_count==17)
	var tracks_checked:=0
	for id in ORDER:
		var name="fantasy_combat/"+id;assert(lab.player.has_animation(name))
		var clip:Animation=lab.player.get_animation(name);assert(clip.get_track_count()>=20)
		for track in range(clip.get_track_count()):
			var n=clip.track_get_key_count(track);assert(n>=2)
			for k in range(n):
				var value=clip.track_get_key_value(track,k)
				if value is Quaternion:assert(value.is_finite() and absf(value.length()-1.0)<0.02)
				elif value is Vector3:assert(value.is_finite())
			tracks_checked+=1
		lab.select_clip(name)
		for p in [0.0,0.25,0.5,0.75,1.0]:
			lab._seek(p);assert(lab.preview_fx.active_state==id and lab.preview_hud.state==id)
			if id=="guard_confirm":assert(lab.preview_fx.active_charges==1)
			if id=="guard_depleted":assert(lab.preview_fx.active_charges==0)
			if id=="guard_recharge":assert(lab.preview_fx.active_charges==(0 if p<0.72 else 2))
			if p==1.0 and id in ["soul_release","seal_bloom","shield_dissolve","guard_depleted","time_exit","light_reaction","soul_fade"]:assert(not lab.preview_fx._instance.visible and lab.preview_fx._mesh.get_surface_count()==0)
	for class_id in [3,4,5,6,7]:
		lab.select_class(class_id)
		for id in ORDER:
			lab.select_clip("fantasy_combat/"+id);lab._seek(0.5)
		await process_frame
	lab.select_class(3);lab.select_clip("fantasy_combat/time_hold");lab._seek(0.5)
	assert(lab.stage_floor.albedo_color!=lab.stage_base_color and lab.camera.size<2.85)
	lab.fx_toggle.button_pressed=false;lab._update_fantasy_preview();assert(lab.preview_fx.active_state=="" and lab.stage_floor.albedo_color==lab.stage_base_color)
	lab.fx_toggle.button_pressed=true;lab.select_clip("Idle");assert(lab.preview_fx.active_state=="" and lab.stage_floor.albedo_color==lab.stage_base_color and is_equal_approx(lab.camera.size,2.85))
	lab.select_clip("fantasy_combat/guard_confirm");lab._pin();lab.select_clip("fantasy_combat/guard_depleted");lab._seek(0.42);lab._compare()
	assert(lab.selected_clip=="fantasy_combat/guard_confirm" and is_equal_approx(lab.phase,0.42))
	if capture:
		lab.set_angle(35.0);lab.select_class(3)
		lab.select_clip("fantasy_combat/shield_hold");lab._pin();lab.select_clip("fantasy_combat/guard_confirm");lab._seek(0.42);await still("comparison-a.png")
		lab._compare();await still("comparison-b.png")
		lab.pinned_clip="";lab.compare_button.disabled=true;lab.pin_button.text="Fijar B";lab._refresh_compare_label()
		lab.backdrop.select(2);lab.set_backdrop(2);lab.select_clip("fantasy_combat/soul_release");lab._seek(0.5);await still("dark-echo.png")
		lab.select_clip("fantasy_combat/seal_bloom");lab._seek(0.5);await still("dark-seal.png")
		lab.backdrop.select(0);lab.set_backdrop(0)
		for id in ORDER:
			lab.select_clip("fantasy_combat/"+id)
			for j in range(3):
				lab._seek([0.2,0.5,0.8][j]);await process_frame;await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join("shots").path_join(id+"-%d.png"%j))
		var f:=0
		for j in range(ORDER.size()):
			var id=ORDER[j];lab.select_class([3,4,5,6,7][j%5]);lab.select_clip("fantasy_combat/"+id)
			for i in range(24):
				lab._seek(float(i)/23.0);await process_frame;await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join("lab-frames").path_join("%04d.png"%f));f+=1
		print("FANTASY LAB FRAMES|",f)
	assert(a.hero.position==old_position and a.health==old_health and a.anim.get_animation_list().size()==prior_count)
	view._close_animation_lab();assert(a.fantasy_presentation!=null)
	# Live demonstration: actual guard count and temporal state are read from the
	# retained game controller. No new timings or gameplay rules are introduced.
	a.hero.position=Vector3(-13,0,-12);a.camera_detail=true;a.camera.position=a.hero.position+a.CAMERA_OFFSET
	a.guard_charges=2;a.update_guard(true,0.0)
	await live_ticks(a,view,18,true)
	assert(a.fantasy_presentation.active_charges==2 and a.guard_charges==2)
	if capture:await still("game-guard-two.png")
	a.receive_practice_pulse(a.hero.position+Vector3.UP)
	await live_ticks(a,view,4,true)
	assert(a.guard_charges==1 and a.fantasy_presentation.active_charges==1)
	if capture:await still("game-guard-one.png")
	await live_ticks(a,view,7,true)
	await live_ticks(a,view,22,true)
	a.receive_practice_pulse(a.hero.position+Vector3.UP)
	await live_ticks(a,view,11,true)
	assert(a.guard_charges==0 and a.fantasy_presentation.active_charges==0)
	if capture:await still("game-guard-zero.png")
	await live_ticks(a,view,52,false)
	assert(a.guard_charges==2)
	assert(a.fantasy_presentation.active_state=="guard_recharge" and a.message.begins_with("GUARDIA RESTAURADA"))
	if capture:await still("game-guard-restored.png")
	await live_ticks(a,view,12,false)
	await live_ticks(a,view,20,false)
	a.combo.meter=100.0;assert(a.request_combo("slow"));await live_ticks(a,view,20,false)
	assert(absf(a.combo.world_rate()-a.combo.SLOW_WORLD_RATE)<0.0001 and a.fantasy_presentation.active_state=="time_hold")
	assert(view.temporal_bar.visible and view.temporal_bar.value>0.0)
	if capture:await still("game-slow.png")
	await live_ticks(a,view,110,false)
	assert(a.combo.slow_remaining<=0.0 and a.fantasy_presentation.active_state=="")
	a.combo.meter=100.0;assert(a.request_combo("time_stop"));await live_ticks(a,view,16,false)
	assert(a.combo.world_rate()==0.0 and a.fantasy_presentation.active_state=="time_frozen")
	if capture:await still("game-frozen.png")
	await live_ticks(a,view,45,false)
	assert(a.fantasy_presentation.active_state=="time_frozen_exit")
	if capture:await still("game-time-exit.png")
	await live_ticks(a,view,23,false)
	assert(a.combo.time_stop_remaining<=0.0 and a.fantasy_presentation.active_state=="" and not view.temporal_bar.visible)
	assert(not view.temporal_badge.visible and a.fantasy_presentation._mesh.get_surface_count()==0 and a.combo_fx.freeze_amount<=0.003 and a.combo_fx.slow_amount<=0.003)
	if capture:await still("game-neutral.png")
	if capture:
		var record=FileAccess.open(out.path_join("live-timeline.json"),FileAccess.WRITE);record.store_string(JSON.stringify(live_timeline,"  "));record.close()
		# Same VFX implementation on the actual terrain, deliberately isolated
		# from gameplay input so the contrast can be inspected without combat.
		a.message="VISTA VFX | ECO DORADO";a._presentation_event("soul_release",0.75);a._update_fantasy_presentation(0.375);refresh_hud(a,view);await still("floor-echo.png")
		a.message="VISTA VFX | SELLO ALTO";a._presentation_event("seal_bloom",0.75);a._update_fantasy_presentation(0.375);refresh_hud(a,view);await still("floor-seal.png")
		a._update_fantasy_presentation(1.0);assert(a.fantasy_presentation._mesh.get_surface_count()==0)
	print("FANTASY LIVE FRAMES|",live_frame)
	print("FANTASY QA PASS|17 visual states | ",tracks_checked," tracks | 5 avatars | guard 2/1/0/2 | Q/T independent | neutral restored | original IDs and durations retained")
	quit()

func live_ticks(a,view,frames:int,held:bool):
	for i in range(frames):
		var dt:=1.0/FPS
		a.update_guard(held,dt);a.advance_combo(dt);a.step_mobility(dt,Vector3.ZERO,false,0.0);a.anim.advance(dt)
		refresh_hud(a,view)
		if a.fantasy_visual_state.is_empty():assert(a.fantasy_presentation._mesh.get_surface_count()==0)
		if capture:
			live_timeline.append({"frame":live_frame,"video_seconds":17.0+float(live_frame)/FPS,"state":a.fantasy_visual_state,"charges":a.guard_charges,"world_rate":a.combo.world_rate(),"mesh_surfaces":a.fantasy_presentation._mesh.get_surface_count(),"time_badge_visible":view.temporal_badge.visible,"freeze_overlay":a.combo_fx.freeze_amount,"slow_overlay":a.combo_fx.slow_amount})
			await process_frame;await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("live-frames").path_join("%04d.png"%live_frame));live_frame+=1

func refresh_hud(a,view):
	a.hud.text="%s  |  Base %d / Job %d\nVida: %d/100  Alma: %d/100 | XP: %d\nEsencias: %d/3   |  SP: %d  | Altura: %.1f m\n%s\n%s"%[a.active_class_name.to_upper(),a.base_level,a.job_level,a.health,a.energy,a.xp,a.scores,a.skill_points,a.flight_height,a.combo_status_text(),a.message]
	view._refresh_native_interface()

func still(name:String):
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name))
