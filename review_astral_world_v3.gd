extends SceneTree
## Verifies the authored world layer without changing any saved profile.
const VIEW=preload("res://arcade_view.tscn")
var v
var a
var cap:=false
var out:=""

func _initialize()->void:call_deferred("run")

func still(name:String)->void:
	if not cap:return
	for i in range(8):await process_frame
	await RenderingServer.frame_post_draw
	var img:Image=v.buffer.get_texture().get_image()
	assert(not img.is_empty())
	assert(img.save_png(out.path_join(name))==OK)

func run()->void:
	cap=OS.get_cmdline_user_args().has("--capture")
	out=ProjectSettings.globalize_path("res://design/animation-lab/astral-sanctuary-v3")
	root.size=Vector2i(1280,720) if not cap else Vector2i(96,96)
	v=VIEW.instantiate();root.add_child(v)
	await process_frame
	a=v.arena;a.set_physics_process(false)
	var data:Dictionary=v.refined_data
	assert(data.prop_count==34 and data.echoes.size()==3)
	assert(data.v3_prop_count==31,"Eight trees, eighteen lamps, four columns and one monolith")
	assert(data.grass_count>=500)
	assert(data.orbs_v3.size()==3 and is_instance_valid(data.sentinel_v3))
	assert(data.root.find_children("*","CollisionObject3D",true,false).is_empty())
	assert(data.sentinel_v3.find_children("*","CollisionObject3D",true,false).is_empty())
	assert(is_equal_approx(a.sentinel.position.y,0.0) and is_equal_approx(a.sentinel.position.z,6.0) and absf(a.sentinel.position.x)<=3.0 and a.orbs.size()==3)
	var sentinel_position:Vector3=a.sentinel.position
	var target_positions:Array=[]
	for target in a.training_echoes:target_positions.append(target.home)
	var orb_positions:Array=[]
	for row in data.orbs_v3:
		var orb:Node3D=row.node.get_parent()
		orb_positions.append(orb.position)
		assert(row.node.visible and row.node.mesh!=null)
		for old in row.old:assert(not old.node.visible)
		orb.visible=false;assert(not row.node.is_visible_in_tree());orb.visible=true
	for row in data.old_visuals_v3:assert(not row.node.visible)
	assert(v.smooth_floor_mat.get_shader_parameter("nature_blend_enabled"))
	v.buffer.size=Vector2i(1280,720)
	await still("01-plaza-v3.png")
	a.hero.position=Vector3(-3.7,0,-4.0);a.camera.position=a.hero.position+a.CAMERA_OFFSET;a.camera.size=8.4
	await still("02-jardin-v3.png")
	a.hero.position=Vector3(0,0,4.2);a.camera.position=a.hero.position+a.CAMERA_OFFSET;a.camera.size=5.4
	await still("03-inmutable-v3.png")
	a.hero.position=Vector3(0,0,-18);a.camera.position=a.hero.position+a.CAMERA_OFFSET;a.camera.size=12.0
	await still("04-camino-v3.png")
	v.set_refined_art(false)
	assert(not data.root.visible and not data.sentinel_v3.visible)
	assert(not v.smooth_floor_mat.get_shader_parameter("nature_blend_enabled"))
	for row in data.orbs_v3:
		assert(not row.node.visible)
		for old in row.old:assert(old.node.visible==old.visible)
	for row in data.old_visuals_v3:assert(row.node.visible==row.visible)
	v.set_refined_art(true)
	assert(data.root.visible and data.sentinel_v3.visible)
	assert(a.sentinel.position==sentinel_position)
	for i in range(a.orbs.size()):assert(a.orbs[i].position==orb_positions[i])
	for i in range(a.training_echoes.size()):assert(a.training_echoes[i].home==target_positions[i])
	var saved_speed:float=a.actual_horizontal_speed
	a.actual_horizontal_speed=12.8;v._process(0.3)
	assert(v.motion_accent>0.60)
	a.actual_horizontal_speed=3.2;v._process(0.5)
	assert(v.motion_accent<0.03)
	a.actual_horizontal_speed=saved_speed
	print("WORLD V3 PASS | ",data.v3_prop_count," new/replacement visual props, 3 carved crystals, 21 targets preserved, 0 added collisions")
	quit(0)
