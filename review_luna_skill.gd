extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
const CATALOG=preload("res://meshy_animation_catalog.gd")
const OUT="res://design/animation-lab/organic-vfx-v8/luna"
const CLIP="meshy_skill/monje_luna_2"

func _initialize()->void:call_deferred("run")

func capture(v:Viewport,name:String)->void:
	for i in range(3):await process_frame
	await RenderingServer.frame_post_draw
	assert(v.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT+"/"+name+".png"))==OK)

func run()->void:
	var render:=DisplayServer.get_name()!="headless"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size=Vector2i(96,96) if render else Vector2i(1280,720)
	if render:
		root.borderless=true;root.set_flag(Window.FLAG_NO_FOCUS,true)
		root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
	var screen:=SubViewport.new();screen.size=Vector2i(1280,720);screen.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(screen)
	var view=VIEW.instantiate();screen.add_child(view);await process_frame
	var arena=view.arena;arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	arena.skill_loadout.setup("user://luna_skill_test.cfg")
	assert(arena.anim.has_animation(CLIP))
	assert(is_equal_approx(arena.anim.get_animation(CLIP).length,7.2))
	assert(CATALOG.set_hidden(CLIP,false))
	assert(arena.skill_loadout.assign(3,0,"eclipse_luna_2"))
	view._open_animation_lab();await process_frame
	var lab=view.animation_lab;lab.playing=false;lab.select_clip(CLIP)
	assert(lab.selected_clip==CLIP and lab.clips.has(CLIP))
	for phase:float in [0.14,0.30,0.48,0.60,0.70,0.85,1.0]:
		lab._seek(phase)
		assert(lab.preview_fx.active_state==CLIP)
		if phase<0.99:assert(lab.preview_fx._mesh.get_surface_count()>0 and lab.preview_fx._lunar_light.visible)
		else:assert(not lab.preview_fx._lunar_light.visible)
		if render:await capture(lab.stage,"luna_%03d"%roundi(phase*100))
	lab._seek(0.60)
	if render:await capture(screen,"laboratorio_luna")
	lab.select_class(4);lab.select_clip(CLIP)
	assert(lab.assign_button.disabled)
	lab.select_class(3);lab.select_clip(CLIP)
	assert(not lab.assign_button.disabled)
	lab.remove_button.pressed.emit();assert(CATALOG.is_hidden(CLIP) and not lab.clips.has(CLIP))
	assert(arena.skill_loadout.get_assignment(3,0)=="eclipse_luna_2")
	for row in arena.skill_loadout.get_catalogue(3):assert(row.id!="eclipse_luna_2")
	var archived:Dictionary=arena.skill_loadout.get_slot_status(3,0,100.0)
	assert(archived.archived and not archived.ready)
	assert(arena.skill_loadout.activate(3,0,100.0).reason=="archived")
	assert(arena.skill_loadout.resolve_animation(arena.anim,"eclipse_luna_2").is_empty())
	lab.archive_toggle.button_pressed=true;lab.select_clip(CLIP);lab.remove_button.pressed.emit()
	assert(not CATALOG.is_hidden(CLIP));lab.archive_toggle.button_pressed=false
	assert(arena.skill_loadout.get_assignment(3,0)=="eclipse_luna_2")
	assert(arena.skill_loadout.get_slot_status(3,0,100.0).ready)
	lab.select_clip(CLIP);lab.assign_button.pressed.emit();await process_frame
	assert(is_instance_valid(view.skill_panel) and view.skill_panel.selected_class==3 and view.skill_panel.selected_skill=="eclipse_luna_2")
	view.skill_panel.preview_elapsed=4.32
	view.skill_panel._process(0.0)
	if render:await capture(screen,"habilidad_luna_editor")
	view._close_skill_panel()
	assert(arena.skill_loadout.assign(3,0,"eclipse_luna_2"));arena.energy=100.0;arena.combo.meter=0.0
	assert(arena.request_class_skill(0));assert(arena.skill_loadout.is_casting());assert(is_equal_approx(arena.anim.get_animation(arena.anim.assigned_animation).length,7.2))
	assert(is_equal_approx(arena.energy,75.0) and is_equal_approx(arena.combo.meter,0.0))
	arena.guard_charges=1;arena.guard_recovery=0.0;arena.health=100.0
	arena.receive_practice_pulse(arena.hero.position+Vector3(1,0,0))
	assert(is_equal_approx(arena.health,98.0))
	var finger_indices:Array[int]=[]
	for b in range(arena.hero_skeleton.get_bone_count()):
		var bone_name:=String(arena.hero_skeleton.get_bone_name(b)).to_lower()
		if "index" in bone_name or "thumb" in bone_name:finger_indices.append(b)
	assert(not finger_indices.is_empty())
	for i in range(435):
		arena.update_guard(false,1.0/60.0)
		arena.advance_combo(1.0/60.0);arena.anim.advance(1.0/60.0)
		if i==90:arena._presentation_event("time_exit",0.52)
		if i in [120,180,258]:
			assert(arena.fantasy_visual_state==CLIP and arena.fantasy_presentation._lunar_light.visible)
			var before:Array[Quaternion]=[]
			for b in finger_indices:before.append(arena.hero_skeleton.get_bone_pose_rotation(b))
			arena._update_combat_hands(1.0/60.0)
			for b in range(finger_indices.size()):assert(before[b].is_equal_approx(arena.hero_skeleton.get_bone_pose_rotation(finger_indices[b])))
		if i<258:assert(is_equal_approx(arena.combo.meter,0.0))
		if i>=260:assert(is_equal_approx(arena.combo.meter,30.0))
		if i==259 and render:
			arena.avatar_display.sync(false)
			await capture(screen,"luna_en_juego")
	assert(not arena.skill_loadout.is_casting())
	assert(not arena.fantasy_presentation._lunar_light.visible)
	for i in range(15):
		arena.step_mobility(1.0/60.0,Vector3.ZERO,false,0.0);arena.anim.advance(1.0/60.0)
	assert(arena.last_clip=="Idle")
	print("LUNA SKILL PASS | 7.2s | organic VFX cleanup | hidden slot denied and restored | passive events and authored fingers preserved | delayed meter at climax | 75% practice damage reduction | Idle return")
	quit(0)
