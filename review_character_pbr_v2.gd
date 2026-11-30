extends SceneTree
## Actual arena material A/B on all eight visible class characters. The A
## shader was archived before editing; mesh, pose, scene lighting and camera
## are kept identical. This test never writes the class profile.
const VIEW=preload("res://arcade_view.tscn")
const MATERIALS=preload("res://isometric_materials.gd")
const NEW=preload("res://isometric_character.gdshader")
const CLASSES=preload("res://demo_classes.gd")
const OLD_PATH:="res://design/animation-lab/isometric-pilot/character-pbr-v2/baseline/isometric_character.gdshader.txt"
const PROFILES:=["monk","monk","monk","monk","impulso","espectro","arcanista","centinela"]
var old_shader:Shader
var old_uniforms:Array[String]=[]
var view:Node
var arena:Node
var folder:=""
var capture:=false

func _initialize()->void:call_deferred("run")

func old_material(new_material:ShaderMaterial)->ShaderMaterial:
	var result:=ShaderMaterial.new()
	result.shader=old_shader
	for uniform in old_uniforms:
		var value:Variant=new_material.get_shader_parameter(uniform)
		if value!=null:result.set_shader_parameter(uniform,value)
	# These are the previous actual pair defaults.
	result.set_shader_parameter("normal_strength",0.55)
	result.set_shader_parameter("texture_smoothing",0.20)
	return result

func discover()->Array[Dictionary]:
	var rows:Array[Dictionary]=[]
	for child in arena.hero_visual.find_children("*","MeshInstance3D",true,false):
		var mesh:=child as MeshInstance3D
		if not mesh.mesh or not mesh.is_visible_in_tree():continue
		if mesh.material_override is ShaderMaterial:
			var current:=mesh.material_override as ShaderMaterial
			if current.shader==NEW and current.get_meta("pbr_profile","")=="wardrobe_geometry":
				var old:BaseMaterial3D=mesh.get_meta("visual_pixel_material").duplicate()
				old.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT
				old.specular_mode=BaseMaterial3D.SPECULAR_SCHLICK_GGX
				old.roughness=0.80
				rows.append({"mesh":mesh,"surface":-1,"new":current,"old":old,"mesh_id":mesh.mesh.get_instance_id(),"profile":"wardrobe_geometry"})
				continue
		for surface in range(mesh.mesh.get_surface_count()):
			var active:Material=mesh.get_active_material(surface)
			if active is ShaderMaterial and active.shader==NEW and active.get_shader_parameter("use_surface_maps")==true:
				var profile:String=active.get_meta("pbr_profile","")
				rows.append({"mesh":mesh,"surface":surface,"new":active,"old":old_material(active),"mesh_id":mesh.mesh.get_instance_id(),"profile":profile})
	return rows

func apply(rows:Array[Dictionary],after:bool)->void:
	for row in rows:
		var material:Material=row.new if after else row.old
		if row.surface<0:row.mesh.material_override=material
		else:row.mesh.set_surface_override_material(row.surface,material)
		assert(row.mesh.mesh.get_instance_id()==row.mesh_id,"The material test altered geometry")

func still(filename:String)->Image:
	for _i in range(4):await process_frame
	await RenderingServer.frame_post_draw
	var image:Image=view.buffer.get_texture().get_image()
	assert(image!=null and not image.is_empty())
	assert(image.save_png(folder.path_join(filename))==OK)
	return image

func delta(before:Image,after:Image)->Dictionary:
	var width:=before.get_width()
	var height:=before.get_height()
	var errors:=0.0
	var changed:=0
	var samples:=0
	for y in range(roundi(height*0.12),roundi(height*0.91),3):
		for x in range(roundi(width*0.30),roundi(width*0.70),3):
			var a:=before.get_pixel(x,y);var b:=after.get_pixel(x,y)
			var e:float=(absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b))/3.0
			errors+=e
			if e>3.0/255.0:changed+=1
			samples+=1
	return {"mean_rgb_delta":errors/samples,"changed_fraction":float(changed)/samples}

func class_pose(index:int)->void:
	assert(arena.switch_demo_class(index))
	view._refresh_character_presentation()
	arena.anim.play("Idle",0.0)
	arena.anim.advance(0.0)
	arena.anim.seek(0.35,true)
	arena.hero_skeleton.force_update_all_bone_transforms()
	for i in range(8):arena.avatar_display.sync(true)

func run()->void:
	capture=OS.get_cmdline_user_args().has("--capture")
	folder=ProjectSettings.globalize_path("res://design/animation-lab/isometric-pilot/character-pbr-v2")
	DirAccess.make_dir_recursive_absolute(folder)
	old_shader=Shader.new()
	old_shader.code=FileAccess.get_file_as_string(OLD_PATH)
	assert(not old_shader.code.is_empty())
	for info in old_shader.get_shader_uniform_list():old_uniforms.append(String(info.name))
	var supported:Array[String]=[]
	for info in NEW.get_shader_uniform_list():supported.append(String(info.name))
	for name in old_uniforms:assert(supported.has(name),"Previous shader API removed: "+name)
	root.size=Vector2i(1280,720)
	view=VIEW.instantiate()
	root.add_child(view)
	await process_frame
	arena=view.arena
	arena.set_physics_process(false)
	view.set_process(false)
	arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	arena.hero.position=Vector3(-25,0,28)
	arena.hero.rotation.y=deg_to_rad(18.0)
	arena.camera.position=arena.hero.position+Vector3(4.6,3.1,5.9)
	arena.camera.look_at(arena.hero.position+Vector3.UP*0.92)
	arena.camera.size=2.75
	var reports:Array[Dictionary]=[]
	for index in range(8):
		class_pose(index)
		var rows:=discover()
		var role_count:=0
		var wardrobe_count:=0
		var explicit_wardrobe_count:=0
		var has_authored:=false
		for row in rows:
			if row.profile=="wardrobe_geometry":
				wardrobe_count+=1
				assert(row.new.get_shader_parameter("use_vertex_color")==true)
			else:
				role_count+=1
				assert(row.profile==PROFILES[index],"Wrong avatar material profile")
				assert(row.new.get_shader_parameter("use_surface_maps")==true)
				assert(row.new.get_shader_parameter("albedo_map")==row.old.get_shader_parameter("albedo_map"),"Original albedo replaced")
				for map in ["surface_roles","surface_orm","surface_detail_normal"]:
					var texture:Texture2D=row.new.get_shader_parameter(map)
					assert(texture and texture.get_width()==1024 and texture.get_height()==1024)
				has_authored=row.new.get_shader_parameter("use_authored_orm")==true
				assert(has_authored==(index<4))
				if index<4:assert(row.new.get_shader_parameter("use_normal_map")==true)
		assert(role_count>0,"No visible class model with new PBR maps")
		# The concurrent wardrobe V2 has explicit physically distinct metal/
		# cloth StandardMaterials. Do not replace or falsely attribute those
		# surfaces in this shader A/B: retain the exact authored materials.
		for node in arena.hero_visual.find_children("*","MeshInstance3D",true,false):
			if node.is_visible_in_tree() and node.has_meta("wardrobe_v2"):
				assert(node.material_override==node.get_meta("visual_smooth_material"))
				assert(node.material_override is BaseMaterial3D)
				explicit_wardrobe_count+=1
		if index<4:assert(wardrobe_count+explicit_wardrobe_count>0)
		var row_report:Dictionary={"class_id":index,"name":CLASSES.CLASSES[index].name,"profile":PROFILES[index],"mapped_surfaces":role_count,"procedural_wardrobe_surfaces":wardrobe_count,"explicit_wardrobe_v2_preserved":explicit_wardrobe_count,"authored_orm_retained":has_authored,"geometry_unchanged":true,"captures":[]}
		if capture:
			var camera_sizes:Array=[2.75]
			if index in [3,6,7]:camera_sizes.append(6.20)
			for size in camera_sizes:
				arena.camera.size=size
				var tag:="%02d-%s"%[index,"detail" if size<4 else "game"]
				apply(rows,false)
				var before:=await still(tag+"-a.png")
				apply(rows,true)
				var after:=await still(tag+"-b.png")
				var difference:=delta(before,after)
				assert(difference.mean_rgb_delta>0.0001,"No rendered material effect")
				var capture_row:Dictionary={"before":tag+"-a.png","after":tag+"-b.png","camera_size":size}
				capture_row.merge(difference,true)
				row_report.captures.append(capture_row)
		apply(rows,true)
		reports.append(row_report)
		print("CHARACTER PBR V2 ",JSON.stringify(row_report))
	# Confirm the established legacy switch still restores and reapplies the
	# exact material resources on vertex-colored wardrobe attachments.
	class_pose(3)
	var retained:=discover()
	MATERIALS.style_wardrobe(arena.hero_visual,false)
	for row in retained:
		if row.surface<0:assert(row.mesh.material_override==row.mesh.get_meta("visual_pixel_material"))
	MATERIALS.style_wardrobe(arena.hero_visual,true)
	for row in retained:
		if row.surface<0:assert(row.mesh.material_override==row.new)
	var file:=FileAccess.open(folder.path_join("qa-material-integration.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"eight_classes":reports,"old_uniform_contract":old_uniforms,"same_geometry_and_source_albedo":true,"legacy_switch":true},"  "));file.close()
	print("CHARACTER PBR V2 PASS: 8 visible avatars, real imported PBR data; legacy switch and original geometry retained")
	quit(0)
