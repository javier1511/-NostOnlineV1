extends SceneTree
## Independent V7 asset/retarget review. Uses the real selector, controller,
## AnimationMixer, visible meshes and practice targets, not a mock avatar.
## --baseline allows existing V6 assets for validating the review itself.
## --capture renders the actual game and optional close-ups without focus.
const GAME = preload("res://arcade_view.tscn")
const CLASSES = preload("res://demo_classes.gd")
const AVATAR = preload("res://demo_avatar_display.gd")
const ASSIGN = preload("res://class_motion_assignments.gd")
const SKILLS = preload("res://class_skill_loadout.gd")
const GRAPHICS = preload("res://desktop_graphics.gd")
const OUT := "res://design/animation-lab/meshy-roster-v7-qa/"
const DT := 1.0/60.0
const CORE := ["Hips","Head","LeftArm","RightArm","LeftForeArm","RightForeArm","LeftHand","RightHand","LeftUpLeg","RightUpLeg","LeftLeg","RightLeg","LeftFoot","RightFoot","LeftToeBase","RightToeBase"]
const KIND := {"light":"meshy_combat/combo_1_2","heavy":"meshy_combat/pata_combo_matrix"}
const CANDIDATE_PATHS := {3:"monje_eclipse",4:"impulso",5:"espectro",6:"arcanista",7:"centinela"}
var outer:SubViewport
var view
var arena
var display
var rig:Skeleton3D
var capture := false
var capture_rest := false
var selector_gallery := false
var baseline := false
var asset_override := ""
var candidate_roster := false
var out := ""
var issues:Array[String] = []
var warnings:Array[String] = []
var screenshots:Array[String] = []
var records:Array[Dictionary] = []
var samples:Array[Dictionary] = []
var edges:Array[Vector3] = []
var shoe_samples := {"Left":[], "Right":[]}
var shoe_candidates:Dictionary = {}
var skin_rows:Array[Dictionary] = []
var class_key := ""
var rest_origin := Vector3.ZERO
var motion_profile := ""
var skill_profile := ""

func _initialize()->void:call_deferred("run")

func check(ok:bool,message:String)->bool:
	if not ok:
		issues.append(class_key+": "+message)
		printerr("ROSTER QA FAIL ",issues.back())
	return ok

func note(message:String)->void:
	warnings.append(class_key+": "+message)
	print("ROSTER QA REVIEW ",warnings.back())

func preferences()->Dictionary:
	var result:Dictionary={}
	for path in [ASSIGN.DEFAULT_PATH,SKILLS.DEFAULT_PATH,GRAPHICS.PATH]:
		result[path]=FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
	return result

func tick(move:=Vector3.ZERO,sprint:=false,vertical:=0.0)->void:
	arena.update_guard(false,DT)
	arena.advance_combo(DT)
	arena.step_mobility(DT,move,sprint,vertical)
	arena.anim.advance(DT)
	arena.energy=minf(100.0,arena.energy+8.0*DT)
	if not arena.hero.position.is_finite():check(false,"non-finite gameplay controller position")

func ticks(count:int,move:=Vector3.ZERO,sprint:=false,vertical:=0.0)->void:
	for _i in range(count):tick(move,sprint,vertical)

func shot(name:String,closeup:=false,rear:=false,ui:=false,sideview:=false)->void:
	if not capture:return
	var saved:Transform3D=arena.camera.global_transform
	var saved_size:float=arena.camera.size
	if closeup:
		var center:Vector3=arena.hero.global_position+Vector3.UP*0.95
		# Follow actual hero facing; no interruption of the gameplay tick clock.
		var rel:=Vector3(2.4,1.35,-3.7 if rear else 3.7)
		# View a combo from the side, away from the physical target in front.
		# Keeps hands and articulated feet visible alongside the confirmed target.
		if sideview:rel=Vector3(-4.25,1.48,-0.40 if rear else 0.40)
		arena.camera.global_position=center+arena.hero.global_basis.orthonormalized()*rel
		arena.camera.look_at(center,Vector3.UP)
		arena.camera.size=2.95
	view.buffer.size=Vector2i(1280,720)
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var image:Image=(outer if ui else view.buffer).get_texture().get_image()
	if check(not image.is_empty(),"empty native capture "+name):
		var path:=out.path_join(String(RenderingServer.get_current_rendering_method())+"_"+name+".png")
		if check(image.save_png(path)==OK,"cannot save capture "+name):screenshots.append(path)
	arena.camera.global_transform=saved
	arena.camera.size=saved_size

func mapped_name(index:int)->String:
	var source:Skeleton3D=display.source
	if index<0 or index>=display.mapping.size():return ""
	var i:int=display.mapping[index]
	return source.get_bone_name(i) if i>=0 and i<source.get_bone_count() else ""

func skin_bone(skin:Skin,bind_index:int)->int:
	if bind_index<0 or bind_index>=skin.get_bind_count():return -1
	var b:=skin.get_bind_bone(bind_index)
	if b<0:b=rig.find_bone(skin.get_bind_name(bind_index))
	return b if b<rig.get_bone_count() else -1

func textures_for(mat:Material)->Dictionary:
	if not mat is BaseMaterial3D:return {"type":mat.get_class() if mat else "none"}
	var result:Dictionary={"type":mat.get_class()}
	for slot in ["albedo_texture","normal_texture","roughness_texture","metallic_texture","ao_texture","orm_texture"]:
		# ORM materials and StandardMaterial3D expose different properties.
		var texture:Variant=mat.get(slot)
		if texture is Texture2D:
			result[slot]={"path":texture.resource_path,"size":[texture.get_width(),texture.get_height()]}
	result["normal_enabled"]=bool(mat.get("normal_enabled"))
	return result

func bind_vertex(row:Dictionary,index:int)->Dictionary:
	var verts:PackedVector3Array=row.vertices
	var joint_ids:PackedInt32Array=row.joints
	var weights:PackedFloat32Array=row.weights
	var count:int=row.influences
	var entries:Array[Dictionary]=[]
	var dominant:=-1
	var top:=0.0
	for j in range(count):
		var weight:=weights[index*count+j]
		if weight<=0.00001:continue
		var slot:=joint_ids[index*count+j]
		if slot<0 or slot>=row.bind_bones.size() or row.bind_bones[slot]<0:continue
		var bone:int=row.bind_bones[slot]
		entries.append({"bone":bone,"local":(row.bind_poses[slot] as Transform3D)*verts[index],"weight":weight})
		if weight>top:top=weight;dominant=bone
	var rest:=Vector3.ZERO
	for entry in entries:
		rest+=(rig.global_transform*(display.target_rest[entry.bone] as Transform3D)*(entry.local as Vector3))*float(entry.weight)
	return {"entries":entries,"rest":rest,"dominant":dominant,"weight":top,"vertex_index":index,"mesh_surface":row.get("surface","")}

func add_sample(row:Dictionary,i:int)->int:
	if row.sample_ids.has(i):return int(row.sample_ids[i])
	var id:=samples.size()
	samples.append(bind_vertex(row,i))
	row.sample_ids[i]=id
	return id

func shoe_pick(sample:Dictionary)->void:
	var bone:=mapped_name(sample.dominant)
	var side:="Left" if bone.begins_with("Left") else ("Right" if bone.begins_with("Right") else "")
	if side.is_empty() or not (bone.contains("Foot") or bone.contains("Toe")) or float(sample.weight)<0.65:return
	if not shoe_candidates.has(bone):shoe_candidates[bone]=[]
	var bucket:Array=shoe_candidates[bone]
	bucket.append(sample)
	# Keep foot and toe groups independent because whichever is lowest changes
	# with foot pitch. Use a larger candidate pool, bounded for large meshes.
	if bucket.size()>96:
		bucket.sort_custom(func(a,b):return a.rest.y<b.rest.y)
		bucket.resize(64)

func finalize_shoes()->void:
	for bone in shoe_candidates:
		var bucket:Array=shoe_candidates[bone]
		if bucket.is_empty():continue
		bucket.sort_custom(func(a,b):return a.rest.y<b.rest.y)
		var side:="Left" if String(bone).begins_with("Left") else "Right"
		var low:float=bucket[0].rest.y
		var sole:Array=bucket.filter(func(v):return v.rest.y<=low+0.035)
		for i in range(mini(12,sole.size())):shoe_samples[side].append(sole[i])
		for axis in [0,2]:
			sole.sort_custom(func(a,b):return a.rest[axis]<b.rest[axis])
			shoe_samples[side].append(sole[0]);shoe_samples[side].append(sole.back())

func model_audit(id:int)->Dictionary:
	samples.clear();edges.clear();skin_rows.clear();shoe_samples={"Left":[], "Right":[]};shoe_candidates.clear()
	rest_origin=arena.hero.global_position
	var loaded_path:String=display.model.scene_file_path
	var configured_path:String=asset_override if not asset_override.is_empty() else AVATAR.MODEL_PATHS.get(id,"")
	check(loaded_path==configured_path,"visible scene is not the registered model: "+loaded_path)
	if not baseline:check(loaded_path.contains("roster_v7"),"visible class still on previous model, not V7")
	check(rig!=display.source and rig.get_bone_count()>=22,"visible skeleton missing/hiding behind original")
	check(display.mapping.size()==rig.get_bone_count(),"retarget mapping size does not match visible rig")
	var mapped:Array[String]=[]
	for i in range(rig.get_bone_count()):
		var name:=mapped_name(i)
		if not name.is_empty():mapped.append(name)
		check(rig.get_bone_rest(i).is_finite(),"non-finite bind transform "+rig.get_bone_name(i))
	for name in CORE:check(mapped.has(name),"unmapped core bone "+name)
	var digits:Dictionary={"Left":0,"Right":0}
	for name in mapped:
		var low:=name.to_lower()
		if "thumb" in low or "index" in low or "middle" in low or "ring" in low or "pinky" in low or "little" in low:
			if low.begins_with("left"):digits.Left+=1
			elif low.begins_with("right"):digits.Right+=1
	if digits.Left<10 or digits.Right<10:note("finger articulation limited: "+str(digits)+"; inspect both authored combo fist poses")
	for mesh in display.original_meshes:check(not mesh.visible,"old reference mesh visible underneath the new class")
	var old_wardrobes:Array[String]=[]
	for attachment in rig.get_children():
		if String(attachment.name).begins_with("VestuarioB"):old_wardrobes.append(String(attachment.name))
	if not baseline:check(old_wardrobes.is_empty(),"old class ornaments still grafted onto the new model: "+str(old_wardrobes))
	var surfaces:Array[Dictionary]=[]
	var vertices:=0
	var triangles:=0
	var skinned_vertices:=0
	var invalid_weights:=0
	var max_weight_error:=0.0
	var bind_bad:=0
	var max_albedo:=0
	var normal_surfaces:=0
	var rest_bounds:=AABB()
	var first:=true
	for child in display.model.find_children("*","MeshInstance3D",true,false):
		var mesh:MeshInstance3D=child
		if not mesh.mesh:continue
		for s in range(mesh.mesh.get_surface_count()):
			var arr:=mesh.mesh.surface_get_arrays(s)
			var vs:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
			if vs.is_empty():continue
			var indices:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			vertices+=vs.size();triangles+=(indices.size() if not indices.is_empty() else vs.size())/3
			var source_tex:=textures_for(mesh.mesh.surface_get_material(s))
			var active_tex:=textures_for(mesh.get_active_material(s))
			surfaces.append({"mesh":String(mesh.name),"vertices":vs.size(),"triangles":(indices.size() if not indices.is_empty() else vs.size())/3,"skinned":mesh.skin!=null,"source_material":source_tex,"active_material":active_tex})
			if source_tex.has("albedo_texture"):
				var size:Array=source_tex.albedo_texture.size
				max_albedo=maxi(max_albedo,maxi(int(size[0]),int(size[1])))
			if source_tex.has("normal_texture"):normal_surfaces+=1
			if mesh.skin==null:continue
			if not check(arr[Mesh.ARRAY_BONES]!=null and arr[Mesh.ARRAY_WEIGHTS]!=null,"skin has no vertex bones or weights"):continue
			var joints:PackedInt32Array=arr[Mesh.ARRAY_BONES]
			var weights:PackedFloat32Array=arr[Mesh.ARRAY_WEIGHTS]
			var influence:=joints.size()/vs.size()
			if not check(influence in [4,8] and weights.size()==joints.size(),"invalid skin influence layout"):continue
			var bind_bones:PackedInt32Array=[]
			var bind_poses:Array[Transform3D]=[]
			for b in range(mesh.skin.get_bind_count()):
				bind_bones.append(skin_bone(mesh.skin,b));bind_poses.append(mesh.skin.get_bind_pose(b))
			var row:Dictionary={"vertices":vs,"joints":joints,"weights":weights,"influences":influence,"bind_bones":bind_bones,"bind_poses":bind_poses,"sample_ids":{},"surface":String(mesh.name)+":"+str(s)}
			skin_rows.append(row)
			skinned_vertices+=vs.size()
			for i in range(vs.size()):
				var total:=0.0
				var bad:=not vs[i].is_finite()
				var top_joint:=-1
				var best:=0.0
				for j in range(influence):
					var w:=weights[i*influence+j]
					var slot:=joints[i*influence+j]
					if not is_finite(w) or w<0.0:bad=true;continue
					if w>0.00001:
						if slot<0 or slot>=bind_bones.size() or bind_bones[slot]<0:bind_bad+=1;bad=true
						elif w>best:best=w;top_joint=bind_bones[slot]
					total+=w
				max_weight_error=maxf(max_weight_error,absf(total-1.0))
				if bad or total<0.97 or total>1.03:invalid_weights+=1
				var name:=mapped_name(top_joint)
				if best>=0.65 and (name.contains("Foot") or name.contains("Toe")):
					shoe_pick(bind_vertex(row,i))
				if i%maxi(1,vs.size()/900)==0:add_sample(row,i)
			# Deterministic sample of true triangle edges catches exploded cloth
			# and skin stretching, including pieces without a dedicated bone.
			var face_count:=(indices.size() if not indices.is_empty() else vs.size())/3
			for face in range(0,face_count,maxi(1,face_count/420)):
				var ids:PackedInt32Array=[]
				for corner in range(3):
					var j:=face*3+corner
					ids.append(add_sample(row,indices[j] if not indices.is_empty() else j))
				for pair in [[0,1],[1,2],[2,0]]:
					var p:int=ids[pair[0]];var q:int=ids[pair[1]]
					var length:float=(samples[p].rest as Vector3).distance_to(samples[q].rest)
					if length>0.003:edges.append(Vector3(p,q,length))
	finalize_shoes()
	for v in samples:
		if first:rest_bounds=AABB(v.rest,Vector3.ZERO);first=false
		else:rest_bounds=rest_bounds.expand(v.rest)
	check(vertices>500 and triangles>500 and skinned_vertices>500,"mesh too small or no visible skinned geometry")
	check(edges.size()>100 and samples.size()>200,"insufficient actual geometry samples for reliable skin QA")
	check(invalid_weights==0 and bind_bad==0,"invalid binds/weights or vertices: "+str(invalid_weights)+" / "+str(bind_bad))
	check(max_albedo>=512,"missing source albedo texture")
	if max_albedo<2048:note("source albedo below the 2K target: "+str(max_albedo))
	if normal_surfaces==0:note("no authored normal map; inspect texture depth and material definition in closeups")
	check(rest_bounds.size.y>=1.3 and rest_bounds.size.y<=2.5,"sampled skinned rest height unrealistic: "+str(rest_bounds.size.y))
	for side in shoe_samples:check(shoe_samples[side].size()>0,"no valid shoe samples on "+side)
	return {"path":loaded_path,"bones":rig.get_bone_count(),"mapped":mapped.size(),"finger_bones":digits,"vertices":vertices,"triangles":triangles,"skinned_vertices":skinned_vertices,"invalid_weights":invalid_weights,"max_weight_error":max_weight_error,"invalid_binds":bind_bad,"rest_size_m":str(rest_bounds.size),"sampled_vertices":samples.size(),"sampled_edges":edges.size(),"shoe_samples":{"Left":shoe_samples.Left.size(),"Right":shoe_samples.Right.size()},"surfaces":surfaces,"max_albedo_px":max_albedo,"normal_surfaces":normal_surfaces,"old_wardrobe_attachments":old_wardrobes}

func sample_world(sample:Dictionary,transforms:Array[Transform3D])->Vector3:
	var p:=Vector3.ZERO
	for e in sample.entries:p+=(transforms[e.bone]*(e.local as Vector3))*float(e.weight)
	return p

func pose_metrics(label:String,grounded:bool)->Dictionary:
	rig.force_update_all_bone_transforms()
	var transforms:Array[Transform3D]=[]
	for i in range(rig.get_bone_count()):
		var t:=rig.global_transform*rig.get_bone_global_pose(i)
		if not t.is_finite():check(false,"non-finite animated transform "+rig.get_bone_name(i))
		transforms.append(t)
	var positions:Array[Vector3]=[]
	var bounds:=AABB()
	for v in samples:
		var p:=sample_world(v,transforms)
		if not p.is_finite():check(false,"non-finite skinned vertex in "+label)
		bounds=AABB(p,Vector3.ZERO) if positions.is_empty() else bounds.expand(p)
		positions.append(p)
	var sole:Dictionary={}
	var floor_y:float=arena.ground_level
	for side in shoe_samples:
		var y:=INF
		for s in shoe_samples[side]:y=minf(y,sample_world(s,transforms).y-floor_y)
		sole[side]=y if is_finite(y) else null
		if grounded and is_finite(y) and y< -0.07:note("shoe penetration in "+label+" "+side+" "+str(snappedf(y,0.001))+" m")
	var stretched:=0
	var collapsed:=0
	var extreme:=0.0
	var stretch_regions:Dictionary={}
	var largest:Array[Dictionary]=[]
	for edge in edges:
		var ratio:float=positions[int(edge.x)].distance_to(positions[int(edge.y)])/edge.z
		extreme=maxf(extreme,ratio)
		if ratio>3.0:
			stretched+=1
			var va:Dictionary=samples[int(edge.x)];var vb:Dictionary=samples[int(edge.y)]
			var ba:=rig.get_bone_name(va.dominant) if int(va.dominant)>=0 else "unknown"
			var bb:=rig.get_bone_name(vb.dominant) if int(vb.dominant)>=0 else "unknown"
			var group:=ba+" → "+bb
			stretch_regions[group]=int(stretch_regions.get(group,0))+1
			largest.append({"ratio":ratio,"bones":group,"rest_from_hero_m":str(((va.rest as Vector3)+(vb.rest as Vector3))*0.5-rest_origin),"rest_length_m":edge.z,"posed_length_m":positions[int(edge.x)].distance_to(positions[int(edge.y)]),"vertices":[va.vertex_index,vb.vertex_index],"surface":va.mesh_surface,"endpoint_a_weights":va.entries.map(func(e):return {"bone":rig.get_bone_name(e.bone),"weight":e.weight}),"endpoint_b_weights":vb.entries.map(func(e):return {"bone":rig.get_bone_name(e.bone),"weight":e.weight})})
		if ratio<0.20:collapsed+=1
	var fraction:float=float(stretched)/maxi(1,edges.size())
	largest.sort_custom(func(a,b):return a.ratio>b.ratio)
	if largest.size()>8:largest.resize(8)
	check(fraction<0.025,"more than 2.5% of sampled real edges stretched >3x: "+label+" "+str(fraction))
	check(maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z))<3.6,"exploded visible geometry in "+label+" "+str(bounds.size))
	return {"state":label,"clip":String(arena.anim.assigned_animation),"speed_m_s":arena.actual_horizontal_speed,"height_m":arena.flight_height-floor_y,"shoe_clearance_m":sole,"posed_size_m":str(bounds.size),"max_edge_stretch":extreme,"fraction_edges_gt_3x":fraction,"collapsed_edges":collapsed,"stretched_bone_regions":stretch_regions,"most_stretched_edges":largest}

func combos(kind:String)->Dictionary:
	ticks(160)
	var target:Dictionary={}
	for row in arena.training_echoes:
		if row.get("immortal",false):target=row;break
	if not check(not target.is_empty(),"practice target missing"):return {}
	arena.hero.position=target.node.position+Vector3(1.02,0.0,0.0)
	arena.hero.position.y=arena.ground_level
	arena.camera.position=arena.hero.position+arena.CAMERA_OFFSET
	arena.energy=100.0
	var events:Dictionary={"count":0}
	var observer:=func(_a:String,_s:int,_p:float):events.count+=1
	arena.combo.impact.connect(observer)
	var accepted:bool=arena.request_combo(kind)
	if not check(accepted,"game refused "+kind+" combo"):
		arena.combo.impact.disconnect(observer);return {}
	var clip_id:String=arena.combo_visual_clip
	check(clip_id==KIND[kind],"wrong actual authored combo clip "+clip_id)
	var clip:Animation=arena.anim.get_animation(clip_id)
	if clip==null:
		arena.combo.impact.disconnect(observer);check(false,"combo animation missing");return {}
	check(int(clip.get_meta("source_fps",0))==60,"combo lost 60 fps source metadata")
	var scheduled:int=arena.combo.current_contact_count()
	var real_target:Dictionary=arena.combo_target
	var received:float=real_target.get("total_received",0.0)
	var seen_elapsed:=0.0
	var samples_report:Array[Dictionary]=[]
	var moments:Array[int]=[]
	for p in [0.27,0.51,0.76]:moments.append(roundi(clip.length*60.0*p))
	for i in range(ceili(clip.length*60.0)+80):
		tick()
		if arena.anim.current_animation==clip_id:seen_elapsed=maxf(seen_elapsed,arena.anim.current_animation_position)
		if moments.has(i):
			samples_report.append(pose_metrics(kind+"_%03d"%i,true))
			await shot(class_key+"_"+kind+"_%03d"%i,true,i==moments[1],false,true)
	arena.combo.impact.disconnect(observer)
	check(seen_elapsed>=clip.length*0.88,"full source clip was cut off")
	check(events.count==scheduled and scheduled>0,"actual combo events incomplete")
	check(float(real_target.get("total_received",0.0))>received,"practice target didn't receive confirmed animation feedback")
	return {"clip":clip_id,"duration_s":clip.length,"elapsed_s":seen_elapsed,"events":events.count,"scheduled_events":scheduled,"target_confirmed":float(real_target.get("total_received",0.0))>received,"poses":samples_report}

func route(id:int)->Dictionary:
	class_key="%02d"%id
	if candidate_roster:
		asset_override="res://assets/demo-almas/class_models/roster_v7/"+CANDIDATE_PATHS[id]+".glb"
	check(arena.can_switch_class(),"controller cannot enter class selection")
	view._open_class_picker()
	check(view.class_picker.visible,"real class selector didn't open")
	if id==3 and asset_override.is_empty():await shot("00_selector",false,false,true)
	var pos:int=CLASSES.ACTIVE_IDS.find(id)
	var portrait:Texture2D=view.class_portraits[pos].texture
	check(portrait!=null,"missing class portrait")
	if not baseline and asset_override.is_empty() and portrait!=null:check(portrait.resource_path.contains("roster_v7") or portrait.resource_path.contains("conceptos-v2"),"selector still shows old portrait: "+portrait.resource_path)
	view.class_cards[pos].pressed.emit()
	check(not view.class_picker.visible and arena.active_class_index==id,"real selector changed wrong class")
	display=arena.avatar_display
	if not asset_override.is_empty():
		# Candidate-only review before changing the public model registry.
		# The real controller/selector are still exercised; only its visual
		# skin is substituted in this temporary review scene.
		check(display.select(id,asset_override),"candidate override could not load the new rig")
		view._refresh_character_presentation()
		arena._refresh_current_class_motion()
	if not check(display.active and display.target!=null and display.current_class==id,"new visual avatar failed to activate"):return {"class_id":id,"failed":true}
	rig=display.target
	arena.hero.position=Vector3(-24,0,29)
	arena.camera.position=arena.hero.position+arena.CAMERA_OFFSET
	arena.hero.rotation.y=0.0
	ticks(60)
	var record:=model_audit(id)
	record.class_id=id;record.class_name=arena.active_class_name;record.portrait=portrait.resource_path if portrait else ""
	if capture and capture_rest:
		# Passive source geometry viewed in the actual game's renderer; reset
		# only the temporary test skeleton and immediately restore its live pose.
		rig.reset_bone_poses();rig.force_update_all_bone_transforms()
		await shot(class_key+"_source_rest",true);await shot(class_key+"_source_rest_rear",true,true)
		display.sync(true,[],arena.ground_level)
	var poses:Array[Dictionary]=[pose_metrics("idle",true)]
	var sole:Dictionary=poses[0].shoe_clearance_m
	if sole.Left!=null and sole.Right!=null:
		var low:=minf(float(sole.Left),float(sole.Right))
		if not baseline:check(low>=-0.045 and low<=0.09,"visible idle soles float/sink: "+str(low)+"m")
	await shot(class_key+"_idle_front",true)
	await shot(class_key+"_idle_rear",true,true)
	var dir:=Vector3(0.08,0,-1).normalized()
	ticks(100,dir)
	check(arena.last_clip=="style/normal" and arena.anim.assigned_animation=="v4_monk_run_normal","natural run not active")
	poses.append(pose_metrics("run",true));await shot(class_key+"_run",true)
	ticks(70,dir,true)
	check(arena.last_clip=="style/sprint" and arena.anim.assigned_animation=="style/runfast" and arena.actual_horizontal_speed>8.5,"native RunFast sprint not active")
	poses.append(pose_metrics("sprint",true));await shot(class_key+"_sprint",true)
	arena.set_flight(true);ticks(85,dir)
	check(arena.last_clip=="style/glide" and arena.flying,"glide not active")
	poses.append(pose_metrics("glide",false));await shot(class_key+"_glide",true,true)
	ticks(54,dir,true)
	check(arena.last_clip=="style/boost" and arena.flying,"aerial sprint not active")
	poses.append(pose_metrics("boost",false));await shot(class_key+"_boost",true,true)
	arena.set_flight(false);ticks(235,Vector3.ZERO,false,-1.0)
	check(arena.last_clip=="Idle" and not arena.flying and arena.actual_horizontal_speed<0.05,"landing didn't restore idle")
	poses.append(pose_metrics("landed",true))
	record.poses=poses
	record.combos={"J":await combos("light"),"K":await combos("heavy")}
	ticks(180)
	print("ROSTER QA ",arena.active_class_name," | ",rig.get_bone_count()," bones | ",record.vertices," vertices | ",record.triangles," triangles | 6 mobility poses and J/K reviewed")
	return record

func gallery_route(id:int)->Dictionary:
	# Short native evidence pass after all candidates have passed movement
	# and the strict headless route. Every portrait and model comes through
	# the newly registered production selector, never through an override.
	class_key="%02d"%id
	view._open_class_picker()
	check(view.class_picker.visible,"production selector failed")
	if id==3:await shot("00_selector",false,false,true)
	var pos:int=CLASSES.ACTIVE_IDS.find(id)
	var portrait:Texture2D=view.class_portraits[pos].texture
	check(portrait!=null and portrait.resource_path.contains("roster_v7"),"old production portrait")
	view.class_cards[pos].pressed.emit()
	check(not view.class_picker.visible and arena.active_class_index==id,"selector changed wrong class")
	display=arena.avatar_display
	if not check(display.active and display.target!=null and display.current_class==id,"failed to load new production class"):
		return {"class_id":id,"failed":true}
	var path:String=display.model.scene_file_path
	check(path==AVATAR.MODEL_PATHS[id] and path.contains("roster_v7"),"wrong production model")
	arena.hero.position=Vector3(-24,0,29)
	arena.camera.position=arena.hero.position+arena.CAMERA_OFFSET
	arena.hero.rotation.y=0.0
	ticks(60)
	await shot(class_key+"_final_appearance",true)
	return {"class_id":id,"class_name":arena.active_class_name,"path":path,"portrait":portrait.resource_path if portrait else ""}

func run()->void:
	var args:=OS.get_cmdline_user_args()
	baseline=args.has("--baseline")
	capture=args.has("--capture") and DisplayServer.get_name()!="headless"
	capture_rest=args.has("--rest")
	selector_gallery=args.has("--selector-gallery")
	candidate_roster=args.has("--candidate-roster")
	for option in args:
		if option.begins_with("--asset="):asset_override=option.trim_prefix("--asset=")
	root.size=Vector2i(96,96) if capture else Vector2i(1280,720)
	if capture:
		root.borderless=true;root.set_flag(Window.FLAG_NO_FOCUS,true)
		root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
	out=ProjectSettings.globalize_path(OUT)
	if baseline:out=out.path_join("baseline")
	if not asset_override.is_empty() or candidate_roster:out=out.path_join("candidates")
	assert(DirAccess.make_dir_recursive_absolute(out)==OK)
	var before:=preferences()
	motion_profile="user://roster_v7_motion_%d.cfg"%OS.get_process_id()
	skill_profile="user://roster_v7_skill_%d.cfg"%OS.get_process_id()
	outer=SubViewport.new();outer.size=Vector2i(1280,720);outer.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(outer)
	view=GAME.instantiate();outer.add_child(view)
	await process_frame
	arena=view.arena;arena.set_physics_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	arena.motion_assignments.setup(arena.anim,motion_profile)
	arena.skill_loadout.setup(skill_profile)
	arena.combo_audio.enabled=false
	if capture:
		view.desktop_graphics.choose(1,false);view._apply_desktop_graphics()
		view.buffer.size=Vector2i(1280,720)
	check(view.class_cards.size()==5 and view.class_portraits.size()==5,"selector does not have the five accepted classes")
	var classes:Array=CLASSES.ACTIVE_IDS.duplicate()
	for option in args:
		if option.begins_with("--class="):
			var id:=int(option.get_slice("=",1));classes=[id] if CLASSES.ACTIVE_IDS.has(id) else []
		elif option.begins_with("--classes="):
			classes=[]
			for value in option.trim_prefix("--classes=").split(","):
				var id:=int(value)
				if CLASSES.ACTIVE_IDS.has(id) and not classes.has(id):classes.append(id)
	if not asset_override.is_empty() and classes.size()!=1 and not candidate_roster:
		printerr("Candidate preview requires exactly one --class=X");quit(2);return
	if selector_gallery and (not capture or not asset_override.is_empty() or candidate_roster or baseline):
		printerr("Gallery requires --capture and production routes");quit(2);return
	for id in classes:
		if selector_gallery:records.append(await gallery_route(id))
		else:records.append(await route(id))
	class_key="global"
	check(before==preferences(),"real player preferences changed")
	for path in [motion_profile,skill_profile]:
		if FileAccess.file_exists(path):check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK,"temporary profile cleanup failed")
	var renderer:=String(RenderingServer.get_current_rendering_method()) if capture else "headless"
	var label:PackedStringArray=[]
	for id in classes:label.append(str(id))
	var suffix:=renderer+"-"+"-".join(label) if classes.size()!=CLASSES.ACTIVE_IDS.size() else renderer
	if selector_gallery:suffix="gallery-"+suffix
	var report:=FileAccess.open(out.path_join("qa-"+suffix+".json"),FileAccess.WRITE)
	assert(report!=null)
	report.store_string(JSON.stringify({"pass":issues.is_empty(),"baseline":baseline,"candidate_override":asset_override if not candidate_roster else "roster_v7 batch","selector_gallery":selector_gallery,"renderer":renderer,"classes":classes,"records":records,"errors":issues,"visual_review_notes":warnings,"native_images":screenshots,"preferences_unchanged":before==preferences()},"  "))
	report.close()
	print("MESHY ROSTER ","PASS" if issues.is_empty() else "FAIL"," | ",classes.size()," classes | ",issues.size()," errors | ",warnings.size()," review notes | ",screenshots.size()," captures")
	quit(0 if issues.is_empty() else 1)
