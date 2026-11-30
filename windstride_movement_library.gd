extends RefCounted
## Three original, in-place movement personalities for NostOnline. The local
## rig and its existing validated step cadence are the only source assets.
## Ground contacts/root retain their source; swing recovery, silhouette and
## upper-body arcs are newly authored. The glide is an independent wingless
## posture with a slow asymmetric drift. No copied external animation.

const STYLE=preload("res://mobility_style.gd")
const LIBRARY:="windstride_motion"
const LABELS:={
	"windstride_motion/run_breeze":"Carrera · brisa errante",
	"windstride_motion/glide_drift":"Planeo · deriva celeste",
	"windstride_motion/sprint_comet":"Impulso · cometa astral"
}
const SOURCES:={
	"run_breeze":"style/normal_original",
	"glide_drift":"style/glide",
	"sprint_comet":"style/sprint_original"
}
const SLOTS:={"run_breeze":"ground","glide_drift":"glide","sprint_comet":"sprint"}
const UPPER:=[
	"Spine01","Spine02","Spine","neck","Head","LeftShoulder","RightShoulder",
	"LeftArm","RightArm","LeftForeArm","RightForeArm","LeftHand","RightHand"
]

static func install(player:AnimationPlayer)->void:
	if player==null or player.has_animation_library(LIBRARY):return
	var rigs:=player.get_parent().find_children("*","Skeleton3D",true,false)
	assert(not rigs.is_empty(),"Windstride requires NostOnline's original skeleton")
	var rig:=rigs[0] as Skeleton3D
	var source_animations:Array[Animation]=[]
	for id:String in SOURCES:
		assert(player.has_animation(SOURCES[id]),"Missing original windstride source "+SOURCES[id])
		source_animations.append(player.get_animation(SOURCES[id]))
	var tracks:=STYLE._collect_tracks(source_animations,rig)
	var rotations:Dictionary={}
	var positions:Dictionary={}
	var scales:Dictionary={}
	for i in range(tracks.size()):
		var track:Dictionary=tracks[i]
		match track.type:
			Animation.TYPE_ROTATION_3D:rotations[track.bone]=i
			Animation.TYPE_POSITION_3D:positions[track.bone]=i
			Animation.TYPE_SCALE_3D:scales[track.bone]=i
	# Full rotation tracks make switching from another lab/runtime clip safe.
	var skeleton_path:=String(tracks[0].path).get_slice(":",0)
	for i in range(rig.get_bone_count()):
		var bone:=rig.get_bone_name(i)
		if not rotations.has(bone):
			rotations[bone]=tracks.size()
			tracks.append({"path":NodePath(skeleton_path+":"+bone),"bone":bone,"type":Animation.TYPE_ROTATION_3D,"rest":rig.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()})
	var context:Dictionary={"rig":rig,"tracks":tracks,"rotations":rotations,"positions":positions,"scales":scales}
	var library:=AnimationLibrary.new()
	for id:String in SOURCES:
		var input_animation:=player.get_animation(SOURCES[id])
		var clip:=_make_loop(id,input_animation,context)
		library.add_animation(id,clip)
	player.add_animation_library(LIBRARY,library)

static func _global_pose(pose:Array,ctx:Dictionary)->Array[Transform3D]:
	var rig:Skeleton3D=ctx.rig
	var result:Array[Transform3D]=[]
	for i in range(rig.get_bone_count()):
		var bone:=rig.get_bone_name(i)
		var rest:=rig.get_bone_rest(i)
		var p:Vector3=pose[ctx.positions[bone]] if ctx.positions.has(bone) else rest.origin
		var q:Quaternion=pose[ctx.rotations[bone]]
		var scale:Vector3=pose[ctx.scales[bone]] if ctx.scales.has(bone) else rest.basis.get_scale()
		var local:=Transform3D(Basis(q).scaled_local(scale),p)
		var parent:=rig.get_bone_parent(i)
		result.append(result[parent]*local if parent>=0 else local)
	return result

static func _make_loop(id:String,source:Animation,ctx:Dictionary)->Animation:
	var tracks:Array[Dictionary]=ctx.tracks
	var count:=maxi(2,ceili(source.length*STYLE.SAMPLE_RATE))
	var clip:=STYLE._new_clip(source.length,true,tracks)
	var rig:Skeleton3D=ctx.rig
	var world_scale:=maxf(rig.global_basis.get_scale().y,0.00005)
	var first:Array=[]
	for frame in range(count+1):
		var p:=float(frame)/count
		if frame==count:
			STYLE._write_frame(clip,source.length,first)
			continue
		var pose:=STYLE._sample_pose(source,p*source.length,tracks)
		var globals:=_global_pose(pose,ctx)
		if id!="glide_drift":
			# Retain the complete loaded/low-foot section of the original gait.
			# Only an already elevated recovery foot receives the new shaping.
			for side in ["Left","Right"]:
				_shape_ground_swing(id,side,p,pose,globals,ctx,world_scale)
		_author_silhouette(id,p,pose,globals,ctx)
		if frame==0:first=pose.duplicate(true)
		STYLE._write_frame(clip,p*source.length,pose)
	_polish_upper_wrap(clip,tracks)
	clip.set_meta("original_motion",true)
	clip.set_meta("windstride_source",SOURCES[id])
	clip.set_meta("windstride_slot",SLOTS[id])
	return clip

static func _shape_ground_swing(id:String,side:String,p:float,pose:Array,source_world:Array[Transform3D],ctx:Dictionary,world_scale:float)->void:
	var rig:Skeleton3D=ctx.rig
	var thigh_id:=rig.find_bone(side+"UpLeg")
	var shin_id:=rig.find_bone(side+"Leg")
	var foot_id:=rig.find_bone(side+"Foot")
	var toe_id:=rig.find_bone(side+"ToeBase")
	var thigh:=source_world[thigh_id]
	var shin:=source_world[shin_id]
	var foot:=source_world[foot_id]
	# Measured in world metres above the rig origin; a grounded contact at
	# <=0.125m is intentionally not modified. Blend only safely in the swing.
	var toe_height:float=(rig.global_basis*source_world[toe_id].origin).y
	var recover:=smoothstep(0.155,0.285,toe_height)
	if recover<=0.0001:return
	var sign:=1.0 if side=="Left" else -1.0
	var wave:=sin(TAU*p+(0.0 if side=="Left" else PI)+0.28)
	var offset_m:Vector3
	if id=="run_breeze":
		# A slightly lighter, closer-to-centre recovery arc. The supporting
		# foot still follows the exact validated source step.
		offset_m=Vector3(-sign*0.018,0.043+0.011*wave,0.013*wave)
	else:
		# Short, compact rear recovery gives the faster cycle a springy shape
		# without pushing the foot's contact point or controller stride.
		offset_m=Vector3(-sign*0.014,0.035+0.008*wave,-0.025+0.012*wave)
	var target:=foot.origin+offset_m*(recover/world_scale)
	# Two-bone correction in original rig space. Keep the source bend plane
	# and the foot's global orientation; no joint scale or root displacement.
	var upper_length:=thigh.origin.distance_to(shin.origin)
	var lower_length:=shin.origin.distance_to(foot.origin)
	var ray:=target-thigh.origin
	if ray.length_squared()<0.000001:return
	var axis:=ray.normalized()
	var bend:Vector3=(shin.origin-thigh.origin).slide(axis)
	if bend.length_squared()<0.00001:return
	bend=bend.normalized()
	var distance:=clampf(ray.length(),absf(upper_length-lower_length)+0.05,upper_length+lower_length-0.05)
	var along:float=(upper_length*upper_length+distance*distance-lower_length*lower_length)/(2.0*distance)
	var knee:=thigh.origin+axis*along+bend*sqrt(maxf(0.0,upper_length*upper_length-along*along))
	var ankle:=thigh.origin+axis*distance
	var upper_correction:=Quaternion((shin.origin-thigh.origin).normalized(),(knee-thigh.origin).normalized())
	var upper_q:Quaternion=(upper_correction*thigh.basis.orthonormalized().get_rotation_quaternion()).normalized()
	var lower_correction:=Quaternion((upper_correction*(foot.origin-shin.origin)).normalized(),(ankle-knee).normalized())
	var lower_q:Quaternion=(lower_correction*upper_correction*shin.basis.orthonormalized().get_rotation_quaternion()).normalized()
	var foot_q:=foot.basis.orthonormalized().get_rotation_quaternion()
	var parent:=rig.get_bone_parent(thigh_id)
	var parent_q:=source_world[parent].basis.orthonormalized().get_rotation_quaternion()
	var rot:Dictionary=ctx.rotations
	pose[rot[side+"UpLeg"]]=(parent_q.inverse()*upper_q).normalized()
	pose[rot[side+"Leg"]]=(upper_q.inverse()*lower_q).normalized()
	pose[rot[side+"Foot"]]=(lower_q.inverse()*foot_q).normalized()

static func _author_silhouette(id:String,p:float,pose:Array,source_world:Array[Transform3D],ctx:Dictionary)->void:
	var rig:Skeleton3D=ctx.rig
	var rot:Dictionary=ctx.rotations
	var theta:=TAU*p
	var cycle:=sin(theta)
	var double_wave:=cos(theta*2.0+0.22)
	var globals:Array[Quaternion]=[]
	for i in range(rig.get_bone_count()):
		var bone:=rig.get_bone_name(i)
		var local:Quaternion=pose[rot[bone]]
		var parent:=rig.get_bone_parent(i)
		var parent_q:=globals[parent] if parent>=0 else Quaternion.IDENTITY
		var q:Quaternion=(parent_q*local).normalized()
		var source_q:=source_world[i].basis.orthonormalized().get_rotation_quaternion()
		var changed:=false
		var pitch:=0.0
		var yaw:=0.0
		var roll:=0.0
		if bone=="Hips" and id=="glide_drift":
			pitch=-3.5+1.3*cycle
			yaw=2.2*sin(theta-0.42)
			roll=4.0*cos(theta+0.24)
		elif bone in ["Spine01","Spine02","Spine","neck","Head"]:
			match id:
				"run_breeze":
					match bone:
						"Spine01":pitch=-1.8;roll=1.3*cycle
						"Spine02":pitch=-4.0+1.2*double_wave;yaw=4.1*sin(theta+0.20);roll=-1.8*cycle
						"Spine":pitch=-1.7;yaw=1.6*cycle
						"neck":pitch=2.3;yaw=-1.9*cycle
						"Head":pitch=1.2;yaw=-1.2*cycle
				"sprint_comet":
					match bone:
						"Spine01":pitch=-4.3;yaw=2.2*cycle
						"Spine02":pitch=-8.0+1.4*double_wave;yaw=5.2*sin(theta+0.12);roll=2.5*cycle
						"Spine":pitch=-2.7;yaw=2.0*cycle
						"neck":pitch=3.5;yaw=-2.0*cycle
						"Head":pitch=1.2;yaw=-1.4*cycle
				"glide_drift":
					match bone:
						"Spine01":pitch=-2.0;yaw=1.4*cycle
						"Spine02":pitch=-4.1+1.1*sin(theta+0.33);yaw=-3.0+2.4*cycle;roll=2.5*cos(theta+0.18)
						"Spine":pitch=-1.7;yaw=1.0*cycle
						"neck":pitch=3.3;yaw=2.4*cycle;roll=-1.8*cos(theta)
						"Head":pitch=0.8;yaw=1.1*cycle
		if absf(pitch)+absf(yaw)+absf(roll)>0.001:
			q=(STYLE._yaw(yaw)*STYLE._roll(roll)*STYLE._pitch(pitch)*q).normalized()
			changed=true
		if bone in ["neck","Head"]:
			# Counter torso accents so the eye line remains readable during
			# faster alternating motion or the drifting airborne posture.
			q=q.slerp(source_q,0.46 if bone=="neck" else 0.65).normalized()
			changed=true
		var direction:=Vector3.ZERO
		var weight:=0.0
		var side:=1.0 if bone.begins_with("Left") else -1.0
		if bone in ["LeftShoulder","RightShoulder"]:
			var ripple:=cycle*side
			q=(STYLE._roll(side*(1.8+1.5*ripple))*STYLE._yaw(2.1*ripple)*q).normalized()
			changed=true
		if bone in ["LeftArm","RightArm","LeftForeArm","RightForeArm","LeftHand","RightHand"]:
			var upper:=bone.ends_with("Arm") and not bone.ends_with("ForeArm")
			var fore:=bone.ends_with("ForeArm")
			if id=="glide_drift":
				# One leading and one trailing arc deliberately avoid a
				# symmetrical airplane silhouette. Only small flowing accents
				# vary over the loop; no arm flapping or aerial running.
				var float_wave:=sin(theta+0.31*side)
				if side>0.0:
					if upper:direction=Vector3(0.74,-0.38+0.065*float_wave,0.55)
					elif fore:direction=Vector3(0.55,-0.30+0.06*float_wave,0.76)
					else:direction=Vector3(0.47,-0.42,0.76)
				else:
					if upper:direction=Vector3(-0.67,-0.48-0.065*float_wave,-0.56)
					elif fore:direction=Vector3(-0.46,-0.32-0.045*float_wave,-0.83)
					else:direction=Vector3(-0.37,-0.44,-0.82)
				weight=0.95
			else:
				# The same-side arm counters the measured knee direction of
				# the source gait (rather than an unrelated arbitrary clock).
				var prefix:="Left" if side>0.0 else "Right"
				var upper_leg:=source_world[rig.find_bone(prefix+"UpLeg")].origin
				var lower_leg:=source_world[rig.find_bone(prefix+"Leg")].origin
				var drive:=tanh(-(lower_leg-upper_leg).normalized().z*2.7)
				if id=="run_breeze":
					if upper:direction=Vector3(side*(0.30+0.045*double_wave),-0.86,0.63*drive+0.03)
					elif fore:direction=Vector3(side*0.20,-0.42+0.16*drive,0.83+0.09*drive)
					else:direction=Vector3(side*0.15,-0.53+0.10*drive,0.78)
					weight=0.92 if upper or fore else 0.72
				else:
					if upper:direction=Vector3(side*(0.31+0.040*double_wave),-0.63-0.10*drive,0.86*drive-0.10)
					elif fore:direction=Vector3(side*0.22,-0.15+0.18*drive,0.92-0.05*drive)
					else:direction=Vector3(side*0.14,-0.32+0.12*drive,0.89)
					weight=0.94 if upper or fore else 0.78
		elif id=="glide_drift" and bone in ["LeftUpLeg","RightUpLeg","LeftLeg","RightLeg","LeftFoot","RightFoot"]:
			var drift:=0.045*sin(theta+0.33*side)
			if bone.ends_with("UpLeg"):
				direction=Vector3(side*0.14,-0.90,0.38+drift) if side>0.0 else Vector3(side*0.12,-0.78,-0.62+drift)
			elif bone.ends_with("Leg"):
				direction=Vector3(side*0.09,-0.73,-0.68+drift) if side>0.0 else Vector3(side*0.06,-0.87,-0.48+drift)
			else:
				direction=Vector3(side*0.07,-0.68,-0.73+drift)
			weight=0.90
		if direction.length_squared()>0.01:
			var align:=Quaternion((q*Vector3.UP).normalized(),direction.normalized())
			q=(Quaternion.IDENTITY.slerp(align,weight)*q).normalized()
			changed=true
		if changed:pose[rot[bone]]=(parent_q.inverse()*q).normalized()
		globals.append(q)

static func _rotation_step(a:Quaternion,b:Quaternion)->Vector3:
	var q:Quaternion=(b*a.inverse()).normalized()
	if q.w<0.0:q=Quaternion(-q.x,-q.y,-q.z,-q.w)
	var axis:=Vector3(q.x,q.y,q.z)
	return axis.normalized()*2.0*atan2(axis.length(),q.w) if axis.length_squared()>0.000000001 else Vector3.ZERO

static func _add_rotation(q:Quaternion,delta:Vector3)->Quaternion:
	return (Quaternion(delta.normalized(),delta.length())*q).normalized() if delta.length_squared()>0.000000001 else q

static func _polish_upper_wrap(clip:Animation,tracks:Array[Dictionary])->void:
	# Endpoints are already exact. Also align the local upper-body tangents
	# over a small adjacent window so the seam reads as a continuous glide or
	# stride, retaining the source lower-body contact frames unchanged.
	for t in range(tracks.size()):
		if tracks[t].type!=Animation.TYPE_ROTATION_3D or not UPPER.has(tracks[t].bone):continue
		var last:=clip.track_get_key_count(t)-1
		var width:=clampi(roundi(last*0.09),3,7)
		if last<2*width+2:continue
		var q0:Quaternion=clip.track_get_key_value(t,0)
		var q1:Quaternion=clip.track_get_key_value(t,1)
		var prev:Quaternion=clip.track_get_key_value(t,last-1)
		var tangent:=(_rotation_step(prev,q0)+_rotation_step(q0,q1))*0.5
		var forward:=_rotation_step(q1,_add_rotation(q0,tangent))
		var backward:=_rotation_step(prev,_add_rotation(q0,-tangent))
		for k in range(1,width+1):
			var factor:=float(k)*(1.0-STYLE._ease(float(k-1)/float(width-1)))
			for begin in [true,false]:
				var key:=k if begin else last-k
				var value:Quaternion=clip.track_get_key_value(t,key)
				clip.track_set_key_value(t,key,_add_rotation(value,(forward if begin else backward)*factor))
