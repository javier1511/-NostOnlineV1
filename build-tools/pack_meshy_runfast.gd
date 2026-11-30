extends SceneTree
## Pack Blender's target-space samples into a native, animation-only resource.
## godot --headless --path . --script build-tools/pack_meshy_runfast.gd
const MODEL=preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const DATA="res://design/animation-lab/meshy-runfast/retargeted-runfast.json"
const OUT="res://assets/characters/eclipse-monk/locomotion/meshy_runfast.res"

func _initialize()->void:call_deferred("run")

func vector(data:Array)->Vector3:return Vector3(float(data[0]),float(data[1]),float(data[2]))
func quat(data:Array)->Quaternion:return Quaternion(float(data[0]),float(data[1]),float(data[2]),float(data[3])).normalized()

func run()->void:
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var model:Node=MODEL.instantiate()
	root.add_child(model)
	var rig:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
	var player:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
	var idle:Animation=player.get_animation("Idle")
	var hips_track:=-1
	for i in range(idle.get_track_count()):
		if idle.track_get_path(i).get_subname_count()==1 and idle.track_get_path(i).get_subname(0)=="Hips" and idle.track_get_type(i)==Animation.TYPE_POSITION_3D:
			hips_track=i
			break
	assert(hips_track>=0)
	var skeleton_path:=String(idle.track_get_path(hips_track)).get_slice(":",0)
	var clip:=Animation.new()
	clip.resource_name="Meshy RunFast | Blender retarget"
	clip.length=float(data.duration_seconds)
	clip.step=1.0/float(data.sample_fps)
	clip.loop_mode=Animation.LOOP_LINEAR
	for i in range(rig.get_bone_count()):
		var bone:=rig.get_bone_name(i)
		assert(data.rotations.has(bone),"RunFast missing bone "+bone)
		var path:=NodePath(skeleton_path+":"+bone)
		var rotation_track:=clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(rotation_track,path)
		var seq:Array=data.rotations[bone]
		for k in range(seq.size()):clip.rotation_track_insert_key(rotation_track,k*clip.step,quat(seq[k]))
		var position_track:=clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(position_track,path)
		if bone=="Hips":
			var rest:=rig.get_bone_rest(i).origin
			for k in range(data.hips.size()):
				var value:=vector(data.hips[k])
				assert(absf(value.x-rest.x)<0.002 and absf(value.z-rest.z)<0.002,"Root reference mismatches target skeleton")
				clip.position_track_insert_key(position_track,k*clip.step,value)
		else:
			clip.position_track_insert_key(position_track,0.0,rig.get_bone_rest(i).origin)
			clip.position_track_insert_key(position_track,clip.length,rig.get_bone_rest(i).origin)
		var scale_track:=clip.add_track(Animation.TYPE_SCALE_3D)
		clip.track_set_path(scale_track,path)
		clip.scale_track_insert_key(scale_track,0.0,rig.get_bone_rest(i).basis.get_scale())
		clip.scale_track_insert_key(scale_track,clip.length,rig.get_bone_rest(i).basis.get_scale())
	clip.set_meta("meshy_source",String(data.source_filename))
	clip.set_meta("meshy_source_sha256",String(data.source_sha256))
	clip.set_meta("retargeted_blender",true)
	clip.set_meta("source_fps",int(data.source_fps))
	clip.set_meta("source_duration",float(data.source_duration_seconds))
	clip.set_meta("root_motion",false)
	var library:=AnimationLibrary.new()
	library.add_animation("runfast",clip)
	assert(ResourceSaver.save(library,OUT)==OK)
	print("RUNFAST PACK OK: ",rig.get_bone_count()," bones, ",clip.get_track_count()," tracks, ",clip.length," seconds | ",skeleton_path)
	quit()
