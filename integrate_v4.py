from pathlib import Path
p=Path('arena.gd');s=p.read_text();s=s.replace('locomotion/monk_mobility.glb','locomotion/monk_mobility_v4.glb').replace('play("custom/walk" if moving else "Idle",0.16)','play("style/normal" if moving else "Idle",0.16)');p.write_text(s,encoding='utf-8')
p=Path('mobility_style.gd');s=p.read_text();a=s.index('\tvar tracks := _collect_tracks');b=s.index('\tanim.add_animation_library',a)
s=s[:a]+'''\tvar tracks := _collect_tracks([idle, sprint, hover], skeleton)
	var style := AnimationLibrary.new()
	var new_normal := anim.get_animation("v4_monk_run_normal") if anim.has_animation("v4_monk_run_normal") else sprint
	var new_sprint := anim.get_animation("v4_monk_run_astral") if anim.has_animation("v4_monk_run_astral") else sprint
	var new_glide := anim.get_animation("v4_monk_flight_glide") if anim.has_animation("v4_monk_flight_glide") else hover
	var new_boost := anim.get_animation("v4_monk_flight_boost") if anim.has_animation("v4_monk_flight_boost") else hover
	style.add_animation("normal",_make_loop("normal",new_normal.length,new_normal,idle,tracks))
	# Retain the short, proven sprint cadence; blend in the renewed source's arm and torso pose.
	var fast := _make_loop("sprint", sprint.length, sprint, idle, tracks)
	_apply_candidate(fast,new_sprint,0.23,true)
	style.add_animation("sprint",fast)
	style.add_animation("glide", _make_loop("new_glide", new_glide.length, new_glide, idle, tracks))
	style.add_animation("boost", _make_loop("new_boost", new_boost.length, new_boost, idle, tracks))
	style.add_animation("hover", _make_loop("hover", hover.length, hover, idle, tracks))
	var takeoff := _make_transition(true, 0.6, idle, hover, tracks)
	var land := _make_transition(false, 0.55, idle, hover, tracks)
	if anim.has_animation("v4_monk_flight_takeoff"):
		_apply_candidate(takeoff,anim.get_animation("v4_monk_flight_takeoff"),0.35,false)
	if anim.has_animation("v4_monk_flight_land"):
		_apply_candidate(land,anim.get_animation("v4_monk_flight_land"),0.28,false)
	style.add_animation("takeoff",takeoff)
	style.add_animation("land",land)
'''+s[b:];s=s.replace('if mode != "sprint":','if mode not in ["sprint","normal"]:');s=s.replace('var q: Quaternion = v\n\tif mode == "sprint":','var q: Quaternion = v\n\tif mode == "normal":\n\t\treturn q\n\tif mode == "new_glide" or mode == "new_boost":\n\t\tif bone in ["Head","neck"]:\n\t\t\tq = q.slerp(track.rest,0.35).normalized()\n\t\treturn q\n\tif mode == "sprint":');s += '''
static func _apply_candidate(base: Animation, candidate: Animation, weight: float, upper_only: bool) -> void:
	for i in range(base.get_track_count()):
		if base.track_get_type(i) != Animation.TYPE_ROTATION_3D:
			continue
		var path := base.track_get_path(i)
		if upper_only and not str(path).contains("Spine") and not str(path).contains("Arm") and not str(path).contains("Shoulder"):
			continue
		var j := candidate.find_track(path,Animation.TYPE_ROTATION_3D)
		if j < 0:
			continue
		for k in range(base.track_get_key_count(i)):
			var phase := base.track_get_key_time(i,k)/base.length
			var envelope := sin(PI*phase)*weight
			var original: Quaternion = base.track_get_key_value(i,k)
			var fresh := candidate.rotation_track_interpolate(j,phase*candidate.length)
			base.track_set_key_value(i,k,original.slerp(fresh,envelope).normalized())
''';p.write_text(s,encoding='utf-8')
