extends SceneTree
const SOURCE=preload("res://assets/characters/eclipse-monk/combat/catalog-stages-v2.glb")
const TARGET=preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_v4.glb")
func _initialize() -> void:
	call_deferred("work")
func work() -> void:
	var source=SOURCE.instantiate()
	var target=TARGET.instantiate()
	root.add_child(source)
	root.add_child(target)
	var sa=source.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	var ta=target.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	var ss=source.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var ts=target.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	print("Rig counts ",ss.get_bone_count()," ",ts.get_bone_count()," source ",sa.get_animation_list())
	var worst_rotation:=0.0
	var worst_pos:=0.0
	for i in range(ts.get_bone_count()):
		var j:=ss.find_bone(ts.get_bone_name(i))
		assert(j>=0)
		var a:=ss.get_bone_rest(j)
		var b:=ts.get_bone_rest(i)
		worst_rotation=maxf(worst_rotation,a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion()))
		worst_pos=maxf(worst_pos,a.origin.distance_to(b.origin))
	print("Rest delta ",worst_rotation," rad / ",worst_pos," units")
	var lib:=AnimationLibrary.new()
	var names={"NostOnline_J1":"echo1","NostOnline_J2":"echo2","NostOnline_J3":"echo3","NostOnline_K1":"heavy1","NostOnline_K2":"heavy2","NostOnline_K3":"burst","NostOnline_G0":"guard","NostOnline_G1":"guard1","NostOnline_G2":"guard2"}
	var target_paths:={}
	var idle=ta.get_animation("Idle")
	for i in range(idle.get_track_count()):
		var p:=idle.track_get_path(i)
		if p.get_subname_count()==1:
			target_paths[str(p.get_subname(0))+":"+str(idle.track_get_type(i))]=p
	for clip in sa.get_animation_list():
		if not names.has(clip):continue
		var a:=sa.get_animation(clip).duplicate(true) as Animation
		for i in range(a.get_track_count()-1,-1,-1):
			var path:=a.track_get_path(i)
			if path.get_subname_count()!=1:
				a.remove_track(i)
				continue
			var bone:=str(path.get_subname(0))
			var kind:=a.track_get_type(i)
			var key:=bone+":"+str(kind)
			if not target_paths.has(key):
				a.remove_track(i)
				continue
			var si:=ss.find_bone(bone)
			var ti:=ts.find_bone(bone)
			if si<0 or ti<0:
				a.remove_track(i)
				continue
			var sr:=ss.get_bone_rest(si)
			var tr:=ts.get_bone_rest(ti)
			for k in range(a.track_get_key_count(i)):
				var value:Variant=a.track_get_key_value(i,k)
				if kind==Animation.TYPE_ROTATION_3D:
					value=(tr.basis.get_rotation_quaternion()*sr.basis.get_rotation_quaternion().inverse()*value).normalized()
				elif kind==Animation.TYPE_POSITION_3D:
					value=tr.origin+tr.basis*(sr.basis.inverse()*(value-sr.origin))
				elif kind==Animation.TYPE_SCALE_3D:
					value=tr.basis.get_scale()*value/sr.basis.get_scale()
				a.track_set_key_value(i,k,value)
			a.track_set_path(i,target_paths[key])
		if names[clip]=="guard":a.loop_mode=Animation.LOOP_LINEAR
		lib.add_animation(names[clip],a)
	assert(lib.get_animation_list().size()==9)
	assert(ResourceSaver.save(lib,"res://assets/characters/eclipse-monk/combat/catalog_stage_actions.res")==OK)
	print("Extracted nine candidate game clips, no duplicate character mesh")
	source.free()
	target.free()
	quit()
