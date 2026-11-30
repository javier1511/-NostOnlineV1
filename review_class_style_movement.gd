extends SceneTree
## Validates the six new class-loop resources against their local sources.
## Root path, ground timings, leg samples and closed endpoints are verified;
## the new silhouette is independently checked to differ from its source.
const VIEW=preload("res://arcade_view.tscn")
const CLASS_STYLE=preload("res://class_style_movement_library.gd")
const STYLE=preload("res://mobility_style.gd")
const UPPER=["Spine01","Spine02","Spine","neck","Head","LeftArm","RightArm","LeftForeArm","RightForeArm","LeftHand","RightHand"]

func _initialize():call_deferred("run")

func run():
	root.size=Vector2i(1280,720)
	var view=VIEW.instantiate()
	root.add_child(view)
	var arena=view.arena
	arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	CLASS_STYLE.install(arena.anim)
	var library:AnimationLibrary=arena.anim.get_animation_library(CLASS_STYLE.LIBRARY)
	assert(library.get_animation_list().size()==6 and CLASS_STYLE.LABELS.size()==6)
	var data:Dictionary={}
	var folder:=ProjectSettings.globalize_path("res://design/animation-lab/matrix-gameplay-capture/pilot-final/class-movement")
	DirAccess.make_dir_recursive_absolute(folder)
	var render:=OS.get_cmdline_user_args().has("--render")
	var sk:Skeleton3D=arena.hero_skeleton
	var toes: Array[int]=[sk.find_bone("LeftToeBase"),sk.find_bone("RightToeBase")]
	arena.hero.position=Vector3(-26,0,26)
	arena.hero.rotation.y=deg_to_rad(20.0)
	arena.camera.position=arena.hero.position+Vector3(6,5.8,6)
	arena.camera.look_at(arena.hero.position+Vector3.UP*1.1)
	arena.camera.size=3.6
	arena.last_clip="class_review"
	if is_instance_valid(view.ui_panel):view.ui_panel.hide()
	if is_instance_valid(view.help_card):view.help_card.hide()
	if is_instance_valid(view.ui_help):view.ui_help.hide()
	for name in CLASS_STYLE.SOURCES:
		var id:String=CLASS_STYLE.LIBRARY+"/"+name
		var source_id:String=CLASS_STYLE.SOURCES[name]
		var source:Animation=arena.anim.get_animation(source_id)
		var clip:Animation=arena.anim.get_animation(id)
		assert(CLASS_STYLE.LABELS.has(id) and clip.loop_mode==Animation.LOOP_LINEAR and absf(clip.length-source.length)<0.0001)
		var maximum_upper_delta:=0.0
		var max_lower_angle:=0.0
		var max_root_delta:=0.0
		for track in range(clip.get_track_count()):
			var last:=clip.track_get_key_count(track)-1
			var first:Variant=clip.track_get_key_value(track,0)
			var final:Variant=clip.track_get_key_value(track,last)
			var kind:=clip.track_get_type(track)
			if first is Quaternion:assert(first.is_finite() and absf(first.dot(final))>0.99999)
			else:assert(first.is_finite() and first.is_equal_approx(final))
			var path:=clip.track_get_path(track)
			var bone:=String(path.get_subname(0))
			var source_track:=source.find_track(path,kind)
			if source_track<0:continue
			# Test native sampled key times, not just the first pose.
			for k in range(0,last,maxi(1,last/48)):
				var t:=clip.track_get_key_time(track,k)
				var v:Variant=clip.track_get_key_value(track,k)
				if kind==Animation.TYPE_ROTATION_3D:
					var q:Quaternion=source.rotation_track_interpolate(source_track,t) if source.track_get_key_count(source_track)>1 else source.track_get_key_value(source_track,0)
					var difference:=rad_to_deg(q.normalized().angle_to(v))
					if bone in UPPER:maximum_upper_delta=maxf(maximum_upper_delta,difference)
					elif bone=="Hips" or bone.contains("Leg") or bone.ends_with("Foot") or bone.ends_with("ToeBase"):
						max_lower_angle=maxf(max_lower_angle,difference)
				elif kind==Animation.TYPE_POSITION_3D and bone=="Hips":
					var p:Vector3=source.position_track_interpolate(source_track,t) if source.track_get_key_count(source_track)>1 else source.track_get_key_value(source_track,0)
					max_root_delta=maxf(max_root_delta,p.distance_to(v))
		assert(maximum_upper_delta>10.0 and max_lower_angle<0.12 and max_root_delta<0.001)
		var toe_difference:=0.0
		for phase in [0.12,0.40,0.73]:
			var before:Array[Vector3]=[]
			for variant in [source_id,id]:
				arena.anim.play(variant,0.0)
				arena.anim.advance(0.0)
				arena.anim.seek(phase*clip.length,true)
				sk.force_update_all_bone_transforms()
				for foot in toes:
					var pos:=sk.to_global(sk.get_bone_global_pose(foot).origin)
					if variant==source_id:before.append(pos)
					else:toe_difference=maxf(toe_difference,pos.distance_to(before[toes.find(foot)]))
				if render:
					await process_frame
					await RenderingServer.frame_post_draw
					var file:=folder.path_join(name+"_"+("a" if variant==source_id else "b")+"_%02d.jpg"%roundi(phase*100))
					assert(root.get_texture().get_image().save_jpg(file,0.94)==OK)
		assert(toe_difference<0.025,"The original feet must remain in place")
		var info:Dictionary={"id":id,"label":CLASS_STYLE.LABELS[id],"source":source_id,"duration":clip.length,"tracks":clip.get_track_count(),"closed_seam":true,"maximum_original_upper_delta_degrees":maximum_upper_delta,"maximum_source_lower_delta_degrees":max_lower_angle,"maximum_source_hip_position_delta_rig_units":max_root_delta,"max_rendered_toe_delta_m":toe_difference}
		data[id]=info
		print("CLASS STYLE: ",JSON.stringify(info))
	var file:=FileAccess.open(folder.path_join("qa.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(data,"\t"))
	print("CLASS STYLE PASS: six new movements, visibly distinct upper silhouette; source root and limb timing retained.")
	quit()
