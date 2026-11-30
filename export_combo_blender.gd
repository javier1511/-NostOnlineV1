extends SceneTree
const MODEL=preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_v4.glb")
const POSES=preload("res://eclipse_combo_pose.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var model=MODEL.instantiate()
	root.add_child(model)
	var anim=model.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	POSES.install(anim)
	for name in anim.get_animation_library_list():
		if name!="combo":
			anim.remove_animation_library(name)
	var gltf=GLTFDocument.new()
	var state=GLTFState.new()
	assert(gltf.append_from_scene(model,state)==OK)
	var file=ProjectSettings.globalize_path("res://design/combate-boceto/monje-combo-poses.glb")
	assert(gltf.write_to_filesystem(state,file)==OK)
	print("Blender source exported: ",file," | clips ",anim.get_animation_list())
	quit()
