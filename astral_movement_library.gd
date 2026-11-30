extends RefCounted
## Original, wingless fantasy traversal previews on the shared rig.
## Pure animation: world elevation, collisions and locomotion remain managed by the game.
const STYLE=preload("res://mobility_style.gd")
const LABELS={
	"astral/quiet_hover":"Flotación serena",
	"astral/air_lookaround":"Observación suspendida",
	"astral/glide_bank_left":"Planeo inclinado · izquierda",
	"astral/glide_bank_right":"Planeo inclinado · derecha",
	"astral/hover_to_glide":"Suspensión a planeo",
	"astral/glide_to_hover":"Planeo a suspensión",
	"astral/glide_to_landing":"Planeo a postura de llegada",
	"astral/slow_spiral":"Deriva astral"
}
static func install(anim:AnimationPlayer)->void:
	if anim==null or anim.has_animation_library("astral"):return
	var skeletons=anim.get_parent().find_children("*","Skeleton3D",true,false)
	assert(not skeletons.is_empty())
	var rig:Skeleton3D=skeletons[0]
	var hover=anim.get_animation("style/hover")
	var glide=anim.get_animation("style/glide")
	var landing=anim.get_animation("style/land_prepare")
	var tracks=STYLE._collect_tracks([hover,glide,landing],rig)
	var library=AnimationLibrary.new()
	for item in [["quiet_hover",3.2],["air_lookaround",3.6],["glide_bank_left",1.4],["glide_bank_right",1.4],["slow_spiral",3.0]]:
		var name:String=item[0]
		var clip=_cycle(name,float(item[1]),hover,glide,tracks)
		library.add_animation(name,clip)
	for item in [["hover_to_glide",1.1,hover,glide],["glide_to_hover",1.2,glide,hover],["glide_to_landing",0.88,glide,landing]]:
		var duration:float=item[1]
		var from:Animation=item[2];var to:Animation=item[3]
		var start=STYLE._sample_pose(from,0.0,tracks)
		var finish=STYLE._sample_pose(to,to.length if String(item[0]).ends_with("landing") else 0.0,tracks)
		var middle:Array=[]
		for i in range(tracks.size()):middle.append(STYLE._mix(start[i],finish[i],0.56))
		library.add_animation(item[0],STYLE._keyed_transition(duration,[start,middle,finish],[0.0,0.48,1.0],tracks))
	anim.add_animation_library("astral",library)

static func _cycle(name:String,duration:float,hover:Animation,glide:Animation,tracks:Array[Dictionary])->Animation:
	var clip=STYLE._new_clip(duration,true,tracks)
	var steps=ceili(duration*60.0)
	var first:Array=[]
	for frame in range(steps+1):
		var progress=float(frame)/steps
		if frame==steps:
			STYLE._write_frame(clip,duration,first)
			break
		var phase=progress*TAU
		var bank=0.0
		var gaze=0.0
		var blend=0.0
		var pitch=0.0
		match name:
			"quiet_hover":
				bank=2.0*sin(phase);pitch=1.2*sin(phase+0.4)
			"air_lookaround":
				gaze=18.0*sin(phase);bank=1.8*sin(phase-0.35);pitch=2.0*sin(phase*2.0)
			"glide_bank_left", "glide_bank_right":
				var side=-1.0 if name.ends_with("left") else 1.0
				blend=1.0;bank=side*14.0*pow(sin(PI*progress),2.0);gaze=side*9.0*pow(sin(PI*progress),2.0)
			"slow_spiral":
				blend=0.30+0.13*cos(phase);bank=7.0*sin(phase);pitch=3.0*cos(phase);gaze=4.0*sin(phase-0.45)
		var a=STYLE._sample_pose(hover,progress*hover.length,tracks)
		var b=STYLE._sample_pose(glide,progress*glide.length,tracks)
		var pose:Array=[]
		for t in range(tracks.size()):
			var track=tracks[t]
			var value:Variant=STYLE._mix(a[t],b[t],blend)
			if track.type==Animation.TYPE_ROTATION_3D:
				if track.bone=="Hips":value=(STYLE._roll(bank)*STYLE._pitch(pitch)*value).normalized()
				elif track.bone=="Spine02":value=(STYLE._roll(bank*0.22)*value).normalized()
				elif track.bone=="neck":value=(STYLE._yaw(gaze*0.55)*STYLE._roll(-bank*0.15)*value).normalized()
				elif track.bone=="Head":value=(STYLE._yaw(gaze*0.45)*value).normalized()
			pose.append(value)
		if frame==0:first=pose.duplicate()
		STYLE._write_frame(clip,progress*duration,pose)
	return clip
