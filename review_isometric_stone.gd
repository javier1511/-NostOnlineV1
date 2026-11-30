extends SceneTree
## Isolated native-render A/B of the masonry shader, using the retained
## arena light energy, palette and world coordinates. No gameplay state.
const A=preload("res://arcade_stone.gdshader")
const B=preload("res://isometric_stone.gdshader")
const FLOOR_TEX=preload("res://assets/demo-almas/sanctuary_floor_256.png")
const MANDALA=preload("res://assets/demo-almas/soul_mandala.svg")
var surfaces:Array[MeshInstance3D]=[]
var floor_mesh:MeshInstance3D
var folder:=""

func _initialize()->void:call_deferred("run")

func material(shader:Shader,is_floor:bool)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	mat.set_shader_parameter("tone_a",Color("3f4d52") if is_floor else Color("394d5a"))
	mat.set_shader_parameter("tone_b",Color("596361") if is_floor else Color("667e7d"))
	mat.set_shader_parameter("grout",Color("2e3d44") if is_floor else Color("25343f"))
	mat.set_shader_parameter("block_size",1.02 if is_floor else 0.60)
	mat.set_shader_parameter("detail_strength",0.055 if is_floor else 0.11)
	mat.set_shader_parameter("sanctuary_inlays",is_floor)
	mat.set_shader_parameter("use_floor_texture",is_floor)
	mat.set_shader_parameter("floor_texture",FLOOR_TEX)
	mat.set_shader_parameter("soul_mandala_texture",MANDALA)
	return mat

func box(dimensions:Vector3,position:Vector3)->MeshInstance3D:
	var mesh:=BoxMesh.new();mesh.size=dimensions
	var obj:=MeshInstance3D.new();obj.mesh=mesh
	root.add_child(obj);obj.position=position
	surfaces.append(obj)
	return obj

func cylinder(radius:float,height:float,position:Vector3)->void:
	var mesh:=CylinderMesh.new()
	mesh.top_radius=radius;mesh.bottom_radius=radius;mesh.height=height
	var obj:=MeshInstance3D.new();obj.mesh=mesh
	root.add_child(obj);obj.position=position
	surfaces.append(obj)

func frame(name:String)->Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	assert(img.save_png(folder.path_join(name))==OK)
	return img

func run()->void:
	root.size=Vector2i(1280,720)
	folder=ProjectSettings.globalize_path("res://design/animation-lab/matrix-gameplay-capture/pilot-final/isometric-materials")
	DirAccess.make_dir_recursive_absolute(folder)
	var base_parameters:Dictionary={}
	var new_parameters:Dictionary={}
	for prop in A.get_shader_uniform_list():base_parameters[prop.name]=prop.type
	for prop in B.get_shader_uniform_list():new_parameters[prop.name]=prop.type
	assert(base_parameters.size()==14)
	for parameter in base_parameters:assert(new_parameters.has(parameter) and base_parameters[parameter]==new_parameters[parameter])
	var env:=WorldEnvironment.new();env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("101727")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("a9c0cd")
	env.environment.ambient_light_energy=0.40
	root.add_child(env)
	var sun:=DirectionalLight3D.new()
	root.add_child(sun)
	sun.light_color=Color("f9ead7")
	sun.light_energy=0.74
	sun.shadow_enabled=true
	sun.shadow_opacity=0.74
	sun.shadow_blur=1.40
	sun.rotation_degrees=Vector3(-55,-30,0)
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=10.2
	camera.position=Vector3(9.0,10.0,9.0)
	camera.look_at(Vector3(0,0.7,0))
	camera.current=true
	floor_mesh=box(Vector3(14,0.32,14),Vector3(0,-0.16,0))
	# Identical geometry in each material capture, including sloping/curved faces.
	box(Vector3(1.2,2.9,1.2),Vector3(-3.7,1.45,-1.5))
	box(Vector3(1.55,0.24,1.55),Vector3(-3.7,3.02,-1.5))
	box(Vector3(1.55,0.40,1.55),Vector3(-3.7,0.20,-1.5))
	box(Vector3(1.2,2.9,1.2),Vector3(-3.7,1.45,1.6))
	box(Vector3(1.55,0.24,1.55),Vector3(-3.7,3.02,1.6))
	box(Vector3(1.55,0.40,1.55),Vector3(-3.7,0.20,1.6))
	box(Vector3(0.70,0.45,4.2),Vector3(-3.7,3.35,0.05))
	for i in range(3):
		box(Vector3(3.4-float(i)*0.45,0.25,2.4-float(i)*0.45),Vector3(2.7,0.125+float(i)*0.25,-3.0))
	cylinder(0.68,0.65,Vector3(4.4,0.325,1.25))
	cylinder(0.49,1.60,Vector3(4.4,1.45,1.25))
	cylinder(0.72,0.22,Vector3(4.4,2.36,1.25))
	for shader:Shader in [A,B]:
		var floor_mat:=material(shader,true)
		var wall_mat:=material(shader,false)
		for obj in surfaces:obj.material_override=floor_mat if obj==floor_mesh else wall_mat
		if shader==A:
			await frame("stone-a-original.png")
		else:
			await frame("stone-b-isometric.png")
			floor_mat.set_shader_parameter("soul_ground_center",Vector2(0.0,0.0))
			floor_mat.set_shader_parameter("soul_ground_y",0.0)
			floor_mat.set_shader_parameter("soul_ground_opacity",0.96)
			floor_mat.set_shader_parameter("soul_ground_active",true)
			await frame("stone-b-mandala.png")
			floor_mat.set_shader_parameter("soul_ground_active",false)
			floor_mat.set_shader_parameter("focus_weight",1.0)
			await frame("stone-b-focus.png")
	print("STONE MATERIAL PASS: 14 compatible uniforms, isolated native render, mandala and focus material paths exercised")
	quit(0)
