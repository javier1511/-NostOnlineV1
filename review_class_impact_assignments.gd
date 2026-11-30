extends SceneTree
## Independent integration QA for the original arcade-energy candidates.
## This exercises the real arena's action queue, visual aliases, logical
## clock and effect dispatcher without altering the user's class profile.

const VIEW=preload("res://arcade_view.tscn")
const ASSIGNMENTS=preload("res://class_motion_assignments.gd")
const BANK=preload("res://original_animation_bank.gd")
const DT:=1.0/60.0
const PREFIX:="class_impact/"
const EXPECTED:={
	"light":["class_impact/lumen_spark","class_impact/prism_ripple","class_impact/moon_shards"],
	"heavy":["class_impact/eclipse_flower","class_impact/aurora_pillars","class_impact/gravity_chime"],
	"finisher":["class_impact/nebula_wreath","class_impact/celestial_gate"]
}
const STEPS:=["light","heavy","finisher"]
const CANONICAL:=["j_motion/imported","combo/heavy2","combo/finish_JKJ"]
var view:Node
var arena:Node
var controller:RefCounted
var profile:=""
var catalogue:Array[Dictionary]=[]
var lab_evidence:Array[Dictionary]=[]
var runs:Array[Dictionary]=[]
var permanent_picks:Dictionary={}
var trace:Array[Dictionary]=[]
var stages:Array[Dictionary]=[]
var fx_samples:Dictionary={}
var active_picks:Dictionary={}
var active_tick:=-1
var observed_hits:Array[int]=[]

func _initialize()->void:
	call_deferred("run")

func fresh(class_id:int)->void:
	if is_instance_valid(view):view.free()
	view=VIEW.instantiate()
	root.add_child(view)
	arena=view.arena
	arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	controller=arena.motion_assignments
	controller.storage_path=profile
	controller.load_assignments()
	assert(arena.switch_demo_class(class_id))
	arena._refresh_current_class_motion()
	arena.combo_audio.enabled=false

func check_alias(slot:String,source_id:String,base_id:String,alias_id:String)->Dictionary:
	assert(alias_id.begins_with("class_motion/") and arena.anim.has_animation(alias_id),"Missing alias "+source_id+" -> "+alias_id)
	var animation:Animation=arena.anim.get_animation(alias_id)
	var base:Animation=arena.anim.get_animation(base_id)
	var source:Animation=controller.source_bank[source_id]
	assert(String(animation.get_meta("motion_assignment_slot",""))==slot)
	assert(String(animation.get_meta("motion_assignment_source",""))==source_id)
	assert(String(animation.get_meta("motion_assignment_base",""))==base_id)
	assert(is_equal_approx(animation.length,base.length))
	assert(animation.loop_mode==base.loop_mode and source.loop_mode==Animation.LOOP_NONE)
	assert(animation.get_track_count()==source.get_track_count())
	for t in range(source.get_track_count()):
		assert(animation.track_get_path(t)==source.track_get_path(t))
		assert(animation.track_get_type(t)==source.track_get_type(t))
		assert(animation.track_get_key_count(t)==source.track_get_key_count(t))
		if source.track_get_key_count(t)==0:continue
		var last:=source.track_get_key_count(t)-1
		for k in [0,last/2,last]:
			var expected_time:=source.track_get_key_time(t,k)*animation.length/source.length
			assert(absf(animation.track_get_key_time(t,k)-expected_time)<0.00001)
			var key:Variant=animation.track_get_key_value(t,k)
			var original:Variant=source.track_get_key_value(t,k)
			if key is Quaternion:assert(absf(key.dot(original))>0.99999)
			elif key is Vector3:assert(key.is_equal_approx(original))
			else:assert(key==original)
	return {"slot":slot,"source":source_id,"logical_clip":base_id,"alias":alias_id,"source_duration":source.length,"runtime_duration":animation.length,"loop_mode":animation.loop_mode}

func check_catalogue()->void:
	var all_new:Array[String]=[]
	for slot in controller.get_slot_choices():
		var available:Array=controller.get_clip_choices(slot.id)
		var new_ids:Array=[]
		for choice in available:
			if String(choice.id).begins_with(PREFIX):new_ids.append(choice.id)
		var expected:Array=EXPECTED.get(slot.id,[])
		var ordered:=new_ids.duplicate();ordered.sort()
		var expected_ordered:=expected.duplicate();expected_ordered.sort()
		assert(ordered==expected_ordered,"Incorrect new choices for "+String(slot.id)+": "+str(ordered))
		for id:String in new_ids:
			assert(not all_new.has(id),"Unexpected duplicate class-impact option")
			all_new.append(id)
			assert(BANK.is_candidate(id) and not BANK.label(id).is_empty())
			assert(BANK.family(id)!="biblioteca previa")
			assert(controller.source_bank.has(id) and not arena.anim.has_animation(id),"The public candidate must stay separate from runtime alias resources")
			assert(controller.assign(3,slot.id,id))
			var alias_id:String=controller.resolve_clip(3,slot.id,slot.default_clip)
			catalogue.append(check_alias(slot.id,id,slot.default_clip,alias_id))
			for other in controller.get_slot_choices():
				if other.id!=slot.id:
					assert(not controller.assign(3,other.id,id),"Incompatible slot accepted "+id+" in "+String(other.id))
			assert(controller.assign(3,slot.id,""))
	assert(all_new.size()==8)
	assert(controller.reset_class(3))

func check_public_lab()->void:
	view._open_animation_lab()
	await process_frame
	var lab:Control=view.animation_lab
	assert(is_instance_valid(lab))
	assert(not lab.player.has_animation_library("class_motion"))
	var shown:Dictionary={}
	for i in range(lab.list.item_count):
		var metadata:Variant=lab.list.get_item_metadata(i)
		if metadata is String or metadata is StringName:
			shown[String(metadata)]=lab.list.get_item_text(i)
	for slot in EXPECTED:
		for id in EXPECTED[slot]:
			assert(shown.has(id),"New candidate missing from the default full public lab catalogue: "+String(id))
			assert(lab.player.has_animation(id))
			lab.playing=false
			lab.select_clip(id)
			lab._seek(0.42)
			assert(lab.selected_clip==id and lab.player.assigned_animation==id)
			assert(lab.preview_fx.active_state==id and is_equal_approx(lab.preview_fx.active_phase,0.42),"Preview FX not synced for "+String(id))
			lab.fx_toggle.button_pressed=false
			lab._update_fantasy_preview()
			assert(lab.preview_fx.active_state.is_empty(),"VFX toggle failed to hide preview")
			lab.fx_toggle.button_pressed=true
			lab._update_fantasy_preview()
			assert(lab.preview_fx.active_state==id)
			lab_evidence.append({"id":id,"listed":true,"previewed":true,"vfx_toggle":true,"preview_phase":lab.preview_fx.active_phase})
	view._close_animation_lab()
	await process_frame

func _stage_started(action:String,step:int)->void:
	assert(step>=1 and step<=3)
	var slot:String=STEPS[step-1]
	var expected_base:String=CANONICAL[step-1]
	var visual_clip:String=arena.anim.assigned_animation
	var row:Dictionary
	if active_picks.is_empty():
		assert(visual_clip==expected_base,"Wrong baseline animation source "+visual_clip)
		row={"slot":slot,"logical_clip":expected_base,"runtime_duration":arena.anim.get_animation(visual_clip).length}
	else:
		row=check_alias(slot,active_picks[slot],expected_base,visual_clip)
	row.tick=active_tick
	row.step=step
	row.action_duration=arena.combo.current_action_duration()
	assert(is_equal_approx(arena.combo_anim_speed,row.runtime_duration/maxf(0.01,row.action_duration)))
	stages.append(row)

func key(code:Key)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	arena._unhandled_key_input(event)

func tick()->void:
	var previous_hits:int=arena.practice_hits
	arena.update_guard(false,DT)
	arena.advance_combo(DT)
	arena.step_mobility(DT,Vector3.ZERO,false,0.0)
	arena.anim.advance(DT)
	if arena.practice_hits>previous_hits:observed_hits.append(active_tick)
	if not active_picks.is_empty() and arena.combo.is_executing():
		var slot:String=STEPS[arena.combo.combo_count-1]
		var source_id:String=active_picks[slot]
		var logical_phase:float=arena.combo.action_progress()
		if logical_phase>0.02 and logical_phase<0.98:
			assert(arena.fantasy_visual_state==source_id and arena.fantasy_presentation.active_state==source_id,"Runtime energy cue does not follow assigned motion "+source_id)
			assert(absf(arena.fantasy_presentation.active_phase-logical_phase)<0.0001,"Energy cue diverged from the logical clock")
			fx_samples[source_id]=int(fx_samples.get(source_id,0))+1
	trace.append({"phase":arena.combo.phase,"remaining":arena.combo.phase_remaining,"elapsed":arena.combo.current_action_elapsed(),"duration":arena.combo.current_action_duration(),"step":arena.combo.combo_count,"meter":arena.combo.meter,"pattern":arena.combo.chain_pattern,"hitstop":arena.combo.hitstop_remaining,"confirmed":arena.practice_hits,"world_rate":arena.combo.world_rate()})

func chain_route(class_id:int,picks:Dictionary)->Dictionary:
	fresh(class_id)
	active_picks=picks
	active_tick=-1
	trace=[];stages=[];fx_samples={};observed_hits=[]
	arena.combo.action_started.connect(_stage_started)
	key(KEY_J);key(KEY_K);key(KEY_J)
	assert(arena.combo.planned_pattern()=="JKJ","Real keyboard action queue did not retain the chain")
	for i in range(600):
		active_tick=i
		tick()
		if arena.combo.phase=="idle" and stages.size()==3:break
	assert(arena.combo.phase=="idle" and stages.size()==3)
	assert(arena.practice_hits==3 and observed_hits.size()==3)
	assert(arena.combo.last_chain_pattern=="JKJ")
	for id in picks.values():assert(int(fx_samples.get(id,0))>4,"Insufficient live FX clock coverage")
	var result:Dictionary={"trace":trace.duplicate(true),"stages":stages.duplicate(true),"hit_ticks":observed_hits.duplicate(),"fx_ticks":fx_samples.duplicate()}
	for i in range(40):
		active_tick+=1;tick()
	assert(arena.fantasy_presentation.active_state.is_empty() and not arena.fantasy_visual_state.begins_with(PREFIX),"Custom energy cue survived the action")
	return result

func compare_routes(class_id:int,baseline:Dictionary,custom:Dictionary)->void:
	assert(baseline.trace==custom.trace,"Logical action trace changed in "+arena.active_class_name)
	assert(baseline.hit_ticks==custom.hit_ticks)
	for i in range(3):
		var a:Dictionary=baseline.stages[i]
		var b:Dictionary=custom.stages[i]
		assert(a.tick==b.tick and is_equal_approx(a.action_duration,b.action_duration))
		assert(is_equal_approx(a.runtime_duration,b.runtime_duration))
	runs.append({"class_id":class_id,"class":arena.active_class_name,"logical_ticks":custom.trace.size(),"confirmed_ticks":custom.hit_ticks,"same_as_default":true,"actual_playback":custom.stages,"fx_phase_samples":custom.fx_ticks,"returned_to_neutral":true})

func run()->void:
	root.size=Vector2i(1280,720)
	profile="user://impact_assignments_qa_%d_%d.cfg"%[OS.get_process_id(),Time.get_ticks_msec()]
	fresh(3)
	assert(controller.get_class_choices().size()==5)
	check_catalogue()
	await check_public_lab()
	for class_id in range(3,8):
		var baseline:=chain_route(class_id,{})
		var picks:Dictionary={}
		for slot in EXPECTED:
			picks[slot]=EXPECTED[slot][class_id%EXPECTED[slot].size()]
			assert(controller.assign(class_id,slot,picks[slot]))
		permanent_picks[str(class_id)]=picks.duplicate(true)
		var custom:=chain_route(class_id,picks)
		compare_routes(class_id,baseline,custom)
		print("IMPACT ASSIGNMENTS | ",arena.active_class_name," | J/K/closure actual and three confirmations, same logical trace and energy clock")
	fresh(3)
	for class_id in range(3,8):
		for slot in STEPS:
			assert(controller.get_assignment(class_id,slot)==permanent_picks[str(class_id)][slot])
		for slot in controller.get_slot_choices():
			if not STEPS.has(slot.id):assert(controller.get_assignment(class_id,slot.id).is_empty())
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))==OK)
	var out:=ProjectSettings.globalize_path("res://design/animation-lab/matrix-gameplay-capture/pilot-final/assignments")
	DirAccess.make_dir_recursive_absolute(out)
	var file:=FileAccess.open(out.path_join("qa-impact-assignments-roster5.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"new_catalogue":catalogue,"public_lab":lab_evidence,"classes":5,"actual_playback_checks":15,"identical_logical_action_traces":true,"persisted_per_class":true,"routes":runs},"  "))
	file.close()
	print("IMPACT ASSIGNMENTS PASS: 8 candidates, public preview/toggle, 15 live slot checks across 5 active classes; same confirmation clocks, VFX follows logical phase and clears")
	quit(0)
