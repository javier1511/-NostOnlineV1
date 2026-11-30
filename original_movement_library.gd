extends RefCounted
## Original non-combat exploration and locomotion clips for the retained rig.
## The only source assets are the project's own approved walk/idle motion tracks.
## Controller-owned navigation stays separate; all clips are authored in-place.
const STYLE = preload("res://mobility_style.gd")
const LIBRARY_NAME := "movement"
const LABELS := {
	"movement/marcha_calmada":"Marcha calmada",
	"movement/marcha_rapida":"Marcha rápida",
	"movement/marcha_atras":"Marcha hacia atrás",
	"movement/paso_lateral_izquierdo":"Paso lateral izquierdo",
	"movement/paso_lateral_derecho":"Paso lateral derecho",
	"movement/giro_visual_izquierdo":"Giro visual izquierdo",
	"movement/giro_visual_derecho":"Giro visual derecho",
	"movement/respiracion":"Respiración tranquila",
	"movement/cambio_de_peso":"Cambio de peso",
	"movement/observar_entorno":"Observar el entorno",
	"movement/mirar_arriba":"Mirar hacia arriba",
	"movement/estudiar_suelo":"Estudiar el suelo"
}
const CLIP_INFO := {
	"marcha_calmada": {"duration":1.44,"loop":true,"family":"locomotion"},
	"marcha_rapida": {"duration":0.78,"loop":true,"family":"locomotion"},
	"marcha_atras": {"duration":1.10,"loop":true,"family":"locomotion"},
	"paso_lateral_izquierdo": {"duration":1.02,"loop":true,"family":"locomotion"},
	"paso_lateral_derecho": {"duration":1.02,"loop":true,"family":"locomotion"},
	"giro_visual_izquierdo": {"duration":0.96,"loop":false,"family":"locomotion"},
	"giro_visual_derecho": {"duration":0.96,"loop":false,"family":"locomotion"},
	"respiracion": {"duration":3.60,"loop":true,"family":"exploration"},
	"cambio_de_peso": {"duration":3.20,"loop":true,"family":"exploration"},
	"observar_entorno": {"duration":3.40,"loop":false,"family":"exploration"},
	"mirar_arriba": {"duration":2.10,"loop":false,"family":"exploration"},
	"estudiar_suelo": {"duration":2.40,"loop":false,"family":"exploration"}
}

static func install(anim: AnimationPlayer) -> void:
	if anim == null or anim.has_animation_library(LIBRARY_NAME):
		return
	assert(anim.has_animation("Idle"), "Exploration requires the project's original idle")
	assert(anim.has_animation("custom/walk"), "Exploration requires the project's walk library")
	var skeletons := anim.get_parent().find_children("*","Skeleton3D",true,false)
	assert(not skeletons.is_empty(),"Exploration requires the retained skeleton")
	var skeleton := skeletons[0] as Skeleton3D
	var idle := anim.get_animation("Idle")
	var walk := anim.get_animation("custom/walk")
	var back := anim.get_animation("Walk_Backward_inplace") if anim.has_animation("Walk_Backward_inplace") else walk
	var tracks := STYLE._collect_tracks([idle,walk,back],skeleton)
	var rotation_indices: Dictionary = {}
	var position_indices: Dictionary = {}
	for i in range(tracks.size()):
		var track: Dictionary = tracks[i]
		if track.type == Animation.TYPE_ROTATION_3D:
			rotation_indices[track.bone] = i
		elif track.type == Animation.TYPE_POSITION_3D:
			position_indices[track.bone] = i
	# Explicit tracks prevent stale pose state after switching from another clip.
	# Preserve finger and auxiliary joint poses rather than removing them.
	var skeleton_path := String(tracks[0].path).get_slice(":",0)
	for i in range(skeleton.get_bone_count()):
		var bone := skeleton.get_bone_name(i)
		if not rotation_indices.has(bone):
			rotation_indices[bone]=tracks.size()
			tracks.append({"path":NodePath(skeleton_path+":"+bone),"bone":bone,"type":Animation.TYPE_ROTATION_3D,"rest":skeleton.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()})
	if not position_indices.has("Hips"):
		position_indices["Hips"]=tracks.size()
		tracks.append({"path":NodePath(skeleton_path+":Hips"),"bone":"Hips","type":Animation.TYPE_POSITION_3D,"rest":skeleton.get_bone_rest(skeleton.find_bone("Hips")).origin})
	var context := {"skeleton":skeleton,"tracks":tracks,"rotations":rotation_indices,"positions":position_indices}
	var neutral := STYLE._sample_pose(idle,0.0,tracks)
	# Start original exploration poses from an upright torso. The arm/leg
	# directions below then produce a relaxed stance without a T-pose.
	for bone in ["Hips","Spine02","Spine01","Spine","neck","Head"]:
		var slot:int=rotation_indices[bone]
		neutral[slot]=tracks[slot].rest
	context["neutral"]=neutral
	var lib := AnimationLibrary.new()
	for name in CLIP_INFO:
		var info:Dictionary=CLIP_INFO[name]
		var clip:Animation
		if name.begins_with("marcha_"):
			clip=_gait(name,back if name=="marcha_atras" else walk,info.duration,context)
		else:
			clip=_authored(name,info.duration,info.loop,context)
		lib.add_animation(name,clip)
	anim.add_animation_library(LIBRARY_NAME,lib)

static func _gait(name:String,source:Animation,duration:float,ctx:Dictionary)->Animation:
	var tracks:Array[Dictionary]=ctx.tracks
	var clip:=STYLE._new_clip(duration,true,tracks)
	var first:=STYLE._sample_pose(source,0.0,tracks)
	var last:=STYLE._sample_pose(source,source.length,tracks)
	var frames:=maxi(2,ceili(duration*60.0))
	var first_pose:Array=[]
	for frame in range(frames+1):
		var phase:=float(frame)/frames
		if frame==frames:
			STYLE._write_frame(clip,duration,first_pose)
			continue
		var pose:=STYLE._sample_pose(source,phase*source.length,tracks)
		# Preserve the project's actual foot timing and close the original
		# gait seam over its last quarter. The new pacing and torso style
		# are separate from the source motion.
		var correction:=STYLE._ease((phase-0.74)/0.26)
		for i in range(pose.size()):
			if pose[i] is Quaternion:
				var q:Quaternion=pose[i]
				var end:Quaternion=last[i]
				var begin:Quaternion=first[i]
				pose[i]=(q*Quaternion.IDENTITY.slerp(end.inverse()*begin,correction)).normalized()
			else:
				pose[i]+=(first[i]-last[i])*correction
		var rotations:Dictionary=ctx.rotations
		var walk_wave:=sin(TAU*phase)
		var energetic:=name=="marcha_rapida"
		var backwards:=name=="marcha_atras"
		# Upper silhouette distinguishes a quiet stroll, hurried walk,
		# and backwards exploration. No travel is baked into Hips.
		_delta(pose,rotations,"Spine02",4.0 if energetic else -2.5 if backwards else -1.8,0.8*walk_wave,0.7*walk_wave)
		_delta(pose,rotations,"Spine01",3.5 if energetic else -1.2,2.2*walk_wave if energetic else 0.8*walk_wave,-0.5*walk_wave)
		_delta(pose,rotations,"neck",-4.0 if energetic else -1.5,0.5*walk_wave,0.0)
		for side in ["Left","Right"]:
			var sign:=1.0 if side=="Left" else -1.0
			if energetic:
				_delta(pose,rotations,side+"Arm",3.3*walk_wave*sign,0.0,1.0*sign)
				_delta(pose,rotations,side+"ForeArm",-2.5*walk_wave*sign,0.0,0.0)
			elif not backwards:
				# Relax the wrist and shoulder arc without changing the steps.
				_delta(pose,rotations,side+"Arm",-1.0*walk_wave*sign,0.0,0.0)
				_delta(pose,rotations,side+"Hand",-2.0*sign,0.0,0.0)
		_ground_gait(pose,ctx)
		if frame==0:
			first_pose=pose.duplicate(true)
		STYLE._write_frame(clip,duration*phase,pose)
	_polish_gait_wrap(clip)
	return clip

static func _rotation_step(a:Quaternion,b:Quaternion)->Vector3:
	# Local-track quaternion displacement in a consistent coordinate frame.
	var q:Quaternion=(b*a.inverse()).normalized()
	if q.w<0.0:
		q=Quaternion(-q.x,-q.y,-q.z,-q.w)
	var axis:=Vector3(q.x,q.y,q.z)
	return axis.normalized()*2.0*atan2(axis.length(),q.w) if axis.length_squared()>0.0000000001 else Vector3.ZERO

static func _apply_rotation_step(pose:Quaternion,step:Vector3)->Quaternion:
	return (Quaternion(step.normalized(),step.length())*pose).normalized() if step.length_squared()>0.0000000001 else pose

static func _polish_gait_wrap(clip:Animation)->void:
	# Equal endpoints alone are not enough: source gait derivatives may differ
	# either side of the wrap. Match the nearest samples' tangent, blending
	# that small correction into a short window on both sides. The original
	# duration, phase, footfall order and in-place horizontal root are retained.
	for track in range(clip.get_track_count()):
		var n:=clip.track_get_key_count(track)
		var last:=n-1
		var window:=clampi(roundi(last*0.12),4,10)
		if last<window*2+2:
			continue
		var rotation:=clip.track_get_type(track)==Animation.TYPE_ROTATION_3D
		var begin:Variant=clip.track_get_key_value(track,0)
		var next:Variant=clip.track_get_key_value(track,1)
		var previous:Variant=clip.track_get_key_value(track,last-1)
		var forward_offset:Vector3
		var backward_offset:Vector3
		if rotation:
			var average:=(_rotation_step(previous,begin)+_rotation_step(begin,next))*0.5
			forward_offset=_rotation_step(next,_apply_rotation_step(begin,average))
			backward_offset=_rotation_step(previous,_apply_rotation_step(begin,-average))
		else:
			var average:Vector3=(next-previous)*0.5
			forward_offset=begin+average-next
			backward_offset=begin-average-previous
		for k in range(1,window+1):
			var amount:=float(k)*(1.0-STYLE._ease(float(k-1)/maxf(float(window-1),1.0)))
			for endpoint in [true,false]:
				var i:=k if endpoint else last-k
				var offset:Vector3=(forward_offset if endpoint else backward_offset)*amount
				var v:Variant=clip.track_get_key_value(track,i)
				clip.track_set_key_value(track,i,_apply_rotation_step(v,offset) if rotation else v+offset)

static func _ground_gait(pose:Array,ctx:Dictionary)->void:
	# The reused source walk had a small lift from retargeting. Adjust vertical
	# pose offset from the lowest toe marker, never horizontal displacement.
	# This is a lab pose correction, not a runtime locomotion solver.
	var skeleton:Skeleton3D=ctx.skeleton
	var rotations:Dictionary=ctx.rotations
	var positions:Dictionary=ctx.positions
	var transforms:Array[Transform3D]=[]
	for i in range(skeleton.get_bone_count()):
		var name:=skeleton.get_bone_name(i)
		var rest:=skeleton.get_bone_rest(i)
		var ridx:int=rotations.get(name,-1)
		var pidx:int=positions.get(name,-1)
		var q:Quaternion=pose[ridx] if ridx>=0 else rest.basis.orthonormalized().get_rotation_quaternion()
		var location:Vector3=pose[pidx] if pidx>=0 else rest.origin
		var parent:=skeleton.get_bone_parent(i)
		var local:=Transform3D(Basis(q),location)
		transforms.append(transforms[parent]*local if parent>=0 else local)
	var left:=transforms[skeleton.find_bone("LeftToeBase")].origin.y
	var right:=transforms[skeleton.find_bone("RightToeBase")].origin.y
	# A soft minimum avoids popping between stance feet.
	var difference:=maxf(0.0,2.0-absf(left-right))
	var lowest:=minf(left,right)-difference*difference/8.0
	var hip_idx:int=positions["Hips"]
	var h:Vector3=pose[hip_idx]
	h.y-=clampf(lowest-1.8,-2.0,20.0)
	pose[hip_idx]=h

static func _delta(pose:Array,rotations:Dictionary,bone:String,pitch:float,yaw:float,roll:float)->void:
	if not rotations.has(bone):
		return
	var idx:int=rotations[bone]
	pose[idx]=(STYLE._yaw(yaw)*STYLE._roll(roll)*STYLE._pitch(pitch)*pose[idx]).normalized()

static func _pulse(p:float,start:float,peak:float,finish:float)->float:
	if p<start or p>finish:
		return 0.0
	if p<=peak:
		return STYLE._ease((p-start)/maxf(peak-start,0.0001))
	return 1.0-STYLE._ease((p-peak)/maxf(finish-peak,0.0001))

static func _pose_controls(name:String,p:float)->Dictionary:
	var theta:=TAU*p
	var controls:Dictionary={"hip_x":0.0,"hip_y":0.0,"pelvis_yaw":0.0,"pelvis_roll":0.0,
		"lean":0.0,"torso_yaw":0.0,"head_yaw":0.0,"head_pitch":0.0,"resp":0.0,
		"arm_swing":0.0,"arm_out":0.0,"feet":{"Left":Vector3(15.0,13.1,0.0),"Right":Vector3(-15.0,13.1,0.0)}}
	if name.begins_with("paso_lateral_"):
		var sign:=1.0 if name.ends_with("izquierdo") else -1.0
		var widening:=0.5-0.5*cos(theta)
		var lead:="Left" if sign>0.0 else "Right"
		var trail:="Right" if sign>0.0 else "Left"
		var lead_lift:=maxf(0.0,sin(theta))*8.0
		var trail_lift:=maxf(0.0,-sin(theta))*8.0
		controls.feet[lead]=Vector3(sign*(15.0+22.0*widening),13.1+lead_lift,0.0)
		controls.feet[trail]=Vector3(-sign*(15.0+6.0*widening),13.1+trail_lift,0.0)
		controls.hip_x=sign*(4.6*widening-4.5*sin(theta))
		controls.hip_y=-4.0*widening
		controls.pelvis_roll=-sign*3.3*sin(theta)
		controls.torso_yaw=sign*3.6*widening
		controls.head_yaw=sign*8.0
		controls.arm_swing=3.5*sin(theta)
		controls.arm_out=4.4*widening
	elif name.begins_with("giro_visual_"):
		var sign:=1.0 if name.ends_with("izquierdo") else -1.0
		var lead:="Left" if sign>0.0 else "Right"
		var trail:="Right" if sign>0.0 else "Left"
		var look:=_pulse(p,0.03,0.29,0.94)
		var turn:=_pulse(p,0.15,0.55,0.97)
		var step:=_pulse(p,0.24,0.55,0.83)
		controls.head_yaw=sign*28.0*look
		controls.torso_yaw=sign*18.0*turn
		controls.pelvis_yaw=sign*13.0*turn
		controls.hip_x=-sign*3.0*step
		controls.hip_y=-1.6*step
		controls.feet[lead]=Vector3(sign*(15.0+8.0*step),13.1+6.0*step,6.0*step)
		controls.feet[trail]=Vector3(-sign*15.0,13.1,-2.5*turn)
		controls.arm_swing=4.0*turn*sign
	elif name=="respiracion":
		controls.resp=sin(theta)
		controls.hip_y=0.7*sin(theta)
		controls.lean=-0.65*sin(theta)
		controls.head_pitch=0.9*sin(theta)
	elif name=="cambio_de_peso":
		controls.hip_x=7.4*sin(theta)
		controls.hip_y=-1.7*sin(theta)*sin(theta)
		controls.pelvis_roll=-2.6*sin(theta)
		controls.lean=1.2*sin(theta)
		controls.torso_yaw=4.2*sin(theta)
		controls.head_yaw=-2.1*sin(theta)
		controls.resp=sin(2.0*theta)
	elif name=="observar_entorno":
		var left:=_pulse(p,0.04,0.26,0.45)
		var right:=_pulse(p,0.48,0.70,0.96)
		controls.head_yaw=35.0*(left-right)
		controls.torso_yaw=12.0*(left-right)
		controls.hip_x=2.5*(left-right)
		controls.head_pitch=-3.0*(left+right)
		controls.pelvis_roll=-1.2*(left-right)
	elif name=="mirar_arriba":
		var lift:=_pulse(p,0.07,0.46,0.95)
		controls.head_pitch=-32.0*lift
		controls.lean=-4.5*lift
		controls.resp=1.5*lift
		controls.arm_out=2.0*lift
	elif name=="estudiar_suelo":
		var bow:=_pulse(p,0.10,0.49,0.96)
		controls.hip_y=-7.5*bow
		controls.lean=15.0*bow
		controls.head_pitch=13.0*bow
		controls.arm_out=3.0*bow
	return controls

static func _authored(name:String,duration:float,looped:bool,ctx:Dictionary)->Animation:
	var tracks:Array[Dictionary]=ctx.tracks
	var clip:=STYLE._new_clip(duration,looped,tracks)
	var frames:=maxi(2,ceili(duration*60.0))
	var first_pose:Array=[]
	for frame in range(frames+1):
		var p:=float(frame)/frames
		var pose:=first_pose if frame==frames and looped else _ground_pose(_pose_controls(name,p),ctx)
		if frame==0:
			first_pose=pose.duplicate(true)
		STYLE._write_frame(clip,duration*p,pose)
	return clip

static func _ground_pose(c:Dictionary,ctx:Dictionary)->Array:
	var skeleton:Skeleton3D=ctx.skeleton
	var tracks:Array[Dictionary]=ctx.tracks
	var rotations:Dictionary=ctx.rotations
	var positions:Dictionary=ctx.positions
	var values:Array=ctx.neutral.duplicate(true)
	var hip_idx:int=positions["Hips"]
	var hip:Vector3=tracks[hip_idx].rest
	hip.x+=c.hip_x
	# Hips may shift over the planted feet inside the pose, but the
	# shift is centred and returns to zero. The controller owns travel.
	hip.y-=6.5
	hip.y+=c.hip_y
	values[hip_idx]=hip
	var world_rotations:Array[Quaternion]=[]
	var world_positions:Array[Vector3]=[]
	var leg_knees:Dictionary={}
	var leg_ankles:Dictionary={}
	for i in range(skeleton.get_bone_count()):
		var bone:=skeleton.get_bone_name(i)
		var idx:int=rotations.get(bone,-1)
		var rest:=skeleton.get_bone_rest(i)
		var local_q:Quaternion=values[idx] if idx>=0 else rest.basis.orthonormalized().get_rotation_quaternion()
		var parent_id:=skeleton.get_bone_parent(i)
		var parent_q:=world_rotations[parent_id] if parent_id>=0 else Quaternion.IDENTITY
		var pidx:int=positions.get(bone,-1)
		var local_pos:Vector3=values[pidx] if pidx>=0 else rest.origin
		var origin:Vector3=world_positions[parent_id]+parent_q*local_pos if parent_id>=0 else local_pos
		var global_q:Quaternion=(parent_q*local_q).normalized()
		match bone:
			"Hips":
				global_q=(STYLE._yaw(c.pelvis_yaw)*STYLE._roll(c.pelvis_roll)*global_q).normalized()
			"Spine02":
				global_q=(STYLE._yaw(c.torso_yaw*0.37)*STYLE._pitch(c.lean*0.39)*global_q).normalized()
			"Spine01":
				global_q=(STYLE._yaw(c.torso_yaw*0.39)*STYLE._pitch(c.lean*0.42+c.resp*0.45)*global_q).normalized()
			"Spine":
				global_q=(STYLE._yaw(c.torso_yaw*0.24)*STYLE._pitch(c.lean*0.19+c.resp*0.55)*global_q).normalized()
			"neck":
				global_q=(STYLE._yaw(c.head_yaw*0.44)*STYLE._pitch(c.head_pitch*0.52)*global_q).normalized()
			"Head":
				global_q=(STYLE._yaw(c.head_yaw*0.56)*STYLE._pitch(c.head_pitch*0.48)*global_q).normalized()
		var desired:=Vector3.ZERO
		if bone.begins_with("Left") or bone.begins_with("Right"):
			var side:="Left" if bone.begins_with("Left") else "Right"
			var sign:=1.0 if side=="Left" else -1.0
			if bone==side+"Arm":
				desired=Vector3(sign*(0.25+0.012*c.arm_out),-0.95+0.005*c.resp,0.12+sign*0.019*c.arm_swing)
			elif bone==side+"ForeArm":
				desired=Vector3(sign*(0.14+0.009*c.arm_out),-0.94,0.31+sign*0.032*c.arm_swing)
			elif bone==side+"Hand":
				desired=Vector3(sign*0.11,-0.92,0.34+sign*0.017*c.arm_swing)
			elif bone==side+"UpLeg":
				var lower:=skeleton.find_bone(side+"Leg")
				var foot:=skeleton.find_bone(side+"Foot")
				var l1:=skeleton.get_bone_rest(lower).origin.length()
				var l2:=skeleton.get_bone_rest(foot).origin.length()
				var ankle:Vector3=c.feet[side]
				var solved:=_leg_target(origin,ankle,l1,l2,sign)
				leg_knees[side]=solved[0]
				leg_ankles[side]=solved[1]
				desired=solved[0]-origin
			elif bone==side+"Leg" and leg_ankles.has(side):
				desired=leg_ankles[side]-origin
			elif bone==side+"Foot":
				desired=Vector3(sign*0.055,-0.64,0.77)
			elif bone==side+"ToeBase":
				desired=Vector3(sign*0.06,0.0,0.998)
		if desired.length_squared()>0.001:
			global_q=(Quaternion((global_q*Vector3.UP).normalized(),desired.normalized())*global_q).normalized()
		if idx>=0:
			values[idx]=(parent_q.inverse()*global_q).normalized()
		world_rotations.append(global_q)
		world_positions.append(origin)
	return values

static func _leg_target(origin:Vector3,ankle:Vector3,l1:float,l2:float,sign:float)->Array[Vector3]:
	var axis:=(ankle-origin).normalized()
	var distance:=clampf(ankle.distance_to(origin),absf(l1-l2)+0.01,l1+l2-0.015)
	var along:=(l1*l1-l2*l2+distance*distance)/(2.0*distance)
	var radius:=sqrt(maxf(0.0,l1*l1-along*along))
	var pole:=Vector3(sign*0.14,0.0,1.0)
	pole=(pole-axis*axis.dot(pole)).normalized()
	return [origin+axis*along+pole*radius,origin+axis*distance]
