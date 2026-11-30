extends SceneTree
## End-to-end coverage of every class motion slot, isolated from the user's
## saved preferences. Unlike a catalogue-only check, observes the live
## AnimationPlayer while exercising the actual local arena controller.

const VIEW=preload("res://arcade_view.tscn")
const ASSIGNMENTS=preload("res://class_motion_assignments.gd")
const DT:=1.0/60.0
const MONJE:=3
const IMPULSO:=4
const PICKS:={
	MONJE:{"idle":"class_style_motion/idle_serene","ground":"class_style_motion/ground_flow","sprint":"class_style_motion/sprint_flow","start":"monk_walk_to_sprint_trans","brake":"monk_sprint_brake_trans","takeoff":"monk_flight_takeoff","glide":"class_style_motion/glide_flow","hover":"astral/quiet_hover","boost":"monk_flight_glide","landing_prepare":"astral/glide_to_landing","landing":"monk_flight_land","light":"class_style_fantasy/pulse_orbit","heavy":"class_style_fantasy/seal_radiance","finisher":"class_style_fantasy/soul_bloom","guard":"class_style_fantasy/guard_constellation","guard_feedback":"fantasy_combat/guard_confirm","time":"class_style_fantasy/time_veil","soul":"class_style_fantasy/soul_bloom"},
	IMPULSO:{"idle":"class_style_motion/idle_weighted","ground":"class_style_motion/ground_weighted","sprint":"class_style_motion/ground_flow","start":"style/arc_start_right","brake":"monk_sprint_brake_trans","takeoff":"monk_flight_takeoff","glide":"astral/glide_bank_right","hover":"astral/slow_spiral","boost":"class_style_motion/glide_flow","landing_prepare":"astral/glide_to_landing","landing":"monk_flight_land","light":"class_style_fantasy/soul_bloom","heavy":"class_style_fantasy/pulse_orbit","finisher":"class_style_fantasy/seal_radiance","guard":"class_style_fantasy/guard_constellation","guard_feedback":"fantasy_combat/guard_depleted","time":"class_style_fantasy/time_veil","soul":"class_style_fantasy/seal_radiance"}
}
const LOGICAL_VARIANTS:={
	"idle":["Idle"], "ground":["style/normal","style/running_arc","style/running_arc_right"],
	"sprint":["style/sprint"],"start":["style/step_start","style/arc_start_left","style/arc_start_right"],
	"brake":["style/brake_left","style/brake_right","style/brake_sprint_left","style/brake_sprint_right","style/arc_brake_left_left","style/arc_brake_right_right"],
	"takeoff":["style/takeoff","style/takeoff_run"],"glide":["style/glide"],"hover":["style/hover"],
	"boost":["style/boost"],"landing_prepare":["style/land_prepare"],"landing":["style/land","style/land_run"],
	"guard":["combo/guard"],"guard_feedback":["combo/guard1","combo/guard2"],"time":["combo/time_stop"],"soul":["soul/communion"]
}
var view:Node
var a:Node
var controller:RefCounted
var store:=""
var seen:Dictionary={}
var resolver_rows:Array[Dictionary]=[]
var all_runtime:Dictionary={}
var guard_rows:Dictionary={}
var soul_rows:Dictionary={}
var physics_rows:Dictionary={}
var inspect_aliases:=false

func _initialize()->void:call_deferred("run")

func fresh(class_id:int)->void:
	if is_instance_valid(view):view.free()
	view=VIEW.instantiate()
	root.add_child(view)
	a=view.arena
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	controller=a.motion_assignments
	controller.storage_path=store
	controller.load_assignments()
	assert(a.switch_demo_class(class_id))
	a._refresh_current_class_motion()
	a.combo_audio.enabled=false
	seen={}

func check_alias(slot:String,clip_id:String,chosen:String,base:String)->void:
	assert(a.anim.has_animation(base),"Missing logical source: "+base)
	if chosen==base:
		assert(clip_id==base)
		return
	assert(a.anim.has_animation(clip_id) and clip_id.begins_with("class_motion/"),"Missing resolved alias: "+slot+" / "+chosen+" -> "+clip_id)
	var alias:Animation=a.anim.get_animation(clip_id)
	var canonical:Animation=a.anim.get_animation(base)
	assert(String(alias.get_meta("motion_assignment_source",""))==chosen)
	assert(String(alias.get_meta("motion_assignment_slot",""))==slot)
	assert(String(alias.get_meta("motion_assignment_base",""))==base)
	assert(is_equal_approx(alias.length,canonical.length), "Duration changed for "+slot)
	assert(alias.loop_mode==canonical.loop_mode,"Loop semantics changed for "+slot)

func check_resolver_catalogue()->void:
	for slot in controller.get_slot_choices():
		var choices:Array=controller.get_clip_choices(slot.id)
		var actual_ids:Array=choices.map(func(x):return x.id)
		assert(actual_ids==slot.choices,"Absent offered clip in "+String(slot.id)+": "+str(slot.choices)+" vs "+str(actual_ids))
		for choice in choices:
			assert(controller.assign(MONJE,slot.id,choice.id))
			var alias_id:String=controller.resolve_clip(MONJE,slot.id,slot.default_clip)
			check_alias(slot.id,alias_id,choice.id,slot.default_clip)
			if alias_id!=slot.default_clip:
				var alias:Animation=a.anim.get_animation(alias_id)
				var source:Animation=controller.source_bank[choice.id]
				assert(alias.get_track_count()==source.get_track_count())
				for t in range(source.get_track_count()):
					assert(alias.track_get_type(t)==source.track_get_type(t) and alias.track_get_path(t)==source.track_get_path(t))
					assert(alias.track_get_key_count(t)==source.track_get_key_count(t))
					if source.track_get_key_count(t)==0:continue
					for k in [0,source.track_get_key_count(t)-1]:
						var target_time:=source.track_get_key_time(t,k)*alias.length/source.length
						assert(absf(alias.track_get_key_time(t,k)-target_time)<0.00001)
			resolver_rows.append({"slot":slot.id,"chosen":choice.id,"base":slot.default_clip,"alias":alias_id})
		assert(controller.assign(MONJE,slot.id,""))
	for slot in LOGICAL_VARIANTS:
		assert(controller.assign(MONJE,slot,PICKS[MONJE][slot]))
		for logical:String in LOGICAL_VARIANTS[slot]:
			assert(controller.slot_for_motion(logical)==slot,"Unexpected runtime slot mapping: "+logical)
			var resolved:String=a._resolve_motion_clip(logical,logical)
			check_alias(slot,resolved,PICKS[MONJE][slot],logical)
			resolver_rows.append({"slot":slot,"chosen":PICKS[MONJE][slot],"base":logical,"alias":resolved})
	assert(controller.reset_class(MONJE))

func observe()->void:
	var id:String=a.anim.assigned_animation
	if not id.begins_with("class_motion/"):
		return
	assert(inspect_aliases and a.anim.has_animation(id),"Unexpected assignment in baseline")
	var alias:Animation=a.anim.get_animation(id)
	var slot:String=alias.get_meta("motion_assignment_slot","")
	var chosen:String=alias.get_meta("motion_assignment_source","")
	var base:String=alias.get_meta("motion_assignment_base","")
	assert(PICKS[a.active_class_index][slot]==chosen,"Class-isolation mismatch in "+slot)
	check_alias(slot,id,chosen,base)
	if not seen.has(slot):seen[slot]={}
	seen[slot][base]={"clip":id,"source":chosen,"duration":alias.length,"loop":alias.loop_mode}

func tick(direction:=Vector3.ZERO,running:=false,held:=false,vertical:=0.0)->void:
	a.update_guard(held,DT)
	a.advance_combo(DT)
	if a.combo_pose_locked() and not a.flying:
		direction*=0.0 if a.soul_cast_remaining>0.0 else 0.25
		running=false
	if a.guarding:
		direction*=0.15
		running=false
	a.step_mobility(DT,direction,running,vertical)
	a.anim.advance(DT)
	a.energy=minf(100.0,a.energy+8.0*DT)
	a.cooldown=maxf(0.0,a.cooldown-DT)
	observe()

func ticks(n:int,direction:=Vector3.ZERO,running:=false,held:=false,vertical:=0.0)->void:
	for _i in range(n):tick(direction,running,held,vertical)

func mobility_route(class_id:int,assigned:bool)->Array[Dictionary]:
	await fresh(class_id)
	inspect_aliases=assigned
	a.hero.position=Vector3(-25,0,28)
	var trace:Array[Dictionary]=[]
	for i in range(680):
		var direction:=Vector3.ZERO
		var run_fast:=false
		var descend:=0.0
		if i>=20 and i<105:direction=Vector3.FORWARD
		elif i>=105 and i<220:direction=Vector3.FORWARD;run_fast=true
		elif i==306:a.set_flight(true)
		elif i>=365 and i<415:direction=Vector3.RIGHT
		elif i>=415 and i<480:direction=Vector3.RIGHT;run_fast=true
		elif i>=480 and i<530:direction=Vector3.FORWARD
		elif i==530:a.set_flight(false)
		elif i>530 and i<590:descend=-1.0
		tick(direction,run_fast,false,descend)
		trace.append({"position":a.hero.position,"speed":a.actual_horizontal_speed,"height":a.flight_height,"logical":a.last_clip,"flying":a.flying})
	if assigned:
		for slot in ["idle","ground","sprint","start","brake","takeoff","glide","hover","boost","landing_prepare","landing"]:
			assert(seen.has(slot),"Mobility failed to exercise "+slot+" for "+a.active_class_name+"; seen="+str(seen.keys()))
		all_runtime[str(class_id)]=seen.duplicate(true)
	assert(a.last_clip=="Idle" and not a.flying)
	return trace

func compare_route(baseline:Array[Dictionary],assigned:Array[Dictionary],class_id:int)->void:
	var position_delta:=0.0
	var speed_delta:=0.0
	var height_delta:=0.0
	for i in range(baseline.size()):
		var lhs:Dictionary=baseline[i]
		var rhs:Dictionary=assigned[i]
		position_delta=maxf(position_delta,lhs.position.distance_to(rhs.position))
		speed_delta=maxf(speed_delta,absf(lhs.speed-rhs.speed))
		height_delta=maxf(height_delta,absf(lhs.height-rhs.height))
		assert(lhs.flying==rhs.flying and lhs.logical==rhs.logical,"Logical mobility changed at tick "+str(i))
	assert(position_delta<0.00001 and speed_delta<0.00001 and height_delta<0.00001)
	physics_rows[str(class_id)]={"ticks":baseline.size(),"position_delta_m":position_delta,"speed_delta_m_s":speed_delta,"height_delta_m":height_delta}

func key(code:Key)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	a._unhandled_key_input(event)
	a.anim.advance(0.0)
	observe()

func action_route(class_id:int)->void:
	await fresh(class_id)
	inspect_aliases=true
	key(KEY_J);key(KEY_K);key(KEY_J)
	for _i in range(600):
		tick()
		if seen.has("finisher") and not a.combo_pose_locked() and a.combo.phase=="idle":break
	assert(a.practice_hits==3 and a.combo.phase=="idle","Expected three in-game fictional action confirmations")
	for slot in ["light","heavy","finisher"]:assert(seen.has(slot),"Missing queued action runtime slot "+slot)
	a.combo.meter=100.0
	key(KEY_T)
	assert(seen.has("time") and a.combo.time_stop_remaining>0.0)
	ticks(200)
	assert(a.combo.world_rate()==1.0)
	all_runtime[str(class_id)].merge(seen,true)

func guard_route(class_id:int)->void:
	await fresh(class_id)
	inspect_aliases=true
	var charge_start:int=a.guard_charges
	var health_start:float=a.health
	var max_blocks:=0
	for _i in range(280):
		tick(Vector3.ZERO,false,true)
		max_blocks=maxi(max_blocks,a.practice_blocks)
		if a.practice_blocks==2:break
	assert(charge_start==2 and max_blocks==2 and a.guard_charges==0 and a.health==health_start)
	assert(seen.has("guard") and seen.has("guard_feedback"))
	assert(seen.guard_feedback.has("combo/guard1") and seen.guard_feedback.has("combo/guard2"),"Both natural arena feedback cues must be observed")
	ticks(150)
	assert(a.guard_charges==2,"Original guard recharge clock changed")
	all_runtime[str(class_id)].merge(seen,true)
	guard_rows[str(class_id)]={"natural_practice_pulses_blocked":max_blocks,"both_feedback_aliases":true,"recharged":true,"health_preserved_during_guard":true}

func soul_route(class_id:int)->void:
	await fresh(class_id)
	inspect_aliases=true
	a.hero.position=Vector3(-25,0,28)
	var tested:Array[Dictionary]=[]
	for entry in [[KEY_1,20.0],[KEY_2,35.0],[KEY_3,50.0]]:
		a.energy=100.0
		var energy_before:float=a.energy
		key(entry[0])
		assert(is_equal_approx(a.energy,energy_before-entry[1]))
		assert(a.anim.assigned_animation.begins_with("class_motion/") and a.anim.get_animation(a.anim.assigned_animation).get_meta("motion_assignment_slot","")=="soul","Soul assignment did not reach actual animation player")
		assert(is_equal_approx(a.cooldown,1.5))
		var is_monje:=class_id==MONJE
		assert(a.combo_pose_locked()==is_monje,"Class soul cosmetic incorrectly affects gameplay locks")
		assert((a.soul_cast_remaining>0.0)==is_monje and (a.class_soul_visual_remaining>0.0)==(not is_monje))
		ticks(12)
		var start:Vector3=a.hero.position
		ticks(10,Vector3.RIGHT)
		if is_monje:assert(a.hero.position.distance_to(start)<0.00001)
		else:
			assert(a.hero.position.distance_to(start)>0.05 and a.class_soul_visual_remaining==0.0,"Non-Monje visual interferes with normal navigation")
		ticks(100)
		assert(a.soul_cast_remaining==0.0 and a.class_soul_visual_remaining==0.0 and not a.combo_pose_locked() and a.cooldown==0.0)
		tested.append({"key":OS.get_keycode_string(entry[0]),"cost":entry[1],"original_monk_lock":is_monje,"navigation_cosmetic":not is_monje})
	all_runtime[str(class_id)].merge(seen,true)
	soul_rows[str(class_id)]={"all_three_keys":tested,"retained_cast_duration":0.92}

func run()->void:
	root.size=Vector2i(1280,720)
	store="user://all_slots_qa_%d_%d.cfg"%[OS.get_process_id(),Time.get_ticks_msec()]
	await fresh(MONJE)
	assert(controller.get_class_choices().size()==5 and controller.get_slot_choices().size()==18)
	check_resolver_catalogue()
	for class_id:int in PICKS:
		var baseline:=await mobility_route(class_id,false)
		for slot:String in PICKS[class_id]:
			assert(controller.assign(class_id,slot,PICKS[class_id][slot]))
		var assigned:=await mobility_route(class_id,true)
		compare_route(baseline,assigned,class_id)
		await action_route(class_id)
		await guard_route(class_id)
		await soul_route(class_id)
		assert(all_runtime[str(class_id)].size()==18,"Not all slots actually played for class "+str(class_id))
		print("ALL SLOTS: ",class_id," / ",all_runtime[str(class_id)].keys())
	await fresh(MONJE)
	for class_id:int in PICKS:
		for slot:String in PICKS[class_id]:
			assert(controller.get_assignment(class_id,slot)==PICKS[class_id][slot])
	for class_id in [0,1,2,5,6,7]:
		for slot in controller.get_slot_choices():assert(controller.get_assignment(class_id,slot.id).is_empty())
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(store))==OK)
	var folder:=ProjectSettings.globalize_path("res://design/animation-lab/matrix-gameplay-capture/pilot-final/assignments")
	DirAccess.make_dir_recursive_absolute(folder)
	var file:=FileAccess.open(folder.path_join("qa-todos-los-slots.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"slots":18,"classes_tested":[MONJE,IMPULSO],"catalogue_and_logical_resolvers":resolver_rows,"actual_runtime":all_runtime,"physical_ab":physics_rows,"guard":guard_rows,"soul":soul_rows,"isolated_persistence":true},"  "))
	file.close()
	print("ALL SLOTS PASS: ",resolver_rows.size()," resolver combinations, 36 live class-slot checks, natural guard feedback, all soul keys, equal mobility physics")
	quit(0)
