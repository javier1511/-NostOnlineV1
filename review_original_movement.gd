extends SceneTree
const MODEL=preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const GROUND_ACTIONS=preload("res://assets/characters/eclipse-monk/locomotion/ground_actions.res")
const MOVEMENT=preload("res://original_movement_library.gd")

func _initialize():call_deferred("run")

func run():
	var model=MODEL.instantiate();root.add_child(model)
	var player:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
	var skeleton:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
	player.add_animation_library("custom",GROUND_ACTIONS.duplicate(true))
	MOVEMENT.install(player)
	var lib:=player.get_animation_library("movement")
	assert(lib.get_animation_list().size()==MOVEMENT.CLIP_INFO.size())
	MOVEMENT.install(player)
	assert(player.get_animation_library("movement")==lib)
	for name in lib.get_animation_list():
		var clip:=lib.get_animation(name)
		assert(is_equal_approx(clip.length,MOVEMENT.CLIP_INFO[name].duration))
		assert((clip.loop_mode==Animation.LOOP_LINEAR)==MOVEMENT.CLIP_INFO[name].loop)
		var total_variation:=0.0
		var max_hip_displacement:=0.0
		for i in range(clip.get_track_count()):
			var n:=clip.track_get_key_count(i)
			assert(n>=2)
			assert(is_equal_approx(clip.track_get_key_time(i,0),0.0))
			assert(is_equal_approx(clip.track_get_key_time(i,n-1),clip.length))
			assert(clip.track_get_path(i).get_subname_count()==1)
			assert(skeleton.find_bone(clip.track_get_path(i).get_subname(0))>=0)
			var a:Variant=clip.track_get_key_value(i,0)
			var b:Variant=clip.track_get_key_value(i,n-1)
			if clip.loop_mode==Animation.LOOP_LINEAR:
				if a is Quaternion:
					assert(absf(a.dot(b))>0.99999)
				else:
					assert(a.distance_to(b)<0.001)
			for key in range(n):
				var v:Variant=clip.track_get_key_value(i,key)
				if v is Quaternion:
					assert(v.is_finite() and absf(v.length()-1.0)<0.0001)
					total_variation+=a.angle_to(v)
				else:
					assert(v.is_finite())
					total_variation+=a.distance_to(v)*0.1
					if clip.track_get_type(i)==Animation.TYPE_POSITION_3D and clip.track_get_path(i).get_subname(0)=="Hips":
						max_hip_displacement=maxf(max_hip_displacement,Vector2(v.x-a.x,v.z-a.z).length())
		assert(total_variation>0.005)
		assert(max_hip_displacement<15.0)
		var min_toe_height:=100.0
		var max_toe_height:=0.0
		player.play("movement/"+name);player.advance(0.0)
		for f in range(25):
			player.seek(clip.length*float(f)/24.0,true)
			skeleton.force_update_all_bone_transforms()
			for toe in ["LeftToeBase","RightToeBase"]:
				var tr:=skeleton.get_bone_global_pose(skeleton.find_bone(toe))
				assert(tr.origin.is_finite())
				min_toe_height=minf(min_toe_height,tr.origin.y)
				max_toe_height=maxf(max_toe_height,tr.origin.y)
		if not String(name).begins_with("marcha_"):
			assert(min_toe_height>=-2.0,"Unexpected toe penetration: "+name+" at "+str(min_toe_height))
		print("MOVEMENT: ",name," | duration=",clip.length," tracks=",clip.get_track_count()," loop=",clip.loop_mode==Animation.LOOP_LINEAR," toe=",snappedf(min_toe_height,0.01),"..",snappedf(max_toe_height,0.01)," hip shift=",snappedf(max_hip_displacement,0.01))
	print("ORIGINAL MOVEMENT PASS: ",lib.get_animation_list().size()," clips; finite rig poses; cyclic seams; in-place travel.")
	quit()
