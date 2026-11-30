extends SceneTree
## Direct native rig verification of the user's imported animation. Optional
## -- --render captures the actual Monje model at representative run phases.
const VIEW=preload("res://arcade_view.tscn")
const SOURCE="style/runfast"
const OUT="res://design/animation-lab/meshy-runfast"

func _initialize()->void:call_deferred("run")

func run()->void:
	root.size=Vector2i(1280,720)
	var v:Node=VIEW.instantiate()
	root.add_child(v)
	await process_frame
	var a:Node=v.arena
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if a.anim.mixer_applied.is_connected(a._apply_sprint_foot_plant):a.anim.mixer_applied.disconnect(a._apply_sprint_foot_plant)
	var anim:AnimationPlayer=a.anim
	var rig:Skeleton3D=a.hero_skeleton
	var clip:Animation=anim.get_animation(SOURCE)
	assert(clip.get_meta("retargeted_blender") and clip.get_meta("source_fps")==60)
	assert(anim.get_animation("style/normal").get_meta("meshy_source")==clip.get_meta("meshy_source"))
	assert(clip.loop_mode==Animation.LOOP_LINEAR and clip.get_track_count()==rig.get_bone_count()*3)
	for track in clip.get_track_count():
		var start:Variant=clip.track_get_key_value(track,0)
		var end:Variant=clip.track_get_key_value(track,clip.track_get_key_count(track)-1)
		assert(start.is_finite() and end.is_finite())
		if start is Quaternion:assert(absf(start.dot(end))>0.99999)
		else:assert(start.is_equal_approx(end))
	a.hero.position=Vector3(-25,0,28)
	a.hero.rotation.y=0
	a.camera.position=a.hero.position+Vector3(5.8,2.6,4.0)
	a.camera.look_at(a.hero.position+Vector3.UP*0.91)
	a.camera.size=2.65
	a.last_clip="runfast_review"
	for child in v.get_children():
		if child is CanvasLayer or (child is Control and child!=v.display):child.hide()
	anim.play(SOURCE,0.0)
	anim.advance(0.0)
	var count:=int(round(clip.length/clip.step))
	var floor_min:=INF
	var floor_max:=-INF
	var left_min:=INF
	var left_max:=-INF
	var right_min:=INF
	var right_max:=-INF
	var contact_frames:=0
	var prev:Dictionary={}
	var max_step:=0.0
	var samples:=[]
	var render:=OS.get_cmdline_user_args().has("--render")
	for i in range(count):
		anim.seek(i*clip.step,true)
		rig.force_update_all_bone_transforms()
		a.avatar_display.sync(false,[0.0,0.0])
		var l:Vector3=a.sprint_foot_plant.outsole_world(0)
		var r:Vector3=a.sprint_foot_plant.outsole_world(1)
		var lowest:=minf(l.y,r.y)
		floor_min=minf(floor_min,lowest)
		floor_max=maxf(floor_max,lowest)
		left_min=minf(left_min,l.y);left_max=maxf(left_max,l.y)
		right_min=minf(right_min,r.y);right_max=maxf(right_max,r.y)
		if lowest<0.05:contact_frames+=1
		for j in range(rig.get_bone_count()):
			var q:=rig.get_bone_pose_rotation(j)
			assert(q.is_finite())
			if prev.has(j):max_step=maxf(max_step,rad_to_deg(q.angle_to(prev[j])))
			prev[j]=q
		samples.append({"frame":i,"left_outsole_y":l.y,"right_outsole_y":r.y})
		if render and i%7==0:
			await process_frame
			await RenderingServer.frame_post_draw
			var path:=OUT+"/RunFast-%02d.png"%i
			assert(v.buffer.get_texture().get_image().save_png(path)==OK)
	var report:={"clip":SOURCE,"source":clip.get_meta("meshy_source"),"source_fps":clip.get_meta("source_fps"),"runtime_length":clip.length,"track_count":clip.get_track_count(),"frames":count,"outsole_min_m":floor_min,"outsole_max_m":floor_max,"left_outsole_min_m":left_min,"left_outsole_max_m":left_max,"right_outsole_min_m":right_min,"right_outsole_max_m":right_max,"contact_frames":contact_frames,"max_step_degrees":max_step,"samples":samples}
	var out:=FileAccess.open(OUT+"/qa-runtime.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(report,"\t"));out.close()
	print("RUNFAST NATIVE RIG QA ",JSON.stringify(report))
	assert(floor_min>=-0.015 and floor_max<0.16 and contact_frames>count/2)
	assert(left_max>0.25 and right_max>0.25 and left_min<0.05 and right_min<0.05)
	quit()
