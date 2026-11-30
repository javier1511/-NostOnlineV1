extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
func _initialize():
	call_deferred("audit")
func audit():
	var view=VIEW.instantiate()
	root.add_child(view)
	var anim:AnimationPlayer=view.arena.anim
	var result:={}
	for name in anim.get_animation_list():
		if not (name.begins_with("combo/finish_") or name in ["combo/echo1","combo/echo2","combo/echo3","combo/heavy1","combo/heavy2","combo/burst"]):
			continue
		var clip:=anim.get_animation(name)
		var count:=maxi(3,ceili(clip.length*60.0))
		var speeds:Array[float]=[]
		for f in range(count):
			var a:=clip.length*float(f)/count
			var b:=clip.length*float(f+1)/count
			var squared:=0.0
			var n:=0
			for t in range(clip.get_track_count()):
				if clip.track_get_type(t)!=Animation.TYPE_ROTATION_3D:
					continue
				var q1:=clip.rotation_track_interpolate(t,a)
				var q2:=clip.rotation_track_interpolate(t,b)
				squared+=pow(q1.angle_to(q2),2.0)
				n+=1
			speeds.append(sqrt(squared/maxi(n,1)))
		var sorted:=speeds.duplicate()
		sorted.sort()
		var change:=0.0
		for i in range(1,speeds.size()):
			change+=absf(speeds[i]-speeds[i-1])
		result[name]={"peak":sorted.back(),"p95":sorted[mini(sorted.size()-1,ceili(sorted.size()*0.95)-1)],"mean_change":change/maxi(1,speeds.size()-1)}
	var args:=OS.get_cmdline_user_args()
	var path:= args[0] if args.size()>0 else "user://combo-visual-tempo.json"
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"  "))
	file.close()
	print("VISUAL TEMPO METRICS: ",result.size()," clips; aggregate only.")
	view.free()
	quit()
