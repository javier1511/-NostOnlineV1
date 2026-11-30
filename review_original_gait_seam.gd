extends SceneTree
const MODEL=preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const GROUND_ACTIONS=preload("res://assets/characters/eclipse-monk/locomotion/ground_actions.res")
const MOVEMENT=preload("res://original_movement_library.gd")

func _initialize():call_deferred("run")

func _delta(a:Variant,b:Variant,dt:float)->Vector3:
	if a is Quaternion:
		var q:Quaternion=(b*a.inverse()).normalized()
		if q.w<0.0:
			q=Quaternion(-q.x,-q.y,-q.z,-q.w)
		var v:=Vector3(q.x,q.y,q.z)
		return v.normalized()*2.0*atan2(v.length(),q.w)/dt if v.length_squared()>0.0000000001 else Vector3.ZERO
	return (b-a)/dt

func run():
	var model=MODEL.instantiate();root.add_child(model)
	var player:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
	player.add_animation_library("custom",GROUND_ACTIONS.duplicate(true))
	MOVEMENT.install(player)
	for name in ["marcha_calmada","marcha_rapida","marcha_atras"]:
		var clip:=player.get_animation("movement/"+name)
		var rows:Array=[]
		var max_rotation:=0.0
		var max_position:=0.0
		for track in range(clip.get_track_count()):
			var values:Array=[]
			var velocities:Array[Vector3]=[]
			var n:=clip.track_get_key_count(track)
			for i in range(n-1):
				velocities.append(_delta(clip.track_get_key_value(track,i),clip.track_get_key_value(track,i+1),clip.track_get_key_time(track,i+1)-clip.track_get_key_time(track,i)))
			var seam:=velocities[0].distance_to(velocities[-1])
			for i in range(velocities.size()-1):values.append(velocities[i].distance_to(velocities[i+1]))
			values.sort()
			var p95:float=values[mini(values.size()-1,int(values.size()*0.95))]
			var maximum:float=values[-1]
			var degrees:=clip.track_get_type(track)==Animation.TYPE_ROTATION_3D
			var scale:=180.0/PI if degrees else 1.0
			if degrees:max_rotation=maxf(max_rotation,seam*scale)
			else:max_position=maxf(max_position,seam)
			var unit:="deg/s" if degrees else "cm/s"
			var bone:=String(clip.track_get_path(track).get_subname(0))
			if not (bone.begins_with("LeftHand") and bone!="LeftHand") and not (bone.begins_with("RightHand") and bone!="RightHand"):
				rows.append({"bone":bone,"seam":seam*scale,"p95":p95*scale,"max":maximum*scale,"unit":unit,"ratio":seam/maxf(0.03,p95)})
		rows.sort_custom(func(a,b):return a.ratio>b.ratio)
		print("GAIT: ",name)
		for r in rows.slice(0,12):
			print("  ",r.bone," seam=",snappedf(r.seam,0.01)," ",r.unit," p95=",snappedf(r.p95,0.01)," max=",snappedf(r.max,0.01)," ratio=",snappedf(r.ratio,0.01))
		print("  ALL TRACKS: max rotation ",snappedf(max_rotation,0.000001)," deg/s; max position/scale ",snappedf(max_position,0.000001)," units/s")
		assert(max_rotation<0.03 and max_position<0.03,"Unexpected discontinuity at gait wrap")
	print("GAIT WRAP PASS: 3/3 cycles, all tracks.")
	quit()
