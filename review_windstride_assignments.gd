extends SceneTree
## Independent catalogue and runtime assignment QA. Geometry-level assertions
## complement review_windstride_movement.gd, the author's rig tests.
const VIEW=preload("res://arcade_view.tscn")
const BANK=preload("res://original_animation_bank.gd")
const ASSIGNMENTS=preload("res://class_motion_assignments.gd")
const DT:=1.0/60.0
const PICKS:={"ground":"windstride_motion/run_breeze","glide":"windstride_motion/glide_drift","sprint":"windstride_motion/sprint_comet"}
const SOURCE:={"ground":"style/normal_original","glide":"style/glide","sprint":"style/sprint_original"}
var view:Node
var arena:Node
var controller:RefCounted
var profile:=""
var catalogue:Array[Dictionary]=[]
var lab_rows:Array[Dictionary]=[]
var runs:Array[Dictionary]=[]
var seen:Dictionary={}

func _initialize()->void:call_deferred("run")

func fresh(class_id:int)->void:
	if is_instance_valid(view):view.free()
	view=VIEW.instantiate();root.add_child(view)
	arena=view.arena;arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	controller=arena.motion_assignments
	controller.storage_path=profile;controller.load_assignments()
	assert(arena.switch_demo_class(class_id))
	arena._refresh_current_class_motion()
	arena.combo_audio.enabled=false

func distance(a:Variant,b:Variant)->float:
	if a is Quaternion and b is Quaternion:return 2.0*acos(clampf(absf(a.normalized().dot(b.normalized())),0.0,1.0))
	if a is Vector3 and b is Vector3:return a.distance_to(b)
	if a is float and b is float:return absf(a-b)
	return 0.0 if a==b else 1.0

func verify_motion(slot:String,id:String)->Dictionary:
	assert(controller.source_bank.has(id) and not arena.anim.has_animation(id))
	var clip:Animation=controller.source_bank[id]
	var original:Animation=controller.source_bank[SOURCE[slot]]
	assert(clip.loop_mode==Animation.LOOP_LINEAR and clip.length>0.2)
	assert(is_equal_approx(clip.length,original.length) and clip.get_track_count()>=30)
	var dynamic:=0
	var pose_delta:=0.0
	var distinct_delta:=0.0
	var seam_delta:=0.0
	for track in range(clip.get_track_count()):
		var n:=clip.track_get_key_count(track)
		if n==0:continue
		var first:Variant=clip.track_get_key_value(track,0)
		var final:Variant=clip.track_get_key_value(track,n-1)
		seam_delta=maxf(seam_delta,distance(first,final))
		var movement:=0.0
		for k in range(n):
			var v:Variant=clip.track_get_key_value(track,k)
			if v is Quaternion or v is Vector3:assert(v.is_finite())
			movement=maxf(movement,distance(first,v))
		if clip.track_get_type(track)==Animation.TYPE_ROTATION_3D:
			pose_delta=maxf(pose_delta,movement)
			if movement>deg_to_rad(3.0):dynamic+=1
			var t:=original.find_track(clip.track_get_path(track),Animation.TYPE_ROTATION_3D)
			if t<0 or original.track_get_key_count(t)==0:continue
			for phase in [0.13,0.28,0.42,0.59,0.77,0.90]:
				var lhs:Quaternion=clip.rotation_track_interpolate(track,clip.length*phase) if n>1 else first
				var rhs:Quaternion=original.rotation_track_interpolate(t,original.length*phase) if original.track_get_key_count(t)>1 else original.track_get_key_value(t,0)
				distinct_delta=maxf(distinct_delta,distance(lhs,rhs))
	assert(seam_delta<0.006,"Open loop "+id)
	assert(dynamic>=4 and pose_delta>deg_to_rad(10.0),"Static clip "+id)
	assert(distinct_delta>deg_to_rad(5.0),"Not a distinct candidate "+id)
	return {"slot":slot,"id":id,"label":BANK.label(id),"duration":clip.length,"loop":clip.loop_mode,"tracks":clip.get_track_count(),"dynamic_tracks":dynamic,"pose_delta_deg":rad_to_deg(pose_delta),"source_delta_deg":rad_to_deg(distinct_delta),"seam_rad_or_units":seam_delta}

func verify_alias(slot:String,id:String,base_id:String,alias_id:String)->Dictionary:
	assert(alias_id.begins_with("class_motion/") and arena.anim.has_animation(alias_id))
	var alias:Animation=arena.anim.get_animation(alias_id)
	var source:Animation=controller.source_bank[id]
	var base:Animation=arena.anim.get_animation(base_id)
	assert(String(alias.get_meta("motion_assignment_source",""))==id)
	assert(String(alias.get_meta("motion_assignment_slot",""))==slot)
	assert(String(alias.get_meta("motion_assignment_base",""))==base_id)
	assert(is_equal_approx(alias.length,base.length) and alias.loop_mode==base.loop_mode)
	assert(alias.get_track_count()==source.get_track_count())
	for t in range(source.get_track_count()):
		assert(alias.track_get_path(t)==source.track_get_path(t) and alias.track_get_type(t)==source.track_get_type(t))
		var n:=source.track_get_key_count(t)
		assert(n==alias.track_get_key_count(t))
		if n==0:continue
		for k in [0,int((n-1)/2),n-1]:
			assert(absf(alias.track_get_key_time(t,k)-source.track_get_key_time(t,k)*alias.length/source.length)<0.00001)
			assert(distance(alias.track_get_key_value(t,k),source.track_get_key_value(t,k))<0.002)
	return {"id":id,"slot":slot,"base":base_id,"alias":alias_id,"duration":alias.length,"loop":alias.loop_mode}

func check_catalogue()->void:
	var count:=0
	assert(controller.get_class_choices().size()==5 and controller.get_slot_choices().size()==18)
	for slot in controller.get_slot_choices():
		var ids:Array=controller.get_clip_choices(slot.id).map(func(x):return x.id)
		var actual:Array=ids.filter(func(x):return String(x).begins_with("windstride_motion/"))
		var expected:Array=[PICKS[slot.id]] if PICKS.has(slot.id) else []
		assert(actual==expected,"Incorrect slot offering "+String(slot.id))
		for id in actual:
			assert(BANK.is_candidate(id) and not BANK.label(id).is_empty())
			catalogue.append(verify_motion(slot.id,id));count+=1
	assert(count==3)

func check_lab()->void:
	view._open_animation_lab();await process_frame
	var lab:Control=view.animation_lab
	assert(is_instance_valid(lab) and not lab.player.has_animation_library("class_motion"))
	var shown:Dictionary={}
	for i in range(lab.list.item_count):
		var m:Variant=lab.list.get_item_metadata(i)
		if m is String or m is StringName:shown[String(m)]=true
	for id in PICKS.values():
		assert(shown.has(id) and lab.player.has_animation(id))
		lab.playing=false;lab.select_clip(id);lab._seek(0.21)
		assert(lab.selected_clip==id and lab.player.assigned_animation==id)
		lab._seek(0.68)
		assert(lab.player.assigned_animation==id and is_equal_approx(lab.phase,0.68))
		lab_rows.append({"id":id,"listed":true,"previewed":true,"phase":lab.phase})
	view._close_animation_lab();await process_frame

func tick(direction:Vector3,running:bool,vertical:float)->void:
	arena.update_guard(false,DT);arena.advance_combo(DT)
	arena.step_mobility(DT,direction,running,vertical);arena.anim.advance(DT)
	arena.energy=minf(100.0,arena.energy+8.0*DT);arena.cooldown=maxf(0.0,arena.cooldown-DT)
	var anim_id:String=arena.anim.assigned_animation
	if not anim_id.begins_with("class_motion/"):return
	var clip:Animation=arena.anim.get_animation(anim_id)
	var slot:String=clip.get_meta("motion_assignment_slot","")
	var id:String=clip.get_meta("motion_assignment_source","")
	assert(PICKS.has(slot) and PICKS[slot]==id)
	if not seen.has(slot):seen[slot]=verify_alias(slot,id,String(clip.get_meta("motion_assignment_base","")),anim_id)

func route(class_id:int,custom:bool)->Array[Dictionary]:
	fresh(class_id);seen={}
	arena.hero.position=Vector3(-25,0,28)
	var trace:Array[Dictionary]=[]
	for i in range(680):
		var direction:=Vector3.ZERO;var running:=false;var descend:=0.0
		if i>=20 and i<105:direction=Vector3.FORWARD
		elif i>=105 and i<220:direction=Vector3.FORWARD;running=true
		elif i==306:arena.set_flight(true)
		elif i>=365 and i<415:direction=Vector3.RIGHT
		elif i>=415 and i<480:direction=Vector3.RIGHT;running=true
		elif i>=480 and i<530:direction=Vector3.FORWARD
		elif i==530:arena.set_flight(false)
		elif i>530 and i<590:descend=-1.0
		tick(direction,running,descend)
		trace.append({"position":arena.hero.position,"speed":arena.actual_horizontal_speed,"height":arena.flight_height,"logical":arena.last_clip,"flying":arena.flying})
	if custom:
		for slot in PICKS:assert(seen.has(slot),"Missing live assignment: "+slot)
	else:assert(seen.is_empty())
	assert(arena.last_clip=="Idle" and not arena.flying)
	return trace

func compare(a:Array[Dictionary],b:Array[Dictionary])->Dictionary:
	assert(a.size()==b.size())
	var pos:=0.0;var speed:=0.0;var height:=0.0
	for i in range(a.size()):
		assert(a[i].logical==b[i].logical and a[i].flying==b[i].flying)
		pos=maxf(pos,a[i].position.distance_to(b[i].position))
		speed=maxf(speed,absf(a[i].speed-b[i].speed))
		height=maxf(height,absf(a[i].height-b[i].height))
	assert(pos<0.00001 and speed<0.00001 and height<0.00001)
	return {"ticks":a.size(),"position_delta_m":pos,"speed_delta_m_s":speed,"height_delta_m":height}

func run()->void:
	root.size=Vector2i(1280,720)
	profile="user://windstride_qa_%d_%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	var before:=FileAccess.get_sha256(ASSIGNMENTS.DEFAULT_PATH) if FileAccess.file_exists(ASSIGNMENTS.DEFAULT_PATH) else ""
	fresh(3);check_catalogue();await check_lab()
	for class_id in range(3,8):
		var baseline:=route(class_id,false)
		for slot in PICKS:
			for wrong in controller.get_slot_choices():
				if wrong.id!=slot:assert(not controller.assign(class_id,wrong.id,PICKS[slot]))
			assert(controller.assign(class_id,slot,PICKS[slot]))
		var assigned:=route(class_id,true)
		var physical:=compare(baseline,assigned)
		runs.append({"class_id":class_id,"class":arena.active_class_name,"runtime":seen.duplicate(true),"physics":physical})
		print("WINDSTRIDE LIVE | ",arena.active_class_name," | 3 overrides | identical 680 ticks")
	fresh(3)
	for class_id in range(3,8):
		for slot in controller.get_slot_choices():assert(controller.get_assignment(class_id,slot.id)==PICKS.get(slot.id,""))
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))==OK)
	var after:=FileAccess.get_sha256(ASSIGNMENTS.DEFAULT_PATH) if FileAccess.file_exists(ASSIGNMENTS.DEFAULT_PATH) else ""
	assert(before==after,"Actual preference file changed")
	var out:=ProjectSettings.globalize_path("res://design/animation-lab/windstride-movement")
	DirAccess.make_dir_recursive_absolute(out)
	var f:=FileAccess.open(out.path_join("qa-assignments-roster5.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"catalogue":catalogue,"public_lab":lab_rows,"classes":5,"live_slots":15,"physics_identical":true,"profile_untouched":true,"routes":runs},"  "));f.close()
	print("WINDSTRIDE ASSIGNMENTS PASS | 3 catalogue clips, five active classes, 15 real playback slots, 3400 identical route ticks, real profile untouched")
	quit(0)
