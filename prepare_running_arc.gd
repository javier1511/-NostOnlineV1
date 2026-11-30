extends SceneTree
## Retarget authorized Running Arc asset, retaining its turn lean and limb motion.
const SOURCE="res://assets/characters/eclipse-monk/mixamo/running_arc.fbx"
const TARGET="res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb"
const OUTPUT="res://assets/characters/eclipse-monk/mixamo/running_arc.res"
const MAP={"Spine02":"Spine","Spine01":"Spine1","Spine":"Spine2","neck":"Neck"}
const NEXT={"Hips":"Spine02","Spine02":"Spine01","Spine01":"Spine","Spine":"neck","neck":"Head","LeftShoulder":"LeftArm","RightShoulder":"RightArm","LeftArm":"LeftForeArm","RightArm":"RightForeArm","LeftForeArm":"LeftHand","RightForeArm":"RightHand","LeftUpLeg":"LeftLeg","RightUpLeg":"RightLeg","LeftLeg":"LeftFoot","RightLeg":"RightFoot","LeftFoot":"LeftToeBase","RightFoot":"RightToeBase"}
func _initialize(): call_deferred("run")
func source_name(name:String)->String:
	return "mixamorig_"+str(MAP.get(name,name))
func rest_world(s:Skeleton3D)->Array[Transform3D]:
	var result:Array[Transform3D]=[]
	for i in range(s.get_bone_count()):
		var parent:=s.get_bone_parent(i)
		result.append((result[parent] if parent>=0 else Transform3D.IDENTITY)*s.get_bone_rest(i))
	return result
func run():
	var src=load(SOURCE).instantiate()
	var dst=load(TARGET).instantiate()
	root.add_child(src)
	root.add_child(dst)
	var ss:Skeleton3D=src.find_children("*","Skeleton3D",true,false)[0]
	var ds:Skeleton3D=dst.find_children("*","Skeleton3D",true,false)[0]
	var sp:AnimationPlayer=src.find_children("*","AnimationPlayer",true,false)[0]
	var dp:AnimationPlayer=dst.find_children("*","AnimationPlayer",true,false)[0]
	var src_rest=rest_world(ss)
	var dst_rest=rest_world(ds)
	var original=sp.get_animation("mixamo_com")
	var timing:float=original.length
	var out:=Animation.new()
	out.resource_name="Running Arc retargeted"
	out.length=timing
	out.loop_mode=Animation.LOOP_LINEAR
	out.step=1.0/60.0
	var neutral=dp.get_animation("Idle")
	var tracks:Dictionary={}
	var pos_track:=-1
	for i in range(neutral.get_track_count()):
		var path:NodePath=neutral.track_get_path(i)
		if path.get_subname_count()==0:continue
		var name:=str(path.get_subname(path.get_subname_count()-1))
		var b:=ds.find_bone(name)
		if b<0:continue
		if neutral.track_get_type(i)==Animation.TYPE_ROTATION_3D:
			if ss.find_bone(source_name(name))<0:continue
			tracks[b]=out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(tracks[b],path)
		elif neutral.track_get_type(i)==Animation.TYPE_POSITION_3D and name=="Hips":
			pos_track=out.add_track(Animation.TYPE_POSITION_3D)
			out.track_set_path(pos_track,path)
	assert(tracks.size()>=20 and pos_track>=0)
	sp.play("mixamo_com")
	var hips:=ss.find_bone("mixamorig_Hips")
	var dhips:=ds.find_bone("Hips")
	var samples:=int(round(timing*60.0))
	var values:Array=[]
	var hips_y:Array[float]=[]
	var toe_heights:Array[float]=[]
	var source_toes:Array[float]=[]
	for i in range(samples+1):
		var t:=minf(timing,float(i)/60.0)
		sp.seek(t,true)
		ss.force_update_all_bone_transforms()
		var hip_pose:=ss.get_bone_global_pose(hips)
		# Remove the authored world heading; the game controller already steers.
		var unturn:=Basis(Vector3.UP,-hip_pose.basis.get_euler().y)
		var world:Array[Basis]=[]
		var points:Array[Vector3]=[]
		var local:Dictionary={}
		for j in range(ds.get_bone_count()):
			var parent:=ds.get_bone_parent(j)
			var parent_basis:Basis=world[parent] if parent>=0 else Basis.IDENTITY
			var sb:=ss.find_bone(source_name(ds.get_bone_name(j)))
			var basis:Basis
			if sb>=0 and tracks.has(j):
				var delta:Basis=unturn*ss.get_bone_global_pose(sb).basis.orthonormalized()*src_rest[sb].basis.orthonormalized().inverse()
				basis=(delta*dst_rest[j].basis.orthonormalized()).orthonormalized()
				var next_name:String=NEXT.get(ds.get_bone_name(j),"")
				if not next_name.is_empty():
					var sc:=ss.find_bone(source_name(next_name))
					var dc:=ds.find_bone(next_name)
					if sc>=0 and dc>=0:
						var desired:Vector3=(unturn*(ss.get_bone_global_pose(sc).origin-ss.get_bone_global_pose(sb).origin)).normalized()
						var current:Vector3=(basis*ds.get_bone_rest(dc).origin).normalized()
						if current.length_squared()>0.8 and desired.length_squared()>0.8:
							basis=(Basis(Quaternion(current,desired))*basis).orthonormalized()
				local[j]=(parent_basis.inverse()*basis).get_rotation_quaternion()
			else:
				basis=parent_basis*ds.get_bone_rest(j).basis.orthonormalized()
			world.append(basis)
			points.append((points[parent]+parent_basis*ds.get_bone_rest(j).origin) if parent>=0 else ds.get_bone_rest(j).origin)
		toe_heights.append(minf(points[ds.find_bone("LeftToeBase")].y,points[ds.find_bone("RightToeBase")].y))
		source_toes.append(minf(ss.get_bone_global_pose(ss.find_bone("mixamorig_LeftToeBase")).origin.y,ss.get_bone_global_pose(ss.find_bone("mixamorig_RightToeBase")).origin.y))
		values.append(local)
		hips_y.append(hip_pose.origin.y)
	# Retain modest vertical bob. The retarget rig uses centimetres internally.
	var average:=0.0
	for y in hips_y:average+=y
	average/=float(hips_y.size())
	var hip_rest:=ds.get_bone_rest(dhips).origin
	var source_ground:float=source_toes.min()
	for i in range(samples+1):
		var t:=minf(timing,float(i)/60.0)
		# Match endpoints softly rather than leave a heading jump at the loop seam.
		var edge:=clampf((float(i)-float(samples-5))/5.0,0.0,1.0)
		for b in tracks:
			var q:Quaternion=values[i][b]
			if edge>0.0:q=q.slerp(values[0][b],edge).normalized()
			out.rotation_track_insert_key(tracks[b],t,q)
		var toe_y:=lerpf(toe_heights[i],toe_heights[0],edge)
		var src_y:=lerpf(source_toes[i],source_toes[0],edge)
		# Calibrated lowest toe remains at least 5 cm above floor; retain natural small flight phase.
		var ground_bob:=clampf((src_y-source_ground)*70.0,0.0,8.0)
		out.position_track_insert_key(pos_track,t,Vector3(hip_rest.x,hip_rest.y-toe_y+5.2+ground_bob,hip_rest.z))
	var lib:=AnimationLibrary.new()
	lib.add_animation("running_arc",out)
	assert(ResourceSaver.save(lib,OUTPUT)==OK)
	print("MIXAMO: ",tracks.size()," rotation tracks, ",samples+1," samples, ",timing," seconds, root horizontal removed")
	quit()
