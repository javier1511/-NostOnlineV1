extends SceneTree
## Actual native 3D arena playback; no profile changes and no comparison filters.
const VIEW=preload("res://arcade_view.tscn")
const DT:=1.0/60.0
var view
var a
var out:=""
var capture:=false
var frame:=0
var timeline:Array[Dictionary]=[]
var peak:=0.0

func _initialize()->void:call_deferred("run")

func tick(direction:Vector3,running:bool)->void:
	for i in range(2):
		a.update_guard(false,DT);a.advance_combo(DT);a.step_mobility(DT,direction,running,0.0);a.anim.advance(DT)
	peak=maxf(peak,a.flight_height-a.ground_level)
	a.hud.text="%s  |  Base %d / Job %d" % [a.active_class_name.to_upper(),a.base_level,a.job_level]
	view._refresh_native_interface()

func record(label:String)->void:
	timeline.append({"frame":frame,"phase":label,"height":a.flight_height-a.ground_level,"speed":a.actual_horizontal_speed})
	if capture:
		await process_frame;await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(out.path_join("showcase-frames/frame_%04d.jpg"%frame),0.91)==OK)
	frame+=1

func run()->void:
	root.size=Vector2i(1280,720)
	capture=OS.get_cmdline_user_args().has("--capture")
	out=ProjectSettings.globalize_path("res://design/animation-lab/isometric-pilot")
	DirAccess.make_dir_recursive_absolute(out)
	if capture:DirAccess.make_dir_recursive_absolute(out.path_join("showcase-frames"))
	view=VIEW.instantiate();root.add_child(view);await process_frame
	a=view.arena;a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	# Same original scene and mobility system, shown in the new art direction.
	a.hero.position=Vector3(0,0,-4);a.camera.position=a.hero.position+a.CAMERA_OFFSET
	for i in range(20):tick(Vector3.ZERO,false)
	for i in range(330):
		var t:=float(i)/30.0
		var direction:=Vector3.ZERO
		var running:=false
		var label:="Santuario"
		if t>=0.6 and t<1.6:
			direction=Vector3.BACK;label="Inicio"
		elif t>=1.6 and t<2.75:
			direction=Vector3.BACK;running=true;label="Impulso"
		elif t>=2.75 and t<3.2:
			if i==83:a.set_flight(true)
			direction=Vector3.BACK;label="Despegue"
		elif t>=3.2 and t<4.5:
			direction=Vector3(0.60,0.0,0.8).normalized();label="Planeo"
		elif t>=4.5 and t<7.3:
			direction=Vector3(-0.3,0.0,0.95).normalized();label="Descenso"
		elif t>=7.3 and t<8.0:
			direction=Vector3.LEFT;label="Recorrido"
		elif t>=8.0 and t<9.4:
			label="Reposo"
		else:
			label="Glifo de energía"
			if i==282:a._presentation_event("class_impact/nebula_wreath",1.10)
		tick(direction,running)
		await record(label)
	assert(peak>1.1 and peak<=a.LIFT_HEIGHT+0.005 and not a.flying)
	assert(view.isometric_mode and frame==330)
	var f:=FileAccess.open(out.path_join("showcase-timeline.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"frames":frame,"fps":30,"peak":peak,"timeline":timeline,"capture":capture},"  "));f.close()
	print("3D SHOWCASE PASS | ",frame," frames, height ",peak)
	quit(0)
