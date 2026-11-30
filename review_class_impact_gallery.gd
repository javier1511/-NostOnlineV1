extends SceneTree
## Native, reproducible visual catalogue of the original arcade energy clips.
const VIEW = preload("res://arcade_view.tscn")
const LIB = preload("res://class_impact_library.gd")
const FPS := 24.0
var capture := false
var out := ""
var frame := 0
var records: Array[Dictionary] = []
var view
var lab

func _initialize() -> void:
	call_deferred("run")

func record() -> void:
	if capture:
		await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(out.path_join("frames/frame_%04d.jpg" % frame),0.92)==OK)
	frame+=1

func run() -> void:
	root.size=Vector2i(1280,720)
	capture=OS.get_cmdline_user_args().has("--capture")
	out=ProjectSettings.globalize_path("res://design/animation-lab/impactos-arcade")
	DirAccess.make_dir_recursive_absolute(out)
	if capture:DirAccess.make_dir_recursive_absolute(out.path_join("frames"))
	view=VIEW.instantiate()
	root.add_child(view)
	await process_frame
	view._open_animation_lab()
	await process_frame
	lab=view.animation_lab
	lab.playing=false
	lab.groups.select(12)
	lab._refresh_list()
	assert(lab.list.item_count==8 and lab.clips.size()==146 and lab.clips.has("style/runfast"))
	lab.select_class(3)
	lab.set_angle(28.0)
	for id in LIB.STATES:
		var full: String = LIB.LIBRARY+"/"+id
		var spec: Dictionary=LIB.STATES[id]
		lab.select_clip(full)
		assert(lab.selected_clip==full)
		lab.playing=false
		var duration:float=lab.player.get_animation(full).length
		var count:=ceili(duration*FPS)+1
		var start:=frame
		var still_frame:=-1
		var seen_mesh:=false
		for i in range(count):
			var p:=minf(float(i)/float(count-1),1.0)
			lab._seek(p)
			assert(lab.preview_fx.active_state==full)
			if p>=0.20 and p<=0.80:
				assert(lab.preview_fx._mesh.get_surface_count()==1)
				seen_mesh=true
			if still_frame<0 and p>=0.5:
				still_frame=frame
				if capture:
					await process_frame
					await RenderingServer.frame_post_draw
					assert(root.get_texture().get_image().save_png(out.path_join("%s.png"%id))==OK)
					lab.preview_hud.hide()
					await process_frame
					await RenderingServer.frame_post_draw
					assert(root.get_texture().get_image().save_png(out.path_join("%s-pose.png"%id))==OK)
					lab.preview_hud.show()
			await record()
		assert(seen_mesh and lab.preview_fx._mesh.get_surface_count()==0)
		records.append({"id":full,"nombre":LIB.LABELS[full],"slot":spec.slot,"duracion":duration,"inicio_frame":start,"fin_frame":frame-1,"muestra_frame":still_frame})
	# New candidates retain the existing VFX switch, with neutral geometry.
	lab.fx_toggle.button_pressed=false
	lab._seek(0.5)
	assert(lab.preview_fx._mesh.get_surface_count()==0)
	lab.fx_toggle.button_pressed=true
	lab._seek(0.5)
	assert(lab.preview_fx._mesh.get_surface_count()==1)
	var file:=FileAccess.open(out.path_join("catalogo.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"catalogo_total":lab.clips.size(),"nuevos":records,"frames":frame,"fps":FPS,"capture":capture}, "  "))
	file.close()
	print("IMPACT GALLERY PASS | 8 NEW | 146 total | ",frame," frames | VFX toggle/clean endpoints")
	quit(0)
