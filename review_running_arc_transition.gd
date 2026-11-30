extends SceneTree
func _initialize():call_deferred("run")
func run():
	var a=load("res://arena.tscn").instantiate()
	root.add_child(a)
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for side in ["left","right"]:
		var entry:Animation=a.anim.get_animation("style/arc_start_"+side)
		var loop:Animation=a.anim.get_animation("style/running_arc_right" if side=="right" else "style/running_arc")
		for i in range(loop.get_track_count()):
			var tr:=entry.find_track(loop.track_get_path(i),loop.track_get_type(i))
			assert(tr>=0)
			if loop.track_get_type(i)==Animation.TYPE_ROTATION_3D:
				var q1:Quaternion=entry.rotation_track_interpolate(tr,entry.length)
				var q2:Quaternion=loop.rotation_track_interpolate(i,0.0)
				assert(q1.angle_to(q2)<0.001)
	var e:=InputEventKey.new();e.physical_keycode=KEY_F3;e.pressed=true
	a._unhandled_key_input(e)
	var start_seen:=false
	var stop_seen:=false
	for i in range(220):
		var d:=Vector3(0,0,1) if i<140 else Vector3.ZERO
		a.step_mobility(1.0/60.0,d,false,0.0)
		a.anim.advance(1.0/60.0)
		start_seen=start_seen or a.anim.current_animation.begins_with("style/arc_start")
		stop_seen=stop_seen or a.anim.current_animation.begins_with("style/arc_brake")
	print("Transition flags ",start_seen," ",stop_seen," ",a.last_clip," / ",a.anim.current_animation)
	assert(start_seen and stop_seen and a.last_clip=="Idle")
	print("ARC TRANSITION QA: source endpoints match; entry/exit both active and returned to idle.")
	quit()
