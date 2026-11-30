extends SceneTree
## End-to-end per-class assignments with a disposable separate profile.
## Proves actual runtime animation selection, not merely saving a menu choice.
const VIEW = preload("res://arcade_view.tscn")
const ASSIGNMENTS = preload("res://class_motion_assignments.gd")
const DT := 1.0/60.0
var view: Node
var a: Node
var controller: RefCounted
var store := ""
var capture := false
var out := ""
var checked: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("run")

func fresh() -> void:
	if is_instance_valid(view):view.free()
	view=VIEW.instantiate();root.add_child(view);await process_frame
	a=view.arena;a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	controller=a.motion_assignments
	controller.storage_path=store
	controller.load_assignments()
	a._refresh_current_class_motion()

func tick(direction := Vector3.ZERO, running := false, held := false) -> void:
	a.update_guard(held,DT);a.advance_combo(DT);a.step_mobility(DT,direction,running,0.0);a.anim.advance(DT)

func ticks(n:int, direction:=Vector3.ZERO, running:=false, held:=false) -> void:
	for i in range(n):tick(direction,running,held)

func wait_idle() -> void:
	for i in range(600):
		if a.combo.phase=="idle" and not a.combo_pose_locked():return
		tick()
	assert(false,"Action state did not settle with the retained gameplay clock")

func actual_source(slot: String, expected: String) -> void:
	var visual: String = a.anim.assigned_animation
	assert(visual.begins_with("class_motion/"), "Actual player is not using a class alias: "+visual)
	var alias: Animation = a.anim.get_animation(visual)
	assert(String(alias.get_meta("motion_assignment_source", ""))==expected, "Wrong source for "+slot)
	assert(String(alias.get_meta("motion_assignment_slot", ""))==slot)
	var base: String = alias.get_meta("motion_assignment_base")
	assert(is_equal_approx(alias.length,a.anim.get_animation(base).length), "Changed a logical animation clock")
	assert(alias.loop_mode==a.anim.get_animation(base).loop_mode)
	checked.append({"clase":a.active_class_index,"slot":slot,"source":expected,"runtime":visual,"base":base,"duration":alias.length})

func still(filename:String) -> void:
	if not capture:return
	await process_frame;await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(out.path_join(filename))==OK)

func run() -> void:
	root.size=Vector2i(1280,720)
	capture=OS.get_cmdline_user_args().has("--capture")
	out=ProjectSettings.globalize_path("res://design/animation-lab/matrix-gameplay-capture/pilot-final/assignments")
	DirAccess.make_dir_recursive_absolute(out)
	store="user://assignment_qa_%d.cfg"%OS.get_process_id()
	await fresh()
	assert(controller.get_class_choices().size()==5 and controller.get_slot_choices().size()==18)
	assert(controller.get_clip_choices("idle").size()>=5)
	assert(not controller.assign(3,"idle","class_style_fantasy/pulse_orbit"),"Incompatible class slot accepted")
	assert(controller.assign(3,"idle","class_style_motion/idle_serene"))
	assert(controller.assign(4,"idle","class_style_motion/idle_weighted"))
	ticks(15);actual_source("idle","class_style_motion/idle_serene")
	await still("monje-idle-personalizado.png")
	assert(a.switch_demo_class(4));ticks(15);actual_source("idle","class_style_motion/idle_weighted")
	await still("impulso-idle-personalizado.png")
	assert(a.switch_demo_class(3));ticks(6);actual_source("idle","class_style_motion/idle_serene")
	assert(controller.assign(3,"ground","class_style_motion/ground_flow"))
	assert(controller.assign(3,"sprint","class_style_motion/sprint_flow"))
	assert(controller.assign(3,"glide","class_style_motion/glide_flow"))
	var start:Vector3=a.hero.position
	ticks(105,Vector3.FORWARD)
	assert(a.last_clip=="style/normal" and a.hero.position.distance_to(start)>1.0)
	actual_source("ground","class_style_motion/ground_flow")
	await still("marcha-personalizada-en-juego.png")
	ticks(100,Vector3.FORWARD,true)
	assert(a.last_clip=="style/sprint" and a.actual_horizontal_speed>11.5)
	actual_source("sprint","class_style_motion/sprint_flow")
	a.set_flight(true);ticks(65,Vector3.RIGHT)
	assert(a.flying and a.last_clip=="style/glide")
	actual_source("glide","class_style_motion/glide_flow")
	await still("planeo-personalizado-en-juego.png")
	assert(a.flight_height-a.ground_level<=a.LIFT_HEIGHT+0.005)
	# A new arena and AnimationPlayer load the exact profile, isolating class changes.
	await fresh()
	assert(controller.get_assignment(3,"ground")=="class_style_motion/ground_flow")
	assert(controller.get_assignment(4,"ground").is_empty())
	assert(controller.get_assignment(4,"idle")=="class_style_motion/idle_weighted")
	ticks(10);actual_source("idle","class_style_motion/idle_serene")
	assert(controller.assign(3,"light","class_style_fantasy/pulse_orbit"))
	assert(controller.assign(3,"heavy","class_style_fantasy/seal_radiance"))
	assert(controller.assign(3,"finisher","class_style_fantasy/soul_bloom"))
	assert(controller.assign(3,"guard","class_style_fantasy/guard_constellation"))
	assert(controller.assign(3,"time","class_style_fantasy/time_veil"))
	var prior_hits:int=a.practice_hits
	assert(a.request_combo("light"));a.anim.advance(DT)
	actual_source("light","class_style_fantasy/pulse_orbit")
	ticks(18);await still("accion-ligera-personalizada.png");wait_idle()
	assert(a.practice_hits>prior_hits)
	prior_hits=a.practice_hits
	assert(a.request_combo("heavy"));a.anim.advance(DT);actual_source("heavy","class_style_fantasy/seal_radiance")
	ticks(21);await still("accion-potente-personalizada.png");wait_idle()
	assert(a.practice_hits>prior_hits)
	# Validate assignable final-chain slot through the existing game action queue.
	await fresh()
	assert(a.request_combo("light"));assert(a.request_combo("heavy"));assert(a.request_combo("light"))
	var finish_seen:=false
	for i in range(600):
		tick()
		var current: String=a.anim.assigned_animation
		if not finish_seen and current.begins_with("class_motion/") and a.anim.get_animation(current).get_meta("motion_assignment_slot", "")=="finisher":
			actual_source("finisher","class_style_fantasy/soul_bloom");finish_seen=true
		if finish_seen and a.combo.phase=="idle" and not a.combo_pose_locked():break
	assert(finish_seen,"Assigned closure was never used")
	assert(a.practice_hits==3,"Original fictional confirmation count changed")
	ticks(10,Vector3.ZERO,false,true);assert(a.guarding);actual_source("guard","class_style_fantasy/guard_constellation")
	await still("guardia-personalizada-en-juego.png")
	ticks(10)
	a.combo.meter=100.0;assert(a.request_combo("time_stop"));a.anim.advance(DT)
	actual_source("time","class_style_fantasy/time_veil")
	ticks(200);assert(a.combo.world_rate()==1.0)
	# Actual picker, filtering, choosing a source, previewing in the public lab,
	# then returning to the same class/slot and restoring this class only.
	view._open_motion_picker(3,"idle");await process_frame
	assert(is_instance_valid(view.motion_picker) and a.process_mode==Node.PROCESS_MODE_DISABLED)
	for node in view.get_children():
		if node is CanvasLayer:assert(not node.visible, "Gameplay HUD overlaps selector")
	var picker=view.motion_picker
	assert(picker.selected_class==3 and picker.selected_slot=="idle")
	for i in range(picker.clip_list.item_count):
		if picker.clip_list.get_item_metadata(i)=="class_style_motion/idle_weighted":
			picker.clip_list.select(i);picker._on_clip_selected(i);break
	picker._assign_selected()
	assert(controller.get_assignment(3,"idle")=="class_style_motion/idle_weighted")
	await still("selector-real-1280.png")
	picker._preview_selected();await process_frame
	assert(is_instance_valid(view.animation_lab) and view.animation_lab.class_index==3)
	assert(view.animation_lab.selected_clip=="class_style_motion/idle_weighted")
	assert(not view.animation_lab.player.has_animation_library("class_motion"))
	await still("vista-previa-real.png")
	view._close_animation_lab();await process_frame;await process_frame
	assert(is_instance_valid(view.motion_picker) and view.motion_picker.selected_slot=="idle")
	view.motion_picker._restore_class()
	assert(controller.get_assignment(3,"ground").is_empty() and controller.get_assignment(4,"idle")=="class_style_motion/idle_weighted")
	view._close_motion_picker();assert(a.process_mode!=Node.PROCESS_MODE_DISABLED)
	assert(view.hud_card.is_visible_in_tree(),"Gameplay HUD did not return")
	var reloaded=ASSIGNMENTS.new();reloaded.setup(a.anim,store)
	assert(reloaded.get_assignment(3,"idle").is_empty() and reloaded.get_assignment(4,"idle")=="class_style_motion/idle_weighted")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store))
	var file=FileAccess.open(out.path_join("qa-asignaciones-roster5.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"clases":5,"acciones":18,"aplicaciones_reales":checked,"persistencia":true,"aislamiento":true,"selector_y_preview":true,"reversion":true},"  "));file.close()
	print("CLASS MOTION ASSIGNMENTS PASS | 5 active classes | 18 slots | ",checked.size()," actual runtime playback checks | scoped storage | preview and restore")
	quit(0)
