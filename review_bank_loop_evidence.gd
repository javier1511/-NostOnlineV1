extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
const CASES=[["movement/marcha_calmada",3],["astral/quiet_hover",5],["narrative/listen",7],["astral/slow_spiral",6]]
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(1280,720)
	var game=VIEW.instantiate();root.add_child(game);game._open_animation_lab();await process_frame
	var lab=game.animation_lab;lab.playing=false;lab.play_button.text="Reproducir"
	var capture:=OS.get_cmdline_user_args().has("--capture")
	var out=ProjectSettings.globalize_path("res://design/animation-lab/loop-frames")
	if capture:DirAccess.make_dir_recursive_absolute(out)
	var no:=0;var records:Array=[]
	for sample in CASES:
		var id:String=sample[0];var clip:Animation=lab.player.get_animation(id)
		var angular_gap:=0.0;var hip_span:=Vector3.ZERO;var seam_error:=0.0
		for t in range(clip.get_track_count()):
			var n:=clip.track_get_key_count(t)
			if n<3:continue
			var first=clip.track_get_key_value(t,0);var last=clip.track_get_key_value(t,n-1)
			if first is Quaternion:
				var b:Quaternion=clip.track_get_key_value(t,n-2)
				var after:Quaternion=clip.track_get_key_value(t,1)
				seam_error=maxf(seam_error,rad_to_deg(first.angle_to(last)))
				var d1:Quaternion=(b.inverse()*last).normalized();var d2:Quaternion=(first.inverse()*after).normalized()
				angular_gap=maxf(angular_gap,rad_to_deg(d1.angle_to(d2)))
			if first is Vector3 and String(clip.track_get_path(t)).ends_with(":Hips") and clip.track_get_type(t)==Animation.TYPE_POSITION_3D:
				var min_pos:Vector3=first;var max_pos:Vector3=first
				for k in range(n):
					var p:Vector3=clip.track_get_key_value(t,k)
					min_pos=min_pos.min(p);max_pos=max_pos.max(p)
				hip_span=max_pos-min_pos
		if id.begins_with("astral/"):
			assert(hip_span.x<0.0001 and hip_span.z<0.0001 and hip_span.y<0.0001)
		print("LOOP|",id,"| seam degrees ",seam_error," | step gap degrees ",angular_gap," | hip span ",hip_span)
		var start=no
		if capture:
			lab.select_class(sample[1]);lab.groups.select(lab.group_of(id));lab.select_clip(id)
			var count=ceili(clip.length*2.0*24.0)
			for i in range(count):
				lab._seek(fposmod(float(i)/24.0,clip.length)/clip.length);await process_frame;await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join("%04d.png"%no));no+=1
		records.append({"id":id,"seconds":clip.length,"seam_degrees":seam_error,"step_gap_degrees":angular_gap,"hip_span_units":[hip_span.x,hip_span.y,hip_span.z],"video_start_frame":start,"video_end_frame":no})
	var file=FileAccess.open(ProjectSettings.globalize_path("res://design/animation-lab/loop-evidence.json"),FileAccess.WRITE);file.store_string(JSON.stringify(records,"  "));file.close()
	game._close_animation_lab();print("LOOP EVIDENCE PASS|",no," frames");quit()
