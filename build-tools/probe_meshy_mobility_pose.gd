extends SceneTree
const GAME=preload("res://arcade_view.tscn")
const CLIPS:=["Idle","style/runfast","Lean_Forward_Sprint_inplace","monk_astral_sprint","v4_monk_run_astral","v4_monk_run_normal","monk_walk_to_sprint_trans","monk_sprint_brake_trans","monk_flight_takeoff","v4_monk_flight_takeoff","monk_flight_glide","v4_monk_flight_glide","monk_flight_hover","v4_monk_flight_boost","monk_flight_land","v4_monk_flight_land"]
func _initialize():call_deferred("run")
func run():
	var view=GAME.instantiate();root.add_child(view)
	var a=view.arena;a.set_physics_process(false)
	var rig:Skeleton3D=a.hero_skeleton
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	a.anim.mixer_applied.disconnect(a._apply_sprint_foot_plant)
	var h:=rig.find_bone("Hips");var head:=rig.find_bone("Head")
	for id in CLIPS:
		var anim:Animation=a.anim.get_animation(id);a.anim.play(id,0.0)
		var low:=INF;var high:=-INF;var tilt_low:=INF;var tilt_high:=-INF;var root_low:=Vector3(INF,INF,INF);var root_high:=-root_low
		for p in range(25):
			a.anim.seek(anim.length*float(p)/24.0,true)
			rig.force_update_all_bone_transforms()
			var hips:Vector3=rig.to_global(rig.get_bone_global_pose(h).origin)-a.hero.position
			var top:Vector3=rig.to_global(rig.get_bone_global_pose(head).origin)-a.hero.position
			var trunk:=rad_to_deg((top-hips).normalized().angle_to(Vector3.UP))
			var sole:float=minf(a.sprint_foot_plant.outsole_world(0).y,a.sprint_foot_plant.outsole_world(1).y)-a.hero.position.y
			root_low=root_low.min(hips);root_high=root_high.max(hips)
			low=minf(low,sole);high=maxf(high,sole);tilt_low=minf(tilt_low,trunk);tilt_high=maxf(tilt_high,trunk)
		print(id," | sole ",snappedf(low,0.001)," to ",snappedf(high,0.001)," | trunk ",snappedf(tilt_low,0.1)," to ",snappedf(tilt_high,0.1)," | hips Y ",root_low.y,"–",root_high.y," | range ", root_high-root_low)
	view.free();quit()
