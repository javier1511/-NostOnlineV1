extends SceneTree
const ASTRAL=preload("res://astral_movement_library.gd")
func _initialize():call_deferred("run")
func run():
	var a=load("res://arena.tscn").instantiate();root.add_child(a);a.set_physics_process(false)
	ASTRAL.install(a.anim)
	var lib:AnimationLibrary=a.anim.get_animation_library("astral")
	assert(lib.get_animation_list().size()==8)
	for id in lib.get_animation_list():
		var anim:Animation=lib.get_animation(id)
		assert(anim.length>0.0 and anim.get_track_count()>=20)
		for j in range(anim.get_track_count()):
			var n:=anim.track_get_key_count(j)
			assert(n>=2)
			assert(is_equal_approx(anim.track_get_key_time(j,0),0.0) and is_equal_approx(anim.track_get_key_time(j,n-1),anim.length))
			if anim.loop_mode==Animation.LOOP_LINEAR:
				var first=anim.track_get_key_value(j,0);var last=anim.track_get_key_value(j,n-1)
				if first is Quaternion:assert(first.angle_to(last)<0.001)
				elif first is Vector3:assert(first.distance_to(last)<0.001)
		a.anim.play("astral/"+String(id));a.anim.advance(0.0);a.anim.seek(anim.length*0.37,true)
		print("ASTRAL|",id,"|",anim.length,"|",anim.get_track_count())
	quit()
