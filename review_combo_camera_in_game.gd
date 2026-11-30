extends SceneTree
## Integration audit for the real current arcade view at the two supported
## presentation resolutions. Render is optional and does not modify the game.
const VIEW=preload("res://arcade_view.tscn")
const CLOCK=preload("res://eclipse_combo.gd")
const FPS:=30
const OUT:="res://design/combate-boceto/focus-v4/"
var render:=false

func _initialize() -> void:
	call_deferred("review")

func press(view:Node,key:int) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=key
	e.pressed=true
	view._unhandled_key_input(e)

func focus_sequence_frames(arena:Node) -> int:
	# JJJ is now governed by the imported animation's actual logical length.
	# Allow the full sequence and hitstop to finish before the recovery audit.
	var seconds := 0.0
	for stage in range(3):
		seconds += arena.combo.light_duration_override if arena.combo.light_duration_override>0.0 else float(CLOCK.LIGHT_TOTALS[stage])
		seconds += CLOCK.HITSTOP_ACCENT if stage==2 else CLOCK.HITSTOP_LIGHT
	return maxi(100,ceili(seconds*FPS)+2)

func snapshot(name:String) -> void:
	if render:
		await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT+name+".png"))==OK)

func check_projected_envelopes(view:Node,target:Vector3) -> Dictionary:
	var a = view.arena
	var camera:Camera3D=a.camera
	var size:Vector2=camera.get_viewport().get_visible_rect().size
	var lo:=Vector2.ONE
	var hi:=Vector2.ZERO
	for actor in [a.hero.position,target]:
		for y in [0.0,1.80]:
			for x in [-0.42,0.42]:
				for z in [-0.42,0.42]:
					var projected:=camera.unproject_position(actor+Vector3(x,y,z))/size
					lo=Vector2(minf(lo.x,projected.x),minf(lo.y,projected.y))
					hi=Vector2(maxf(hi.x,projected.x),maxf(hi.y,projected.y))
	var viewport_box:=Rect2(view.display.global_position+lo*view.display.size,(hi-lo)*view.display.size)
	assert(lo.x>0.0 and hi.x<1.0 and lo.y>0.0 and hi.y<1.0,"Avatar or target clipped")
	assert(not viewport_box.intersects(view.hud_card.get_global_rect()),"Avatar/target envelope overlaps HUD")
	assert(not viewport_box.intersects(view.ui_help.get_global_rect()),"Avatar/target envelope overlaps instructions")
	var height:=absf((camera.unproject_position(a.hero.position)-camera.unproject_position(a.hero.position+Vector3.UP*1.8)).y)/size.y
	return {"lo":lo,"hi":hi,"height":height}

func review() -> void:
	render=OS.get_cmdline_user_args().has("--render-focus")
	if render:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for resolution in [Vector2i(1280,720),Vector2i(640,360)]:
		root.size=resolution
		var view:=VIEW.instantiate()
		root.add_child(view)
		await process_frame
		await process_frame
		var a=view.arena
		a.set_physics_process(false)
		a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var initial_basis:Basis=a.camera.global_basis
		for frame in range(6):
			a._physics_process(1.0/FPS)
			a.anim.advance(1.0/FPS)
		await snapshot("neutral_"+str(resolution.x))
		for key in [KEY_J,KEY_J,KEY_J]:
			press(view,key)
		var recorded:=false
		for frame in range(focus_sequence_frames(a)):
			a._physics_process(1.0/FPS)
			a.anim.advance(1.0/FPS)
			var target:Vector3=a.combo_target.node.position
			assert(a.camera.global_basis.is_equal_approx(initial_basis),"Camera orientation must never change")
			var metrics:=check_projected_envelopes(view,target)
			if a.practice_hits==3 and not recorded:
				recorded=true
				assert(float(metrics.height)>=0.28,"Settled focus should increase projected avatar height")
				print("FOCUS ",resolution.x,": ",metrics," | ortho ",a.camera.size)
				await snapshot("focus_"+str(resolution.x))
		assert(recorded,"Missing final focus frame")
		assert(a.combo.phase=="idle","Sequence did not recover within the logical clock budget")
		for frame in range(100):
			a._physics_process(1.0/FPS)
			a.anim.advance(1.0/FPS)
		assert(absf(a.camera.size-a.CAMERA_BASE_SIZE)<0.001,"Camera should recover neutral travel composition")
		await snapshot("released_"+str(resolution.x))
		view.free()
	print("REAL CAMERA QA: 1280/640, group framing, HUD-safe envelope, settled height, fixed basis, smooth recovery.")
	quit()
