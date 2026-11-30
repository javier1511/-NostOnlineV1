extends SceneTree
const VIEW=preload("res://arcade_view.tscn")
const BANK=preload("res://original_animation_bank.gd")
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(1280,720)
	var v=VIEW.instantiate();root.add_child(v)
	var a=v.arena
	var prior_count:int=a.anim.get_animation_list().size()
	var old_mode:Node.ProcessMode=a.process_mode
	var old_class:int=a.active_class_index
	var old_pos:Vector3=a.hero.position
	v._open_animation_lab()
	await process_frame
	var lab=v.animation_lab
	assert(is_instance_valid(lab));assert(a.process_mode==Node.PROCESS_MODE_DISABLED)
	var count:int=lab.clips.size()
	assert(prior_count>=60 and count>prior_count)
	assert(a.anim.get_animation_list().size()==prior_count)
	var new_ids:Array[String]=[]
	for clip in lab.clips:
		if BANK.is_candidate(clip):new_ids.append(clip)
	assert(count==prior_count+new_ids.size() and new_ids.size()>=25)
	for g in [7,8,9]:
		lab.groups.select(g);lab._refresh_list();assert(lab.list.item_count>=5)
	lab.groups.select(0);lab._refresh_list()
	lab.playing=false
	lab.play_button.text="Reproducir"
	lab.groups.select(3);lab._refresh_list();assert(lab.list.item_count>0 and lab.list.item_count<count)
	lab.search.text="glide";lab._refresh_list();assert(lab.list.item_count==1)
	lab.search.clear();lab.groups.select(0);lab._refresh_list()
	for clip in lab.clips:
		lab.select_clip(clip)
		for p in [0.0,0.25,0.5,0.75,1.0]:lab._seek(p)
		assert(lab.selected_clip==clip and is_equal_approx(lab.phase,1.0))
	lab.select_clip("style/running_arc");lab._pin();lab.select_clip("style/sprint");lab._seek(0.42);lab._compare()
	assert(lab.selected_clip=="style/running_arc" and is_equal_approx(lab.phase,0.42))
	lab._compare();assert(lab.selected_clip=="style/sprint" and is_equal_approx(lab.phase,0.42))
	var phase_before:float=lab.phase
	lab._step_frame(1);assert(lab.phase>phase_before)
	lab.select_clip("style/running_arc");lab._seek(0.0);lab.speed.select(0);lab.playing=true;lab._process(0.12)
	assert(absf(lab.phase-0.05)<0.002)
	lab.speed.select(2);lab._seek(0.0);lab._process(0.12);assert(absf(lab.phase-0.2)<0.002)
	lab.loop_button.button_pressed=true;lab._seek(0.95);lab._process(0.12);assert(absf(lab.phase-0.15)<0.002)
	lab.loop_button.button_pressed=false;lab._seek(0.95);lab._process(0.12);assert(not lab.playing and lab.phase==1.0)
	for index in [4,5,6,7]:
		lab.select_class(index);assert(lab.avatar.active);assert(lab.avatar.current_class==index)
		lab._seek(0.4)
		await process_frame
	lab.select_class(3);assert(lab.avatar.active and lab.avatar.current_class==3)
	var capture:=OS.get_cmdline_user_args().has("--capture")
	if capture:
		var output=ProjectSettings.globalize_path("res://design/animation-lab")
		DirAccess.make_dir_recursive_absolute(output)
		for scene in [["style/running_arc",4,0.36,35.0,"running-arc",0],["style/glide",5,0.4,35.0,"glide",0],["soul/communion",3,0.65,0.0,"soul-d",0],["Idle",7,0.25,35.0,"centinela",0]]:
			lab.select_class(scene[1]);lab.select_clip(scene[0]);lab.set_angle(scene[3]);lab._seek(scene[2]);lab.backdrop.select(scene[5]);lab.set_backdrop(scene[5]);await process_frame;await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output.path_join(scene[4]+".png"))
		var folder=output.path_join("frames");DirAccess.make_dir_recursive_absolute(folder)
		var no:=0
		for scene in [["style/running_arc",4],["style/glide",5],["soul/communion",3],["style/land_run",6]]:
			lab.select_class(scene[1]);lab.select_clip(scene[0]);lab.set_angle(35.0);lab.backdrop.select(0);lab.set_backdrop(0)
			for i in range(45):
				lab._seek(float(i)/44.0);await process_frame;await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(folder.path_join("%04d.png"%no));no+=1
		lab.select_class(4);lab.select_clip("style/running_arc");lab._pin();lab.select_clip("style/normal");lab._seek(0.4)
		for j in range(3):
			for i in range(30):
				await process_frame;await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png(folder.path_join("%04d.png"%no));no+=1
			lab._compare()
	assert(a.hero.position==old_pos and a.active_class_index==old_class)
	v._close_animation_lab();assert(a.process_mode==old_mode);assert(v.animation_lab==null)
	print("ANIMATION LAB PASS: ",count," clips (",new_ids.size()," new candidates) across 5 sample phases; four B avatars; A/B phase; unchanged arena and class.")
	quit()
