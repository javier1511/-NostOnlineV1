extends SceneTree
## Native real-scene shadow diagnosis and A/B for the next lighting pass.
## No user graphics preferences are saved. The visible window is non-focusable.
const VIEW := preload("res://arcade_view.tscn")
const PROFILE := preload("res://astral_sanctuary_lighting.gd")
const OUT := "res://design/animation-lab/astral-lighting-v3/"
var view: Node
var arena: Node3D
var out := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size=Vector2i(96,96)
	root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
	root.borderless=true
	root.set_flag(Window.FLAG_NO_FOCUS,true)
	out=ProjectSettings.globalize_path(OUT)
	assert(DirAccess.make_dir_recursive_absolute(out)==OK)
	view=VIEW.instantiate()
	root.add_child(view)
	view.hide()
	view.set_process(false)
	view.buffer.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await process_frame
	arena=view.arena
	arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	arena.anim.play("Idle");arena.anim.advance(0.0);arena.anim.seek(0.43,true)
	view.desktop_graphics.choose(1,false)
	view._apply_desktop_graphics()
	view.buffer.size=Vector2i(1280,720)
	if OS.get_cmdline_user_args().has("--diagnose"):
		await _diagnose()
	else:
		await _compare()
	quit(0)

func _ground_casters() -> Array[Dictionary]:
	var rows:Array[Dictionary]=[]
	for child in arena.get_children():
		var is_floor:=false
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var dimensions:Vector3=child.mesh.size
			is_floor=dimensions.x>=3.8 and dimensions.z>=3.8 and dimensions.y<0.5
		elif child is MultiMeshInstance3D and String(child.name).begins_with("StoneTileZone"):
			is_floor=true
		if is_floor:
			rows.append({"node":child,"original":child.cast_shadow,"visible":child.is_visible_in_tree()})
	return rows

func _diagnose() -> void:
	var floors:=_ground_casters()
	var visible_floors:=0
	for row in floors:
		if row.visible:
			visible_floors+=1
			print("VISIBLE FLOOR CASTER ",row.node.name," | cast=",row.original)
	print("GROUND CASTER SOURCE COUNT ",floors.size()," | visible ",visible_floors)
	var sun:DirectionalLight3D=view.art_sun
	sun.shadow_enabled=false
	var reference:=await _frame()
	assert(reference.save_png(out.path_join("shadow-reference.png"))==OK)
	sun.shadow_enabled=true
	var cases:Array=[
		["v2",false,0,27.5,0.065,0.48,RenderingServer.SHADOW_QUALITY_SOFT_ULTRA],
		["old-hard-two",false,1,36.0,0.015,0.12,RenderingServer.SHADOW_QUALITY_HARD],
		["floor-off-hard-two",true,1,36.0,0.015,0.12,RenderingServer.SHADOW_QUALITY_HARD],
		["floor-off-soft-two",true,1,36.0,0.025,0.15,RenderingServer.SHADOW_QUALITY_SOFT_ULTRA],
		["floor-off-two-biased",true,1,36.0,0.065,0.48,RenderingServer.SHADOW_QUALITY_SOFT_ULTRA],
		["floor-off-wide-orthogonal",true,0,50.0,0.025,0.15,RenderingServer.SHADOW_QUALITY_SOFT_ULTRA],
		["floor-off-four",true,2,50.0,0.025,0.15,RenderingServer.SHADOW_QUALITY_SOFT_ULTRA]
	]
	if OS.get_cmdline_user_args().has("--filter-probe"):
		cases=[
			["base-off-hard",2,1,36.0,0.015,0.12,RenderingServer.SHADOW_QUALITY_HARD],
			["base-off-low",2,1,36.0,0.015,0.12,RenderingServer.SHADOW_QUALITY_SOFT_LOW],
			["base-off-medium",2,1,36.0,0.015,0.12,RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM],
			["base-off-high",2,1,36.0,0.015,0.12,RenderingServer.SHADOW_QUALITY_SOFT_HIGH],
			["base-off-ultra",2,1,36.0,0.015,0.12,RenderingServer.SHADOW_QUALITY_SOFT_ULTRA],
			["base-off-soft-close",2,1,32.0,0.015,0.08,RenderingServer.SHADOW_QUALITY_SOFT_LOW]
		]
	var results:Array[Dictionary]=[]
	for row in cases:
		for floor in floors:
			var disabled:bool=bool(row[1]) and (row[1]!=2 or floor.visible)
			floor.node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if disabled else floor.original
		sun.directional_shadow_mode=row[2]
		sun.directional_shadow_max_distance=row[3]
		sun.shadow_bias=row[4];sun.shadow_normal_bias=row[5]
		sun.light_angular_distance=0.0
		sun.directional_shadow_split_1=0.30;sun.directional_shadow_split_2=0.55;sun.directional_shadow_split_3=0.78
		sun.directional_shadow_blend_splits=true
		RenderingServer.directional_soft_shadow_filter_set_quality(row[6])
		var img:=await _frame()
		var filename:="shadow-"+String(row[0])+".png"
		assert(img.save_png(out.path_join(filename))==OK)
		var delta:=_difference(reference,img)
		results.append({"variant":row[0],"ground_casters_disabled":row[1],"mode":row[2],"distance":row[3],"bias":row[4],"normal_bias":row[5],"filter":row[6],"delta":delta,"file":filename})
		print("SHADOW FLOOR DIAG ",row[0]," | delta ",delta)
	for floor in floors:floor.node.cast_shadow=floor.original
	var report:=FileAccess.open(out.path_join("shadow-diagnosis.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify({"floor_casters":floors.size(),"visible_floors":visible_floors,"variants":results},"  "));report.close()

func _compare() -> void:
	# The genuine previous profile is archived as source, not an edited
	# image. Both variants will use this same current arena and camera.
	var old:=GDScript.new()
	old.source_code=FileAccess.get_file_as_string(out.path_join("profile-v2.gd.txt"))
	assert(old.reload()==OK)
	var method:=String(RenderingServer.get_current_rendering_method())
	var advanced:=PROFILE.is_advanced()
	var preferences_before:=_prefs()
	var records:Array[Dictionary]=[]
	for preset in range(3):
		await _comparison_at(old,preset,"plaza",records)
	# A second genuine location in the expanded garden and its new props.
	# Move only the isolated QA scene, never the user's active game.
	arena.hero.position=Vector3(6.25,0,28.60)
	arena.camera.position=arena.hero.position+arena.CAMERA_OFFSET
	view._update_ground_shadow()
	await _comparison_at(old,2,"jardin",records)
	assert(_prefs()==preferences_before)
	var report:=FileAccess.open(out.path_join(method+"-v3-audit.json"),FileAccess.WRITE)
	assert(report!=null)
	report.store_string(JSON.stringify({"renderer":method,"gpu":RenderingServer.get_video_adapter_name(),"advanced":advanced,"preferences_unchanged":true,"lighting_only_same_geometry":true,"comparisons":records,"scope":"Genuine archived V2 profile vs V3 on the identical current scene. Performance samples are frame-loop times under the current system load, not a controlled standalone GPU benchmark."},"  "))
	report.close()
	print("ASTRAL V3 NATIVE PASS | ",method," | ",records.size()," A/B pairs | real cast delta | no changes to user prefs")

func _comparison_at(old:GDScript,preset:int,location:String,records:Array[Dictionary]) -> void:
	var graphics=view.desktop_graphics
	graphics.choose(preset,false)
	view._apply_desktop_graphics()
	# The integrated wrapper already installs V3. Restore its genuine
	# baseline so both profile implementations start from an identical state.
	assert(not view.lighting_baseline.is_empty())
	PROFILE.restore(arena,view.art_environment,view.art_sun,view.art_fill,view.lighting_baseline)
	view.lighting_baseline.clear()
	view.buffer.size=graphics.render_size(Vector2(1280,720))
	var base:=PROFILE.snapshot(arena,view.art_environment,view.art_sun,view.art_fill)
	assert(base.local.is_empty() and base.base_casters.size()==1)
	for value in base.base_casters.values():assert(value==GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	var camera:Transform3D=arena.camera.global_transform
	var hero:Vector3=arena.hero.position
	var before_old:Dictionary=old.snapshot(arena,view.art_environment,view.art_sun,view.art_fill)
	old.apply(arena,view.art_environment,view.art_sun,view.art_fill,preset)
	var before:=await _frame()
	var timing_before:Dictionary=await _timing(28) if preset==1 and location=="plaza" else {}
	old.restore(arena,view.art_environment,view.art_sun,view.art_fill,before_old)
	assert(PROFILE.snapshot(arena,view.art_environment,view.art_sun,view.art_fill)==base)
	var local:=PROFILE.apply(arena,view.art_environment,view.art_sun,view.art_fill,preset)
	assert(PROFILE.apply(arena,view.art_environment,view.art_sun,view.art_fill,preset)==local)
	assert(PROFILE.snapshot(arena,view.art_environment,view.art_sun,view.art_fill).base_casters.values()[0]==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert(local.get_child_count()==PROFILE.ACCENTS.size() and PROFILE.ACCENTS.size()==4)
	var lit:=0
	for lamp in local.get_children():
		if lamp.visible:lit+=1
	assert(lit==PROFILE.active_local_limit(preset,PROFILE.is_advanced()))
	assert(arena.camera.global_transform.is_equal_approx(camera) and arena.hero.position==hero)
	assert(view.buffer.size==graphics.render_size(Vector2(1280,720)) and view.buffer.msaa_3d==graphics.PROFILES[preset].msaa)
	var after:=await _frame()
	var timing_after:Dictionary=await _timing(28) if preset==1 and location=="plaza" else {}
	var tag:="%s-%s-%d"%[graphics.renderer,location,preset]
	assert(before.save_png(out.path_join(tag+"-v2.png"))==OK)
	assert(after.save_png(out.path_join(tag+"-v3.png"))==OK)
	var tone_before:=_stats(before)
	var tone_after:=_stats(after)
	assert(float(tone_after.mean)>0.16 and float(tone_after.mean)<0.75 and float(tone_after.clipped_white)<0.035)
	# A physical shadow-only test: turn off just the native directional
	# shadows. No material/color change is included in this measurement.
	view.art_sun.shadow_enabled=false
	var shadowless:=await _frame()
	view.art_sun.shadow_enabled=true
	assert(shadowless.save_png(out.path_join(tag+"-v3-sin-sombra.png"))==OK)
	var shadow_delta:=_difference(after,shadowless)
	assert(shadow_delta>0.001,"The native directional shadows are not reaching this scene")
	var record:Dictionary={"location":location,"preset":preset,"local_lights":lit,"old":tag+"-v2.png","new":tag+"-v3.png","without_directional_shadow":tag+"-v3-sin-sombra.png","shadow_only_delta":shadow_delta,"old_luma":tone_before,"new_luma":tone_after,"mean_pixel_change":_difference(before,after),"timing_v2":timing_before,"timing_v3":timing_after,"base_only_caster_disabled":true}
	PROFILE.restore(arena,view.art_environment,view.art_sun,view.art_fill,base)
	assert(PROFILE.snapshot(arena,view.art_environment,view.art_sun,view.art_fill)==base,"Shadow caster/filter restoration failed")
	assert(not is_instance_valid(arena.get_node_or_null(PROFILE.ROOT_NAME)))
	record.restored=true
	records.append(record)
	print("ASTRAL V3 ",graphics.renderer," ",location," / ",preset," | cast shadow delta=",shadow_delta," | mean luma ",tone_before.mean," → ",tone_after.mean," | restored")

func _timing(frames:int)->Dictionary:
	var times:Array[float]=[]
	for i in range(frames):
		var t:=Time.get_ticks_usec()
		await process_frame
		await RenderingServer.frame_post_draw
		times.append(float(Time.get_ticks_usec()-t)/1000.0)
	times.sort()
	var total:=0.0
	for ms in times:total+=ms
	return {"frames":frames,"mean_ms":total/frames,"median_ms":times[frames/2],"p95_ms":times[clampi(ceili(frames*0.95)-1,0,frames-1)]}

func _prefs()->Dictionary:
	var d:Dictionary={}
	for path in ["user://desktop_graphics_v1.cfg","user://class_motion_assignments_v1.cfg","user://animation_lab_review.cfg"]:
		d[path]=FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
	return d

func _stats(img:Image)->Dictionary:
	var count:=0
	var sum:=0.0
	var white:=0
	var dark:=0
	for y in range(0,img.get_height(),4):
		for x in range(0,img.get_width(),4):
			var c:=img.get_pixel(x,y)
			var value:=0.2126*c.r+0.7152*c.g+0.0722*c.b
			sum+=value;count+=1
			if value>0.97:white+=1
			if value<0.05:dark+=1
	return {"mean":sum/count,"clipped_white":float(white)/count,"clipped_dark":float(dark)/count}

func _frame() -> Image:
	for i in range(4):await process_frame
	await RenderingServer.frame_post_draw
	return view.buffer.get_texture().get_image()

func _difference(a:Image,b:Image)->float:
	var n:=0
	var sum:=0.0
	for y in range(0,a.get_height(),4):
		for x in range(0,a.get_width(),4):
			var c:=a.get_pixel(x,y);var d:=b.get_pixel(x,y)
			sum+=(absf(c.r-d.r)+absf(c.g-d.g)+absf(c.b-d.b))/3.0;n+=1
	return sum/n
