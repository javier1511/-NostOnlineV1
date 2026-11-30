extends SceneTree
## Isolated gallery of NostOnline's own abstract ornamental visual states.
## No character/model is present; no game scene or runtime is modified.

const FX = preload("res://fantasy_combat_presentation.gd")
const FPS := 18
const STATES := [
	["soul_gather",1.6,false],["soul_hold",2.0,true],["soul_release",1.2,false],
	["seal_bloom",1.6,false],["shield_appear",1.3,false],["shield_hold",2.0,true],
	["shield_dissolve",1.3,false],["guard_confirm",1.0,false],["guard_depleted",1.2,false],
	["guard_recharge",1.6,false],["time_enter",1.5,false],["time_hold",2.0,true],
	["time_frozen",2.0,true],["time_exit",1.5,false],["light_reaction",1.0,false],
	["soul_fade",1.5,false],["soul_restore",1.6,false]
]

var stage: SubViewport
var world: Node3D
var fx: Node3D
var floor_material: ShaderMaterial
var output: String


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.size = Vector2i(320,320)
	stage = SubViewport.new()
	stage.size = Vector2i(640,640)
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage.msaa_3d = Viewport.MSAA_4X
	root.add_child(stage)
	world = Node3D.new()
	stage.add_child(world)
	_studio()
	fx = FX.new()
	world.add_child(fx)
	output = ProjectSettings.globalize_path("res://design/animation-lab/astral-gif-library/efectos/_frames")
	DirAccess.make_dir_recursive_absolute(output)
	var args := OS.get_cmdline_user_args()
	var recorded: Array[Dictionary] = []
	var count:=0
	await process_frame
	await RenderingServer.frame_post_draw
	for entry in STATES:
		var id: String = entry[0]
		if not args.is_empty() and not args.has(id):
			continue
		assert(FX.STATES.has(id))
		var frames := maxi(2, roundi(float(entry[1]) * FPS))
		var looping: bool = entry[2]
		var subdir := output.path_join(id)
		DirAccess.make_dir_recursive_absolute(subdir)
		for i in range(frames):
			var phase := float(i) / float(frames if looping else frames-1)
			# For a stable cycle, display each distinct sample once. Transitions
			# include the true final state, including intentional disappearance.
			fx.show_state(id, phase)
			_temporal_ambience(id, phase)
			await process_frame
			await RenderingServer.frame_post_draw
			var image := stage.get_texture().get_image()
			var result := image.save_png(subdir.path_join("%04d.png" % i))
			if result != OK:
				push_error("Failed to capture " + id + "/" + str(i)); quit(1); return
			count += 1
		recorded.append({"id":id,"frames":frames,"fps":FPS,"source_loop":looping,"duration_seconds":float(frames)/FPS})
		print("ASTRAL EFFECT ", id, " | ", frames, " frames")
	if args.is_empty():
		var file := FileAccess.open(output.path_join("render_manifest.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify({"items":recorded}, "\t"))
		file.close()
		assert(recorded.size()==17)
	print("ASTRAL FX RENDER PASS | ", recorded.size(), " states | ",count," frames")
	quit()


func _studio() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("797d7f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d2d5d6")
	env.ambient_light_energy = 0.60
	var environment := WorldEnvironment.new()
	environment.environment = env
	world.add_child(environment)
	# Neutral gray matte studio, subtly illuminated at the center, with an
	# optional localized, low-intensity temporal field. No HUD dependency.
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded;
uniform vec4 temporal_tint : source_color = vec4(0.0);
uniform float temporal_level = 0.0;
uniform float temporal_phase = 0.0;
uniform float frozen = 0.0;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
	float r=length(p.xz);
	float focus=exp(-pow(r/2.7,2.0));
	vec3 base=mix(vec3(0.275,0.288,0.294), vec3(0.340,0.350,0.355), focus);
	float pool=1.0-smoothstep(0.1,1.62,r);
	float trace_radius=mix(0.87,1.37,temporal_phase*(1.0-frozen)+0.22*frozen);
	float trace=exp(-pow((r-trace_radius)/0.060,2.0));
	base=mix(base,temporal_tint.rgb,temporal_level*(0.12*pool+0.10*trace));
	ALBEDO=base;
}
"""
	floor_material = ShaderMaterial.new()
	floor_material.shader = shader
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(18,18)
	var floor := MeshInstance3D.new()
	floor.mesh = floor_mesh
	floor.material_override = floor_material
	floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(floor)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.7
	world.add_child(camera)
	camera.position = Vector3(3.8,4.9,5.7)
	camera.look_at(Vector3(0,0.54,0))
	camera.current = true


func _temporal_ambience(id:String, phase:float) -> void:
	var alpha:=0.0
	var tint:=Color("76dcd3")
	var frozen:=0.0
	var wave:=0.0
	match id:
		"time_enter":
			alpha=smoothstep(0.0, 1.0, phase); wave=phase
		"time_hold":
			alpha=0.85 + 0.13 * sin(TAU*phase); wave=0.5+0.5*sin(TAU*phase)
		"time_frozen":
			alpha=0.94 + 0.06 * cos(TAU*phase); tint=Color("b9a3f3"); frozen=1.0
		"time_exit":
			alpha=1.0-smoothstep(0.0,1.0,phase); wave=1.0-phase
	floor_material.set_shader_parameter("temporal_tint", tint)
	floor_material.set_shader_parameter("temporal_level", alpha)
	floor_material.set_shader_parameter("temporal_phase", wave)
	floor_material.set_shader_parameter("frozen", frozen)
