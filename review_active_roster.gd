extends SceneTree
## Five visible playable characters with stable archived IDs. Tests only a
## disposable config, preserving even retired profile sections on save.
const VIEW=preload("res://arcade_view.tscn")
const ROSTER=preload("res://demo_classes.gd")
const ASSIGNMENTS=preload("res://class_motion_assignments.gd")
var v:Node
var a:Node
var capture:=false
var folder:=""
var profile:=""
func _initialize()->void:call_deferred("run")
func key(k:Key)->void:
	var event:=InputEventKey.new();event.physical_keycode=k;event.pressed=true
	v._unhandled_key_input(event)
func still(filename:String)->void:
	if not capture:return
	await process_frame;await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join(filename))==OK)
func run()->void:
	root.size=Vector2i(1280,720)
	capture=OS.get_cmdline_user_args().has("--capture")
	folder=ProjectSettings.globalize_path("res://design/animation-lab/active-roster")
	DirAccess.make_dir_recursive_absolute(folder)
	assert(ROSTER.ACTIVE_IDS==[3,4,5,6,7] and ROSTER.DEFAULT_ID==3)
	var previous_hash:=FileAccess.get_sha256(ASSIGNMENTS.DEFAULT_PATH) if FileAccess.file_exists(ASSIGNMENTS.DEFAULT_PATH) else ""
	var previous_keys:Dictionary={}
	profile="user://active_roster_qa_%d_%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	var old:=ConfigFile.new()
	for id in range(8):
		var value: String="class_style_motion/ground_flow" if id%2==0 else "style/normal"
		old.set_value("class_%d"%id,"ground",value);previous_keys[id]=value
	assert(old.save(profile)==OK)
	v=VIEW.instantiate();root.add_child(v);await process_frame
	a=v.arena;a.set_physics_process(false)
	var c=a.motion_assignments
	c.storage_path=profile;c.load_assignments();a._refresh_current_class_motion()
	assert(a.active_class_index==3)
	assert(c.get_class_choices().map(func(x):return x.id)==ROSTER.ACTIVE_IDS)
	assert(v.class_cards.map(func(x):return x.get_meta("class_id"))==ROSTER.ACTIVE_IDS)
	assert(v.class_shortcut.is_visible_in_tree() and v.class_shortcut.text.contains("CAMBIAR PERSONAJE"))
	await still("boton-visible.png")
	# All retired classes reject both public selection and new assignments.
	for id in [0,1,2]:
		assert(not a.switch_demo_class(id))
		assert(c.get_assignment(id,"ground").is_empty() and c.get_effective_clip(id,"ground").is_empty())
		assert(not c.assign(id,"ground","style/normal") and not c.reset_class(id))
	assert(a.active_class_index==3)
	# Test actual button/card signals and actual keyboard routing, not merely arrays.
	v.class_shortcut.pressed.emit();assert(v.class_picker.visible)
	await still("selector-1280.png")
	assert(v.class_card_labels[0].text.contains("ACTUAL"))
	for keycode in [KEY_6,KEY_7,KEY_8]:key(keycode)
	assert(v.class_picker.visible and a.active_class_index==3)
	key(KEY_ESCAPE);assert(not v.class_picker.visible)
	var played:Array[String]=[]
	for n in range(ROSTER.ACTIVE_IDS.size()):
		var id:int=ROSTER.ACTIVE_IDS[n]
		v.class_shortcut.pressed.emit();assert(v.class_picker.visible)
		key(KEY_1+n)
		assert(not v.class_picker.visible and a.active_class_index==id)
		assert(c.get_assignment(id,"ground")==previous_keys[id])
		a.anim.advance(0.0);v._refresh_native_interface()
		assert(v.hud_labels.title.text==ROSTER.CLASSES[id].name.to_upper())
		assert(a.avatar_display.active and a.avatar_display.current_class==id,"Selected character does not have a visible independent 3D model")
		if id==3:
			assert(a.avatar_display.model.has_meta("user_supplied_appearance"))
			var textured:=0
			for mesh in a.avatar_display.model.find_children("*","MeshInstance3D",true,false):
				if not mesh.is_visible_in_tree() or not mesh.mesh:continue
				for surface in range(mesh.mesh.get_surface_count()):
					var mat:Material=mesh.get_active_material(surface)
					assert(mat is BaseMaterial3D,"The supplied Monk's imported material must remain intact")
					if is_instance_valid(mat.albedo_texture):textured+=1
			assert(textured>=1)
		played.append(a.active_class_name)
	v.class_shortcut.pressed.emit();v.class_cards[1].pressed.emit()
	assert(a.active_class_index==4 and not v.class_picker.visible)
	root.size=Vector2i(960,540);await process_frame
	v.class_shortcut.pressed.emit();await process_frame
	var bounds:=Rect2(Vector2.ZERO,Vector2(root.size))
	for card in v.class_cards:assert(bounds.encloses(card.get_global_rect()),"Roster card exceeds compact viewport")
	await still("selector-960.png")
	key(KEY_ESCAPE);root.size=Vector2i(1280,720);await process_frame
	# Existing class_ID config is loaded unchanged; editing active ID5 does not
	# renumber another class or erase hidden archival sections.
	assert(c.assign(5,"ground","class_style_motion/ground_weighted"))
	var saved:=ConfigFile.new();assert(saved.load(profile)==OK)
	for id in range(8):
		var wanted:String="class_style_motion/ground_weighted" if id==5 else previous_keys[id]
		assert(saved.get_value("class_%d"%id,"ground")==wanted)
	# Motion picker and laboratory expose the exact same stable five IDs.
	v._open_motion_picker(0);await process_frame
	var picker=v.motion_picker
	assert(picker.selected_class==3 and picker.class_select.item_count==5)
	for i in range(5):assert(picker.class_select.get_item_metadata(i)==ROSTER.ACTIVE_IDS[i])
	picker._on_class_selected(4);assert(picker.selected_class==7)
	assert(not v.class_shortcut.visible)
	await still("selector-movimientos.png")
	v._close_motion_picker()
	v._open_animation_lab();await process_frame
	var lab=v.animation_lab
	assert(lab.class_choices.item_count==5)
	for i in range(5):assert(lab.class_choices.get_item_id(i)==ROSTER.ACTIVE_IDS[i])
	var selected_before:int=lab.class_index
	for id in [0,1,2]:lab.select_class(id);assert(lab.class_index==selected_before)
	lab.select_class(7);assert(lab.class_index==7)
	await still("selector-laboratorio.png")
	v._close_animation_lab();await process_frame
	assert(v.class_shortcut.visible)
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))==OK)
	var new_hash:=FileAccess.get_sha256(ASSIGNMENTS.DEFAULT_PATH) if FileAccess.file_exists(ASSIGNMENTS.DEFAULT_PATH) else ""
	assert(previous_hash==new_hash)
	var report:=FileAccess.open(folder.path_join("qa.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify({"active_ids":ROSTER.ACTIVE_IDS,"characters":played,"keyboard_and_cards":true,"retired_rejected":true,"lab_and_picker":true,"retained_config_ids":true,"archived_sections_preserved":true,"real_profile_untouched":true,"responsive":true},"  "));report.close()
	print("ACTIVE ROSTER PASS | 5 real characters IDs 3..7 | C/1–5 + visible click | retired blocked | L/V consistent | old config preserved")
	quit(0)
