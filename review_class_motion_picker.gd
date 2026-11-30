extends SceneTree
## Isolated UI contract and layout review. The production controller is separate.
const PICKER=preload("res://class_motion_picker.gd")
class MockController:
	extends RefCounted
	var saved:Dictionary={}
	func get_class_choices()->Array:
		return [{"id":3,"label":"Monje del Eclipse"},{"id":5,"label":"Centinela del Alba"},{"id":7,"label":"Vigía Astral"}]
	func get_slot_choices()->Array:
		return [{"id":"idle","label":"Reposo","section":"Locomoción","default_clip":"Idle"},{"id":"walk","label":"Marcha","section":"Locomoción","default_clip":"style/normal"},{"id":"sprint","label":"Impulso","section":"Locomoción","default_clip":"style/sprint"},{"id":"seal","label":"Sello astral","section":"Combate fantástico","default_clip":"fantasy_combat/seal_bloom"}]
	func get_clip_choices(slot_id:String)->Array:
		var default_id:String=""
		for slot in get_slot_choices():
			if slot.id==slot_id:default_id=slot.default_clip
		return [{"id":default_id,"label":"Estado predeterminado","description":"Estado original que se ejecuta al usar esta acción dentro del juego."},{"id":"movement/pilot_alt","label":"Variante refinada del taller","description":"Candidata original, con continuidad y suavidad visual verificadas. El controlador conserva las reglas del juego."}]
	func get_assignment(class_id:int,slot_id:String)->String:
		return saved.get(str(class_id)+":"+slot_id,"")
	func get_effective_clip(class_id:int,slot_id:String)->String:
		var v:=get_assignment(class_id,slot_id)
		if v.is_empty():
			for s in get_slot_choices():
				if s.id==slot_id:return s.default_clip
		return v
	func assign(class_id:int,slot_id:String,clip_id:String)->bool:
		var key:=str(class_id)+":"+slot_id
		if clip_id.is_empty():saved.erase(key)
		else:saved[key]=clip_id
		return true
	func reset_class(class_id:int)->bool:
		for k in saved.keys():
			if k.begins_with(str(class_id)+":"):saved.erase(k)
		return true

var previewed:Array=[]
var closed:=false
func _initialize():call_deferred("run")

func snap(name:String):
	if not OS.get_cmdline_user_args().has("--capture"):return
	var folder=ProjectSettings.globalize_path("res://design/animation-lab/matrix-gameplay-capture/pilot-final/art")
	DirAccess.make_dir_recursive_absolute(folder)
	await process_frame;await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join(name))==OK)

func run():
	root.size=Vector2i(1280,720)
	var c=MockController.new();var v=PICKER.new();v.configure(c,3)
	v.preview_requested.connect(func(id:int,clip:String):previewed=[id,clip]);v.close_requested.connect(func():closed=true)
	root.add_child(v);await process_frame;await process_frame
	assert(v.selected_class==3 and v.selected_slot=="idle")
	v.clip_list.select(1);v._on_clip_selected(1);v._preview_selected()
	assert(previewed==[3,"movement/pilot_alt"])
	v._assign_selected();assert(c.get_assignment(3,"idle")=="movement/pilot_alt")
	assert(v.current_label.text.contains("Personalizado") and v.apply_button.disabled)
	await snap("07-movement-picker-1280.png")
	v._on_class_selected(1);assert(c.get_assignment(5,"idle")=="")
	assert(v.current_label.text.contains("Predeterminado"))
	v._filter_clips("variante");assert(v.clip_list.item_count==1)
	v._assign_selected();assert(c.get_assignment(5,"idle")=="movement/pilot_alt")
	v._restore_slot();assert(c.get_assignment(5,"idle")=="")
	v._on_class_selected(0);v._restore_class();assert(c.get_assignment(3,"idle")=="")
	v._filter_clips("sin-coincidencia-xyz");assert(v.clip_list.item_count==0 and v.apply_button.disabled and v.preview_button.disabled)
	v._filter_clips("");v.clip_list.select(1);v._on_clip_selected(1)
	root.size=Vector2i(960,540);await process_frame;await process_frame
	var stage:=Rect2(Vector2.ZERO,Vector2(root.size))
	for item in [v.class_select,v.slot_list,v.clip_list,v.apply_button,v.preview_button,v.restore_button,v.restore_class_button,v.feedback,v.close_button]:
		assert(stage.encloses(item.get_global_rect()),"UI overflows compact viewport: "+str(item.get_global_rect()))
	await snap("08-movement-picker-960.png")
	var e:=InputEventKey.new();e.physical_keycode=KEY_ESCAPE;e.pressed=true;v._unhandled_key_input(e);assert(closed)
	print("CLASS_MOTION_PICKER PASS | per-class UI, assign/restore/preview/filter, 1280/960 layout")
	quit()
