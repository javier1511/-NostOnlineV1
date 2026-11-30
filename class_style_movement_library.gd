extends RefCounted
## Original class-selectable exploration silhouettes. All motion starts from
## NostOnline's own installed rig and locomotion clips. The source leg cycles,
## root transforms, duration and contacts are retained; the new character of
## each loop is authored in the upper-body skeleton space.

const STYLE = preload("res://mobility_style.gd")
const LIBRARY := "class_style_motion"
const LABELS := {
	"class_style_motion/idle_serene":"Reposo · resonancia serena",
	"class_style_motion/idle_weighted":"Reposo · presencia firme",
	"class_style_motion/ground_flow":"Carrera normal · fluidez del viento",
	"class_style_motion/ground_weighted":"Carrera normal · paso contundente",
	"class_style_motion/sprint_flow":"Impulso · estela celeste",
	"class_style_motion/glide_flow":"Planeo · alas del éter"
}
const SOURCES := {
	"idle_serene":"Idle",
	"idle_weighted":"Idle",
	"ground_flow":"style/normal_original",
	"ground_weighted":"style/normal_original",
	"sprint_flow":"style/sprint_original",
	"glide_flow":"style/glide"
}

static func install(player: AnimationPlayer) -> void:
	if player==null or player.has_animation_library(LIBRARY):return
	var rigs:=player.get_parent().find_children("*","Skeleton3D",true,false)
	assert(not rigs.is_empty(),"Class styles require the original rig")
	var skeleton:=rigs[0] as Skeleton3D
	var sources:Array[Animation]=[]
	for id in SOURCES:
		assert(player.has_animation(SOURCES[id]),"Missing class style source: "+SOURCES[id])
		sources.append(player.get_animation(SOURCES[id]))
	var tracks:=STYLE._collect_tracks(sources,skeleton)
	var rotations:Dictionary={}
	for i in range(tracks.size()):
		if tracks[i].type==Animation.TYPE_ROTATION_3D:rotations[tracks[i].bone]=i
	# Sample every existing joint explicitly so a class choice cannot inherit
	# a stale pose from the previously played animation.
	var skeleton_path:=String(tracks[0].path).get_slice(":",0)
	for i in range(skeleton.get_bone_count()):
		var name:=skeleton.get_bone_name(i)
		if not rotations.has(name):
			rotations[name]=tracks.size()
			tracks.append({"path":NodePath(skeleton_path+":"+name),"bone":name,"type":Animation.TYPE_ROTATION_3D,"rest":skeleton.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()})
	var library:=AnimationLibrary.new()
	for id in SOURCES:
		var source:=player.get_animation(SOURCES[id])
		var clip:=STYLE._new_clip(source.length,true,tracks)
		var n:=maxi(2,ceili(source.length*STYLE.SAMPLE_RATE))
		var first:Array=[]
		for frame in range(n+1):
			var phase:=float(frame)/n
			var pose:Array=[]
			if frame==n:
				pose=first.duplicate(true)
			else:
				for track in tracks:
					pose.append(STYLE._sample(source,track,phase*source.length))
				_author_upper(id,phase,pose,skeleton,rotations)
				if frame==0:first=pose.duplicate(true)
			STYLE._write_frame(clip,source.length*phase,pose)
		library.add_animation(id,clip)
	player.add_animation_library(LIBRARY,library)

static func _author_upper(id:String,phase:float,pose:Array,skeleton:Skeleton3D,rotations:Dictionary)->void:
	var theta:=TAU*phase
	var wave:=sin(theta)
	var wave2:=sin(theta*2.0+0.28)
	var world_rotations:Array[Quaternion]=[]
	for i in range(skeleton.get_bone_count()):
		var bone:=skeleton.get_bone_name(i)
		var idx:int=rotations[bone]
		var local_q:Quaternion=pose[idx]
		var parent_id:=skeleton.get_bone_parent(i)
		var parent_q:=world_rotations[parent_id] if parent_id>=0 else Quaternion.IDENTITY
		var global_q:Quaternion=(parent_q*local_q).normalized()
		var desired:=Vector3.ZERO
		var weight:=0.0
		var changed:=false
		# Local-space joint hierarchy is retained; each accent is expressed in
		# the original rig's upright coordinate system, never in a copied pose.
		if bone in ["Spine01","Spine02","Spine","neck","Head"]:
			var pitch:=0.0
			var yaw:=0.0
			var roll:=0.0
			var chest:=bone in ["Spine02","Spine"]
			match id:
				"idle_serene":
					pitch=(-3.0+1.3*wave) if chest else (-3.5+wave*0.5 if bone=="Head" else 0.0)
					yaw=1.5*wave if bone=="Head" else 0.0
				"idle_weighted":
					pitch=(5.0+1.1*wave) if chest else (-3.0 if bone in ["neck","Head"] else 2.0)
					roll=1.5*wave if bone=="Spine02" else 0.0
				"ground_flow":
					pitch=-5.0 if chest else 2.0 if bone=="Head" else 0.0
					yaw=2.5*wave if bone=="Spine02" else -1.0*wave if bone=="Head" else 0.0
					roll=1.5*wave if bone=="Spine02" else 0.0
				"ground_weighted":
					pitch=7.0 if bone=="Spine02" else 4.0 if bone=="Spine01" else -5.0 if bone in ["neck","Head"] else 0.0
					yaw=3.7*wave if bone=="Spine02" else 0.0
					roll=-1.7*wave if bone=="Spine01" else 0.0
				"sprint_flow":
					pitch=-10.0 if bone=="Spine02" else -3.5 if bone=="Spine01" else 1.0 if bone=="Head" else 0.0
					yaw=2.8*wave if bone=="Spine02" else 0.0
					roll=1.8*wave if bone=="Spine02" else 0.0
				"glide_flow":
					pitch=-5.0+1.3*wave if bone=="Spine02" else 3.0 if bone=="Head" else 0.0
					yaw=4.0+2.8*wave if bone=="Spine02" else -2.5 if bone=="Head" else 0.0
					roll=2.1*wave if bone=="Spine02" else 0.0
			if absf(pitch)+absf(yaw)+absf(roll)>0.001:
				global_q=(STYLE._yaw(yaw)*STYLE._roll(roll)*STYLE._pitch(pitch)*global_q).normalized()
				changed=true
		elif bone in ["LeftArm","RightArm","LeftForeArm","RightForeArm","LeftHand","RightHand"]:
			var side:=1.0 if bone.begins_with("Left") else -1.0
			var upper:=bone.ends_with("Arm") and not bone.ends_with("ForeArm")
			var forearm:=bone.ends_with("ForeArm")
			var source_dir:Vector3=(global_q*Vector3.UP).normalized()
			var swing:=sin(theta+0.12)*side
			match id:
				"idle_serene":
					if upper:desired=Vector3(side*(0.24+0.025*wave),-0.88,0.42)
					elif forearm:desired=Vector3(-side*0.24,-0.25+0.045*wave,0.94)
					else:desired=Vector3(-side*0.18,-0.35,0.90)
					weight=0.93
				"idle_weighted":
					if upper:desired=Vector3(side*(0.60+0.02*wave),-0.79,0.06)
					elif forearm:desired=Vector3(side*0.31,-0.90,0.30+0.02*wave)
					else:desired=Vector3(side*0.25,-0.95,0.18)
					weight=0.93
				"ground_flow":
					if upper:desired=Vector3(side*(0.38+0.07*wave2),-0.85,clampf(source_dir.z*0.88,-0.62,0.62))
					elif forearm:desired=Vector3(side*0.30,-0.75,clampf(source_dir.z*0.78+0.05,-0.7,0.64))
					weight=0.65
				"ground_weighted":
					if upper:desired=Vector3(side*0.24,-0.89,clampf(source_dir.z*0.55+0.13,-0.48,0.50))
					elif forearm:desired=Vector3(side*0.18,-0.53,0.80+0.11*swing)
					else:desired=Vector3(side*0.13,-0.62,0.76)
					weight=0.80
				"sprint_flow":
					if upper:desired=Vector3(side*(0.46+0.095*swing),-0.46,-0.76-0.10*swing)
					elif forearm:desired=Vector3(side*(0.34+0.06*swing),-0.34,-0.86)
					else:desired=Vector3(side*0.22,-0.38,-0.88)
					weight=0.85
				"glide_flow":
					var openness:=0.73+0.22*side+0.035*wave
					if upper:desired=Vector3(side*openness,-0.30+0.18*side,-0.52+0.18*side)
					elif forearm:desired=Vector3(side*(0.62+0.28*side),-0.27+0.17*side+0.04*wave,-0.58+0.16*side)
					else:desired=Vector3(side*(0.62+0.24*side),-0.33+0.16*side,-0.56+0.17*side)
					weight=0.95
			if desired.length_squared()>0.05:
				var correction:=Quaternion(source_dir,desired.normalized())
				global_q=(Quaternion.IDENTITY.slerp(correction,weight)*global_q).normalized()
				changed=true
		if changed:
			pose[idx]=(parent_q.inverse()*global_q).normalized()
		world_rotations.append(global_q)
