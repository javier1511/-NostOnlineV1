extends Node3D

const WORLD_RULES = preload("res://world_rules.gd")
const DEMO_CLASSES = preload("res://demo_classes.gd")
const DEMO_WARDROBE = preload("res://demo_wardrobe.gd")
const DEMO_AVATAR_DISPLAY = preload("res://demo_avatar_display.gd")
var avatar_display=DEMO_AVATAR_DISPLAY.new()
const DEMO_MONSTERS = preload("res://demo_monsters.gd")
const SOUL_POSE_D = preload("res://soul_pose_d.gd")
var soul_cast_remaining := 0.0
var class_soul_visual_remaining := 0.0
var soul_cast_fx: Node3D
var selected_monster := -1
var bestiary_inspecting := false
var use_running_arc := false
## F5 compares current locomotion continuity with retained playback. The
## physics, travel speeds, user inputs and authored clips stay identical.
var use_mobility_pilot := true
var mobility_visual_delta := 1.0/60.0
var arc_turn_right:=false
var arc_transition_mode:=false
var camera_detail:=false
var active_class_index := DEMO_CLASSES.DEFAULT_ID
var active_class_name: String:
	get:
		return DEMO_CLASSES.CLASSES[active_class_index].name
var active_soul_name: String:
	get:
		return DEMO_CLASSES.CLASSES[active_class_index].soul
@export var map_kind: WORLD_RULES.MapKind = WORLD_RULES.MapKind.TEST
var sentinel: Node3D
var sentinel_time := 0.0
const MODEL = preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const GROUND_ACTIONS = preload("res://assets/characters/eclipse-monk/locomotion/ground_actions.res")
var hero: Node3D
var anim: AnimationPlayer
var camera: Camera3D
var hud: Label
var energy := 100.0
var health := 100.0
var cooldown := 0.0
var effect := 0.0
var ring: MeshInstance3D
var message := "Santuario del Eclipse"
var orbs: Array[Node3D] = []
var scores := 0
var base_level := 1
var job_level := 1
var xp := 0
var skill_points := 0
var effect_kind := 0
var last_clip := ""
const TRAIL_SCRIPT = preload("res://mobility_trail.gd")
const STYLE_SCRIPT = preload("res://mobility_style.gd")
const LEAF_SHADER = preload("res://arcade_foliage.gdshader")
const COMBO_SCRIPT = preload("res://eclipse_combo.gd")
const MESHY_COMBAT = preload("res://meshy_combat_runtime.gd")
const MESHY_SKILL = preload("res://meshy_skill_runtime.gd")
const MESHY_MOBILITY = preload("res://meshy_mobility_runtime.gd")
const COMBO_FX_SCRIPT = preload("res://eclipse_combo_fx.gd")
const FANTASY_PRESENTATION = preload("res://fantasy_combat_presentation.gd")
const FANTASY_RUNTIME_ALIASES = preload("res://fantasy_runtime_aliases.gd")
const CLASS_MOTION_ASSIGNMENTS = preload("res://class_motion_assignments.gd")
const CLASS_SKILLS = preload("res://class_skill_loadout.gd")
const COMBAT_ECHO_SCRIPT = preload("res://combat_echo.gd")
const HAND_EXPRESSION_SCRIPT = preload("res://hand_expression.gd")
const AUTOMATON_ART = preload("res://training_automaton_art.gd")
const COMBO_POSES = preload("res://eclipse_combo_pose.gd")
const COMBO_PRESENTATION = preload("res://combo_presentation.gd")
const COMBO_CAMERA_FOCUS = preload("res://combo_camera_focus.gd")
const COMBO_AUDIO = preload("res://combo_audio.gd")
const COMBAT_CANDIDATE = preload("res://assets/characters/eclipse-monk/combat/catalog_stage_actions.res")
const J_MOTION = preload("res://assets/characters/eclipse-monk/mixamo/j_motion.res")
const ECHO_RANGE := 1.46
const ECHO_LOCK_RANGE := 1.85
const COMBO_SIGNATURES := {
	"JJJ": "ECO TRIPLE", "JJK": "ECLIPSE ASCENDENTE",
	"JKJ": "CONTRAECO", "JKK": "DOBLE RESONANCIA",
	"KJJ": "OLEADA LIGERA", "KJK": "RITMO QUEBRADO",
	"KKJ": "RUPTURA Y ECO", "KKK": "ECLIPSE TRIPLE"
}
var combo: RefCounted
var combo_fx: Node3D
var fantasy_presentation:Node3D
var fantasy_visual_event:=""
var fantasy_visual_remaining:=0.0
var fantasy_visual_duration:=0.0
var fantasy_visual_clock:=0.0
var fantasy_visual_state:=""
var _lunar_environment:Environment
var _lunar_environment_original:Array=[]
var combat_echo: Node3D
var combo_audio: Node
var combo_target: Dictionary = {}
var training_echoes: Array[Dictionary] = []
var practice_hits := 0
var practice_resets := 0
var sprint_step_down := [false,false]
var keep_brake_support := false
var sprint_foot_plant := preload("res://sprint_foot_plant.gd").new()
var sprint_corner := 0.0
var sprint_recover := 0.0
var time_cast_remaining := 0.0
var combo_anim_speed := 1.0
var combo_visual_clip := ""
var combo_hold_pose := false
var combo_camera_accent := 0.0
var combo_camera_focus = COMBO_CAMERA_FOCUS.new()
var combo_result_timer := 0.0
var combo_display_states: Array[String] = []
var combo_step_remaining := 0.0
var original_combo_library: AnimationLibrary
var motion_assignments = CLASS_MOTION_ASSIGNMENTS.new()
var skill_loadout = CLASS_SKILLS.new()
var use_catalog_combat := true
var guard_reaction_remaining := 0.0
const GUARD_MAX := 2
const GUARD_RECHARGE_TIME := 2.0
var guard_charges := GUARD_MAX
var guard_recovery := 0.0
var guarding := false
var practice_blocks := 0
var practice_received := 0
const MAP_LIMIT := 47.0
const LIFT_HEIGHT := 1.35
const GLIDE_DESCENT_SPEED := 2.6
const GLIDE_SPEED := 5.5
const WALK_SPEED := 1.3
const FAST_RUN_SPEED := 6.8
const SPRINT_ENTRY_SPEED := 8.5
const AUTHORED_BRAKE_TRAVEL_FRACTION := 0.70
const GROUND_GAIT_CLIPS := ["style/walk","style/normal","style/fast_run","style/sprint"]
const GLIDE_SINK_RATE := 0.22
const BOOST_SINK_RATE := 0.30
const HOVER_SINK_RATE := 0.42
const LAUNCH_ANTICIPATION := 0.040
const LAUNCH_RISE_DURATION := 0.44
const LAUNCH_DURATION := LAUNCH_ANTICIPATION + LAUNCH_RISE_DURATION
const AIR_BRAKE := 10.5
const LAND_PREPARE_HEIGHT := 0.55
const LAND_RUN_DURATION := 0.42
const LAND_IDLE_DURATION := 0.46
const CAMERA_OFFSET := Vector3(10,10.85,10)
const CAMERA_BASE_SIZE := 6.2
var hero_visual: Node3D
var mobility_trail: Node3D
var flying := false
var velocity := Vector3.ZERO
var flight_height := 0.0
var flight_target := 0.0
var flight_ceiling := 0.0
var launch_pending := false
var launching := false
var launch_elapsed := 0.0
var launch_origin_y := 0.0
var launch_start_speed := 0.0
var hero_skeleton: Skeleton3D
var combat_hand_meshes: Array[MeshInstance3D] = []
var combat_hand_shapes: Array[int] = []
var combat_hand_weight := 0.0
var hand_expression = HAND_EXPRESSION_SCRIPT.new()
var emitter_bones: Array[int] = []
var vertical_velocity := 0.0
var actual_horizontal_speed := 0.0
var transition_remaining := 0.0
var brake_deceleration := 0.0
var ground_level := 0.0
var practice_pads: Array[Dictionary] = []
var mobility_state := "ground"

func material(color: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if glow:
		m.emission_enabled = true
		m.emission = color
	return m

func mesh_at(mesh: Mesh, pos: Vector3, color: Color, parent: Node3D = self, glow := false) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = material(color, glow)
	parent.add_child(n)
	n.position = pos
	return n

func box_at(size: Vector3, pos: Vector3, color: Color) -> void:
	var b := BoxMesh.new()
	b.size = size
	mesh_at(b, pos, color)

func decor_mesh(mesh: Mesh, pos: Vector3, color: Color, parent: Node3D = self, glow := false) -> MeshInstance3D:
	var node := mesh_at(mesh,pos,color,parent,glow)
	node.set_meta("preserve_arcade_material",true)
	return node

func leaf_mesh(mesh: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var node := decor_mesh(mesh,pos,color)
	var foliage := ShaderMaterial.new()
	foliage.shader = LEAF_SHADER
	foliage.set_shader_parameter("leaf_tone",color)
	node.material_override = foliage
	return node

func add_sanctuary_decor() -> void:
	preload("res://demo_stage_art.gd").install(self)

func add_essence_crystal(orb: Node3D) -> void:
	var upper := CylinderMesh.new()
	upper.top_radius = 0.0
	upper.bottom_radius = 0.34
	upper.height = 0.53
	upper.radial_segments = 6
	var lower := CylinderMesh.new()
	lower.top_radius = 0.34
	lower.bottom_radius = 0.0
	lower.height = 0.44
	lower.radial_segments = 6
	decor_mesh(upper,Vector3.UP*0.265,Color("b5a4f3"),orb,true)
	decor_mesh(lower,Vector3.DOWN*0.22,Color("786ac6"),orb,true)
	var base_ring := TorusMesh.new()
	base_ring.inner_radius = 0.43
	base_ring.outer_radius = 0.47
	base_ring.rings = 24
	base_ring.ring_segments = 5
	decor_mesh(base_ring,Vector3.DOWN*0.80,Color("8f72c4"),orb,true)

func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("101727")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("a6b6de")
	env.environment.ambient_light_energy = 0.8
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	add_child(sun)
	box_at(Vector3(96, 0.35, 96), Vector3(0,-0.2,0), Color("283446"))
	for x in range(-46,47,4):
		for z in range(-46,47,4):
			box_at(Vector3(3.998,0.04,3.998),Vector3(x,-0.005,z),Color("354459") if (x+z)%8==0 else Color("303d50"))
	for i in range(4):
		var a := PI/4 + i*PI/2
		var p := Vector3(cos(a)*45,0,sin(a)*45)
		box_at(Vector3(0.9,3.0,0.9),p+Vector3.UP*1.5,Color("586478"))
		var c := SphereMesh.new()
		c.radius = 0.35
		c.height = 0.7
		mesh_at(c,p+Vector3.UP*3.1,Color("77e3dc"),self,true)
	# Landmarks along the longer training lanes make rapid traversal visible.
	for z in range(-40,41,10):
		for x in [-6.0,6.0]:
			box_at(Vector3(0.16,0.9,0.16),Vector3(x,0.45,z),Color("587989"))
			var marker_light := SphereMesh.new()
			marker_light.radius = 0.13
			marker_light.height = 0.26
			mesh_at(marker_light,Vector3(x,1.0,z),Color("79eee4"),self,true)
	add_sanctuary_decor()
	for pos in [Vector3(0,0.75,-18), Vector3(0,1.50,-30), Vector3(16,2.25,-35), Vector3(27,3.0,-24)]:
		var platform_mesh := CylinderMesh.new()
		platform_mesh.top_radius = 3.1
		platform_mesh.bottom_radius = 2.1
		platform_mesh.height = 0.8
		mesh_at(platform_mesh,pos-Vector3.UP*0.4,Color("687483"))
		var rim := TorusMesh.new()
		rim.inner_radius = 2.93
		rim.outer_radius = 2.98
		mesh_at(rim,pos+Vector3.UP*0.025,Color("789baf"),self,false)
		practice_pads.append({"center":pos,"radius":3.0})
	hero = Node3D.new()
	add_child(hero)
	var model := MODEL.instantiate() as Node3D
	hero.add_child(model)
	hero_visual = model
	var skeletons := model.find_children("*","Skeleton3D",true,false)
	if not skeletons.is_empty():
		hero_skeleton = skeletons[0] as Skeleton3D
		hand_expression.bind(hero_skeleton)
		DEMO_WARDROBE.apply(hero_skeleton,active_class_index)
		avatar_display.bind(hero_visual,hero_skeleton)
		for bone in ["LeftHand","RightHand","LeftFoot","RightFoot"]:
			var index := hero_skeleton.find_bone(bone)
			if index >= 0:
				emitter_bones.append(index)
	for mesh_node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh:
			var hand_shape := mesh_instance.find_blend_shape_by_name("CombatClosed")
			if hand_shape >= 0:
				combat_hand_meshes.append(mesh_instance)
				combat_hand_shapes.append(hand_shape)
				mesh_instance.set_blend_shape_value(hand_shape,0.0)
			for surface in range(mesh_instance.mesh.get_surface_count()):
				var original := mesh_instance.get_active_material(surface)
				if original is BaseMaterial3D:
					var stylized := original.duplicate() as BaseMaterial3D
					stylized.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
					stylized.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
					mesh_instance.set_surface_override_material(surface,stylized)
	mobility_trail = TRAIL_SCRIPT.new()
	add_child(mobility_trail)
	anim = find_anim(model)
	if anim:
		MESHY_MOBILITY.install(anim,hero_skeleton)
		anim.add_animation_library("custom",GROUND_ACTIONS.duplicate(true))
		STYLE_SCRIPT.install(anim)
		MESHY_MOBILITY.install_uploaded(anim)
		COMBO_POSES.install(anim)
		anim.add_animation_library("j_motion", J_MOTION.duplicate(true))
		original_combo_library = anim.get_animation_library("combo").duplicate(true)
		set_combat_animation_set(true)
		MESHY_COMBAT.install(anim)
		MESHY_SKILL.install(anim)
		sprint_foot_plant.bind(hero_skeleton)
		anim.mixer_applied.connect(_apply_sprint_foot_plant)
		for clip in anim.get_animation_list():
			if clip in ["Idle","Walk_Backward_inplace","Lean_Forward_Sprint_inplace","custom/walk","custom/run","monk_astral_sprint","monk_flight_glide","monk_flight_hover"]:
				anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		motion_assignments.setup(anim)
		motion_assignments.assignment_changed.connect(_on_class_motion_changed)
		play("Idle")
		if OS.get_cmdline_user_args().has("--self-test"):
			for clip in ["Idle","custom/walk","custom/run","monk_astral_sprint","monk_walk_to_sprint_trans","monk_sprint_brake_trans","monk_flight_takeoff","monk_flight_glide","monk_flight_hover","monk_flight_land"]:
				assert(anim.has_animation(clip), "Missing clip: " + clip)
				anim.play(clip)
				anim.advance(0.1)
			print("LOCOMOTION TEST: ", anim.get_animation_list())
			anim.play("Idle")
	# Meshy skeleton world units are already meters; raw skinned mesh bounds are not.
	model.scale = Vector3.ONE
	model.position = Vector3.ZERO
	camera = Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CAMERA_BASE_SIZE
	camera.position = CAMERA_OFFSET
	camera.look_at(Vector3.UP*0.85)
	camera.current = true
	var torus := TorusMesh.new()
	torus.inner_radius = 0.965
	torus.outer_radius = 1.0
	ring = mesh_at(torus, Vector3.ZERO,Color("79eee4"),hero,true)
	ring.visible = false
	soul_cast_fx=SOUL_POSE_D.new()
	hero.add_child(soul_cast_fx)
	for i in range(3):
		var orb := Node3D.new()
		add_child(orb)
		orb.position = Vector3(-4+i*4,0.85,-3)
		add_essence_crystal(orb)
		orbs.append(orb)
	spawn_sentinel()
	setup_combo_practice()
	skill_loadout.setup()
	# Run after the presentation wrapper configures the shared source rig.
	# The new Monje is an independent visible avatar, just like classes 4–7.
	_initialize_active_avatar.call_deferred()
	if OS.get_cmdline_user_args().has("--self-test"):
		assert(WORLD_RULES.sentinel_count(WORLD_RULES.MapKind.CITY) == 0)
		assert(WORLD_RULES.sentinel_count(WORLD_RULES.MapKind.FIELD) == 1)
		assert(WORLD_RULES.sentinel_count(WORLD_RULES.MapKind.DUNGEON) == 1)
		assert(sentinel != null)
		spawn_sentinel()
		assert(get_tree().get_nodes_in_group("world_sentinel").size() == 1)
		print("WORLD RULE TEST: city=0, field/dungeon/test=1")
		mobility_trail.update_trail(Vector3.ZERO,true,false,0.04)
		mobility_trail.update_trail(Vector3(0,0,1),true,false,0.04)
		assert(mobility_trail.trail.get_surface_count() == 2)
		mobility_trail.update_trail(Vector3(0,1,2),true,true,0.04)
		assert(mobility_trail.trail.get_surface_count() == 2)
		mobility_trail.history.clear()
		print("MOBILITY TRAIL TEST: ground and flight OK")
		for clip in ["style/normal","style/sprint","style/glide","style/boost","style/hover","style/takeoff","style/takeoff_run","style/land","style/land_run","style/boost_entry","style/boost_exit"]:
			assert(anim.has_animation(clip),"Style clip missing: "+clip)
		for loop_name in ["style/normal","style/sprint","style/glide","style/boost","style/hover"]:
			var clip := anim.get_animation(loop_name)
			assert(clip.loop_mode == Animation.LOOP_LINEAR)
			for index in range(clip.get_track_count()):
				var last := clip.track_get_key_count(index)-1
				var first_pose: Variant = clip.track_get_key_value(index,0)
				var final_pose: Variant = clip.track_get_key_value(index,last)
				if first_pose is Quaternion:
					assert(absf(first_pose.dot(final_pose)) > 0.99999,"Rotation seam: "+loop_name)
				else:
					assert(first_pose.is_equal_approx(final_pose),"Translation/scale seam: "+loop_name)
		print("LOOP TEST: all five refined loops have matching endpoint poses")
		actual_horizontal_speed=12.0
		update_mobility_animation(true,true,false)
		assert(last_clip == "style/sprint")
		actual_horizontal_speed=0.0
		update_mobility_animation(false,false,false)
		assert(last_clip == "Idle")
		set_flight(true)
		update_mobility_animation(false,true,true)
		assert(last_clip == "style/takeoff")
		update_mobility_animation(false,true,true,0.5)
		assert(last_clip == "style/glide")
		update_mobility_animation(true,true,true)
		assert(last_clip == "style/boost_entry")
		update_mobility_animation(true,true,true,0.60)
		assert(last_clip == "style/boost")
		update_mobility_animation(false,true,true)
		assert(last_clip == "style/boost_exit")
		update_mobility_animation(false,true,true,0.40)
		assert(last_clip == "style/glide")
		update_mobility_animation(false,false,true)
		assert(last_clip == "style/hover")
		set_flight(false)
		update_mobility_animation(false,false,false)
		assert(last_clip == "style/land")
		update_mobility_animation(false,false,false,0.5)
		assert(last_clip == "Idle")
		for i in range(180):
			step_mobility(1.0/60.0,Vector3.FORWARD,true,0.0)
		assert(hero.position.z < -25.0 and hero.position.z > -MAP_LIMIT)
		assert(actual_horizontal_speed > 11.0)
		var takeoff_speed := actual_horizontal_speed
		set_flight(true)
		for i in range(18):
			step_mobility(1.0/60.0,Vector3.FORWARD,false,0.0)
		assert(last_clip == "style/takeoff_run")
		assert(actual_horizontal_speed >= takeoff_speed-0.15,"Run momentum lost during jump")
		assert(flight_height < flight_ceiling and flight_height > 0.25)
		assert(trail_emitters().size() == 4)
		set_flight(false)
		print("IMPULSE TEST: running launch carries horizontal momentum; four articulated emitters found")
		# Launch once from the floor, then test prolonged movement, Space and Shift.
		hero.position = Vector3(16,0,0)
		velocity = Vector3.ZERO
		flight_height = 0.0
		ground_level = 0.0
		set_flight(true)
		var start_y := hero.position.y
		step_mobility(1.0/60.0,Vector3.ZERO,false,1.0)
		assert(hero.position.y < start_y+0.1)
		for i in range(35):
			step_mobility(1.0/60.0,Vector3.FORWARD,false,0.0)
			assert(flight_height <= flight_ceiling+0.001)
		assert(hero.position.y > 1.2)
		var stable_y := flight_height
		for i in range(60):
			step_mobility(1.0/60.0,Vector3.FORWARD,false,0.0)
		assert(flight_height < stable_y-0.10 and flying)
		assert(actual_horizontal_speed < 5.6)
		stable_y = flight_height
		for i in range(45):
			step_mobility(1.0/60.0,Vector3.FORWARD,true,0.0)
		assert(flight_height < stable_y-0.12 and flying)
		assert(actual_horizontal_speed > 14.0)
		# F off and immediately back on while airborne must not grant another lift.
		set_flight(false)
		for i in range(4):
			step_mobility(1.0/60.0,Vector3.ZERO,false,0.0)
		var reengage_y := flight_height
		set_flight(true)
		for i in range(420):
			step_mobility(1.0/60.0,Vector3.ZERO,false,0.0)
			assert(flight_height <= reengage_y+0.015)
		assert(hero.position.y < 0.05 and not flying)
		assert(surface_height_at(Vector3(0,1.35,-18),1.35) == 0.75)
		assert(surface_height_at(Vector3(0,0,-18),0.0) == 0.0)
		hero.position = Vector3(0,LIFT_HEIGHT,-18)
		flight_height = LIFT_HEIGHT
		for i in range(180):
			step_mobility(1.0/60.0,Vector3.ZERO,false,0.0)
		assert(absf(hero.position.y-0.75)<0.01)
		hero.position = Vector3.ZERO
		velocity = Vector3.ZERO
		flight_height = 0.0
		flight_target = 0.0
		flight_ceiling = 0.0
		ground_level = 0.0
		vertical_velocity = 0.0
		launch_pending = false
		launching = false
		launch_elapsed = 0.0
		update_mobility_animation(false,false,false,1.0)
		print("GLIDE TEST: fixed launch ceiling, slow glide, boost without ascent, automatic descent and platform landing OK")
	var ui := CanvasLayer.new()
	add_child(ui)
	var panel := ColorRect.new()
	panel.color = Color(0.04,0.07,0.12,0.89)
	panel.position = Vector2(18,18)
	panel.size = Vector2(510,214)
	ui.add_child(panel)
	hud = Label.new()
	hud.position = Vector2(34,28)
	hud.add_theme_font_size_override("font_size",17)
	ui.add_child(hud)
	var help := Label.new()
	help.text = "C: Cambiar personaje | B: Bestiario | J/K: Combos | G: Bloqueo (2) | Q/T: Tiempo | M: Sonido | Z: Detalle | F9: Calidad | F11: Pantalla completa | F8: FPS\nALT + WASD: caminar | WASD: correr | CTRL + WASD: carrera rápida / CTRL: descenso en vuelo | SHIFT: sprint | ESPACIO/F: planeo | Soltar WASD: detenerse | R: reiniciar"
	help.position = Vector2(24,670)
	help.add_theme_font_size_override("font_size",16)
	ui.add_child(help)

func setup_combo_practice() -> void:
	combo = COMBO_SCRIPT.new()
	if anim and anim.has_animation("j_motion/imported"):
		combo.light_duration_override = anim.get_animation("j_motion/imported").length
	combo_fx = COMBO_FX_SCRIPT.new()
	combo_fx.name = "EclipseComboFX"
	add_child(combo_fx)
	combo_fx.external_guard_visual=true
	combo_fx.external_temporal_visual=true
	# New layer is strictly visual; existing input, resources, collision and
	# animation timing stay in the original controller.
	fantasy_presentation=FANTASY_PRESENTATION.new()
	fantasy_presentation.name="FantasyCombatPresentation"
	hero.add_child(fantasy_presentation)
	combat_echo = COMBAT_ECHO_SCRIPT.new()
	combat_echo.name = "CombatEcho"
	add_child(combat_echo)
	combo_audio = COMBO_AUDIO.new()
	combo_audio.name = "ComboAudio"
	add_child(combo_audio)
	combo.action_started.connect(_on_combo_action_started)
	combo.impact.connect(_on_combo_impact)
	combo.combo_ended.connect(_on_combo_visual_ended)
	combo.time_stop_started.connect(_on_time_stop_started)
	combo.time_stop_ended.connect(_on_time_stop_ended)
	combo.slow_started.connect(_on_slow_started)
	combo.slow_ended.connect(_on_slow_ended)
	if map_kind != WORLD_RULES.MapKind.CITY:
		spawn_training_echo(Vector3(0.92,0,-0.72),0,map_kind==WORLD_RULES.MapKind.TEST)
		spawn_training_echo(Vector3(-3.8,0,-5.2),1,map_kind==WORLD_RULES.MapKind.TEST)
		spawn_training_echo(Vector3(3.0,0,-0.1),2,true)
		if map_kind == WORLD_RULES.MapKind.TEST:
			# The test gallery uses three staggered rows in the original southern
			# practice court. Explicit stations avoid the authored V2 lamps,
			# pillars, reliefs and tree beds, including the B inspection offset.
			var homes:Array[Vector3]=[
				Vector3(-15,0,13.5),Vector3(-9,0,13.5),Vector3(-3,0,13.5),Vector3(3,0,13.5),Vector3(9,0,13.5),Vector3(15,0,13.5),
				Vector3(-18,0,18.5),Vector3(-13,0,18.5),Vector3(-3,0,18.5),Vector3(3,0,18.5),Vector3(11.5,0,18.5),Vector3(18,0,18.5),
				Vector3(-19,0,24.5),Vector3(-7.5,0,23.0),Vector3(-2,0,24.5),Vector3(3,0,24.5),Vector3(7,0,23.0),Vector3(17,0,24.5)
			]
			for i in range(DEMO_MONSTERS.MONSTERS.size()):
				spawn_demo_monster(homes[i],i)

func spawn_demo_monster(home:Vector3,index:int) -> void:
	# Lightweight atlas target: no hidden automaton mesh or skeletal overhead.
	var root:=Node3D.new()
	root.name="Bestiario%02d" % (index+1)
	add_child(root)
	root.position=home
	var body:=Node3D.new()
	root.add_child(body)
	var marker:=Node3D.new()
	body.add_child(marker)
	var label:=Label3D.new()
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.render_priority=10
	label.outline_render_priority=9
	label.font_size=20
	label.outline_size=5
	label.pixel_size=0.008
	root.add_child(label)
	training_echoes.append({"id":index+4,"node":root,"body":body,"gem":marker,"halo":marker,"label":label,"home":home,"clock":float(index)*1.8,"hp":100.0,"flicker":0.0,"recharge":0.0,"recoil":0.0,"pulse_clock":1.65,"pulse_warning":false,"immortal":true,"total_received":0.0})
	DEMO_MONSTERS.install(training_echoes.back(),index)
	update_echo_label(training_echoes.back())

func spawn_training_echo(home: Vector3, index: int, immortal := false) -> void:
	# Original jointed arcade training automata; nonliving targets.
	var root := Node3D.new()
	root.name = "EcoPractica%02d" % (index+1)
	add_child(root)
	root.position = home
	var body := Node3D.new()
	root.add_child(body)
	var shell := BoxMesh.new()
	shell.size = Vector3(0.54,0.58,0.38)
	decor_mesh(shell,Vector3(0,1.12,0),Color("a68953"),body)
	var head := BoxMesh.new()
	head.size = Vector3(0.34,0.34,0.32)
	decor_mesh(head,Vector3(0,1.62,0),Color("c4ad75"),body)
	var joint := SphereMesh.new()
	joint.radius = 0.13
	joint.height = 0.26
	joint.radial_segments = 8
	joint.rings = 4
	var limb := BoxMesh.new()
	limb.size = Vector3(0.20,0.42,0.22)
	var boot := BoxMesh.new()
	boot.size = Vector3(0.25,0.17,0.33)
	for sign_value in [-1.0,1.0]:
		var side := float(sign_value)
		var shoulder := decor_mesh(joint,Vector3(side*0.37,1.31,0),Color("69533c"),body)
		shoulder.scale = Vector3.ONE*1.15
		var upper := decor_mesh(limb,Vector3(side*0.43,1.09,0),Color("b39152"),body)
		upper.rotation.z = side*0.13
		decor_mesh(joint,Vector3(side*0.46,0.87,0.02),Color("69533c"),body)
		var lower := decor_mesh(limb,Vector3(side*0.46,0.70,0.08),Color("806e52"),body)
		lower.rotation.x = -0.20
		decor_mesh(limb,Vector3(side*0.17,0.56,0),Color("95754a"),body)
		decor_mesh(joint,Vector3(side*0.17,0.34,0),Color("69533c"),body)
		var shin := decor_mesh(limb,Vector3(side*0.17,0.19,0),Color("826b4d"),body)
		shin.scale.y = 0.65
		decor_mesh(boot,Vector3(side*0.17,0.085,0.04),Color("564c42"),body)
		var eye := BoxMesh.new()
		eye.size = Vector3(0.09,0.045,0.025)
		decor_mesh(eye,Vector3(side*0.08,1.66,0.17),Color("71d6d6"),body,true)
	var gem_shape := SphereMesh.new()
	gem_shape.radius = 0.13
	gem_shape.height = 0.26
	gem_shape.radial_segments = 8
	gem_shape.rings = 4
	var gem := decor_mesh(gem_shape,Vector3(0,1.18,0.21),Color("68c8d5"),body,true)
	var halo := TorusMesh.new()
	halo.inner_radius = 0.145
	halo.outer_radius = 0.18
	var halo_mesh := decor_mesh(halo,Vector3(0,1.18,0.225),Color("bea471"),body)
	halo_mesh.rotation.x = PI*0.5
	var label := Label3D.new()
	label.modulate = Color("d7faf1")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3.UP*2.18
	label.render_priority = 10
	label.outline_render_priority = 9
	label.font_size = 22
	label.outline_size = 5
	label.pixel_size = 0.008
	root.add_child(label)
	training_echoes.append({"id":index+1,"node":root,"body":body,"gem":gem,"halo":halo_mesh,"label":label,"home":home,"clock":float(index)*1.8,"hp":100.0,"flicker":0.0,"recharge":0.0,"recoil":0.0,"pulse_clock":1.65,"pulse_warning":false,"immortal":immortal,"total_received":0.0})
	training_echoes.back()["display_name"]="ECO ETERNO" if index==2 else ("ECO %02d" % (index+1))
	AUTOMATON_ART.install(training_echoes.back())
	var art:=Sprite3D.new()
	art.name="EcoVisualAprobado"
	art.texture=load("res://assets/demo-almas/monster_clean_06.png")
	art.pixel_size=1.81/float(art.texture.get_height())
	art.position.y=0.905
	art.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
	art.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	art.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
	art.shaded=true
	for child in body.get_children():
		if child is MeshInstance3D:
			child.hide()
	body.add_child(art)
	if immortal and halo_mesh.material_override is BaseMaterial3D:
		var eternal_mat := halo_mesh.material_override.duplicate() as BaseMaterial3D
		eternal_mat.albedo_color=Color("bd91ff")
		eternal_mat.emission_enabled=true
		eternal_mat.emission=Color("ad83ed")
		halo_mesh.material_override=eternal_mat
	update_echo_label(training_echoes.back())

func update_echo_label(target: Dictionary) -> void:
	var label: Label3D = target.label
	if target.get("immortal",false):
		label.text="%s | INF\nTotal %d" % [target.get("monster_name",target.get("display_name","ECO ETERNO")),int(target.total_received)]
		if target.has("monster_index"):
			label.text="%s\nINMORTAL  |  %d" % [target.monster_name,int(target.total_received)]
			label.visible=hero.position.distance_to(target.node.position)<4.25
			var height:float=DEMO_MONSTERS.MONSTERS[int(target.monster_index)][1]
			label.position.y=height+0.65
			if is_instance_valid(camera):
				var screen_y:float=camera.unproject_position(label.global_position).y
				var render_h:float=camera.get_viewport().get_visible_rect().size.y
				var margin:=render_h*0.075
				if screen_y<margin:
					label.position.y-=clampf((margin-screen_y)*camera.size/render_h*1.20,0.0,0.40)
			label.outline_modulate=Color("080a10")
			label.modulate=Color("fff0cf") if target.flicker<=0.0 else Color.WHITE
			return
		label.modulate=Color("d1a6ff") if target.flicker<=0.0 else Color("ffffff")
		return
	label.text = "ECO %02d  %d%%" % [target.id,int(round(target.hp))] if target.hp > 0 else "ECO %02d  RECARGA" % target.id
	if target.hp > 0.0 and target.pulse_warning:
		label.text += " !"
	label.modulate = Color("81e6f1") if combo and combo.time_stop_remaining > 0.0 else (Color("fff0bf") if target.flicker > 0 else Color("d7faf1"))
	if target.pulse_warning and combo.time_stop_remaining <= 0.0:
		label.modulate = Color("ffd08b")

func choose_combo_target() -> Dictionary:
	var best: Dictionary = {}
	var shortest := ECHO_LOCK_RANGE
	for target in training_echoes:
		if target.hp <= 0.0 or not is_instance_valid(target.node):
			continue
		var distance := hero.position.distance_to(target.node.position)
		if distance < shortest:
			best = target
			shortest = distance
	return best

func combo_pose_locked() -> bool:
	return combo != null and (combo.is_executing() or time_cast_remaining > 0.0 or soul_cast_remaining>0.0 or skill_loadout.is_casting())

func _update_combat_hands(delta: float) -> void:
	# These imported clips articulate the digits themselves. The old reference
	# mesh's closed-hand morph would not reach the visible retarget, and its
	# neutralizer would erase the user's new finger animation.
	var authored_skill:=false
	if anim and skill_loadout.is_casting() and anim.has_animation(anim.assigned_animation):
		authored_skill=String(anim.get_animation(anim.assigned_animation).get_meta("class_skill_source","")).begins_with("meshy_skill/")
	if authored_skill or (combo and anim and anim.has_animation(combo_visual_clip) and (combo.is_executing() or combo_hold_pose) and MESHY_COMBAT.is_imported(anim.get_animation(combo_visual_clip))):
		combat_hand_weight=0.0
		for i in range(combat_hand_meshes.size()):
			combat_hand_meshes[i].set_blend_shape_value(combat_hand_shapes[i],0.0)
		return
	# The original closed morph remains independent from cosmetic finger animation.
	if combat_hand_meshes.is_empty():
		return
	var closed: bool = guarding or guard_reaction_remaining > 0.0 or combo_hold_pose or (combo != null and bool(combo.is_executing()))
	combat_hand_weight = move_toward(combat_hand_weight,1.0 if closed else 0.0,delta*(25.0 if closed else 12.0))
	for i in range(combat_hand_meshes.size()):
		combat_hand_meshes[i].set_blend_shape_value(combat_hand_shapes[i],combat_hand_weight)
	var gesture: StringName = &"relaxed"
	if flying:
		gesture = &"glide"
	elif soul_cast_remaining>0.0:
		gesture = &"neutral"
	elif time_cast_remaining > 0.0 or (combo != null and combo.slow_remaining > 0.0):
		gesture = &"astral"
	hand_expression.advance(delta,gesture,combat_hand_weight,closed)

func combo_direction() -> Vector3:
	if not combo_target.is_empty() and is_instance_valid(combo_target.node):
		var heading: Vector3 = combo_target.node.position-hero.position
		heading.y = 0.0
		if heading.length_squared() > 0.01:
			return heading.normalized()
	return hero.global_basis.z.normalized()

func _on_combo_action_started(action: String, step: int) -> void:
	class_soul_visual_remaining=0.0
	_presentation_event("seal_bloom" if action=="heavy" else "soul_release",0.58 if action=="heavy" else 0.38)
	time_cast_remaining = 0.0
	guard_reaction_remaining = 0.0
	combo_target = choose_combo_target()
	var heading := combo_direction()
	hero.rotation.y = atan2(heading.x,heading.z)
	combo_step_remaining = clampf(hero.position.distance_to(combo_target.node.position)-0.79,0.0,0.36) if not combo_target.is_empty() else 0.0
	mobility_state = "ground"
	transition_remaining = 0.0
	combo_hold_pose = false
	combo_result_timer = 0.0
	if step == 1:
		combo_display_states.clear()
	combo_display_states.append("active")
	# Each input plays one complete user-provided combo. Retiming a sequence
	# to the old short single-action clock made the character snap between poses.
	combo_visual_clip = MESHY_COMBAT.for_action(action)
	var action_slot := "heavy" if action == "heavy" else "light"
	if step == 3 and not motion_assignments.get_assignment(active_class_index,"finisher").is_empty():
		action_slot = "finisher"
	var chosen := motion_assignments.resolve_full_clip(active_class_index,action_slot,combo_visual_clip)
	if anim and not chosen.is_empty() and anim.has_animation(chosen) and chosen.begins_with("meshy_combat/"):
		combo_visual_clip=chosen
	if not _assigned_impact_style().is_empty():
		fantasy_visual_remaining=0.0
		fantasy_visual_event=""
	if anim and anim.has_animation(combo_visual_clip):
		var source := anim.get_animation(combo_visual_clip)
		combo.use_animation_timing(source.length,MESHY_COMBAT.contact_phases(source))
		# A true crossfade maintains continuity, rather than seeking immediately
		# to the first frame and discarding the previous animated silhouette.
		var repeating:=anim.current_animation==combo_visual_clip
		anim.play(combo_visual_clip,0.10 if step==1 else 0.085)
		# A repeated queued action is a new full take, even if Godot considers
		# play(same_name) a resume. Seek deferred so the blend remains intact.
		if repeating:anim.seek(0.0,false)
		last_clip = combo_visual_clip
		combo_anim_speed = source.length/maxf(combo.current_action_duration(),0.01)
		anim.speed_scale = combo_anim_speed
	if combo_fx and combo_fx.has_method("trigger_cue"):
		combo_fx.trigger_cue(step,hero.position,heading,action=="heavy")
	message = "COMBO MESHY · %s (%d/3)" % ["Pata" if combo_visual_clip==MESHY_COMBAT.PATA else "Combo 1-2",step]

func _on_combo_visual_ended() -> void:
	combo_hold_pose = false
	combo_result_timer = 0.80 if not String(combo.last_chain_pattern).is_empty() else 0.0

func _on_combo_impact(action: String, step: int, power: float) -> void:
	var heading := combo_direction()
	if combo_target.is_empty() or combo_target.hp <= 0.0 or hero.position.distance_to(combo_target.node.position) > ECHO_RANGE:
		if step <= combo_display_states.size() and combo_display_states[step-1]!="confirmed":
			combo_display_states[step-1] = "miss"
		message = "Fuera de alcance"
		return
	combo.confirm_impact()
	if step <= combo_display_states.size():
		combo_display_states[step-1] = "confirmed"
	combo_audio.play_contact(step,action=="heavy",combo.chain_pattern)
	# The visual and game-state clocks meet on the same accent frame. Hitstop
	# then holds that exact image; no frame drift or extra contact is created.
	if anim and not combo_visual_clip.is_empty() and anim.current_animation == combo_visual_clip:
		anim.seek(combo.current_contact_time()*combo_anim_speed,true)
		anim.speed_scale = 0.0
	combo_camera_accent = maxf(combo_camera_accent,0.11 if action=="heavy" else 0.055)
	if step == 3:
		combo_camera_accent = maxf(combo_camera_accent,0.15)
	# Palette and flourish follow the actual virtual action, not just its stage.
	combo_fx.trigger_combat(step,combo_target.node.position+Vector3.UP*1.12-heading*0.20,heading,action == "heavy",combo.chain_pattern)
	if step == 3 and combo.chain_pattern == "JJJ":
		combat_echo.emit_echo(hero,camera,2,active_class_index)
	elif (step == 3 and combo.chain_pattern == "KKJ") or (step == 2 and action == "light"):
		combat_echo.emit_echo(hero,camera,1,active_class_index)
	combo_target.total_received += power
	if not combo_target.get("immortal",false):
		combo_target.hp = maxf(0.0,float(combo_target.hp)-power)
	combo_target.flicker = 0.19
	combo_target.body.scale = Vector3.ONE*1.04
	combo_target.recoil = minf(0.75,float(combo_target.recoil)+(0.46 if action == "heavy" else 0.24))
	practice_hits += 1
	var signature: String = COMBO_SIGNATURES.get(combo.chain_pattern,"") if step == 3 else ""
	message = "%s | %d" % [signature,int(power)] if not signature.is_empty() else "Contacto %d | Automata %02d" % [int(power),combo_target.id]
	if combo_target.hp <= 0.0:
		combo_target.recharge = 1.5
		combo_target.body.visible = combo.time_stop_remaining > 0.0
		practice_resets += 1
		message = (signature+" | Eco desactivado") if not signature.is_empty() else "Automata desactivado | recargando"
	update_echo_label(combo_target)

func _on_time_stop_started(duration: float) -> void:
	_presentation_event("time_frozen_enter",0.42)
	combo_fx.set_time_stop(true)
	combo_fx.trigger_time(hero.position+Vector3.UP*0.07,travel_direction(),false)
	message = "INSTANTE DETENIDO | %.1f s" % duration
	if not combo.is_executing() and anim and anim.has_animation("combo/time_stop"):
		time_cast_remaining = 0.52
		anim.play(_resolve_motion_clip("combo/time_stop","combo/time_stop"),0.09)
		anim.seek(0.0,true)
		last_clip = "combo/time_stop"
		combo_anim_speed = anim.get_animation(last_clip).length/time_cast_remaining
		anim.speed_scale = combo_anim_speed

func _on_time_stop_ended() -> void:
	_presentation_event("time_frozen_exit",0.52)
	combo_fx.set_time_stop(false)
	message = "El tiempo vuelve a fluir"

func _on_slow_started(duration: float) -> void:
	_presentation_event("time_enter",0.50)
	combo_fx.set_slow_motion(true)
	combo_fx.trigger_time(hero.position+Vector3.UP*0.07,travel_direction(),true)
	message = "FOCO TEMPORAL | %.1f s" % duration

func _on_slow_ended() -> void:
	_presentation_event("time_exit",0.52)
	combo_fx.set_slow_motion(false)
	message = "Velocidad normal restaurada"

func request_combo(action: String) -> bool:
	if combo == null or soul_cast_remaining>0.0 or skill_loadout.is_casting():
		return false
	if action in ["light","heavy"] and guarding:
		message = "Suelta G para atacar"
		return false
	if action in ["light","heavy"] and (flying or flight_height-ground_level>0.08):
		message = "Aterriza para encadenar golpes"
		return false
	if action in ["light","heavy"] and (not anim or not anim.has_animation(MESHY_COMBAT.for_action(action))):
		message = "Falta la animación Meshy de este combo"
		return false
	var accepted: bool = combo.request_action(action)
	if accepted and action in ["light","heavy"]:bestiary_inspecting=false
	if not accepted and action == "time_stop":
		message = "Instante detenido en recarga"
	if not accepted and action == "slow":
		message = "Foco no disponible"
	return accepted

func update_guard(held: bool, delta: float) -> void:
	guard_reaction_remaining = maxf(0.0,guard_reaction_remaining-delta)
	guarding = held and guard_charges > 0 and not flying and flight_height-ground_level <= 0.05 and not combo_pose_locked()
	if not held and guard_charges < GUARD_MAX:
		guard_recovery += delta
		if guard_recovery >= GUARD_RECHARGE_TIME:
			guard_charges = GUARD_MAX
			guard_recovery = 0.0
			message="GUARDIA RESTAURADA | 2/2"
			_presentation_event("guard_recharge",0.60)
			if combo_fx:
				combo_fx.trigger_guard(hero.position,hero.global_basis.z,"recharge",guard_charges)
	elif held:
		guard_recovery = 0.0
	if combo_fx:
		combo_fx.set_guard_visual(guarding,hero.position,hero.global_basis.z,guard_charges)

func receive_practice_pulse(origin: Vector3) -> void:
	if bestiary_inspecting:return
	if guarding and guard_charges > 0:
		guard_charges -= 1
		_presentation_event("guard_confirm" if guard_charges>0 else "guard_depleted",0.52)
		practice_blocks += 1
		guarding = guard_charges > 0
		var reaction := "combo/guard%d" % (GUARD_MAX-guard_charges)
		if anim and anim.has_animation(reaction):
			guard_reaction_remaining = anim.get_animation(reaction).length
			anim.play(_resolve_motion_clip(reaction,reaction),0.05)
			anim.seek(0.0,true)
			anim.speed_scale = 1.0
			last_clip = reaction
		message = "BLOQUEO %d/2" % (GUARD_MAX-guard_charges) if guarding else "GUARDIA AGOTADA: suelta G para recargar"
		combo_fx.trigger_guard(hero.position,(origin-hero.position).normalized(),"block" if guard_charges>0 else "break",guard_charges)
		combo_fx.set_guard_visual(guarding,hero.position,hero.global_basis.z,guard_charges)
	else:
		practice_received += 1
		var damage:=2.0 if skill_loadout.is_lunar_casting() else 8.0
		health = maxf(1.0,health-damage)
		message = "Velo lunar | -2 vida" if skill_loadout.is_lunar_casting() else "Impacto de entrenamiento | -8 vida"
		combo_fx.trigger(2,hero.position+Vector3.UP*0.95,(hero.position-origin).normalized(),false)

func _presentation_event(id:String,seconds:float):
	# Short passive events may still play their own guard/time cues, but never
	# replace the active long-form lunar visual or its animation clock.
	if skill_loadout.is_lunar_casting() and id!=MESHY_SKILL.LUNA:return
	fantasy_visual_event=id
	fantasy_visual_duration=seconds
	fantasy_visual_remaining=seconds

func _assigned_impact_style() -> String:
	if not is_instance_valid(anim) or not anim.has_animation(combo_visual_clip):
		return ""
	var source := String(anim.get_animation(combo_visual_clip).get_meta("motion_assignment_source",""))
	return source if source.begins_with("class_impact/") else ""

func _update_fantasy_presentation(delta:float):
	if not is_instance_valid(fantasy_presentation):return
	fantasy_visual_remaining=maxf(0.0,fantasy_visual_remaining-delta)
	var state:=""
	var phase:=0.0
	var assigned_impact := _assigned_impact_style() if combo != null and combo.is_executing() else ""
	if skill_loadout.is_lunar_casting():
		state=MESHY_SKILL.LUNA
		phase=skill_loadout.cast_phase()
	elif not assigned_impact.is_empty():
		state=assigned_impact
		phase=clampf(combo.current_action_elapsed()/maxf(combo.current_action_duration(),0.001),0.0,1.0)
	elif fantasy_visual_remaining>0.0:
		state=fantasy_visual_event
		phase=1.0-fantasy_visual_remaining/maxf(fantasy_visual_duration,0.001)
	elif soul_cast_remaining>0.0:
		state="soul_gather" if soul_cast_remaining>0.46 else "soul_release"
		phase=1.0-fposmod(soul_cast_remaining,0.46)/0.46
	elif combo.time_stop_remaining>0.0:
		state="time_frozen"
	elif combo.slow_remaining>0.0:
		state="time_hold"
	elif guarding:
		if fantasy_visual_state.is_empty():_presentation_event("shield_appear",0.34);state="shield_appear"
		else:state="shield_hold"
	elif fantasy_visual_state in ["shield_hold","shield_appear"]:
		_presentation_event("shield_dissolve",0.30);state="shield_dissolve"
	if state!=fantasy_visual_state:fantasy_visual_clock=0.0
	else:fantasy_visual_clock+=delta
	if fantasy_visual_remaining<=0.0 and (state in ["time_hold","time_frozen","shield_hold"]):phase=fposmod(fantasy_visual_clock,2.4)/2.4
	fantasy_visual_state=state
	var defer_lunar_to_pose:=state==MESHY_SKILL.LUNA and is_physics_processing() and is_instance_valid(anim) and anim.callback_mode_process!=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL and anim.is_playing()
	if not defer_lunar_to_pose:
		if state==MESHY_SKILL.LUNA:
			fantasy_presentation.bind_lunar_rig(avatar_display.target if is_instance_valid(avatar_display.target) else hero_skeleton)
		fantasy_presentation.show_state(state,phase,guard_charges)
		_update_lunar_cinematic(state,phase)

func _update_lunar_cinematic(state:String,phase:float)->void:
	var on:=state==MESHY_SKILL.LUNA
	if on:
		var env:=get_world_3d().environment
		if not is_instance_valid(env):return
		if _lunar_environment!=env:
			_lunar_environment=env
			_lunar_environment_original=[env.adjustment_enabled,env.adjustment_brightness,env.adjustment_saturation]
		var weight:=smoothstep(0.05,0.27,phase)*(1.0-smoothstep(0.68,0.96,phase))
		var accent:=exp(-pow((phase-0.60)/0.055,2.0))
		env.adjustment_enabled=true
		env.adjustment_brightness=lerpf(float(_lunar_environment_original[1]),0.62,weight*(1.0-0.65*accent))
		env.adjustment_saturation=lerpf(float(_lunar_environment_original[2]),0.78,weight)
	elif is_instance_valid(_lunar_environment) and _lunar_environment_original.size()==3:
		_lunar_environment.adjustment_enabled=bool(_lunar_environment_original[0])
		_lunar_environment.adjustment_brightness=float(_lunar_environment_original[1])
		_lunar_environment.adjustment_saturation=float(_lunar_environment_original[2])
		_lunar_environment=null;_lunar_environment_original.clear()

func advance_combo(delta: float) -> float:
	if combo == null:
		return delta
	var boons:Dictionary=skill_loadout.advance(delta,active_class_index)
	energy=clampf(energy+float(boons.get("soul_delta",0.0)),0.0,100.0)
	health=clampf(health+float(boons.get("health_delta",0.0)),0.0,100.0)
	var pulse:=float(boons.get("meter_delta",0.0))
	if pulse>0.0:
		combo.meter=clampf(combo.meter+pulse,0.0,100.0)
		message="Eclipse culminado | +%d Ritmo"%roundi(pulse)
	time_cast_remaining = maxf(0.0,time_cast_remaining-delta)
	class_soul_visual_remaining=maxf(0.0,class_soul_visual_remaining-delta)
	if soul_cast_remaining>0.0:
		soul_cast_remaining=maxf(0.0,soul_cast_remaining-delta)
		if soul_cast_remaining==0.0:
			effect=1.0
			message="Alma liberada"
	if is_instance_valid(soul_cast_fx):
		soul_cast_fx.update(1.0-soul_cast_remaining/0.92 if soul_cast_remaining>0.0 else -1.0)
	combo_result_timer = maxf(0.0,combo_result_timer-delta)
	combo.advance(delta)
	_update_fantasy_presentation(delta)
	combo_fx.advance(delta)
	combat_echo.advance(delta)
	var world_delta: float = delta*float(combo.world_rate())
	for target in training_echoes:
		target.flicker = maxf(0.0,float(target.flicker)-delta)
		# A lightweight, purely cosmetic glint remains visible during hitstop.
		target.body.scale = Vector3.ONE*(1.0+0.04*float(target.flicker)/0.19)
		target.gem.scale = Vector3.ONE*(1.0+0.10*float(target.flicker)/0.19+ (0.055 if target.pulse_warning else 0.0))
		if target.hp <= 0.0:
			target.pulse_warning = false
			target.pulse_clock = 1.65
			if world_delta > 0.0:
				target.body.visible = false
			target.recharge = maxf(0.0,float(target.recharge)-world_delta)
			if target.recharge <= 0.0:
				target.hp = 100.0
				target.body.visible = true
		else:
			target.clock += world_delta*1.35
			var phase: float = target.clock
			target.node.position = target.home+Vector3(sin(phase)*0.10,0.0,cos(phase*0.83)*0.08)
			if world_delta > 0.0:
				var toward: Vector3 = hero.position-target.node.position
				target.node.rotation.y = lerp_angle(target.node.rotation.y,atan2(toward.x,toward.z),minf(world_delta*8.0,1.0))
				target.recoil = move_toward(float(target.recoil),0.0,world_delta*1.8)
				target.body.rotation.x = -float(target.recoil)*0.52
				target.body.position.z = -float(target.recoil)*0.18
			target.gem.rotation.y += world_delta*0.85
			# Deliberately simple telegraphed fantasy practice pulse, paused with the world.
			if hero.position.distance_to(target.node.position) < 2.15 and not flying and not bestiary_inspecting:
				target.pulse_clock = maxf(0.0,float(target.pulse_clock)-world_delta)
				target.pulse_warning = target.pulse_clock < 0.40
				if target.pulse_clock <= 0.0 and world_delta > 0.0:
					receive_practice_pulse(target.node.position)
					target.pulse_clock = 1.65
					target.pulse_warning = false
			else:
				target.pulse_clock = 1.65
				target.pulse_warning = false
		if target.has("monster_index"):
			DEMO_MONSTERS.advance_visual(target)
		update_echo_label(target)
	return world_delta

func combo_status_text() -> String:
	if combo == null:
		return ""
	var temporal := "DETENIDO %.1fs" % combo.time_stop_remaining if combo.time_stop_remaining > 0.0 else ("LENTO %.1fs | 28%%" % combo.slow_remaining if combo.slow_remaining > 0.0 else ("Q recarga %.1fs" % combo.slow_cooldown if combo.slow_cooldown > 0.0 else "Q / T"))
	var chain_text := String(combo.chain_pattern)
	var queued := String(combo.queued_pattern())
	if not queued.is_empty():
		chain_text += ">"+queued
	elif chain_text.is_empty() and combo_result_timer>0.0:
		chain_text = String(combo.last_chain_pattern)
	return "Cadena: %d/3 [%s] | Ritmo: %d%% | Golpes: %d\nGuardia: %d/2 | %s\nTiempo: %s" % [combo.combo_count,chain_text,int(round(combo.meter)),practice_hits,guard_charges,"ACTIVA" if guarding else ("recarga al soltar G" if guard_charges<GUARD_MAX else "G disponible"),temporal]

func combo_ui_state() -> Dictionary:
	if combo == null:
		return {"pattern":"","states":[],"phase":"idle","progress":0.0,"result":false}
	var pattern := String(combo.planned_pattern())
	var states := combo_display_states.duplicate()
	var result: bool = combo.phase=="idle" and combo_result_timer>0.0
	if result:
		pattern = String(combo.last_chain_pattern)
	elif combo.phase=="idle":
		pattern = ""
		states.clear()
	while states.size()<pattern.length():
		states.append("queued")
	var progress: float = combo.chain_window_progress() if combo.phase=="chain_window" else combo.action_progress()
	return {"pattern":pattern,"states":states,"phase":combo.phase,"progress":progress,"result":result}

func spawn_sentinel() -> void:
	if WORLD_RULES.sentinel_count(map_kind) == 0 or is_instance_valid(sentinel):
		return
	sentinel = Node3D.new()
	sentinel.name = "Inmutable"
	sentinel.add_to_group("world_sentinel")
	add_child(sentinel)
	sentinel.position = Vector3(0,0,6)
	# A sanctuary shrine is a provisional marker, not the final Inmutable character design.
	preload("res://demo_stage_art.gd").place(sentinel,3,Vector3.ZERO,0.91)
	var halo := TorusMesh.new()
	halo.inner_radius = 0.68
	halo.outer_radius = 0.72
	mesh_at(halo,Vector3.UP*0.06,Color("ff745b"),sentinel,true)
	var title := Label3D.new()
	title.text = "INMUTABLE\nInvulnerable"
	title.position = Vector3.UP*2.95
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	title.font_size = 48
	title.pixel_size = 0.008
	title.modulate = Color("ffae8c")
	sentinel.add_child(title)

func find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for child in n.get_children():
		var found := find_anim(child)
		if found:
			return found
	return null

func play(clip: String, blend := 0.15) -> void:
	if anim and anim.has_animation(clip) and clip != last_clip:
		if clip != "Idle":
			keep_brake_support = false
		var visual_clip:= "style/running_arc_right" if use_running_arc and arc_turn_right and clip=="style/normal" else clip
		if arc_transition_mode and clip=="style/step_start":
			visual_clip="style/arc_start_"+("right" if arc_turn_right else "left")
		if arc_transition_mode and clip in ["style/brake_left","style/brake_right"]:
			visual_clip="style/arc_brake_"+("right" if arc_turn_right else "left")+"_"+("left" if clip.ends_with("left") else "right")
		anim.play(_resolve_motion_clip(clip,visual_clip),blend)
		last_clip = clip

func _resolve_motion_clip(logical_clip: String, visual_clip: String) -> String:
	# Crossfade the actual Meshy loops through acceleration/deceleration;
	# there is no separate authored entry/exit take for aerial boost.
	if logical_clip=="style/boost_entry":return motion_assignments.resolve_full_clip(active_class_index,"boost","style/boost")
	if logical_clip=="style/boost_exit":return motion_assignments.resolve_full_clip(active_class_index,"glide","style/glide")
	return motion_assignments.resolve_motion(active_class_index,logical_clip,visual_clip)

func _on_class_motion_changed(class_id: int, slot_id: String, _clip_id: String) -> void:
	if class_id == active_class_index:
		_refresh_current_class_motion(slot_id)

func _refresh_current_class_motion(slot_id := "") -> void:
	if not anim or last_clip.is_empty():return
	# An in-progress action continues on the exact same animation clock; the
	# next action resolves the new choice. Idle/locomotion can refresh now.
	if last_clip != "Idle" and not last_clip.begins_with("style/"):return
	var logical := last_clip
	if not slot_id.is_empty() and slot_id != motion_assignments.slot_for_motion(logical):return
	var phase := anim.current_animation_position/maxf(anim.current_animation_length,0.001) if anim.is_playing() else 0.0
	last_clip = ""
	play(logical,0.12)
	if anim.is_playing() and anim.current_animation_length > 0.001 and anim.get_animation(anim.current_animation).loop_mode != Animation.LOOP_NONE:
		anim.seek(fposmod(phase,1.0)*anim.current_animation_length,false)

func _apply_sprint_foot_plant() -> void:
	var motion_visual := (last_clip == "Idle" or last_clip.begins_with("style/")) and not combo_pose_locked() and not guarding and guard_reaction_remaining<=0.0
	var visual_dt := mobility_visual_delta if anim.callback_mode_process==AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL else get_process_delta_time()
	var transient_leg := last_clip.begins_with("style/brake_") or last_clip.begins_with("style/takeoff") or last_clip.begins_with("style/land") or last_clip in ["style/boost_entry","style/boost_exit"]
	sprint_foot_plant.smooth_visual_continuity(use_mobility_pilot and motion_visual,visual_dt,transient_leg)
	var grounded := not flying and flight_height-ground_level < 0.05
	# A brake must release the previous world-space anchors once standing.
	# Keeping them active indefinitely stretched the idle stance after running.
	var settled_support := false
	var gait := last_clip in GROUND_GAIT_CLIPS or last_clip=="style/step_start" or mobility_state == "braking" or settled_support
	var active := grounded and gait and not combo_pose_locked() and not guarding
	var ground_blend := (last_clip in GROUND_GAIT_CLIPS or last_clip=="style/step_start") and transition_remaining > 0.0
	var long_support := mobility_state == "braking" or settled_support or ground_blend
	var arc_contacts:Array[float]=[]
	if arc_transition_mode and last_clip=="style/step_start" and anim.current_animation.begins_with("style/arc_start"):
		var phase:=anim.current_animation_position/maxf(0.05,anim.current_animation_length)
		# Initial anticipation keeps the established feet still; release the
		# swing support smoothly into the same contact used by the source loop.
		arc_contacts=[1.0-smoothstep(0.26,0.68,phase),1.0]
		if arc_turn_right:arc_contacts.reverse()
	elif use_running_arc and last_clip=="style/normal" and anim.current_animation.begins_with("style/running_arc") and anim.current_animation_length>0.1 and transition_remaining<=0.0:
		# Contact windows measured from the user-supplied FBX at 60 samples/s.
		var f:=anim.current_animation_position/anim.current_animation_length*36.0
		arc_contacts=[smoothstep(8.0,11.0,f)*(1.0-smoothstep(24.0,27.0,f)),maxf(1.0-smoothstep(6.0,9.0,f),smoothstep(26.0,29.0,f))]
		if arc_turn_right:arc_contacts.reverse()
	var authored_gait := anim.has_animation(anim.current_animation) and (MESHY_COMBAT.is_imported(anim.get_animation(anim.current_animation)) or anim.get_animation(anim.current_animation).has_meta("meshy_provenance") or anim.current_animation.begins_with("meshy_mobility/") or anim.current_animation in ["style/normal","style/runfast","style/fast_run"] or anim.current_animation.begins_with("class_motion/"))
	if active and authored_gait and (last_clip=="style/walk" or (mobility_state=="braking" and _uses_uploaded_stop())):
		# A walk and brake always have visible support. The tiny transient
		# crossfade/continuity cushion must not make both soles float together.
		var lowest:=minf(sprint_foot_plant.outsole_world(0).y,sprint_foot_plant.outsole_world(1).y)
		var drop:=clampf(ground_level+0.005-lowest,-0.14,0.0)
		if drop < -0.012:
			var hips:=hero_skeleton.find_bone("Hips")
			var parent:=hero_skeleton.get_bone_parent(hips)
			var basis:=hero_skeleton.global_basis*(hero_skeleton.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY)
			hero_skeleton.set_bone_pose_position(hips,hero_skeleton.get_bone_pose_position(hips)+basis.inverse()*Vector3.UP*drop)
			hero_skeleton.force_update_all_bone_transforms()
	var gentle_contact:=anim.current_animation in ["meshy_mobility/walk","meshy_mobility/run"] and last_clip in ["style/walk","style/normal"]
	sprint_foot_plant.apply(active,ground_level,sprint_corner,sprint_recover,long_support,settled_support,arc_contacts,authored_gait,gentle_contact)
	for foot in range(sprint_foot_plant.legs.size()):
		var contact: Vector3 = sprint_foot_plant.toe_world(foot)
		var height := contact.y-ground_level
		var shade := 1.0-smoothstep(0.052,0.21,height) if grounded else 0.0
		var floor_point := Vector3(contact.x,ground_level+0.020,contact.z)-hero.global_basis.z*0.09
		mobility_trail.set_foot_shadow(foot,floor_point,hero.global_rotation.y,shade)
		var planted := active and height < 0.084
		if planted and not sprint_step_down[foot] and actual_horizontal_speed > 2.2:
			var outsole: Vector3 = sprint_foot_plant.outsole_world(foot)
			mobility_trail.emit_footfall(Vector3(outsole.x,ground_level+0.025,outsole.z),travel_direction(),clampf(actual_horizontal_speed/8.0,0.30,1.4))
		sprint_step_down[foot] = planted
	avatar_display.sync(last_clip=="Idle",sprint_foot_plant.weights,ground_level if grounded else NAN)
	if skill_loadout.is_lunar_casting() and is_physics_processing() and anim.callback_mode_process!=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL and is_instance_valid(fantasy_presentation):
		var lunar_phase:float=skill_loadout.cast_phase()
		fantasy_visual_state=MESHY_SKILL.LUNA
		fantasy_presentation.bind_lunar_rig(avatar_display.target if is_instance_valid(avatar_display.target) else hero_skeleton)
		fantasy_presentation.show_state(MESHY_SKILL.LUNA,lunar_phase,guard_charges)
		_update_lunar_cinematic(MESHY_SKILL.LUNA,lunar_phase)

func set_combat_animation_set(catalog_mode: bool,fantasy_aliases:=true) -> void:
	if not anim or original_combo_library==null:
		return
	var lib := original_combo_library.duplicate(true) as AnimationLibrary
	if catalog_mode:
		for clip in COMBAT_CANDIDATE.get_animation_list():
			if lib.has_animation(clip): lib.remove_animation(clip)
			lib.add_animation(clip,COMBAT_CANDIDATE.get_animation(clip).duplicate(true))
	COMBO_PRESENTATION.install(lib,catalog_mode,original_combo_library)
	if catalog_mode and fantasy_aliases:FANTASY_RUNTIME_ALIASES.apply(anim,lib)
	if anim.has_animation_library("combo"):
		anim.remove_animation_library("combo")
	anim.add_animation_library("combo",lib)
	use_catalog_combat=catalog_mode
	combo_visual_clip = ""
	combo_hold_pose = false
	last_clip=""

func travel_direction() -> Vector3:
	return velocity.normalized() if velocity.length() > 0.1 else hero.global_basis.z.normalized()

func trail_emitters() -> Array[Vector3]:
	var points: Array[Vector3] = []
	if not is_instance_valid(hero_skeleton) or emitter_bones.size() != 4:
		return points
	for bone in emitter_bones:
		points.append(hero_skeleton.to_global(hero_skeleton.get_bone_global_pose(bone).origin))
	return points

func _seek_locomotion_phase(phase: float) -> void:
	# The last pose still contributes through the AnimationPlayer crossfade.
	# Seeking with an immediate update samples the mixer twice in one tick,
	# including the planted-foot pass. Schedule the phase instead.
	anim.seek(phase*anim.current_animation_length,not use_mobility_pilot)

func _sprint_playback_rate()->float:
	var rate:=actual_horizontal_speed/STYLE_SCRIPT.SPRINT_STRIDE_RATE
	if anim.has_animation(anim.current_animation):
		var source:=anim.get_animation(anim.current_animation)
		if source.has_meta("source_duration") and source.has_meta("meshy_source"):
			# RunFast was previously expanded to a slow 3.2m/s cycle. For
			# sprint, restore its true Meshy cadence at maximum travel speed.
			rate*=source.length/maxf(0.001,float(source.get_meta("source_duration")))
	return clampf(rate,0.19,2.10)

func _ground_playback_rate(nominal_speed: float) -> float:
	if not anim.has_animation(anim.current_animation):return 1.0
	var source:=anim.get_animation(anim.current_animation)
	# Uploaded clips retain authored timing; adjust cadence to the measured
	# stride rather than stretching the gait by the old procedural clock.
	if source.has_meta("nominal_stride_mps"):
		return clampf(actual_horizontal_speed/maxf(0.15,float(source.get_meta("nominal_stride_mps"))),0.19,2.1)
	if anim.current_animation in ["style/runfast","style/fast_run"]:
		return _sprint_playback_rate()
	return clampf(actual_horizontal_speed/nominal_speed,0.19,2.1)

func _play_ground_gait(clip: String, state: String, nominal_speed: float) -> void:
	var previous:=last_clip
	mobility_state=state
	brake_deceleration=0.0
	if previous!=clip:
		play(clip,0.18)
		if previous in GROUND_GAIT_CLIPS:transition_remaining=0.20
	anim.speed_scale=_ground_playback_rate(nominal_speed)

func _uses_uploaded_stop()->bool:
	return motion_assignments.get_effective_clip(active_class_index,"brake")=="meshy_mobility/stop" and anim.has_animation("meshy_mobility/stop")

func _uploaded_stop_duration()->float:
	return clampf(anim.get_animation("meshy_mobility/stop").length*0.75,0.48,0.90) if _uses_uploaded_stop() else 0.0

func update_mobility_animation(running: bool, moving: bool, airborne: bool, delta := 0.016667, landing_speed := 0.0, has_direction := true, walking := false, fast_running := false) -> void:
	if not anim:
		return
	if combo != null and combo.is_executing() and not combo_visual_clip.is_empty():
		combo_hold_pose = false
		if combo.hitstop_remaining > 0.0:
			anim.speed_scale = 0.0
		else:
			anim.speed_scale = combo_anim_speed
			if anim.current_animation == combo_visual_clip and combo.current_action_elapsed()>0.095:
				var expected := maxf(0.0,(combo.current_action_elapsed()-delta)*combo_anim_speed)
				if absf(anim.current_animation_position-expected)>0.065:
					anim.seek(expected,true)
		return
	if combo_pose_locked():
		anim.speed_scale = 0.0 if combo.hitstop_remaining > 0.0 and combo.is_executing() else combo_anim_speed
		return
	if combo != null and combo.phase == "chain_window" and not (moving or airborne or guarding or guard_reaction_remaining>0.0) and not combo_visual_clip.is_empty() and not combo_visual_clip.begins_with("meshy_combat/"):
		if not combo_hold_pose and anim.has_animation(combo_visual_clip):
			anim.seek(anim.get_animation(combo_visual_clip).length,true)
		combo_hold_pose = true
		anim.speed_scale = 0.0
		return
	combo_hold_pose = false
	if guard_reaction_remaining > 0.0:
		return
	if guarding:
		play("combo/guard",0.09)
		anim.speed_scale = 1.0
		return
	# Other classes can select the same original soul visual slot. Unlike the
	# Monje's existing cast state, this is cosmetic and yields to navigation.
	if class_soul_visual_remaining>0.0:
		if not moving and not airborne:return
		class_soul_visual_remaining=0.0
	transition_remaining = maxf(0.0,transition_remaining-delta)
	if flying and launch_pending:
		launch_pending = false
		mobility_state = "takeoff"
		transition_remaining = LAUNCH_DURATION
		play("style/takeoff_run" if launch_start_speed > 3.5 else "style/takeoff",0.075)
	if mobility_state == "takeoff" and flying and transition_remaining > 0.0:
		anim.speed_scale = anim.get_animation(last_clip).length/LAUNCH_DURATION
		return
	if airborne and landing_speed > 0.0 and anim.has_animation("style/land_prepare"):
		if mobility_state != "land_prepare":
			mobility_state = "land_prepare"
			play("style/land_prepare",0.08)
		# Match the authored foot reach to the actual time remaining before contact.
		var remaining := maxf(0.0,anim.get_animation("style/land_prepare").length-anim.current_animation_position) if anim.is_playing() else 0.0
		var time_to_contact := maxf(0.10,(flight_height-ground_level)/landing_speed)
		anim.speed_scale = clampf(remaining/time_to_contact,0.65,2.1)
		return
	if airborne:
		var wants_boost := running and moving
		if wants_boost:
			if mobility_state not in ["boost_entry","air_boost"]:
				mobility_state = "boost_entry"
				transition_remaining = 0.30
				play("style/boost_entry",0.085)
				if mobility_trail.has_method("emit_pulse"):
					mobility_trail.emit_pulse(hero.position+Vector3.UP*0.85,travel_direction(),true)
			if mobility_state == "boost_entry" and transition_remaining > 0.0:
				anim.speed_scale = 1.0
				return
			mobility_state = "air_boost"
			play("style/boost",0.15)
		else:
			if mobility_state in ["air_boost","boost_entry"]:
				mobility_state = "boost_exit"
				transition_remaining = 0.24
				play("style/boost_exit",0.09)
			if mobility_state == "boost_exit" and transition_remaining > 0.0:
				anim.speed_scale = 1.0
				return
			mobility_state = "air_glide" if moving else "air_hover"
			play("style/glide" if moving else "style/hover",0.18)
		anim.speed_scale = 1.0
		return
	if mobility_state in ["air_glide","air_hover","air_boost","boost_entry","boost_exit","takeoff","land_prepare"] and not airborne:
		mobility_state = "landing"
		transition_remaining = LAND_RUN_DURATION if moving else LAND_IDLE_DURATION
		play("style/land_run" if moving else "style/land",0.06)
		anim.speed_scale = anim.get_animation(last_clip).length/transition_remaining
		return
	if mobility_state == "landing" and transition_remaining > 0.0:
		anim.speed_scale = anim.get_animation(last_clip).length/(LAND_RUN_DURATION if last_clip == "style/land_run" else LAND_IDLE_DURATION)
		return
	if not has_direction and last_clip == "style/sprint" and actual_horizontal_speed > 5.8 and not _uses_uploaded_stop():
		anim.speed_scale = _ground_playback_rate(12.0)
		return
	if not has_direction and last_clip in ["style/normal","style/fast_run","style/sprint"] and actual_horizontal_speed > 0.4:
		var sprint_stop := last_clip in ["style/fast_run","style/sprint"]
		var phase := anim.current_animation_position/maxf(0.001,anim.current_animation_length)
		var left := fposmod(phase+(0.0 if sprint_stop else 0.10),1.0) < 0.5
		mobility_state = "braking"
		transition_remaining = clampf(actual_horizontal_speed/30.0+(0.33 if sprint_stop else 0.29),0.35,0.56)
		arc_transition_mode=use_running_arc and not sprint_stop
		var brake := "style/brake_sprint_" if sprint_stop else "style/brake_"
		play(brake+("left" if left else "right"),0.16)
		if _uses_uploaded_stop():
			transition_remaining=maxf(transition_remaining,_uploaded_stop_duration())
			brake_deceleration=actual_horizontal_speed/maxf(0.01,transition_remaining*AUTHORED_BRAKE_TRAVEL_FRACTION)
		anim.speed_scale = anim.current_animation_length/transition_remaining
		return
	if mobility_state == "braking" and not has_direction and transition_remaining > 0.0:
		return
	if not has_direction and last_clip=="style/walk":
		mobility_state="ground"
		play("Idle",0.16)
		anim.speed_scale=1.0
		return
	if has_direction and last_clip == "Idle" and actual_horizontal_speed > 0.01 and not walking:
		mobility_state = "starting"
		arc_transition_mode=use_running_arc and not running
		transition_remaining = STYLE_SCRIPT.ARC_START_DURATION if arc_transition_mode else STYLE_SCRIPT.START_STEP_DURATION
		play("style/step_start",0.14)
		anim.speed_scale = 1.0
		return
	if mobility_state == "starting" and has_direction:
		if transition_remaining > 0.0:
			return
		mobility_state = "ground"
		_play_ground_gait("style/walk" if walking else "style/normal","walk" if walking else "ground",WALK_SPEED if walking else 3.2)
		return
	if has_direction and not moving and last_clip in GROUND_GAIT_CLIPS:
		# During a reversal physical velocity crosses zero for one or two ticks.
		# Do not start an idle/brake/launch sequence while input is continuous.
		anim.speed_scale=maxf(0.60,anim.speed_scale)
		return
	if moving and running and (actual_horizontal_speed>=SPRINT_ENTRY_SPEED or (last_clip=="style/sprint" and actual_horizontal_speed>7.3)):
		_play_ground_gait("style/sprint","sprint",12.0)
		return
	if moving and ((running or fast_running) and actual_horizontal_speed>=4.7 or last_clip in ["style/fast_run","style/sprint"] and actual_horizontal_speed>5.0):
		_play_ground_gait("style/fast_run","runfast",FAST_RUN_SPEED)
		return
	if has_direction and moving and walking and actual_horizontal_speed<2.0:
		_play_ground_gait("style/walk","walk",WALK_SPEED)
		return
	if mobility_state == "braking" and not moving and not has_direction:
		keep_brake_support = false
		sprint_foot_plant.weights.fill(0.0)
		brake_deceleration=0.0
	if moving:
		_play_ground_gait("style/normal","ground",3.2)
	else:
		mobility_state="ground"
		play("Idle",0.18)
		anim.speed_scale=1.0

func set_flight(enabled: bool) -> void:
	if enabled == flying:
		return
	# Only a grounded takeoff grants one brief impulse. Reengaging never adds height.
	if enabled:
		var grounded := flight_height-ground_level <= 0.05
		if grounded:
			launch_origin_y = ground_level
			flight_ceiling = ground_level+LIFT_HEIGHT
			flight_target = flight_ceiling
			launch_start_speed = actual_horizontal_speed
			launch_elapsed = 0.0
			launching = true
			launch_pending = true
			vertical_velocity = 0.0
			if mobility_trail.has_method("emit_pulse"):
				mobility_trail.emit_pulse(hero.position+Vector3.UP*0.12,travel_direction(),false)
		else:
			flight_ceiling = minf(flight_ceiling if flight_ceiling > 0.0 else flight_height,flight_height)
			flight_target = flight_ceiling
			vertical_velocity = 0.0
			launch_pending = false
			launching = false
	else:
		flight_target = ground_level
		vertical_velocity = minf(vertical_velocity,0.0)
		launch_pending = false
		launching = false
	flying = enabled
	message = "Planeo: descenso automatico" if flying else "Aterrizando"

func surface_height_at(point: Vector3, previous_height: float) -> float:
	var height := 0.0
	for pad in practice_pads:
		var center: Vector3 = pad.center
		var offset := Vector2(point.x-center.x,point.z-center.z)
		if offset.length() < float(pad.radius) and previous_height >= center.y-0.025:
			height = maxf(height,center.y)
	return height

func _separate_platform_sides(previous:Vector3)->void:
	# A raised training platform is a solid obstacle below its deck. The old
	# top-height query alone allowed the player to visibly enter its cylinder
	# from the side. Keep tangential movement, while a genuine takeoff above
	# the rim still permits arriving and landing on the existing deck.
	for pad in practice_pads:
		var center:Vector3=pad.center
		if flight_height>=center.y-0.025:continue
		var radius:=float(pad.radius)+0.28
		var offset:=Vector2(hero.position.x-center.x,hero.position.z-center.z)
		if offset.length_squared()>=radius*radius:continue
		if offset.length_squared()<0.0001:
			offset=Vector2(previous.x-center.x,previous.z-center.z)
		if offset.length_squared()<0.0001:offset=Vector2(1,0)
		var normal:=offset.normalized()
		hero.position.x=center.x+normal.x*radius
		hero.position.z=center.z+normal.y*radius
		var world_normal:=Vector3(normal.x,0,normal.y)
		var inward:=velocity.dot(world_normal)
		if inward<0.0:velocity-=world_normal*inward

func step_mobility(delta: float, direction: Vector3, running: bool, vertical_input: float, walking:=false, fast_running:=false) -> void:
	if direction.length_squared()>0.001:bestiary_inspecting=false
	mobility_visual_delta = delta
	var travel_boost:float=skill_loadout.get_speed_multiplier(active_class_index)
	var speed := 12.0 if running else (FAST_RUN_SPEED if fast_running else (WALK_SPEED if walking else 3.2))
	var aerial := flying or flight_height-ground_level > 0.08
	var steering_turn := 0.0
	if aerial:
		speed = 15.0 if running else GLIDE_SPEED
		if vertical_input < 0.0 or not flying:
			# Keep the horizontal drift during descent without accelerating into boost.
			speed = maxf(3.2,minf(velocity.length(),12.0)) if direction.length() > 0.1 else 0.0
		var current_speed := velocity.length()
		if direction.length() > 0.1:
			# Carry the run's momentum through launch; accelerate or coast in the air.
			if launching:
				speed = maxf(speed,minf(launch_start_speed,15.0))
			if vertical_input>=0.0 and flying:speed*=travel_boost
			var desired_heading := atan2(direction.x,direction.z)
			var current_heading := atan2(velocity.x,velocity.z) if current_speed > 0.1 else desired_heading
			steering_turn = angle_difference(current_heading,desired_heading)
			var heading := lerp_angle(current_heading,desired_heading,1.0-exp(-delta*(5.8 if running else 4.8)))
			var rate := (24.0 if running else 11.0) if current_speed < speed else 8.0
			var next_speed := move_toward(current_speed,speed,delta*rate)
			velocity = Vector3(sin(heading),0.0,cos(heading))*next_speed
		else:
			# Glide coasts in the last heading until the automatic landing.
			var coast_speed := minf(current_speed,GLIDE_SPEED) if flying and not launching else 0.0
			velocity = velocity.move_toward(velocity.normalized()*coast_speed,delta*AIR_BRAKE)
	else:
		var acceleration := 22.0 if direction.length()>0.1 else 30.0
		if direction.length_squared() > 0.01 and last_clip in ["Idle","style/step_start"]:
			speed = WALK_SPEED if walking and not running and not fast_running else 3.2
			if last_clip == "Idle" or transition_remaining > STYLE_SCRIPT.START_STEP_DURATION-0.07:
				acceleration = 7.0
		elif direction.length_squared()>0.01:speed*=travel_boost
		if mobility_state in ["land_prepare","landing"] and direction.length() > 0.1:
			acceleration = 14.0 if running else 9.0
		var ground_speed := velocity.length()
		if running and speed > 3.2 and ground_speed >= 3.0 and direction.dot(velocity) > ground_speed*0.85:
			var effort := clampf((ground_speed-3.2)/8.8,0.0,1.0)
			acceleration = 11.5+15.5*sin(PI*effort)
		if direction.length_squared()<0.01 and _uses_uploaded_stop() and last_clip in ["style/normal","style/fast_run","style/sprint"]:
			# Begin the brake at release, with inertia through the authored loaded
			# part of the take. Remaining frames recover to standing in place.
			acceleration=maxf(2.0,ground_speed/maxf(0.01,_uploaded_stop_duration()*AUTHORED_BRAKE_TRAVEL_FRACTION))
		elif direction.length_squared()<0.01 and mobility_state=="braking" and brake_deceleration>0.0:
			acceleration=brake_deceleration
		elif direction.length_squared() < 0.01 and last_clip == "style/sprint" and ground_speed > 5.8:
			acceleration = 15.0+ground_speed*0.55
		elif direction.length_squared() < 0.01 and mobility_state == "braking":
			acceleration = lerpf(23.0,30.0,smoothstep(0.0,5.8,ground_speed))
		elif not running and last_clip in ["style/fast_run","style/sprint"] and direction.length_squared() >= 0.01:
			acceleration = 12.0+ground_speed*0.45
		var steer_sprint := running and ground_speed > 6.0 and direction.dot(velocity/ground_speed) > 0.0
		if steer_sprint:
			var heading := atan2(velocity.x,velocity.z)
			var target_heading := atan2(direction.x,direction.z)
			steering_turn = angle_difference(heading,target_heading)
			heading = lerp_angle(heading,target_heading,1.0-exp(-delta*7.4))
			velocity = Vector3(sin(heading),0.0,cos(heading))*move_toward(ground_speed,speed,delta*acceleration)
		else:
			velocity = velocity.move_toward(direction*speed,delta*acceleration)
	# A small game-space alignment step makes short-range contact readable,
	# but cannot turn an out-of-range move into a distant hit.
	if not aerial and combo != null and combo.is_executing():
		if combo.phase == "windup" and combo_step_remaining > 0.0:
			var step := minf(combo_step_remaining,delta*3.6)
			velocity = combo_direction()*step/maxf(delta,0.00001)
			combo_step_remaining -= step
		else:
			velocity = Vector3.ZERO
	var previous := hero.position
	hero.position += velocity*delta
	hero.position.x = clampf(hero.position.x,-MAP_LIMIT,MAP_LIMIT)
	hero.position.z = clampf(hero.position.z,-MAP_LIMIT,MAP_LIMIT)
	_separate_platform_sides(previous)
	ground_level = surface_height_at(hero.position,flight_height)
	if launching and (not flying or vertical_input < 0.0):
		launching = false
		flight_target = flight_height if flying else ground_level
		vertical_velocity = minf(vertical_velocity,0.0)
	if launching:
		# A brief grounded anticipation, then a continuous velocity arc with
		# zero vertical speed at each end. Only one impulse per surface contact.
		launch_elapsed += delta
		var progress := clampf((launch_elapsed-LAUNCH_ANTICIPATION)/LAUNCH_RISE_DURATION,0.0,1.0)
		var next_height := launch_origin_y+LIFT_HEIGHT*progress*progress*(3.0-2.0*progress)
		vertical_velocity = (next_height-flight_height)/maxf(delta,0.00001)
		flight_height = next_height
		if progress >= 1.0:
			launching = false
			vertical_velocity = 0.0
			flight_target = flight_ceiling
	else:
		if flying:
			var sink := BOOST_SINK_RATE if running and velocity.length()>0.35 else (GLIDE_SINK_RATE if velocity.length()>0.35 else HOVER_SINK_RATE)
			if vertical_input < 0.0:
				sink = GLIDE_DESCENT_SPEED
			flight_target -= sink*delta
			flight_target = clampf(flight_target,ground_level,maxf(ground_level,flight_ceiling))
		else:
			flight_target = ground_level
		var previous_height := flight_height
		var altitude_error := flight_target-flight_height
		# Descent remains gentle; positive input cannot add any height.
		var vertical_goal := clampf(altitude_error*8.0,-6.0 if not flying else -4.0,0.0)
		vertical_velocity = move_toward(vertical_velocity,vertical_goal,delta*32.0)
		flight_height += vertical_velocity*delta
		if previous_height >= flight_target and flight_height <= flight_target and vertical_velocity < 0.0:
			flight_height = flight_target
			vertical_velocity = 0.0
		if absf(altitude_error) < 0.02 and absf(vertical_velocity) < 0.15:
			flight_height = flight_target
			vertical_velocity = 0.0
	if flight_height < ground_level:
		flight_height = ground_level
		vertical_velocity = maxf(0.0,vertical_velocity)
	if flying and not launching and flight_height-ground_level < 0.035 and flight_target-ground_level < 0.035:
		flight_height = ground_level
		set_flight(false)
	hero.position.y = flight_height
	var horizontal_step := hero.position-previous
	horizontal_step.y = 0.0
	actual_horizontal_speed = horizontal_step.length()/maxf(delta,0.00001)
	var moving := actual_horizontal_speed > 0.35
	var airborne := flying or flight_height-ground_level > 0.05
	var turn := 0.0
	var heading_before := hero.rotation.y
	if guarding and not airborne:
		var guard_target := choose_combo_target()
		if not guard_target.is_empty():
			var aim: Vector3 = guard_target.node.position-hero.position
			hero.rotation.y = lerp_angle(hero.rotation.y,atan2(aim.x,aim.z),1.0-exp(-delta*12.0))
	elif combo_pose_locked() and soul_cast_remaining<=0.0 and not skill_loadout.is_casting() and not airborne:
		var aim := combo_direction()
		hero.rotation.y = lerp_angle(hero.rotation.y,atan2(aim.x,aim.z),minf(delta*14.0,1.0))
	elif moving:
		var target_heading := atan2(horizontal_step.x,horizontal_step.z)
		turn = angle_difference(hero.rotation.y,target_heading)
		var turning_rate := 9.0 if airborne else lerpf(12.0,28.0,smoothstep(4.4,10.0,actual_horizontal_speed))
		hero.rotation.y = lerp_angle(hero.rotation.y,target_heading,minf(delta*turning_rate,1.0))
	elif not airborne and direction.length_squared()>0.01:
		# Use continuous input as the facing hint while velocity crosses zero.
		hero.rotation.y=lerp_angle(hero.rotation.y,atan2(direction.x,direction.z),1.0-exp(-delta*10.0))
	# Slow glide can snap to its small per-tick target and zero vertical_velocity.
	# Use actual displacement so the landing pose still anticipates the ground.
	var descent_speed := maxf(-vertical_velocity,(previous.y-flight_height)/maxf(delta,0.00001))
	var preparation_distance := clampf(descent_speed*0.37+0.08,0.15,LAND_PREPARE_HEIGHT)
	var landing_speed := descent_speed if not launching and descent_speed > 0.10 and flight_height-ground_level < preparation_distance else 0.0
	var corner := clampf(-turn-steering_turn*0.38,-0.85,0.85)*clampf((actual_horizontal_speed-2.4)/5.5,0.0,1.0) if not airborne else 0.0
	sprint_corner = lerpf(sprint_corner,corner,1.0-exp(-delta*13.0))
	var upright := (1.0-smoothstep(4.3,10.2,actual_horizontal_speed)) if last_clip == "style/sprint" else 0.0
	sprint_recover = lerpf(sprint_recover,upright,1.0-exp(-delta*(13.0 if running else 10.5)))
	if use_running_arc and not airborne and not running and moving and absf(turn)>0.055:
		var desired_right:=turn>0.0
		if desired_right!=arc_turn_right:
			arc_turn_right=desired_right
			if last_clip=="style/normal" and anim.current_animation_length>0.1:
				var aphase:=anim.current_animation_position/anim.current_animation_length
				anim.play(_resolve_motion_clip("style/normal","style/running_arc_right" if arc_turn_right else "style/normal"),0.14)
				_seek_locomotion_phase(fposmod(aphase+0.5,1.0))
			elif arc_transition_mode and last_clip=="style/step_start" and anim.current_animation_length>0.1:
				var aphase:=anim.current_animation_position/anim.current_animation_length
				anim.play(_resolve_motion_clip("style/step_start","style/arc_start_"+("right" if arc_turn_right else "left")),0.11)
				_seek_locomotion_phase(aphase)
	update_mobility_animation(running and (not airborne or vertical_input>=0.0),moving,airborne,delta,landing_speed,direction.length_squared() > 0.01,walking and not running and not fast_running,fast_running and not running)
	_update_combat_hands(delta)
	# Additional presentation lean makes the two flight silhouettes distinct
	# even in the isometric view. This never modifies physical altitude.
	var flight_pitch := 0.0
	if airborne and moving:
		match mobility_state:
			"takeoff": flight_pitch = deg_to_rad(9.0)
			"air_glide": flight_pitch = 0.0 if anim.current_animation=="meshy_mobility/glide" else deg_to_rad(26.0)
			# Meshy's boost is already a horizontal flight pose. Adding the old
			# synthetic 39-degree lean made the head and chest roll over.
			"boost_entry", "air_boost": flight_pitch = 0.0 if anim.current_animation=="v4_monk_flight_boost" else deg_to_rad(39.0)
			"boost_exit": flight_pitch = 0.0 if anim.current_animation=="meshy_mobility/glide" else deg_to_rad(25.0)
			"land_prepare": flight_pitch = deg_to_rad(-4.0)
	var pitch_weight := 1.0-exp(-delta*(8.5 if airborne else 17.0))
	hero_visual.rotation.x = lerpf(hero_visual.rotation.x,flight_pitch,pitch_weight)
	var bank := clampf(-(steering_turn*0.42+turn*0.16),-0.55,0.55) if airborne and moving else 0.0
	hero_visual.rotation.z = lerpf(hero_visual.rotation.z,bank,minf(delta*6.0,1.0))
	var fast_ground := not airborne and (running or fast_running or last_clip in ["style/fast_run","style/sprint"]) and actual_horizontal_speed > 4.7
	var released_sprint := not airborne and not running and last_clip == "style/sprint"
	var angular_speed := absf(angle_difference(heading_before,hero.rotation.y))/maxf(delta,0.00001)
	var sharp_ground_turn := not airborne and fast_ground and angular_speed > deg_to_rad(45.0)
	var fx_motion_state: String = "idle"
	if airborne:fx_motion_state="air_boost" if mobility_state in ["boost_entry","air_boost"] else ("glide" if moving else "hover")
	elif mobility_state=="braking":fx_motion_state="stop"
	elif last_clip=="style/walk":fx_motion_state="walk"
	elif last_clip=="style/normal":fx_motion_state="run"
	elif last_clip=="style/fast_run":fx_motion_state="runfast"
	elif last_clip=="style/sprint":fx_motion_state="sprint"
	mobility_trail.update_trail(hero.position+Vector3.UP*(0.8 if airborne else 0.66),(fast_ground or airborne) and moving,airborne,delta,airborne and running,trail_emitters(),released_sprint,sharp_ground_turn,fx_motion_state)
	mobility_trail.update_cinematic(hero.global_position,travel_direction(),actual_horizontal_speed,moving,airborne,airborne and running,delta,fx_motion_state)
	# Original isometric framing: a little look-ahead and mild zoom convey motion,
	# while the fixed 35-degree view keeps the silhouette readable.
	var lead := velocity*(0.075 if airborne else 0.055)
	var camera_target := hero.position+CAMERA_OFFSET+lead
	var focus_target := hero.position
	var focus_enabled := false
	if combo != null and not combo_target.is_empty() and is_instance_valid(combo_target.node) and combo_target.hp>0:
		focus_target = combo_target.node.position
		focus_enabled = combo.is_executing() or combo.phase=="chain_window" or combo_result_timer>0.0
	var temporal_active: bool = combo != null and (combo.slow_remaining>0.0 or combo.time_stop_remaining>0.0)
	var focus: Dictionary = combo_camera_focus.update(delta,camera.global_basis,hero.position,focus_target,focus_enabled,actual_horizontal_speed,airborne,temporal_active)
	camera_target += focus.offset
	camera.position.x = lerpf(camera.position.x,camera_target.x,minf(9*delta,1))
	camera.position.z = lerpf(camera.position.z,camera_target.z,minf(9*delta,1))
	camera.position.y = lerpf(camera.position.y,camera_target.y,minf(11*delta,1))
	var zoom := CAMERA_BASE_SIZE+clampf(actual_horizontal_speed/15.0,0.0,1.0)*0.55+float(focus.zoom_delta)
	combo_camera_accent = move_toward(combo_camera_accent,0.0,delta*0.46)
	zoom -= combo_camera_accent
	if combo and combo.slow_remaining > 0.0:
		zoom -= 0.45
	camera.size = lerpf(camera.size,zoom*(0.73 if camera_detail else 1.0),minf(4.0*delta,1.0))

func _physics_process(delta: float) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(hud):
		return
	var horizontal := float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
	var vertical := float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
	var direction := Vector3(horizontal+vertical,0,vertical-horizontal).normalized()
	var running := Input.is_physical_key_pressed(KEY_SHIFT)
	var walking := Input.is_physical_key_pressed(KEY_ALT) and not running
	var fast_running := Input.is_physical_key_pressed(KEY_CTRL) and not running and not flying and flight_height-ground_level<0.05
	var vertical_input := -float(Input.is_physical_key_pressed(KEY_CTRL))
	update_guard(Input.is_physical_key_pressed(KEY_G),delta)
	var world_delta := advance_combo(delta)
	if combo_pose_locked() and not flying:
		direction *= 0.0 if soul_cast_remaining>0.0 or skill_loadout.is_casting() else 0.25
		running = false
		fast_running=false
		walking=false
	if guarding:
		direction *= 0.15
		running = false
		fast_running=false
		walking=false
	step_mobility(delta,direction,running,vertical_input,walking,fast_running)
	if is_instance_valid(sentinel):
		sentinel_time += world_delta
		sentinel.position.x = sin(sentinel_time*0.22)*3.0
		if hero.position.distance_to(sentinel.position) < 2.4:
			message = "Inmutable: ninguna habilidad puede vencerlo"
	energy = minf(100,energy+8*delta)
	cooldown = maxf(0,cooldown-delta)
	effect = maxf(0,effect-delta)
	ring.visible = effect > 0
	if ring.visible:
		ring.scale = Vector3.ONE*(1.0+(1.0-effect)*(1.25 if active_class_index==3 else (5.0 if effect_kind==1 else 3.0)))
		ring.rotation.y += delta*2.0
	for orb in orbs:
		if orb.visible:
			orb.rotate_y(world_delta*0.8)
		if orb.visible and orb.position.distance_to(hero.position+Vector3.UP*0.85) < 1.1:
			orb.visible = false
			scores += 1
			xp += 10
			if xp >= 30:
				base_level += 1
				job_level += 1
				skill_points += 1
				xp -= 30
			energy = minf(100,energy+20)
			message = "Esencia astral recuperada"
	refresh_hud_readout()

func refresh_hud_readout() -> void:
	if not is_instance_valid(hud):return
	hud.text = "%s  |  Base %d / Job %d\nVida: %d/100  Alma: %d/100 | XP: %d\nEsencias: %d/3   |  SP: %d  | Altura: %.1f m\n%s\n%s" % [active_class_name.to_upper(),base_level,job_level,health,energy,xp,scores,skill_points,flight_height,combo_status_text(),(message + " | VUELO" if flying else message)]

func can_switch_class() -> bool:
	return not flying and not combo_pose_locked() and not guarding and guard_reaction_remaining<=0.0 and combo!=null and combo.phase=="idle" and combo.slow_remaining<=0.0 and combo.time_stop_remaining<=0.0

func switch_demo_class(index: int) -> bool:
	if not DEMO_CLASSES.is_active(index) or not can_switch_class():
		return false
	active_class_index=index
	DEMO_WARDROBE.apply(hero_skeleton,index)
	avatar_display.select(index)
	mobility_trail.soul_tint=DEMO_CLASSES.CLASSES[index].tint
	mobility_trail.soul_tint_weight=0.48 if index>=4 else 0.0
	message=active_soul_name
	combo_display_states.clear()
	combo_result_timer=0.0
	_refresh_current_class_motion()
	return true

func _initialize_active_avatar()->void:
	if active_class_index==DEMO_CLASSES.DEFAULT_ID and not avatar_display.active:
		avatar_display.select(active_class_index)

func request_class_skill(slot:int)->bool:
	if not is_instance_valid(anim) or combo==null:return false
	var allowed:bool=not flying and flight_height-ground_level<=0.05 and not combo_pose_locked() and not guarding and guard_reaction_remaining<=0.0 and combo.phase=="idle"
	var result:Dictionary=skill_loadout.activate(active_class_index,slot,energy,allowed)
	message=String(result.get("message","Habilidad no disponible"))
	if not bool(result.get("ok",false)):return false
	bestiary_inspecting=false
	class_soul_visual_remaining=0.0
	energy=clampf(energy+float(result.soul_delta),0.0,100.0)
	health=clampf(health+float(result.health_delta),0.0,100.0)
	guard_charges=clampi(guard_charges+int(result.guard_delta),0,GUARD_MAX)
	combo.meter=clampf(combo.meter+float(result.meter_delta),0.0,100.0)
	var cast_clip:String=skill_loadout.resolve_animation(anim,String(result.id))
	if not cast_clip.is_empty() and anim.has_animation(cast_clip):
		combo_anim_speed=1.0;combo_hold_pose=false;last_clip=cast_clip
		anim.speed_scale=1.0;anim.play(cast_clip,0.10)
	_presentation_event(String(result.visual),float(result.cast_time))
	return true

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var skill_slot:int=skill_loadout.slot_for_key(event.physical_keycode)
	# 1/2/3 are compatibility aliases of the visible 4/5/6 loadout.
	# The class picker consumes its own number keys before forwarding here.
	if event.physical_keycode in [KEY_1,KEY_2,KEY_3]:
		skill_slot=event.physical_keycode-KEY_1
	if skill_slot>=0:
		request_class_skill(skill_slot)
		return
	if event.physical_keycode == KEY_B:
		if can_switch_class() and training_echoes.size()>3:
			selected_monster=(selected_monster+1) % DEMO_MONSTERS.MONSTERS.size()
			var target:Dictionary=training_echoes[selected_monster+3]
			hero.position=target.node.position+Vector3(0,0,1.12)
			bestiary_inspecting=true
			flight_height=0.0
			ground_level=0.0
			vertical_velocity=0.0
			camera.position=hero.position+CAMERA_OFFSET
			message="%s | B: seguro" % target.monster_name
		return
	if event.physical_keycode == KEY_J:
		request_combo("light")
		return
	if event.physical_keycode == KEY_K:
		request_combo("heavy")
		return
	if event.physical_keycode == KEY_T:
		request_combo("time_stop")
		return
	if event.physical_keycode == KEY_Q:
		request_combo("slow")
		return
	if event.physical_keycode == KEY_M:
		if is_instance_valid(combo_audio):
			combo_audio.enabled = not combo_audio.enabled
			if not combo_audio.enabled:
				for voice in combo_audio.voices:
					voice.stop()
			message = "Sonido astral activado" if combo_audio.enabled else "Sonido astral silenciado"
		return
	if event.physical_keycode in [KEY_F2,KEY_F3,KEY_F5]:
		message="Elige movimientos Meshy en el laboratorio (L)"
		return
	if event.physical_keycode==KEY_Z:
		camera_detail=not camera_detail
		message="Vista de detalle" if camera_detail else "Vista de exploracion"
		return
	if event.physical_keycode == KEY_F:
		if soul_cast_remaining>0.0 or skill_loadout.is_casting(): return
		set_flight(not flying)
		return
	if event.physical_keycode == KEY_SPACE:
		if not flying and flight_height-ground_level <= 0.05 and soul_cast_remaining<=0.0 and not skill_loadout.is_casting():
			set_flight(true)
		return
	if event.physical_keycode == KEY_R:
		get_tree().reload_current_scene()
		return

func _request_legacy_soul(key:int)->void:
	# Historical private comparison effect. No gameplay key binds to it.
	var cost := 0.0
	var label := ""
	match key:
		KEY_1: cost = 20.0; label = "Circulo del Vacio"; effect_kind = 1
		KEY_2: cost = 35.0; label = "Juicio Celestial"; effect_kind = 2
		KEY_3: cost = 50.0; label = "Ultimo Eclipse (prueba visual)"; effect_kind = 3
	if cost > 0 and energy >= cost and cooldown <= 0 and not combo_pose_locked() and not guarding and not flying:
		energy -= cost
		cooldown = 1.5
		effect = 1.0
		if active_class_index==3:
			effect=0.0
			soul_cast_remaining=0.92
			anim.speed_scale=1.0
			combo_anim_speed=1.0
			play("soul/communion",0.12)
		elif not motion_assignments.get_assignment(active_class_index,"soul").is_empty():
			class_soul_visual_remaining=0.92
			anim.speed_scale=1.0
			play("soul/communion",0.12)
		var colors := [Color("79eee4"),Color("79eee4"),Color("ffda80"),Color("b584ef")]
		ring.material_override = material(colors[effect_kind],true)
		message = ("Comunion D | "+label) if active_class_index==3 else label
