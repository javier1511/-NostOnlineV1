extends SceneTree
## Native hardware probe, separate from production project settings. Render a
## controlled scene into an offscreen SubViewport with a tiny blank test
## window, then optionally smoke-test the real arena's render path.
const STONE=preload("res://isometric_stone.gdshader")
const CHARACTER=preload("res://isometric_character.gdshader")
const CONTACT=preload("res://isometric_contact_shadow.gdshader")
const FLOOR_TEX=preload("res://assets/demo-almas/sanctuary_floor_256.png")
const MANDALA=preload("res://assets/demo-almas/soul_mandala.svg")
const VIEW=preload("res://arcade_view.tscn")
const SIZE:=Vector2i(640,360)
var buffer:SubViewport
var env:Environment
var sun:DirectionalLight3D
var stage:Node3D
var out:=""
var method:=""
var feature_report:Dictionary={}

func _initialize()->void:call_deferred("run")

func material(color:Color,roughness:=0.9,metallic:=0.0)->StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.roughness=roughness
	mat.metallic=metallic
	return mat

func object(mesh:Mesh,pos:Vector3,mat:Material,rotation:=Vector3.ZERO)->MeshInstance3D:
	var obj:=MeshInstance3D.new()
	obj.mesh=mesh
	obj.material_override=mat
	stage.add_child(obj)
	obj.position=pos
	obj.rotation_degrees=rotation
	return obj

func box(size:Vector3,pos:Vector3,mat:Material,rot:=Vector3.ZERO)->MeshInstance3D:
	var mesh:=BoxMesh.new()
	mesh.size=size
	return object(mesh,pos,mat,rot)

func sphere(radius:float,pos:Vector3,mat:Material)->MeshInstance3D:
	var mesh:=SphereMesh.new()
	mesh.radius=radius;mesh.height=radius*2.0;mesh.radial_segments=32;mesh.rings=16
	return object(mesh,pos,mat)

func make_stage()->void:
	buffer=SubViewport.new()
	buffer.size=SIZE
	buffer.own_world_3d=true
	buffer.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(buffer)
	stage=Node3D.new();buffer.add_child(stage)
	var world:=WorldEnvironment.new()
	env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("172336")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b4c8de")
	env.ambient_light_energy=0.46
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	world.environment=env;stage.add_child(world)
	sun=DirectionalLight3D.new();stage.add_child(sun)
	sun.rotation_degrees=Vector3(-55,-30,0)
	sun.light_color=Color("fff0d7");sun.light_energy=1.03
	sun.shadow_enabled=true
	var fill:=DirectionalLight3D.new();stage.add_child(fill)
	fill.rotation_degrees=Vector3(-38,145,0)
	fill.light_color=Color("a9c8f0");fill.light_energy=0.30
	var camera:=Camera3D.new();stage.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=7.6
	camera.position=Vector3(8.7,8.3,9.1);camera.look_at(Vector3(0,0.65,0))
	camera.current=true
	var stone:=ShaderMaterial.new();stone.shader=STONE
	stone.set_shader_parameter("tone_a",Color("3f4d52"))
	stone.set_shader_parameter("tone_b",Color("596361"))
	stone.set_shader_parameter("grout",Color("2e3d44"))
	stone.set_shader_parameter("sanctuary_inlays",true)
	stone.set_shader_parameter("use_floor_texture",true)
	stone.set_shader_parameter("floor_texture",FLOOR_TEX)
	stone.set_shader_parameter("soul_mandala_texture",MANDALA)
	box(Vector3(11,0.35,11),Vector3(0,-0.175,0),stone)
	# Tight corners allow the screen-space occlusion probes to reveal actual
	# contact changes. One bright object and a low-roughness slab are deliberately
	# exaggerated test targets, not proposed gameplay materials.
	var wall:=material(Color("64727c"))
	var dark:=material(Color("3f566d"))
	box(Vector3(2.4,2.2,0.40),Vector3(-2.0,1.1,-1.8),wall)
	box(Vector3(0.4,2.0,2.1),Vector3(-3.0,1.0,-0.75),wall)
	box(Vector3(0.9,1.25,0.95),Vector3(-1.9,0.625,-0.65),dark,Vector3(0,12,0))
	box(Vector3(0.88,0.38,0.9),Vector3(-0.85,0.19,-0.76),stone)
	var glossy:=material(Color("849bb7"),0.04,0.75)
	box(Vector3(3.1,0.08,2.9),Vector3(1.9,0.045,0.1),glossy,Vector3(0,-2,0))
	var ember:=material(Color("e6a451"),0.36)
	ember.emission_enabled=true
	ember.emission=Color("ff9e41")
	ember.emission_energy_multiplier=6.0
	sphere(0.36,Vector3(1.42,1.18,-0.42),ember)
	sphere(0.48,Vector3(2.4,0.53,0.18),material(Color("90c3d6"),0.2,0.10))
	var character:=ShaderMaterial.new();character.shader=CHARACTER
	character.set_shader_parameter("albedo_tint",Color("315e9d"))
	character.set_shader_parameter("wardrobe_cloth",Color("356ca0"))
	sphere(0.67,Vector3(-0.3,0.68,2.05),character)
	var sh:=ShaderMaterial.new();sh.shader=CONTACT;sh.set_shader_parameter("opacity",0.45)
	var quad:=QuadMesh.new();quad.size=Vector2(1.75,1.75)
	object(quad,Vector3(-0.3,0.013,2.05),sh,Vector3(-90,0,0))
	var needle:=material(Color("d9b980"),0.38,0.12)
	for i in range(4):
		box(Vector3(0.055,1.3,0.055),Vector3(3.05+0.27*i,0.65,2.1),needle,Vector3(0,0,18))

func frames(n:int)->void:
	for i in range(n):await process_frame
	await RenderingServer.frame_post_draw

func picture(name:String,n:int=12)->Image:
	await frames(n)
	var image:=buffer.get_texture().get_image()
	assert(image!=null and not image.is_empty() and image.get_size()==buffer.size)
	image.convert(Image.FORMAT_RGBA8)
	assert(image.save_png(out.path_join(name+".png"))==OK)
	return image

func difference(base:Image,current:Image)->Dictionary:
	var a:=base.get_data()
	var b:=current.get_data()
	assert(a.size()==b.size())
	var absolute:=0.0
	var changed:=0
	var count:=0
	var strongest:=0
	for i in range(0,a.size(),12):
		var dr:=absi(int(a[i])-int(b[i]))
		var dg:=absi(int(a[i+1])-int(b[i+1]))
		var db:=absi(int(a[i+2])-int(b[i+2]))
		absolute+=float(dr+dg+db)/3.0
		var maximum:=maxi(maxi(dr,dg),db)
		strongest=maxi(strongest,maximum)
		if maximum>2:changed+=1
		count+=1
	return {"mean_absolute_rgb_8bit":absolute/float(count),"pixels_delta_gt_2_fraction":float(changed)/float(count),"max_channel_delta":strongest}

func record(name:String,base:Image,comparison:Image,noise:Dictionary)->void:
	var delta:=difference(base,comparison)
	delta["visibly_changed"]=(delta.mean_absolute_rgb_8bit>maxf(0.025,4.0*noise.mean_absolute_rgb_8bit) and delta.pixels_delta_gt_2_fraction>maxf(0.0004,4.0*noise.pixels_delta_gt_2_fraction))
	feature_report[name]=delta
	print(method," | ",name," | ",JSON.stringify(delta))

func project_smoke()->Dictionary:
	# Real project scene is rendered only in its own offscreen viewport;
	# no visible play session, class profile modification, or input event.
	var view:=VIEW.instantiate()
	root.add_child(view)
	view.hide()
	view.set_process(false)
	view.arena.set_physics_process(false)
	view.arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	view.arena.anim.play("Idle")
	view.arena.anim.advance(0.0)
	view.buffer.size=SIZE
	view.buffer.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await frames(12)
	var image:Image=view.buffer.get_texture().get_image()
	assert(image!=null and not image.is_empty() and image.get_size()==SIZE)
	image.convert(Image.FORMAT_RGBA8)
	assert(image.save_png(out.path_join("project-isometric.png"))==OK)
	var visible_colors:Dictionary={}
	for y in range(0,image.get_height(),8):
		for x in range(0,image.get_width(),8):
			visible_colors[image.get_pixel(x,y).to_html(false)]=true
	assert(visible_colors.size()>50,"Actual project's render was flat or empty")
	var result:Dictionary={"rendered":true,"viewport":str(image.get_size()),"sampled_unique_colors":visible_colors.size(),"isometric_mode":view.isometric_mode,"msaa":view.buffer.msaa_3d}
	if is_instance_valid(view.art_environment):
		var scene_env:Environment=view.art_environment
		result["settings"]={"glow":scene_env.glow_enabled,"ssao":scene_env.ssao_enabled,"ssil":scene_env.ssil_enabled,"ssr":scene_env.ssr_enabled,"tonemap":scene_env.tonemap_mode}
		# Test an optional conservative enhancement in memory, not in settings.
		if method=="forward_plus":
			scene_env.ssao_enabled=true
			scene_env.ssao_radius=0.9
			scene_env.ssao_intensity=0.85
			scene_env.glow_enabled=true
			scene_env.glow_intensity=0.25
			scene_env.glow_bloom=0.0
			scene_env.glow_hdr_threshold=1.4
			await frames(24)
			var enhanced:Image=view.buffer.get_texture().get_image()
			enhanced.convert(Image.FORMAT_RGBA8)
			assert(enhanced.save_png(out.path_join("project-isometric-conservative.png"))==OK)
			result["conservative_scene_delta"]=difference(image,enhanced)
	view.free()
	return result

func project_shadow_probe()->void:
	var view:=VIEW.instantiate()
	root.add_child(view)
	view.hide()
	view.set_process(false)
	view.arena.set_physics_process(false)
	view.arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	view.arena.anim.play("Idle");view.arena.anim.advance(0.0)
	view.buffer.size=Vector2i(1280,720)
	view.buffer.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var light:DirectionalLight3D=view.art_sun
	var starting_blur:float=light.shadow_blur
	var image_a:Image
	var variants:Dictionary={}
	# These RenderingServer overrides are process-local; no project setting
	# or stored preference is mutated. Static evidence only, not a TAA motion QA.
	for i in range(4):
		if i==1:RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
		if i==2:light.shadow_blur=0.85
		if i==3:
			light.shadow_blur=starting_blur
			view.buffer.use_taa=true
			view.buffer.msaa_3d=Viewport.MSAA_DISABLED
		await frames(32)
		var image:Image=view.buffer.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		var filename:String=["shadow-00-original","shadow-01-ultra","shadow-02-ultra-blur085","shadow-03-ultra-taa"][i]
		assert(image.save_png(out.path_join(filename+".png"))==OK)
		if i==0:image_a=image
		variants[filename]={"blur":light.shadow_blur,"taa":view.buffer.use_taa,"msaa":view.buffer.msaa_3d,"delta":difference(image_a,image)}
	var file:=FileAccess.open(out.path_join("shadow-qa.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(variants,"  "));file.close()
	view.free()
	print("SHADOW QUALITY PROBE COMPLETE: ",method)

func run()->void:
	# This is not --headless: that uses a dummy GPU. A real Windows graphics
	# context is necessary. Windows cannot hide the main Godot window without
	# stopping drawing, so this is a tiny blank window, not a gameplay session.
	method=RenderingServer.get_current_rendering_method()
	var driver:=RenderingServer.get_current_rendering_driver_name()
	var adapter:=RenderingServer.get_video_adapter_name()
	var device_supported:=RenderingServer.get_rendering_device()!=null
	out=ProjectSettings.globalize_path("res://design/animation-lab/isometric-pilot/native-render-probe/"+method)
	DirAccess.make_dir_recursive_absolute(out)
	print("REAL RENDERER: ",method," / ",driver," / ",adapter," | RenderingDevice=",device_supported)
	root.size=Vector2i(96,96)
	root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
	root.borderless=true
	root.set_flag(Window.FLAG_NO_FOCUS,true)
	if OS.get_cmdline_user_args().has("--shadow-only"):
		await project_shadow_probe()
		quit(0)
		return
	make_stage()
	var base:=await picture("00-baseline",20)
	var repeat:=await picture("01-baseline-repeat",10)
	var noise:=difference(base,repeat)
	print("CONTROL NOISE: ",JSON.stringify(noise))
	sun.shadow_enabled=false
	record("dynamic_shadows",base,await picture("02-no-shadows"),noise)
	sun.shadow_enabled=true
	buffer.msaa_3d=Viewport.MSAA_4X
	record("msaa4x",base,await picture("03-msaa4x"),noise)
	buffer.msaa_3d=Viewport.MSAA_DISABLED
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	record("aces_tonemapping",base,await picture("04-tonemap-aces"),noise)
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	env.glow_enabled=true
	env.glow_intensity=1.05
	env.glow_bloom=0.12
	env.glow_hdr_threshold=0.75
	record("hdr_glow",base,await picture("05-glow"),noise)
	env.glow_intensity=0.25
	env.glow_bloom=0.0
	env.glow_hdr_threshold=1.4
	record("conservative_glow",base,await picture("05b-glow-conservative"),noise)
	env.glow_enabled=false
	env.ssao_enabled=true
	env.ssao_radius=1.6
	env.ssao_intensity=3.0
	record("ssao",base,await picture("06-ssao",24),noise)
	env.ssao_radius=0.9
	env.ssao_intensity=0.85
	record("conservative_ssao",base,await picture("06b-ssao-conservative",24),noise)
	env.ssao_enabled=false
	env.ssr_enabled=true
	env.ssr_max_steps=80
	env.ssr_depth_tolerance=0.4
	record("ssr",base,await picture("07-ssr",24),noise)
	env.ssr_enabled=false
	env.ssil_enabled=true
	env.ssil_radius=2.5
	env.ssil_intensity=2.5
	record("ssil",base,await picture("08-ssil",32),noise)
	env.ssil_enabled=false
	env.volumetric_fog_enabled=true
	env.volumetric_fog_density=0.18
	env.volumetric_fog_albedo=Color("90b8c5")
	env.volumetric_fog_length=24.0
	record("volumetric_fog",base,await picture("09-volumetric-fog",32),noise)
	env.volumetric_fog_enabled=false
	buffer.use_taa=true
	record("taa",base,await picture("10-taa",32),noise)
	buffer.use_taa=false
	buffer.free()
	var smoke:Dictionary={}
	if OS.get_cmdline_user_args().has("--project-smoke"):smoke=await project_smoke()
	var report:Dictionary={"rendering_method":method,"rendering_driver":driver,"adapter":adapter,"rendering_device":device_supported,"adapter_api":RenderingServer.get_video_adapter_api_version(),"viewport":str(SIZE),"control_repeat_noise":noise,"isolated_feature_deltas":feature_report,"project_smoke":smoke}
	var file:=FileAccess.open(out.path_join("qa.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "));file.close()
	print("NATIVE RENDER PROBE COMPLETE ",method)
	quit(0)
