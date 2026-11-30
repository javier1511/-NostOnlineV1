extends SceneTree
## Isolated rig/resource QA: exact loop endpoints and upper tangent closure,
## unchanged root/contact timing, intentional swing and airborne silhouettes.
## Optional native capture is from the retained game's actual 3D presentation.
const VIEW=preload("res://arcade_view.tscn")
const WIND=preload("res://windstride_movement_library.gd")
const STYLE=preload("res://mobility_style.gd")
var view:Node
var a:Node
var rig:Skeleton3D
var output:=""
var capture:=false

func _initialize()->void:call_deferred("run")

func sample(id:String,p:float)->Array[Vector3]:
	a.anim.play(id,0.0)
	a.anim.advance(0.0)
	var animation:Animation=a.anim.get_animation(id)
	a.anim.seek(minf(p*animation.length,animation.length-0.000001),true)
	rig.force_update_all_bone_transforms()
	var result:Array[Vector3]=[]
	for bone in ["Hips","LeftToeBase","RightToeBase","LeftFoot","RightFoot"]:
		result.append(rig.to_global(rig.get_bone_global_pose(rig.find_bone(bone)).origin))
	return result

func is_lower(bone:String)->bool:
	return bone.contains("Leg") or bone.ends_with("Foot") or bone.ends_with("ToeBase")

func run()->void:
	root.size=Vector2i(1280,720)
	output=ProjectSettings.globalize_path("res://design/animation-lab/isometric-pilot/windstride-movement")
	DirAccess.make_dir_recursive_absolute(output)
	capture=OS.get_cmdline_user_args().has("--render")
	view=VIEW.instantiate()
	root.add_child(view)
	a=view.arena
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	WIND.install(a.anim)
	var library:AnimationLibrary=a.anim.get_animation_library(WIND.LIBRARY)
	assert(library.get_animation_list().size()==3 and WIND.LABELS.size()==3)
	rig=a.hero_skeleton
	a.hero.position=Vector3(-25,0,28)
	a.hero.rotation.y=deg_to_rad(18.0)
	a.camera.position=a.hero.position+Vector3(5.8,4.6,6.1)
	a.camera.look_at(a.hero.position+Vector3.UP*0.95)
	a.camera.size=3.65
	a.last_clip="windstride_review"
	# Direct resource sampling must not have contact/upper smoothing applied
	# differently to A and B. The actual model remains live for render.
	if a.anim.mixer_applied.is_connected(a._apply_sprint_foot_plant):
		a.anim.mixer_applied.disconnect(a._apply_sprint_foot_plant)
	if is_instance_valid(view.ui_panel):view.ui_panel.hide()
	if is_instance_valid(view.help_card):view.help_card.hide()
	if is_instance_valid(view.ui_help):view.ui_help.hide()
	var rows:Dictionary={}
	for name in WIND.SOURCES:
		var id:String=WIND.LIBRARY+"/"+name
		var source_id:String=WIND.SOURCES[name]
		var source:Animation=a.anim.get_animation(source_id)
		var clip:Animation=a.anim.get_animation(id)
		assert(WIND.LABELS.has(id) and clip.loop_mode==Animation.LOOP_LINEAR and is_equal_approx(clip.length,source.length))
		assert(clip.get_meta("windstride_slot")==WIND.SLOTS[name])
		var upper_max:=0.0
		var lower_max:=0.0
		var root_position_max:=0.0
		var upper_wrap_tangent_error:=0.0
		var lower_wrap_source_error:=0.0
		var lower_wrap_candidate_error:=0.0
		var max_local_sample_step:=0.0
		for t in range(clip.get_track_count()):
			var last:=clip.track_get_key_count(t)-1
			var first:Variant=clip.track_get_key_value(t,0)
			var end:Variant=clip.track_get_key_value(t,last)
			var bone:=String(clip.track_get_path(t).get_subname(0))
			var kind:=clip.track_get_type(t)
			if first is Quaternion:
				assert(first.is_finite() and absf(first.dot(end))>0.99999)
			else:assert(first.is_finite() and first.is_equal_approx(end))
			var source_track:=source.find_track(clip.track_get_path(t),kind)
			if source_track<0:continue
			if kind==Animation.TYPE_ROTATION_3D:
				for k in range(last):
					var q:Quaternion=clip.track_get_key_value(t,k)
					var next:Quaternion=clip.track_get_key_value(t,k+1)
					assert(q.is_finite() and absf(q.length_squared()-1.0)<0.0001)
					max_local_sample_step=maxf(max_local_sample_step,rad_to_deg(q.angle_to(next)))
					var time:=clip.track_get_key_time(t,k)
					var prior:Quaternion=source.rotation_track_interpolate(source_track,time) if source.track_get_key_count(source_track)>1 else source.track_get_key_value(source_track,0)
					var angle:=rad_to_deg(prior.normalized().angle_to(q))
					if WIND.UPPER.has(bone):upper_max=maxf(upper_max,angle)
					if is_lower(bone):lower_max=maxf(lower_max,angle)
				var prev:Quaternion=clip.track_get_key_value(t,last-1)
				var next:Quaternion=clip.track_get_key_value(t,1)
				var error:=rad_to_deg((WIND._rotation_step(prev,first)-WIND._rotation_step(first,next)).length())
				if WIND.UPPER.has(bone):upper_wrap_tangent_error=maxf(upper_wrap_tangent_error,error)
				elif is_lower(bone):
					lower_wrap_candidate_error=maxf(lower_wrap_candidate_error,error)
					var s_first:Quaternion=source.rotation_track_interpolate(source_track,0)
					var s_prev:Quaternion=source.rotation_track_interpolate(source_track,clip.track_get_key_time(t,last-1))
					var s_next:Quaternion=source.rotation_track_interpolate(source_track,clip.track_get_key_time(t,1))
					var original_error:=rad_to_deg((WIND._rotation_step(s_prev,s_first)-WIND._rotation_step(s_first,s_next)).length())
					lower_wrap_source_error=maxf(lower_wrap_source_error,original_error)
			elif kind==Animation.TYPE_POSITION_3D and bone=="Hips":
				for k in range(last):
					var original:Vector3=source.position_track_interpolate(source_track,clip.track_get_key_time(t,k))
					var value:Vector3=clip.track_get_key_value(t,k)
					root_position_max=maxf(root_position_max,original.distance_to(value))
		var contact_count:=0
		var toe_min:=INF
		var toe_max:=-INF
		var contact_delta:=0.0
		var swing_delta:=0.0
		var root_world_delta:=0.0
		var stride_samples:=ceili(clip.length*60.0)
		for k in range(stride_samples):
			var phase:=float(k)/stride_samples
			var lhs:=sample(source_id,phase)
			var rhs:=sample(id,phase)
			root_world_delta=maxf(root_world_delta,lhs[0].distance_to(rhs[0]))
			for foot in range(1,3):
				var height:float=lhs[foot].y-a.hero.position.y
				toe_min=minf(toe_min,height)
				toe_max=maxf(toe_max,height)
				var delta:=lhs[foot].distance_to(rhs[foot])
				if height<=0.125:
					contact_delta=maxf(contact_delta,delta)
					contact_count+=1
				else:swing_delta=maxf(swing_delta,delta)
		var row:Dictionary={"source":source_id,"slot":WIND.SLOTS[name],"duration":clip.length,"tracks":clip.get_track_count(),"loop_closed":true,"upper_source_delta_max_deg":upper_max,"lower_source_delta_max_deg":lower_max,"upper_wrap_tangent_error_deg":upper_wrap_tangent_error,"lower_wrap_source_error_deg":lower_wrap_source_error,"lower_wrap_candidate_error_deg":lower_wrap_candidate_error,"max_local_sample_step_deg":max_local_sample_step,"hip_track_position_delta":root_position_max,"hip_world_delta_m":root_world_delta,"source_toe_min_m":toe_min,"source_toe_max_m":toe_max,"low_contact_samples":contact_count,"low_contact_max_delta_m":contact_delta,"swing_or_air_toe_max_delta_m":swing_delta}
		print("WINDSTRIDE ",id," ",JSON.stringify(row))
		assert(upper_max>20.0,"New silhouette not distinct")
		assert(root_position_max<0.001 and root_world_delta<0.001,"Controller-owned root must remain unaltered")
		assert(upper_wrap_tangent_error<0.07,"Upper seam is not continuous")
		assert(max_local_sample_step<72.0,"Unexpected single keyframe jump")
		if name!="glide_drift":
			assert(contact_count>0 and contact_delta<0.001,"Loaded/low foot was displaced")
			assert(swing_delta>0.004 and swing_delta<0.075,"Swing recovery shaping missing/out of bounds")
			assert(lower_wrap_candidate_error<=lower_wrap_source_error+4.0,"New gait introduced a seam jump")
		else:assert(lower_max>9.0 and swing_delta>0.03,"New glide leg silhouette missing")
		rows[id]=row
		if capture:
			for phase in [0.12,0.38,0.68]:
				for variant in [source_id,id]:
					sample(variant,phase)
					await process_frame
					await RenderingServer.frame_post_draw
					assert(root.get_texture().get_image().save_png(output.path_join(name+"_"+("a" if variant==source_id else "b")+"_%02d.png"%roundi(phase*100)))==OK)
	var file:=FileAccess.open(output.path_join("qa.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(rows,"  "));file.close()
	print("WINDSTRIDE PASS: exactly three original loops, closed and finite; grounded contact/root retained, distinct swing and airborne poses.")
	quit(0)
