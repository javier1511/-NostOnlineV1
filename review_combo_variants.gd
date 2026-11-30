extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
func _initialize():
	call_deferred("check")
func check():
	var view=VIEW.instantiate(); root.add_child(view)
	var anim: AnimationPlayer=view.arena.anim
	for family in [["JJJ","JKJ","KJJ","KKJ"],["JJK","JKK","KJK","KKK"]]:
		var heavy: bool=family[0].ends_with("K")
		var pulse := 0.28 if heavy else 0.24
		for i in range(family.size()):
			var a:=anim.get_animation("combo/finish_"+family[i])
			for j in range(i+1,family.size()):
				var b:=anim.get_animation("combo/finish_"+family[j])
				var difference:=0.0
				var max_endpoint:=0.0
				for t in range(a.get_track_count()):
					if a.track_get_type(t)!=Animation.TYPE_ROTATION_3D:
						continue
					difference+=a.rotation_track_interpolate(t,pulse).angle_to(b.rotation_track_interpolate(t,pulse))
					max_endpoint=maxf(max_endpoint,a.rotation_track_interpolate(t,0).angle_to(b.rotation_track_interpolate(t,0)))
					max_endpoint=maxf(max_endpoint,a.rotation_track_interpolate(t,a.length).angle_to(b.rotation_track_interpolate(t,b.length)))
				assert(difference>0.05,"Variant must produce a unique visual silhouette")
				assert(max_endpoint<0.003,"Variants must preserve endpoints")
	print("FINISHER VISUAL QA: all 12 same-family pairs differ at the accent; original start/end poses preserved.")
	view.free()
	quit()
