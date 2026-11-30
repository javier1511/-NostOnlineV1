extends SceneTree
const MODEL=preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const BANK=preload("res://original_animation_bank.gd")
func _initialize():call_deferred("run")
func run():
	var a=load("res://arena.tscn").instantiate();root.add_child(a);a.set_physics_process(false)
	a.set_combat_animation_set(true,false) # Preserve the earlier V2 visual catalog.
	BANK.install(a.anim)
	var model=MODEL.instantiate();root.add_child(model)
	var player:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
	for lib in player.get_animation_library_list():player.remove_animation_library(lib)
	var combined=AnimationLibrary.new();var manifest=[]
	for clip in a.anim.get_animation_list():
		if String(clip).begins_with("fantasy_combat/"):continue # V2 motion package remains reproducible.
		var id:String=String(clip).replace("/","__")
		var animation:Animation=a.anim.get_animation(clip)
		combined.add_animation(id,animation.duplicate(true))
		manifest.append({"id":id,"runtime":clip,"label":BANK.label(clip),"seconds":animation.length,"loop":animation.loop_mode!=Animation.LOOP_NONE,"tracks":animation.get_track_count(),"origin":"original_candidate" if BANK.is_candidate(clip) else "demo_archive","family":BANK.family(clip)})
	player.add_animation_library("",combined)
	var folder=ProjectSettings.globalize_path("res://design/animation-lab")
	DirAccess.make_dir_recursive_absolute(folder)
	var doc=GLTFDocument.new();var state=GLTFState.new()
	assert(doc.append_from_scene(model,state)==OK)
	assert(doc.write_to_filesystem(state,folder.path_join("nostonline-animation-catalog.glb"))==OK)
	var file=FileAccess.open(folder.path_join("manifest.json"),FileAccess.WRITE);file.store_string(JSON.stringify(manifest,"  "));file.close()
	print("GLB MASTER: ",combined.get_animation_list().size()," animations, runtime ID manifest.")
	quit()
