extends SceneTree
## Public catalogue, assigned clips, exact legacy archive, and real L/V UI.
const VIEW := preload("res://arcade_view.tscn")
const CATALOG := preload("res://meshy_animation_catalog.gd")
const CLASSES := preload("res://demo_classes.gd")
const OUT := "res://design/animation-lab/meshy-mobility-v9/lab-catalogue"
var capture := false
var out := ""
var profile := ""
var screenshot_paths: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func screenshot(filename: String) -> void:
	if not capture:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(not image.is_empty())
	var path := out.path_join(filename)
	assert(image.save_png(path)==OK)
	screenshot_paths.append(path)

func run() -> void:
	capture = OS.get_cmdline_user_args().has("--capture")
	root.size = Vector2i(1280,720)
	if capture:
		root.set_flag(Window.FLAG_NO_FOCUS,true)
		root.position = DisplayServer.screen_get_usable_rect().end - Vector2i(100,100)
	profile = "user://meshy-catalogue-qa-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	out = ProjectSettings.globalize_path(OUT)
	assert(DirAccess.make_dir_recursive_absolute(out)==OK)
	var fixture := ConfigFile.new()
	fixture.set_value("version", "schema", 1)
	fixture.set_value("class_3", "ground", "style/runfast")
	fixture.set_value("class_3", "light", "j_motion/imported")
	fixture.set_value("class_4", "ground", "style/normal")
	fixture.set_value("class_3", "guard", "combo/guard")
	fixture.set_value("class_3", "sprint", "Lean_Forward_Sprint_inplace")
	fixture.set_value("class_0", "ground", "windstride_motion/run_breeze")
	assert(fixture.save(profile)==OK)
	var original := FileAccess.get_file_as_bytes(profile)
	var game = VIEW.instantiate()
	root.add_child(game)
	await process_frame
	var arena = game.arena
	arena.set_physics_process(false)
	var controller = arena.motion_assignments
	controller.setup(arena.anim, profile)
	assert(FileAccess.get_file_as_bytes(profile)==original,"Unexpected write on migration load")
	assert(controller.archive_required)
	assert(controller.get_assignment(3,"ground")=="v4_monk_run_normal")
	assert(controller.get_assignment(4,"ground")=="v4_monk_run_normal")
	assert(controller.get_assignment(3,"sprint")=="Lean_Forward_Sprint_inplace")
	assert(controller.get_assignment(3,"light")=="")
	assert(controller.get_assignment(3,"guard")=="")
	assert(not controller.assign(3,"light","combo/echo1"))
	assert(not controller.assign(3,"ground","meshy_combat/pata_combo_matrix"))
	assert(FileAccess.get_file_as_bytes(profile)==original)
	var available := CATALOG.available(arena.anim)
	assert(available.size()==28,"Missing real Meshy sources: "+str(available))
	var slots: Array = controller.get_slot_choices()
	assert(slots.size()==15)
	var verified_choices := 0
	for slot in slots:
		var rows: Array = controller.get_clip_choices(slot.id)
		assert(not rows.is_empty())
		for row in rows:
			assert(available.has(row.id) and CATALOG.provenance(row.id).begins_with("Meshy"))
			verified_choices += 1
	assert(controller.get_clip_choices("guard").is_empty())
	assert(controller.get_clip_choices("soul").is_empty())
	assert(controller.assign(3,"light","meshy_combat/pata_combo_matrix"))
	var saved := ConfigFile.new()
	assert(saved.load(profile)==OK)
	assert(saved.get_value("version","schema")==2)
	assert(saved.get_value("class_0","ground")=="windstride_motion/run_breeze")
	var parent := ProjectSettings.globalize_path(profile.get_base_dir())
	var backups: Array[String] = []
	for filename in DirAccess.get_files_at(parent):
		if filename.begins_with(profile.get_file()+".pre-meshy-") and filename.ends_with(".bak"):
			backups.append(parent.path_join(filename))
	assert(backups.size()==1 and FileAccess.get_file_as_bytes(backups[0])==original,"Original profile not backed up exactly")
	controller.setup(arena.anim,profile)
	assert(not controller.archive_required)
	assert(controller.get_assignment(3,"light")=="meshy_combat/pata_combo_matrix")
	# Deliberate V6 re-selection of RunFast remains valid after reloading.
	assert(controller.assign(3,"ground","style/runfast"))
	controller.load_assignments()
	assert(controller.get_assignment(3,"ground")=="style/runfast")
	for class_id in CLASSES.ACTIVE_IDS:
		assert(controller.assign(class_id,"light","meshy_combat/combo_1_2"))
		assert(controller.assign(class_id,"heavy","meshy_combat/pata_combo_matrix"))
		assert(controller.resolve_full_clip(class_id,"light","combo/echo1")=="meshy_combat/combo_1_2")
		assert(controller.resolve_full_clip(class_id,"heavy","combo/heavy1")=="meshy_combat/pata_combo_matrix")
		assert(controller.reset_class(class_id))
		assert(controller.get_effective_clip(class_id,"ground")=="meshy_mobility/run")
		assert(controller.resolve_motion(class_id,"style/walk","style/walk")=="meshy_mobility/walk")
		assert(controller.resolve_motion(class_id,"style/normal","style/normal")=="meshy_mobility/run")
		assert(controller.resolve_motion(class_id,"style/fast_run","style/fast_run")=="style/runfast")
		assert(controller.resolve_motion(class_id,"style/sprint","style/sprint")=="meshy_mobility/sprint")
		assert(controller.resolve_motion(class_id,"style/glide","style/glide")=="meshy_mobility/glide")
		var brake: String=controller.resolve_motion(class_id,"style/brake_sprint_left","style/brake_sprint_left")
		assert(arena.anim.get_animation(brake).get_meta("motion_assignment_source")=="meshy_mobility/stop")
		assert(is_equal_approx(arena.anim.get_animation(brake).length,arena.anim.get_animation("meshy_mobility/stop").length))
		var trans: String = controller.resolve_motion(class_id,"style/step_start","style/step_start")
		assert(trans.begins_with("class_motion/"))
		var anim: Animation = arena.anim.get_animation(trans)
		assert(anim.get_meta("motion_assignment_source")=="monk_walk_to_sprint_trans")
		assert(is_equal_approx((anim.get_meta("meshy_source_window") as Vector2).y,0.24) and (anim.get_meta("meshy_source_window") as Vector2).x==0.0)
		assert(is_equal_approx(anim.length,arena.anim.get_animation("style/step_start").length))
	game._open_animation_lab()
	await process_frame
	var lab = game.animation_lab
	assert(is_instance_valid(lab) and lab.clips.size()==28 and lab.player.get_animation_list().size()==28)
	assert(lab.class_choices.item_count==5 and lab.groups.item_count==6)
	for id in available:
		assert(lab.clips.has(id) and lab.player.has_animation(id))
	for id in ["meshy_mobility/walk","meshy_mobility/run","style/runfast","meshy_mobility/sprint","meshy_mobility/stop","meshy_mobility/glide","meshy_skill/monje_luna_2"]:
		assert(lab.quick_buttons.has(id) and lab.quick_buttons[id].visible)
		lab.quick_buttons[id].pressed.emit()
		assert(lab.selected_clip==id and not lab.assign_button.disabled and lab.fx_toggle.visible)
		lab._seek(0.45)
		if id=="meshy_mobility/sprint" and capture:
			lab.playing=false
			for i in range(16):await process_frame
			await screenshot("04-laboratorio-sprint.png")
	assert(not lab.player.has_animation("combo/echo1") and not lab.player.has_animation("windstride_motion/run_breeze"))
	lab.select_clip("style/runfast")
	lab.select_clip("combo/echo1")
	assert(lab.selected_clip=="style/runfast")
	lab.groups.select(4);lab._refresh_list()
	assert(lab.list.item_count==2)
	lab.select_clip("meshy_combat/combo_1_2")
	assert(lab.assign_slot.item_count==3 and not lab.assign_button.disabled)
	lab.playing = false
	lab._seek(0.35)
	await screenshot("01-laboratorio-combo.png")
	lab.advanced_toggle.button_pressed=true
	assert(lab.clips.size()==28 and not lab.player.has_animation("class_impact/lumen_spark"))
	lab.select_clip("meshy_combat/pata_combo_matrix")
	lab._seek(0.50)
	await screenshot("02-laboratorio-avanzado.png")
	lab.select_class(6)
	lab.assign_slot.select(1)
	lab.assign_button.pressed.emit()
	assert(controller.get_assignment(6,String(lab.assign_slot.get_selected_metadata()))=="meshy_combat/pata_combo_matrix")
	var combat_slot:=String(lab.assign_slot.get_selected_metadata())
	var original_combat: String=controller.get_assignment(6,combat_slot)
	var other_preferences:Dictionary=controller.mappings.get("3",{}).duplicate(true)
	lab.pack_button.pressed.emit()
	for slot_id in controller.RUNNING_PACK:
		assert(controller.get_assignment(6,slot_id)==controller.RUNNING_PACK[slot_id])
	assert(controller.get_assignment(6,combat_slot)==original_combat and controller.mappings.get("3",{})==other_preferences)
	controller.load_assignments()
	for slot_id in controller.RUNNING_PACK:assert(controller.get_assignment(6,slot_id)==controller.RUNNING_PACK[slot_id])
	# A removed clip leaves both public selectors, survives config reload, and
	# remains safely recoverable. Existing assignments use compatible fallback.
	lab.select_clip("style/runfast")
	lab.remove_button.pressed.emit()
	assert(CATALOG.is_hidden("style/runfast") and not lab.clips.has("style/runfast"))
	assert(not controller.assign(3,"ground","style/runfast"))
	assert(controller.get_effective_clip(3,"sprint")!="style/runfast")
	lab.archive_toggle.button_pressed=true
	assert(lab.clips.has("style/runfast"))
	lab.select_clip("style/runfast");lab.remove_button.pressed.emit()
	assert(not CATALOG.is_hidden("style/runfast"))
	lab.archive_toggle.button_pressed=false
	assert(lab.clips.size()==28)
	game._close_animation_lab()
	game._open_motion_picker(3,"light")
	await process_frame
	var picker = game.motion_picker
	assert(is_instance_valid(picker) and picker.selected_slot=="light")
	assert(picker.clips.size()==2 and picker.clip_list.item_count==2)
	for row in picker.clips:
		assert(CATALOG.has_clip(row.id))
	await screenshot("03-asignaciones-combos.png")
	game._close_motion_picker()
	var renderer := "headless" if DisplayServer.get_name()=="headless" else RenderingServer.get_current_rendering_method()
	var report := FileAccess.open(out.path_join("qa-"+renderer+".json"),FileAccess.WRITE)
	assert(report!=null)
	report.store_string(JSON.stringify({"mesh_sources":28,"slots":slots.size(),"verified_choices":verified_choices,"classes":5,"legacy_archive_exact":true,"valid_choices_preserved":true,"hidden_prototypes":true,"lab_advanced_filtered":true,"ui_captures":screenshot_paths},"  "))
	report.close()
	for path in backups:
		assert(DirAccess.remove_absolute(path)==OK)
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))==OK)
	print("MESHY CATALOGUE PASS | 28 sources | 15 slots | 5 classes | legacy migrated safely | L/V filtered | all Running.zip quick previews")
	quit(0)
