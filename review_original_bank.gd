extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
const BANK=preload("res://original_animation_bank.gd")
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(1280,720)
	var game=VIEW.instantiate();root.add_child(game)
	game._open_animation_lab();await process_frame
	var lab=game.animation_lab
	lab.playing=false;lab.play_button.text="Reproducir"
	var candidate_ids:Array[String]=[]
	for id in lab.clips:
		if BANK.is_movement_candidate(id):candidate_ids.append(id)
	assert(candidate_ids.size()>=25)
	var loop_count:=0;var physical_tracks:=0
	for id in candidate_ids:
		var clip:Animation=lab.player.get_animation(id)
		assert(clip.length>0 and clip.get_track_count()>=20)
		var changed:=false
		for t in range(clip.get_track_count()):
			var n:=clip.track_get_key_count(t)
			assert(n>=2)
			var first:Variant=clip.track_get_key_value(t,0)
			var last:Variant=clip.track_get_key_value(t,n-1)
			var track_path:=String(clip.track_get_path(t))
			var track_type:=clip.track_get_type(t)
			if track_type==Animation.TYPE_POSITION_3D and track_path.ends_with(":Hips"):
				assert(absf(last.x-first.x)<0.03 and absf(last.z-first.z)<0.03,"Accumulated root displacement: "+id)
			for k in range(n):
				var value:Variant=clip.track_get_key_value(t,k)
				if value is Vector3:
					assert(value.is_finite())
					if track_type==Animation.TYPE_POSITION_3D and track_path.ends_with(":Hips"):
						# Bounded pelvis sway in the retained centimeter-scale rig is
						# not gameplay/root travel. No accumulated offset is allowed.
						assert(absf(value.x-first.x)<9.0 and absf(value.z-first.z)<9.0,"Unbounded pelvis sway: "+id)
					if value.distance_to(first)>0.01:changed=true
				elif value is Quaternion:
					assert(value.is_finite() and absf(value.length()-1.0)<0.015)
					if value.angle_to(first)>0.02:changed=true
			if clip.loop_mode==Animation.LOOP_LINEAR:
				if first is Quaternion:assert(first.angle_to(last)<0.012,"Loop rotation: "+id)
				elif first is Vector3:assert(first.distance_to(last)<0.02,"Loop position: "+id)
			physical_tracks+=1
		assert(changed,"Static candidate: "+id)
		loop_count+=int(clip.loop_mode==Animation.LOOP_LINEAR)
	for class_index in [3,4,5,6,7]:
		lab.select_class(class_index)
		for id in candidate_ids:
			lab.select_clip(id)
			for p in [0.0,0.25,0.5,0.75,1.0]:lab._seek(p)
		await process_frame
	var capture:=OS.get_cmdline_user_args().has("--capture")
	if capture:
		var out=ProjectSettings.globalize_path("res://design/animation-lab")
		var shots=out.path_join("candidate-shots");DirAccess.make_dir_recursive_absolute(shots)
		lab.select_class(3);lab.set_angle(35.0);lab.backdrop.select(0);lab.set_backdrop(0)
		for id in candidate_ids:
			lab.groups.select(lab.group_of(id));lab.select_clip(id)
			for j in range(3):
				lab._seek([0.2,0.5,0.8][j]);await process_frame;await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(shots.path_join(id.replace("/","__")+"-%d.png"%j))
		var folder=out.path_join("bank-frames");DirAccess.make_dir_recursive_absolute(folder)
		var no:=0;var representatives:Array[String]=[]
		for family in ["movement/","narrative/","astral/"]:
			var matching:Array[String]=[]
			for id in candidate_ids:
				if id.begins_with(family):matching.append(id)
			for pos in [0,matching.size()/2,matching.size()-1]:
				var chosen:String=matching[int(pos)]
				if not representatives.has(chosen):representatives.append(chosen)
		for j in range(representatives.size()):
			var id=representatives[j]
			lab.select_class([3,4,5,6,7][j%5]);lab.groups.select(lab.group_of(id));lab.select_clip(id)
			var clip:Animation=lab.player.get_animation(id)
			var frame_count:=maxi(2,ceili(clip.length*24.0))
			for i in range(frame_count):
				lab._seek(float(i)/float(frame_count-1));await process_frame;await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(folder.path_join("%04d.png"%no));no+=1
			print("DEMO|",id,"|",frame_count)
		print("PREVIEW FRAMES|",no)
	game._close_animation_lab()
	print("BANK PASS|",candidate_ids.size()," new clips | ",loop_count," loops | ",physical_tracks," tracks | 5 avatars at 5 phases")
	quit()
