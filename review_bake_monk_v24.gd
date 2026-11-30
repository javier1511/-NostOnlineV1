extends SceneTree
## Offline transparent sprite source for the original Monje del Eclipse.
## Godot --path . --script res://review_bake_monk_v24.gd
## 24-direction, 12/24fps source folder, independent from previous bakes.
## Append -- --preview to inspect only two first poses; no manifest is emitted then.

const MODEL = preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const GROUND = preload("res://assets/characters/eclipse-monk/locomotion/ground_actions.res")
const STYLE = preload("res://mobility_style.gd")
const WARDROBE = preload("res://demo_wardrobe.gd")
const CHAR = preload("res://arcade_character.gdshader")
const OUTLINE = preload("res://arcade_outline.gdshader")
const OUT_DIR = "res://design/animation-lab/sprite-pipeline/raw-v24"
const FPS = 12
const LOGICAL_SIZE = Vector2i(160,176)
const OVERSAMPLE = 3
const ORTHO_HEIGHT = 2.35
const PIVOT = Vector2i(80,142)
const CAMERA_ELEVATION = 35.264389683
const SOURCES = {"idle":"Idle","normal":"style/normal"}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var preview := OS.get_cmdline_user_args().has("--preview")
	var depth_pilot := OS.get_cmdline_user_args().has("--anime-depth-pilot")
	var depth_all := OS.get_cmdline_user_args().has("--anime-depth-all")
	var depth_mode := depth_pilot or depth_all
	var angles: Array = []
	for i in range(24):
		angles.append(15.0 * i)
	var out := ProjectSettings.globalize_path("res://design/animation-lab/sprite-pipeline/anime-depth" if depth_mode else OUT_DIR)
	if DirAccess.make_dir_recursive_absolute(out) != OK:
		push_error("Could not create the sprite source folder"); quit(1); return
	var stage := SubViewport.new()
	stage.size = LOGICAL_SIZE * OVERSAMPLE
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(stage)
	var world := Node3D.new()
	stage.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.TRANSPARENT
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c8d7df")
	env.environment.ambient_light_energy = 0.39
	world.add_child(env)
	for data in [[Vector3(-57,-38,0),Color("fff1d8"),1.02],[Vector3(-25,145,0),Color("a2c4e1"),0.32]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = data[0]
		light.light_color = data[1]
		light.light_energy = data[2]
		world.add_child(light)
	var model := MODEL.instantiate() as Node3D
	world.add_child(model)
	var rig := model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var player := model.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	player.add_animation_library("custom",GROUND.duplicate(true))
	STYLE.install(player)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	WARDROBE.apply(rig,3)
	for child in model.find_children("*","MeshInstance3D",true,false):
		var mesh := child as MeshInstance3D
		if not mesh.mesh: continue
		for surface in range(mesh.mesh.get_surface_count()):
			var old := mesh.get_active_material(surface)
			if old is BaseMaterial3D and old.albedo_texture:
				var material := ShaderMaterial.new()
				material.shader = CHAR
				material.set_shader_parameter("albedo_map",old.albedo_texture)
				material.set_shader_parameter("albedo_tint",old.albedo_color)
				material.set_shader_parameter("wardrobe_cloth",WARDROBE.PALETTES[3][0])
				material.set_shader_parameter("wardrobe_trim",WARDROBE.PALETTES[3][2])
				var edge := ShaderMaterial.new()
				edge.shader = OUTLINE
				edge.set_shader_parameter("thickness",0.014)
				material.next_pass = edge
				mesh.set_surface_override_material(surface,material)
	if depth_mode:
		var depth_shader := Shader.new()
		depth_shader.code = "shader_type spatial; render_mode unshaded, cull_disabled; varying float eye_depth; void vertex() { eye_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z; } void fragment() { ALBEDO = vec3(clamp((9.5 - eye_depth) / 3.0, 0.0, 1.0)); }"
		var depth_material := ShaderMaterial.new()
		depth_material.shader = depth_shader
		for child in model.find_children("*","MeshInstance3D",true,false):
			var mesh := child as MeshInstance3D
			if mesh.mesh:
				mesh.material_override = depth_material
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = ORTHO_HEIGHT
	world.add_child(camera)
	camera.current = true
	await process_frame
	var manifest := {"logical_size":[LOGICAL_SIZE.x,LOGICAL_SIZE.y],"raw_size":[stage.size.x,stage.size.y],"oversample":OVERSAMPLE,"pivot_px":[PIVOT.x,PIVOT.y],"pivot_raw_px":[PIVOT.x*OVERSAMPLE,PIVOT.y*OVERSAMPLE],"world_height":ORTHO_HEIGHT,"elevation_degrees":CAMERA_ELEVATION,"direction_convention":"camera position relative to the fixed model: 0000=+Z/front, 0900=+X, 1800=-Z/back, 2700=-X; keys are tenths of degrees incrementing toward +X","angles":angles,"directions":[],"entries":[],"clips":{}}
	for angle in angles:
		manifest.directions.append({"id":_direction_key(float(angle)),"angle_degrees":angle})
	for clip_id in SOURCES:
		if depth_pilot and clip_id != "normal": continue
		var source: String = SOURCES[clip_id]
		if not player.has_animation(source):
			push_error("Missing source animation: " + source); quit(1); return
		var animation := player.get_animation(source)
		var clip_fps := 24 if clip_id == "normal" else FPS
		var frame_count := int(ceil(animation.length * clip_fps))
		manifest.clips[clip_id] = {"source_animation":source,"fps":clip_fps,"frame_count":frame_count,"length_seconds":animation.length,"loop":true}
		for direction in ([45.0] if depth_pilot else ([0.0] if preview else angles)):
			_set_camera(camera,float(direction))
			var direction_id := _direction_key(float(direction))
			var ground_px := camera.unproject_position(Vector3.ZERO)
			if ground_px.distance_to(Vector2(PIVOT*OVERSAMPLE)) > 0.1:
				push_error("Inconsistent ground pivot: %s; expected %s"%[ground_px,PIVOT*OVERSAMPLE]); quit(1); return
			player.stop()
			player.play(source)
			player.advance(0.0)
			for frame in range(1 if preview else frame_count):
				var t := float(frame)/clip_fps
				player.seek(t,true)
				rig.force_update_all_bone_transforms()
				await process_frame
				await RenderingServer.frame_post_draw
				var image := stage.get_texture().get_image()
				image.convert(Image.FORMAT_RGBA8)
				var bounds := image.get_used_rect()
				# Guard against opaque background, empty frame, or cropped silhouette.
				if bounds.size.x < 10 or bounds.size.y < 10 or bounds.position.x < 2 or bounds.position.y < 2 or bounds.end.x >= stage.size.x-2 or bounds.end.y >= stage.size.y-2:
					push_error("Bad transparent silhouette: %s/%s/%d %s"%[clip_id,direction_id,frame,bounds]); quit(1); return
				var file := "%s_%s_%03d.png"%[clip_id,direction_id,frame]
				if image.save_png(out.path_join(file)) != OK:
					push_error("Could not save sprite frame " + file); quit(1); return
				manifest.entries.append({"clip":clip_id,"source_animation":source,"direction":direction_id,"angle_degrees":direction,"frame":frame,"time_seconds":t,"file":file,"alpha_bounds_raw":[bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y]})
			print("SPRITE BAKE: %s %s %d frames"%[clip_id,direction_id,1 if preview else frame_count])
	if not preview and not depth_mode:
		var index := FileAccess.open(out.path_join("manifest.json"),FileAccess.WRITE)
		if index == null:
			push_error("Unable to save sprite manifest"); quit(1); return
		index.store_string(JSON.stringify(manifest,"\t"))
		index.close()
	print("SPRITE BAKE PASS|%d transparent RGBA frames"%manifest.entries.size())
	if depth_mode:
		stage.queue_free()
		await process_frame
	quit(0)

func _direction_key(angle:float) -> String:
	return "%04d" % int(round(angle*10.0))

func _set_camera(camera: Camera3D, direction_degrees: float) -> void:
	var azimuth := deg_to_rad(direction_degrees)
	var elevation := deg_to_rad(CAMERA_ELEVATION)
	var radius := 8.0
	camera.position = Vector3(sin(azimuth)*cos(elevation),sin(elevation),cos(azimuth)*cos(elevation))*radius
	camera.look_at(Vector3.ZERO)
	# Translate the existing camera along its own vertical axis; do not retarget,
	# change elevation or recenter by pose. This projects the fixed world origin
	# to the same bottom-of-frame point for every direction and animation.
	camera.position += camera.global_basis.y * ((float(PIVOT.y)/LOGICAL_SIZE.y-0.5)*ORTHO_HEIGHT)
