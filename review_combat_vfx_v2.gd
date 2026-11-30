extends SceneTree
const VIEW = preload("res://arcade_view.tscn")
const CLOCK = preload("res://eclipse_combo.gd")
const MESHY = preload("res://meshy_combat_runtime.gd")
const FPS := 30
var render := false
var folder := ""
var render_viewport:SubViewport
func _initialize() -> void:
	call_deferred("check_vfx")
func make_view() -> Node:
	var view = VIEW.instantiate()
	if is_instance_valid(render_viewport):render_viewport.add_child(view)
	else:root.add_child(view)
	view.arena.set_physics_process(false)
	view.arena.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return view
func press(view: Node, key: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	view._unhandled_key_input(event)
func tick(arena: Node) -> void:
	arena._physics_process(1.0/FPS)
	arena.anim.advance(1.0/FPS)
func stage_clip(arena:Node,pattern:String,stage:int)->Animation:
	var action:="heavy" if pattern[stage]=="K" else "light"
	var slot_id:=action
	if stage==2 and not arena.motion_assignments.get_assignment(arena.active_class_index,"finisher").is_empty():slot_id="finisher"
	var id:String=arena.motion_assignments.resolve_full_clip(arena.active_class_index,slot_id,MESHY.for_action(action))
	return arena.anim.get_animation(id)

func stage_markers(clip:Animation)->int:
	var times:Array[float]=[]
	for fraction in MESHY.contact_phases(clip):
		var instant:=clampf(float(fraction)*clip.length,0.07,clip.length-0.07)
		if times.is_empty() or instant>times.back()+0.045:times.append(instant)
	return maxi(1,times.size())

func sequence_frames(arena: Node, pattern: String) -> int:
	# Each key now plays the real imported Meshy clip and may emit multiple
	# authored accent markers. Preserve the native duration and all markers.
	var seconds := 0.0
	for stage in range(pattern.length()):
		var clip:=stage_clip(arena,pattern,stage)
		seconds+=clip.length+float(stage_markers(clip))*maxf(CLOCK.HITSTOP_ACCENT,CLOCK.HITSTOP_LIGHT)
	return maxi(105,ceili((seconds+1.1)*FPS)+2)
func capture(name: String) -> void:
	if not render:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var source:Viewport=render_viewport if is_instance_valid(render_viewport) else root
	assert(source.get_texture().get_image().save_png(folder.path_join(name+".png"))==OK)
func check_vfx() -> void:
	root.size = Vector2i(1280,720)
	render = OS.get_cmdline_user_args().has("--render-vfx")
	folder = ProjectSettings.globalize_path("res://design/animation-lab/organic-vfx-v8/combos" if OS.get_cmdline_user_args().has("--organic-v8") else "res://review_combat_vfx_v2/captures")
	if render:
		DirAccess.make_dir_recursive_absolute(folder)
		root.size=Vector2i(96,96);root.borderless=true;root.set_flag(Window.FLAG_NO_FOCUS,true)
		root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
		render_viewport=SubViewport.new();render_viewport.size=Vector2i(1280,720)
		render_viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(render_viewport)
	for pattern in ["JJJ","JJK","JKJ","JKK","KJJ","KJK","KKJ","KKK"]:
		var view = make_view()
		var arena = view.arena
		for key in pattern:
			press(view,KEY_K if key=="K" else KEY_J)
		var hits := 0
		var expected:Array[int]=[]
		for i in range(3):expected.append(stage_markers(stage_clip(arena,pattern,i)))
		var confirmed:Array[int]=[0,0,0]
		var captured:=false
		for f in range(sequence_frames(arena,pattern)):
			tick(arena)
			if arena.practice_hits>hits:
				hits = arena.practice_hits
				var event: Dictionary = arena.combo_fx.last_visual_event
				var stage:=int(event.stage)
				assert(event.kind=="combat" and stage>=1 and stage<=3, "%s hit %d, last visual event %s"%[pattern,hits,event])
				confirmed[stage-1]+=1
				assert(event.heavy==(pattern[stage-1]=="K"))
				assert(event.pattern==pattern.substr(0,stage) or event.pattern==pattern)
				if stage==3 and not captured:
					captured=true
					assert(event.pattern==pattern)
					if pattern=="JJJ" or pattern=="KKJ":
						assert(arena.combat_echo.echoes.size()>0)
					await capture(pattern)
		assert(confirmed==expected,"%s confirmed %s expected authored markers %s"%[pattern,confirmed,expected])
		assert(arena.combo.phase=="idle")
		assert(arena.combat_echo.echoes.is_empty())
		print("VFX ",pattern," OK")
		view.free()
	var view = make_view()
	var arena = view.arena
	var fx = arena.combo_fx
	var target = arena.training_echoes[0].node.position
	arena.update_guard(true,1.0/FPS)
	assert(fx.guard_active and fx.guard_charges==2)
	for i in range(7):
		arena.update_guard(true,1.0/FPS)
		arena.advance_combo(1.0/FPS)
		arena.step_mobility(1.0/FPS,Vector3.ZERO,false,0.0)
		arena.anim.advance(1.0/FPS)
	await capture("guard_2")
	arena.receive_practice_pulse(target)
	assert(fx.last_visual_event.kind=="guard_block" and fx.guard_charges==1)
	for i in range(3):
		arena.advance_combo(1.0/FPS)
		arena.step_mobility(1.0/FPS,Vector3.ZERO,false,0.0)
		arena.anim.advance(1.0/FPS)
	await capture("guard_1")
	arena.receive_practice_pulse(target)
	assert(fx.last_visual_event.kind=="guard_break" and not fx.guard_active)
	for i in range(4):
		arena.advance_combo(1.0/FPS)
		arena.step_mobility(1.0/FPS,Vector3.ZERO,false,0.0)
		arena.anim.advance(1.0/FPS)
	await capture("guard_break")
	for i in range(61):
		arena.update_guard(false,1.0/FPS)
		arena.advance_combo(1.0/FPS)
		arena.step_mobility(1.0/FPS,Vector3.ZERO,false,0.0)
		arena.anim.advance(1.0/FPS)
	assert(arena.guard_charges==2 and fx.last_visual_event.kind=="guard_recharge")
	for i in range(4):
		arena.advance_combo(1.0/FPS)
	await capture("guard_recharge")
	view.free()
	for key in [KEY_Q,KEY_T]:
		view=make_view()
		arena=view.arena
		press(view,key)
		assert(arena.combo_fx.last_visual_event.kind==("time_slow" if key==KEY_Q else "time_stop"))
		for i in range(5):
			tick(arena)
		await capture("Q" if key==KEY_Q else "T")
		view.free()
	print("VFX QA: authored Meshy contact markers, eight signatures, echoes, guard stages and temporal seals verified.")
	quit()
