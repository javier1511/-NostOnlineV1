extends SceneTree
func _initialize():call_deferred("run")
func run():
	var a=load("res://arena.tscn").instantiate()
	root.add_child(a)
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	assert(a.switch_demo_class(7) and a.avatar_display.active)
	var ev:=InputEventKey.new();ev.physical_keycode=KEY_F3;ev.pressed=true
	a._unhandled_key_input(ev)
	assert(a.use_running_arc)
	var toes:=[a.hero_skeleton.find_bone("LeftToeBase"),a.hero_skeleton.find_bone("RightToeBase")]
	var prev:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
	var sum:=0.0
	var count:=0
	var worst:=0.0
	var locked_sum:=0.0
	var locked_samples:=0
	var visible_sum:=0.0
	var visible_peak:=0.0
	var start_visible_peak:=0.0
	var visible_samples:=0
	var start_visible_sum:=0.0
	var start_visible_samples:=0
	var start_source_sum:=0.0
	var prev_visible:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
	var prev_weights:Array[float]=[0.0,0.0]
	for i in range(300):
		var angle:=float(i)*0.012 if i<150 else 1.8-float(i-150)*0.012
		a.step_mobility(1.0/60.0,Vector3(sin(angle),0,cos(angle)),false,0.0)
		a.anim.advance(1.0/60.0)
		for j in range(2):
			var toe:Vector3=a.hero_skeleton.to_global(a.hero_skeleton.get_bone_global_pose(toes[j]).origin)
			if i>80 and toe.y<0.084 and prev[j].y<0.084 and a.last_clip=="style/normal":
				var speed:float=Vector2(toe.x-prev[j].x,toe.z-prev[j].z).length()*60.0
				sum+=speed;count+=1;worst=maxf(worst,speed)
			if i>80 and a.sprint_foot_plant.weights[j]>0.95 and prev_weights[j]>0.95:
				locked_sum+=Vector2(toe.x-prev[j].x,toe.z-prev[j].z).length()*60.0
				locked_samples+=1
			var rig:Skeleton3D=a.avatar_display.target
			var id:=rig.find_bone("LeftToeBase" if j==0 else "RightToeBase")
			var visible:Vector3=rig.to_global(rig.get_bone_global_pose(id).origin)
			if i>0 and i<=80 and a.sprint_foot_plant.weights[j]>0.95 and prev_weights[j]>0.95:
				var speed0:=Vector2(visible.x-prev_visible[j].x,visible.z-prev_visible[j].z).length()*60.0
				start_visible_sum+=speed0
				start_visible_peak=maxf(start_visible_peak,speed0)
				start_source_sum+=Vector2(toe.x-prev[j].x,toe.z-prev[j].z).length()*60.0
				start_visible_samples+=1
			if i>80 and a.sprint_foot_plant.weights[j]>0.95 and prev_weights[j]>0.95:
				var speed1:=Vector2(visible.x-prev_visible[j].x,visible.z-prev_visible[j].z).length()*60.0
				visible_sum+=speed1
				visible_peak=maxf(visible_peak,speed1)
				visible_samples+=1
			prev_visible[j]=visible
			prev_weights[j]=a.sprint_foot_plant.weights[j]
			prev[j]=toe
	print("ARC START DISPLAY: ",start_visible_samples," samples | mean ",start_visible_sum/maxi(1,start_visible_samples)," m/s | peak ",start_visible_peak)
	assert(start_visible_samples>=40 and start_visible_sum/start_visible_samples<0.05)
	assert(visible_samples>=100 and visible_sum/visible_samples<0.05)
	assert(locked_samples>=100 and locked_sum/locked_samples<0.05)
	assert(count>=100 and sum/count<0.10)
	print("ARC DISPLAY SUPPORT: ",visible_samples," samples | mean ",visible_sum/maxi(1,visible_samples)," m/s | peak ",visible_peak)
	print("ARC LOCKED SUPPORT: ",locked_samples," samples | mean ",locked_sum/maxi(1,locked_samples)," m/s")
	print("ARC CONTACT: ",count," samples | mean ",sum/maxi(1,count)," m/s | peak ",worst," m/s")
	quit()
