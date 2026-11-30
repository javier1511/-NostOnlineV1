extends SceneTree
const MODEL=preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const GROUND_ACTIONS=preload("res://assets/characters/eclipse-monk/locomotion/ground_actions.res")
const MOVEMENT=preload("res://original_movement_library.gd")
const STYLE=preload("res://mobility_style.gd")
const LAB=preload("res://animation_lab.gd")

func _initialize():call_deferred("run")

func run():
	root.size=Vector2i(1280,720)
	var source=MODEL.instantiate();root.add_child(source);source.hide()
	var player:AnimationPlayer=source.find_children("*","AnimationPlayer",true,false)[0]
	player.add_animation_library("custom",GROUND_ACTIONS.duplicate(true))
	STYLE.install(player)
	MOVEMENT.install(player)
	var lab=Control.new();lab.set_script(LAB);lab.source=player;root.add_child(lab)
	lab.playing=false
	lab.play_button.text="Reproducir"
	lab.groups.select(7);lab._refresh_list()
	var folder:=ProjectSettings.globalize_path("res://design/animation-lab/movement-candidate-evidence")
	DirAccess.make_dir_recursive_absolute(folder)
	if OS.get_cmdline_user_args().has("--wrap"):
		# Drive the same playback/wrap method as the live lab at exact baked
		# sample intervals, not disconnected stills taken out of sequence.
		lab.set_process(false)
		lab.set_angle(35.0)
		lab.speed.select(2)
		for name in ["marcha_calmada","marcha_rapida","marcha_atras"]:
			lab.select_clip("movement/"+name)
			lab.playing=true;lab.play_button.text="Pausa"
			var clip:Animation=lab.player.get_animation("movement/"+name)
			var dt:float=clip.length/float(clip.track_get_key_count(0)-1)
			var wrap_dir:=folder.path_join("wrap").path_join(name)
			DirAccess.make_dir_recursive_absolute(wrap_dir)
			lab._seek(1.0-12.0*dt/clip.length)
			var wrapped:=false
			for frame in range(25):
				await process_frame;await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(wrap_dir.path_join("%03d.png"%frame))
				var before:float=lab.phase
				lab._process(dt)
				wrapped=wrapped or lab.phase<before
			assert(wrapped)
			print("GAIT WRAP VISUAL: ",name," 25 contiguous rendered samples, wrap detected.")
		quit()
		return
	for name in MOVEMENT.CLIP_INFO:
		lab.select_clip("movement/"+name)
		for phase in [0.25,0.50,0.75]:
			lab.set_angle(35.0);lab._seek(phase)
			await process_frame;await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join(name+"_"+str(roundi(phase*100.0))+".png"))
	print("MOVEMENT VISUAL CAPTURE: 36 candidate frames")
	quit()
