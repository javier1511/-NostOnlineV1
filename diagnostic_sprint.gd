extends SceneTree
const MODEL=preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility.glb")
const STYLE=preload("res://mobility_style.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var m=MODEL.instantiate(); root.add_child(m)
	var a=m.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	var s=m.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	STYLE.install(a)
	for clip in ["Lean_Forward_Sprint_inplace","style/sprint"]:
		a.play(clip)
		for i in range(10):
			a.seek(float(i)/10.0*a.get_animation(clip).length,true)
			s.force_update_all_bone_transforms()
			var l=s.get_bone_global_pose(s.find_bone("LeftHand")).origin-s.get_bone_global_pose(s.find_bone("LeftShoulder")).origin
			var r=s.get_bone_global_pose(s.find_bone("RightHand")).origin-s.get_bone_global_pose(s.find_bone("RightShoulder")).origin
			print(clip," ",i,"  L ",l," R ",r)
	quit()
