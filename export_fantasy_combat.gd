extends SceneTree
const MODEL=preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const BANK=preload("res://original_animation_bank.gd")
func _initialize():call_deferred("run")
func run():
	var arena=load("res://arena.tscn").instantiate();root.add_child(arena);arena.set_physics_process(false)
	BANK.install(arena.anim)
	var model=MODEL.instantiate();root.add_child(model)
	var player:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
	for lib in player.get_animation_library_list():player.remove_animation_library(lib)
	var combined=AnimationLibrary.new();var manifest=[];var fantasy_count:=0
	for clip in arena.anim.get_animation_list():
		var id:String=String(clip).replace("/","__")
		var animation:Animation=arena.anim.get_animation(clip)
		combined.add_animation(id,animation.duplicate(true))
		if String(clip).begins_with("fantasy_combat/"):fantasy_count+=1
		var origin="fantasy_presentation_candidate" if String(clip).begins_with("fantasy_combat/") else ("original_candidate" if BANK.is_candidate(clip) else "demo_archive")
		if animation.has_meta("fantasy_source"):origin="runtime_fantasy_alias"
		manifest.append({"id":id,"runtime":clip,"label":BANK.label(clip),"seconds":animation.length,"loop":animation.loop_mode!=Animation.LOOP_NONE,"tracks":animation.get_track_count(),"origin":origin,"family":BANK.family(clip),"source_id":"fantasy_combat/"+String(animation.get_meta("fantasy_source")) if animation.has_meta("fantasy_source") else ""})
	player.add_animation_library("",combined)
	var folder=ProjectSettings.globalize_path("res://design/animation-lab/combat-presentation")
	DirAccess.make_dir_recursive_absolute(folder)
	var doc=GLTFDocument.new();var state=GLTFState.new()
	assert(doc.append_from_scene(model,state)==OK)
	assert(doc.write_to_filesystem(state,folder.path_join("nostonline-animation-catalog.glb"))==OK)
	var file=FileAccess.open(folder.path_join("manifest.json"),FileAccess.WRITE);file.store_string(JSON.stringify(manifest,"  "));file.close()
	assert(fantasy_count==17 and manifest.size()==122)
	print("FANTASY MASTER|",manifest.size()," total | ",fantasy_count," new states")
	quit()
