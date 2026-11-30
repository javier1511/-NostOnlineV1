extends SceneTree
## Real traversal/animation/FX integration QA, independent of the FX author.
## Run headless for state coverage; add --capture after -- for native 3D frames.
const GAME = preload("res://arcade_view.tscn")
const ASSIGNMENTS = preload("res://class_motion_assignments.gd")
const GRAPHICS = preload("res://desktop_graphics.gd")
const SKILLS = preload("res://class_skill_loadout.gd")
const DT := 1.0/60.0
const RUNFAST := "style/runfast"
const FBX := "Meshy_AI_Monje_del_Eclipse_Rig_funcional_20261130_animated_mixamo_60fps_RunFast.fbx"
const OUT := "res://design/animation-lab/meshy-combat-v6-review/mobility/"

var view:Node
var arena:Node
var fx:Node
var capture:=false
var fx_only:=false
var out:=""
var profile:=""
var records:Array[Dictionary]=[]
var images:Array[String]=[]
var direction:=Vector3(0.10,0.0,0.995).normalized()

func _initialize()->void:
	call_deferred("run")

func preferences()->Dictionary:
	var state:Dictionary={}
	for path in [ASSIGNMENTS.DEFAULT_PATH,GRAPHICS.PATH,SKILLS.DEFAULT_PATH]:
		state[path]=FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
	return state

func fresh(class_id:int)->void:
	if is_instance_valid(view):view.free()
	view=GAME.instantiate()
	root.add_child(view)
	arena=view.arena
	arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	arena.motion_assignments.storage_path=profile
	arena.motion_assignments.load_assignments()
	assert(arena.switch_demo_class(class_id))
	arena._refresh_current_class_motion()
	arena.combo_audio.enabled=false
	arena.hero.position=Vector3(-2.2,0,-29)
	arena.camera.position=arena.hero.position+arena.CAMERA_OFFSET
	fx=arena.mobility_trail.get("cinematic_fx")
	assert(is_instance_valid(fx) and fx.has_method("debug_state"),"New cinematic FX missing from real gameplay")
	if capture:
		view.buffer.size=Vector2i(1280,720)
		view.buffer.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		if view.desktop_graphics!=null:
			view.desktop_graphics.choose(1,false)
			view._apply_desktop_graphics()
		view.buffer.size=Vector2i(1280,720)

func probe()->Dictionary:
	var state:Dictionary=fx.debug_state()
	state=state.duplicate(true)
	state["logical_clip"]=arena.last_clip
	state["played_clip"]=arena.anim.assigned_animation
	state["speed_m_s"]=arena.actual_horizontal_speed
	state["height_m"]=arena.flight_height-arena.ground_level
	state["flying"]=arena.flying
	return state

func tick(move:Vector3,running:bool,vertical:=0.0)->void:
	arena.update_guard(false,DT)
	arena.advance_combo(DT)
	arena.step_mobility(DT,move,running,vertical)
	arena.anim.advance(DT)
	arena.energy=minf(100.0,arena.energy+8.0*DT)
	arena.cooldown=maxf(0.0,arena.cooldown-DT)
	assert(arena.hero.position.is_finite() and is_finite(arena.actual_horizontal_speed))

func ticks(count:int,move:Vector3,running:bool,vertical:=0.0)->void:
	for i in range(count):tick(move,running,vertical)

func check_run_animation(fast:=false)->Dictionary:
	var player:AnimationPlayer=arena.anim
	assert(arena.last_clip in ["style/normal","style/sprint"],"Run state not reached")
	var played:Animation=player.get_animation(player.assigned_animation)
	assert(played!=null)
	if fast:
		assert(played.get_meta("meshy_source","")==FBX,"Real sprint did not play supplied Meshy RunFast")
		assert(played.get_meta("retargeted_blender",false) and int(played.get_meta("source_fps",0))==60)
	else:
		assert(String(played.get_meta("motion_assignment_source",player.assigned_animation))=="v4_monk_run_normal","WASD should use the natural Meshy run")
	assert(played.loop_mode==Animation.LOOP_LINEAR and played.length>0.2 and played.get_track_count()>=20)
	var dynamic:=0
	var seam:=0.0
	var finite:=0
	for t in range(played.get_track_count()):
		var n:=played.track_get_key_count(t)
		if n==0:continue
		var initial:Variant=played.track_get_key_value(t,0)
		var movement:=0.0
		for k in range(n):
			var value:Variant=played.track_get_key_value(t,k)
			if value is Quaternion:
				assert(value.is_finite() and absf(value.length()-1.0)<0.02)
				movement=maxf(movement,2.0*acos(clampf(absf(value.normalized().dot(initial.normalized())),0.0,1.0)))
				finite+=1
			elif value is Vector3:
				assert(value.is_finite())
				finite+=1
		if initial is Quaternion:
			var final:Quaternion=played.track_get_key_value(t,n-1)
			seam=maxf(seam,2.0*acos(clampf(absf(final.normalized().dot(initial.normalized())),0.0,1.0)))
			if movement>deg_to_rad(5):dynamic+=1
	assert(dynamic>=6,"Not enough independently moving bones in imported run")
	if fast:assert(seam<0.035,"Imported RunFast loop discontinuity")
	var ids:Array=arena.motion_assignments.get_clip_choices("ground").map(func(row):return row.id)
	assert(ids.has(RUNFAST),"RunFast missing from movement assignment catalogue")
	return {"played":player.assigned_animation,"source":String(played.get_meta("meshy_source",played.get_meta("motion_assignment_source",player.assigned_animation))),"duration_s":played.length,"loop_mode":played.loop_mode,"tracks":played.get_track_count(),"dynamic_bones":dynamic,"quaternion_seam_rad":seam,"finite_keys":finite,"selectable":true}

func check_fx(expected:int,logical:String)->Dictionary:
	var state:=probe()
	assert(String(state.logical_clip)==logical,"Expected %s, got %s"%[logical,state.logical_clip])
	assert(int(state.get("tier",-1))==expected,"Wrong FX tier: " + str(state))
	assert(int(state.get("mesh_count",0))>0,"Blender meshes absent")
	assert(state.has("active_ribbons") and state.has("active_waves") and state.has("active_motes"))
	var visible:Dictionary={}
	var actual_instances:=0
	for node in fx.find_children("*","MeshInstance3D",true,false):
		if not node.is_visible_in_tree():continue
		assert(node.mesh!=null and node.mesh.get_surface_count()>0 and node.material_override is ShaderMaterial)
		var kind:=String(node.get_meta("blender_mesh",""))
		assert(not kind.is_empty(),"FX mesh was not linked to the Blender asset")
		visible[kind]=int(visible.get(kind,0))+1
		actual_instances+=1
	state["visible_blender_instances"]=visible
	var dust:=int(state.get("active_dust",0))
	assert(actual_instances==int(state.active_ribbons)+int(state.active_waves)+int(state.active_motes)+dust)
	if expected>0:
		assert(actual_instances>0,"FX has no visible runtime elements")
		assert(visible.has(["","RunSlipstream","GlideStreamers","CometMantle"][expected]))
	else:
		assert(actual_instances==0,"FX did not clear at rest")
	return state

func screenshot(name:String)->void:
	if not capture:return
	# Read the live game's own 3D viewport, not the Windows desktop; the root
	# stays a tiny non-focusable window so a playing user is not interrupted.
	view.buffer.size=Vector2i(1280,720)
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var image:Image=view.buffer.get_texture().get_image()
	assert(not image.is_empty() and image.get_size()==Vector2i(1280,720))
	var path:=out.path_join(("preflight_" if fx_only else "")+String(RenderingServer.get_current_rendering_method())+"_"+name+".png")
	assert(image.save_png(path)==OK)
	images.append(path)

func route(class_id:int,with_images:bool)->Dictionary:
	fresh(class_id)
	ticks(40,Vector3.ZERO,false)
	var idle:=check_fx(0,"Idle")
	if with_images:await screenshot("00_reposo")
	ticks(100,direction,false)
	var run:=check_fx(1,"style/normal")
	var animation:Dictionary={} if fx_only else check_run_animation()
	assert(float(run.speed_m_s)>2.9 and float(run.speed_m_s)<3.5)
	if with_images:await screenshot("01_carrera_natural")
	ticks(70,direction,true)
	assert(arena.last_clip=="style/sprint" and arena.actual_horizontal_speed>8.5)
	var sprint_animation:Dictionary={} if fx_only else check_run_animation(true)
	if with_images:await screenshot("01b_sprint_RunFast")
	arena.set_flight(true)
	ticks(85,direction,false)
	var glide:=check_fx(2,"style/glide")
	assert(glide.flying and float(glide.height_m)>0.45 and float(glide.speed_m_s)<6.6)
	if with_images:await screenshot("02_planeo")
	ticks(54,direction,true)
	var boost:=check_fx(3,"style/boost")
	assert(boost.flying and float(boost.height_m)>0.10 and float(boost.speed_m_s)>13.0)
	assert(int(boost.active_motes)>int(glide.active_motes) and int(boost.active_waves)>int(glide.active_waves),"Aerial sprint must visibly intensify glide")
	if with_images:await screenshot("03_sprint_aereo")
	ticks(55,direction,false)
	assert(arena.last_clip=="style/glide" and int(probe().tier)==2,"Release Shift must restore glide")
	arena.set_flight(false)
	ticks(235,Vector3.ZERO,false,-1.0)
	var rest:=check_fx(0,"Idle")
	assert(not rest.flying and absf(float(rest.height_m))<0.05)
	var result:Dictionary={"class_id":class_id,"class_name":arena.active_class_name,"run_animation":animation,"sprint_animation":sprint_animation,"idle":idle,"run":run,"glide":glide,"boost":boost,"rest_after_landing":rest}
	print("MESHY MOBILITY | ",arena.active_class_name," | new run + tier 0/1/2/3/0 | ",animation)
	return result

func check_overrides()->Dictionary:
	fresh(3)
	var controller=arena.motion_assignments
	assert(not controller.assign(3,"ground","windstride_motion/run_breeze"),"Legacy non-Meshy option remains selectable")
	assert(controller.assign(3,"ground",RUNFAST),"Explicit Meshy override unavailable")
	ticks(100,direction,false)
	var overridden:=String(arena.anim.assigned_animation)
	assert(overridden in ["style/normal",RUNFAST] or overridden.begins_with("class_motion/"))
	assert(arena.anim.get_animation(overridden).get_meta("meshy_source","")==FBX)
	assert(controller.assign(3,"ground",""))
	ticks(50,direction,false)
	var restored:=check_run_animation()
	return {"previous_override_working":true,"alias":overridden,"reset_to_meshy":restored.played}

func run()->void:
	capture=OS.get_cmdline_user_args().has("--capture")
	fx_only=OS.get_cmdline_user_args().has("--fx-only")
	assert(not capture or DisplayServer.get_name()!="headless","Capture requires a native renderer")
	root.size=Vector2i(96,96) if capture else Vector2i(1280,720)
	if capture:
		root.borderless=true
		root.set_flag(Window.FLAG_NO_FOCUS,true)
		root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
	out=ProjectSettings.globalize_path(OUT)
	assert(DirAccess.make_dir_recursive_absolute(out)==OK)
	profile="user://meshy_mobility_qa_%d_%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	var before:=preferences()
	var classes:Array=[3] if capture or fx_only else [3,4,5,6,7]
	for class_id in classes:records.append(await route(class_id,capture))
	var overrides:Dictionary={} if fx_only else check_overrides()
	assert(before==preferences(),"Real user preferences were modified")
	if FileAccess.file_exists(profile):assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))==OK)
	var suffix:=("preflight-" if fx_only else "")+(String(RenderingServer.get_current_rendering_method()) if capture else "headless")
	var report:=FileAccess.open(out.path_join("qa-"+suffix+".json"),FileAccess.WRITE)
	assert(report!=null)
	report.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"tested_classes":classes,"records":records,"overrides":overrides,"preferences_unchanged":true,"native_frames":images},"  "))
	report.close()
	print("MESHY MOBILITY ","FX PREFLIGHT" if fx_only else "PASS"," | ",classes.size()," classes | real FX tiers | ",images.size()," native screenshots | preferences unchanged")
	quit(0)
