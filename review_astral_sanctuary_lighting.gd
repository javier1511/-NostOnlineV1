extends SceneTree
## A/B lighting-only review of the real Sanctuary scene. The lighting profile
## can be removed from the same instance and the original resources restored.
const VIEW := preload("res://arcade_view.tscn")
const LIGHTING := preload("res://astral_sanctuary_lighting.gd")
const GRAPHICS := preload("res://desktop_graphics.gd")
const OUT := "res://design/animation-lab/isometric-pilot/astral-lighting/"

var capture := false
var view: Node
var arena: Node3D
var out := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	capture=OS.get_cmdline_user_args().has("--capture")
	# Tiny non-focusable window only supplies the real GPU context. The game
	# under test lives in its own offscreen viewport, not on the user's display.
	root.size=Vector2i(96,96) if capture else Vector2i(1280,720)
	if capture:
		root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
		root.borderless=true
		root.set_flag(Window.FLAG_NO_FOCUS,true)
	out=ProjectSettings.globalize_path(OUT)
	if capture:
		assert(DirAccess.make_dir_recursive_absolute(out)==OK)
	view=VIEW.instantiate()
	root.add_child(view)
	if capture:
		view.hide()
		view.set_process(false)
		view.buffer.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await process_frame
	arena=view.arena
	arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	arena.anim.play("Idle")
	arena.anim.advance(0.0)
	arena.anim.seek(0.43,true)
	var graphics = view.desktop_graphics if view.desktop_graphics!=null else GRAPHICS.new()
	if view.desktop_graphics==null:
		graphics.setup(false)
	var advanced := LIGHTING.is_advanced()
	var method:=String(RenderingServer.get_current_rendering_method())
	var initial_camera:Transform3D=arena.camera.global_transform
	var initial_camera_size:float=arena.camera.size
	var initial_hero:Vector3=arena.hero.position
	var records: Array[Dictionary]=[]
	if capture and OS.get_cmdline_user_args().has("--probe-shadow"):
		await _probe_shadow_modes(graphics)
		quit(0)
		return
	for preset in range(3):
		assert(graphics.choose(preset,false))
		if view.desktop_graphics!=null:
			view._apply_desktop_graphics()
			# After production integration the view captures the genuine
			# pre-profile lighting for F9/legacy restoration. Reuse that
			# actual state rather than synthesizing an approximation.
			_unapply_live_profile()
		else:
			graphics.apply(view.buffer,view.art_environment,view.art_sun)
		view.buffer.size=graphics.render_size(Vector2(1280,720))
		var baseline:=LIGHTING.snapshot(arena,view.art_environment,view.art_sun,view.art_fill)
		assert(baseline.local.is_empty())
		var before:Image
		if capture:
			before=await _frame()
		var viewport_size:Vector2i=view.buffer.size
		var msaa:int=view.buffer.msaa_3d
		var local:=LIGHTING.apply(arena,view.art_environment,view.art_sun,view.art_fill,preset)
		assert(LIGHTING.apply(arena,view.art_environment,view.art_sun,view.art_fill,preset)==local,"Profile must be idempotent")
		assert(local.get_child_count()==LIGHTING.ACCENTS.size())
		var count:=0
		for lamp in local.get_children():
			assert(lamp is OmniLight3D and not lamp.shadow_enabled and lamp.omni_range<=3.25)
			if lamp.visible: count+=1
		assert(count==LIGHTING.active_local_limit(preset,advanced))
		assert(view.art_environment.ssao_enabled==(advanced and preset>0))
		assert(view.art_environment.glow_enabled==(advanced and preset>0))
		assert(view.art_environment.fog_enabled==(advanced and preset>0))
		assert(not view.art_environment.volumetric_fog_enabled)
		assert(view.art_environment.tonemap_mode==(Environment.TONE_MAPPER_AGX if advanced else Environment.TONE_MAPPER_LINEAR))
		assert(view.art_sun.shadow_enabled and not view.art_fill.shadow_enabled)
		assert(view.buffer.size==viewport_size and view.buffer.msaa_3d==msaa,"Profile touched the quality manager")
		assert(arena.camera.global_transform.is_equal_approx(initial_camera) and is_equal_approx(arena.camera.size,initial_camera_size))
		assert(arena.hero.position==initial_hero)
		var record:Dictionary={"renderer":method,"preset":preset,"local_lights":count,"ao":view.art_environment.ssao_enabled,"glow":view.art_environment.glow_enabled,"fog":view.art_environment.fog_enabled,"camera_size":initial_camera_size,"viewport_size":str(viewport_size),"shadow_normal_bias":view.art_sun.shadow_normal_bias}
		if capture:
			var after:=await _frame()
			var tag:="%s-%d"%[method,preset]
			assert(before.save_png(out.path_join(tag+"-actual.png"))==OK)
			assert(after.save_png(out.path_join(tag+"-astral.png"))==OK)
			var stats_before:=_stats(before)
			var stats_after:=_stats(after)
			var change:=_difference(before,after)
			assert(change>0.006,"No measurable lighting change in the real viewport")
			assert(float(stats_after.mean)>0.15 and float(stats_after.mean)<0.75 and float(stats_after.clipped_white)<0.05,"Unusable exposure")
			record.actual=tag+"-actual.png"
			record.astral=tag+"-astral.png"
			record.baseline_luma=stats_before
			record.astral_luma=stats_after
			record.mean_pixel_change=change
			if preset==1:
				# Separate the local-light contribution from the global color
				# grade. The true pool around the crystal and the warm lantern
				# must appear in pixels, not just in node properties.
				local.hide()
				var no_local:=await _frame()
				local.show()
				assert(no_local.save_png(out.path_join(tag+"-sin-pozos.png"))==OK)
				var crystal_screen:Vector2=arena.camera.unproject_position(Vector3(0,0.25,-3))
				var amber_screen:Vector2=arena.camera.unproject_position(Vector3(-5,0.25,-1.8))
				var crystal_delta:=_region_difference(after,no_local,crystal_screen,64)
				var lantern_delta:=_region_difference(after,no_local,amber_screen,64)
				assert(crystal_delta>0.008,"The crystal does not cast a visible pool of light")
				if advanced:assert(lantern_delta>0.008,"Warm lantern does not cast a visible pool of light")
				record.pool_crystal_delta=crystal_delta
				record.pool_lantern_delta=lantern_delta
				record.without_local_accents=tag+"-sin-pozos.png"
				# Inspect a shadow-only A/B as well; it is intentionally recorded
				# separately from the full tonal/local-light change.
				view.art_sun.shadow_enabled=false
				var shadowless:=await _frame()
				view.art_sun.shadow_enabled=true
				assert(shadowless.save_png(out.path_join(tag+"-sin-sombra.png"))==OK)
				record.shadow_delta=_difference(after,shadowless)
				record.without_directional_shadow=tag+"-sin-sombra.png"
		LIGHTING.restore(arena,view.art_environment,view.art_sun,view.art_fill,baseline)
		var restored:=LIGHTING.snapshot(arena,view.art_environment,view.art_sun,view.art_fill)
		if restored!=baseline:
			for group in ["environment","sun","fill"]:
				for key in baseline[group]:
					if restored[group][key]!=baseline[group][key]:
						print("RESTORE DIFF ",group," ",key,": ",baseline[group][key]," -> ",restored[group][key])
		assert(restored==baseline,"A/B did not restore the exact profile")
		assert(not is_instance_valid(arena.get_node_or_null(LIGHTING.ROOT_NAME)))
		record.restored=true
		records.append(record)
		print("ASTRAL PROFILE ",method," ",preset," | ",count," local accents | restored exact values")
	# Test a switch directly between already-installed F9 profiles; only the
	# active light budget changes, and the same scene instance is retained.
	var before_switch:=LIGHTING.snapshot(arena,view.art_environment,view.art_sun,view.art_fill)
	var first:=LIGHTING.apply(arena,view.art_environment,view.art_sun,view.art_fill,0)
	assert(first==LIGHTING.apply(arena,view.art_environment,view.art_sun,view.art_fill,2))
	assert(first.get_child_count()==4)
	LIGHTING.restore(arena,view.art_environment,view.art_sun,view.art_fill,before_switch)
	if capture:
		# Second composition from the normal game camera in the echo garden,
		# not a separate test world. The same transform is used for both images.
		arena.hero.position=Vector3(6.25,0,28.60)
		arena.camera.position=arena.hero.position+arena.CAMERA_OFFSET
		view._update_ground_shadow()
		graphics.choose(2,false)
		if view.desktop_graphics!=null:
			view._apply_desktop_graphics()
			_unapply_live_profile()
		view.buffer.size=graphics.render_size(Vector2(1280,720))
		var garden_snapshot:=LIGHTING.snapshot(arena,view.art_environment,view.art_sun,view.art_fill)
		var garden_camera:Transform3D=arena.camera.global_transform
		var garden_actual:=await _frame()
		LIGHTING.apply(arena,view.art_environment,view.art_sun,view.art_fill,2)
		var garden_astral:=await _frame()
		assert(garden_camera.is_equal_approx(arena.camera.global_transform))
		var garden_tag:=method+"-garden"
		assert(garden_actual.save_png(out.path_join(garden_tag+"-actual.png"))==OK)
		assert(garden_astral.save_png(out.path_join(garden_tag+"-astral.png"))==OK)
		records.append({"renderer":method,"scene":"echo_garden","camera_size":arena.camera.size,"actual":garden_tag+"-actual.png","astral":garden_tag+"-astral.png","baseline_luma":_stats(garden_actual),"astral_luma":_stats(garden_astral),"mean_pixel_change":_difference(garden_actual,garden_astral)})
		LIGHTING.restore(arena,view.art_environment,view.art_sun,view.art_fill,garden_snapshot)
		assert(LIGHTING.snapshot(arena,view.art_environment,view.art_sun,view.art_fill)==garden_snapshot)
		var report:=FileAccess.open(out.path_join(method+"-audit.json"),FileAccess.WRITE)
		assert(report!=null)
		report.store_string(JSON.stringify({"renderer":method,"gpu":RenderingServer.get_video_adapter_name(),"comparisons":records,"scope":"Same real camera and scene with identical game state; light profile only, reversible. No added passes outside the preset's allowed effects."},"  "))
		report.close()
	print("ASTRAL LIGHTING QA PASS | ",method," | three preset budgets | exact A/B restoration | scene and camera unchanged | ",records.size()," comparisons")
	quit(0)

func _unapply_live_profile() -> void:
	if not is_instance_valid(arena.get_node_or_null(LIGHTING.ROOT_NAME)):
		return
	var actual:Dictionary=view.lighting_baseline
	assert(not actual.is_empty(),"The integrated view must expose its reversible prior profile")
	LIGHTING.restore(arena,view.art_environment,view.art_sun,view.art_fill,actual)
	view.lighting_baseline.clear()

func _probe_shadow_modes(graphics) -> void:
	# Diagnose renderer behavior without altering production or persistent
	# settings. The reference frame has the same lighting but no sun shadows.
	graphics.choose(1,false)
	if view.desktop_graphics!=null:
		view._apply_desktop_graphics()
		_unapply_live_profile()
	view.buffer.size=Vector2i(1280,720)
	LIGHTING.apply(arena,view.art_environment,view.art_sun,view.art_fill,1)
	var sun:DirectionalLight3D=view.art_sun
	sun.shadow_enabled=false
	var reference:=await _frame()
	assert(reference.save_png(out.path_join("shadow-probe-reference.png"))==OK)
	sun.shadow_enabled=true
	var choices: Array = [
		["orthogonal",0,27.5,0.0,0.065,0.48,RenderingServer.SHADOW_QUALITY_SOFT_ULTRA],
		["orthogonal-wide",0,50.0,0.0,0.015,0.10,RenderingServer.SHADOW_QUALITY_SOFT_ULTRA],
		["two-splits",1,36.0,0.0,0.025,0.15,RenderingServer.SHADOW_QUALITY_SOFT_ULTRA],
		["four-splits",2,36.0,0.0,0.025,0.15,RenderingServer.SHADOW_QUALITY_SOFT_ULTRA],
		["four-wide",2,60.0,0.0,0.015,0.10,RenderingServer.SHADOW_QUALITY_SOFT_ULTRA],
		["hard-orthogonal",0,36.0,0.0,0.015,0.12,RenderingServer.SHADOW_QUALITY_HARD],
		["hard-two",1,36.0,0.0,0.015,0.12,RenderingServer.SHADOW_QUALITY_HARD],
		["angular-orthogonal",0,35.0,0.32,0.065,0.48,RenderingServer.SHADOW_QUALITY_SOFT_ULTRA],
		["angular-two",1,36.0,0.32,0.065,0.48,RenderingServer.SHADOW_QUALITY_SOFT_ULTRA],
		["angular-four",2,50.0,0.32,0.065,0.48,RenderingServer.SHADOW_QUALITY_SOFT_ULTRA]
	]
	var results: Array[Dictionary]=[]
	for row in choices:
		sun.directional_shadow_mode=row[1]
		sun.directional_shadow_max_distance=row[2]
		sun.light_angular_distance=row[3]
		sun.shadow_bias=row[4]
		sun.shadow_normal_bias=row[5]
		sun.directional_shadow_split_1=0.30
		sun.directional_shadow_split_2=0.55
		sun.directional_shadow_split_3=0.78
		sun.directional_shadow_blend_splits=true
		sun.directional_shadow_fade_start=0.92
		RenderingServer.directional_soft_shadow_filter_set_quality(row[6])
		var img:=await _frame()
		assert(img.save_png(out.path_join("shadow-probe-"+row[0]+".png"))==OK)
		var delta:=_difference(reference,img)
		results.append({"name":row[0],"mode":row[1],"distance":row[2],"angular":row[3],"bias":row[4],"normal_bias":row[5],"filter":row[6],"pixel_delta":delta})
		print("SHADOW PROBE ",row[0]," | ",delta)
	var report:=FileAccess.open(out.path_join("shadow-probe-audit.json"),FileAccess.WRITE)
	assert(report!=null)
	report.store_string(JSON.stringify(results,"  "))
	report.close()

func _frame() -> Image:
	for i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	return view.buffer.get_texture().get_image()

func _stats(image: Image) -> Dictionary:
	var n:=0
	var mean:=0.0
	var dark:=0
	var bright:=0
	for y in range(0,image.get_height(),4):
		for x in range(0,image.get_width(),4):
			var c:=image.get_pixel(x,y)
			var yv:=c.r*0.2126+c.g*0.7152+c.b*0.0722
			mean+=yv
			if yv<0.05:dark+=1
			if yv>0.97:bright+=1
			n+=1
	return {"mean":mean/n,"clipped_dark":float(dark)/n,"clipped_white":float(bright)/n}

func _difference(first:Image,second:Image) -> float:
	assert(first.get_size()==second.get_size())
	var sum:=0.0
	var n:=0
	for y in range(0,first.get_height(),4):
		for x in range(0,first.get_width(),4):
			var a:=first.get_pixel(x,y)
			var b:=second.get_pixel(x,y)
			sum+=(absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b))/3.0
			n+=1
	return sum/n

func _region_difference(first:Image,second:Image,center:Vector2,radius:int) -> float:
	var sum:=0.0
	var n:=0
	for y in range(maxi(0,roundi(center.y)-radius),mini(first.get_height(),roundi(center.y)+radius),3):
		for x in range(maxi(0,roundi(center.x)-radius),mini(first.get_width(),roundi(center.x)+radius),3):
			if Vector2(x,y).distance_to(center)>radius:continue
			var a:=first.get_pixel(x,y)
			var b:=second.get_pixel(x,y)
			sum+=(absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b))/3.0
			n+=1
	return sum/maxi(n,1)
