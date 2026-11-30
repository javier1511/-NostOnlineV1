extends SceneTree
## Pose-only review on a dedicated stage, with the lab's camera and shaders.
## Intentionally independent from concurrent arena/lab and VFX changes.
const LIB=preload("res://fantasy_combat_state_library.gd")
const MODEL=preload("res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb")
const WARDROBE=preload("res://demo_wardrobe.gd")
const CHAR=preload("res://arcade_character.gdshader")
const OUTLINE=preload("res://arcade_outline.gdshader")
const PIXEL=preload("res://arcade_pixel.gdshader")
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(960,540)
	var stage=SubViewport.new();stage.size=Vector2i(960,540);stage.own_world_3d=true;stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(stage)
	var panel=TextureRect.new();panel.texture=stage.get_texture();panel.size=Vector2(960,540);var pixel=ShaderMaterial.new();pixel.shader=PIXEL;pixel.set_shader_parameter("source_texture",stage.get_texture());pixel.set_shader_parameter("logical_size",Vector2(480,270));panel.material=pixel;root.add_child(panel)
	var world=Node3D.new();stage.add_child(world)
	var env=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("5c6a70");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("c8d7df");env.environment.ambient_light_energy=0.39;world.add_child(env)
	for data in [[Vector3(-57,-38,0),Color("fff1d8"),1.02],[Vector3(-25,145,0),Color("a2c4e1"),0.32]]:
		var light=DirectionalLight3D.new();light.rotation_degrees=data[0];light.light_color=data[1];light.light_energy=data[2];light.shadow_enabled=data[2]>0.5;world.add_child(light)
	var floor_mesh=BoxMesh.new();floor_mesh.size=Vector3(14,0.12,14);_mesh(world,floor_mesh,Vector3(0,-0.08,0),Color("5c6a70"))
	var disk=CylinderMesh.new();disk.top_radius=1.38;disk.bottom_radius=1.38;disk.height=0.05;_mesh(world,disk,Vector3(0,-0.025,0),Color("344b58"))
	var model=MODEL.instantiate();world.add_child(model)
	var rig:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
	var player:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
	LIB.install(player);player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	WARDROBE.apply(rig,3)
	for child in model.find_children("*","MeshInstance3D",true,false):
		var mesh:MeshInstance3D=child
		if not mesh.mesh:continue
		for s in range(mesh.mesh.get_surface_count()):
			var old=mesh.get_active_material(s)
			if old is BaseMaterial3D and old.albedo_texture:
				var m=ShaderMaterial.new();m.shader=CHAR;m.set_shader_parameter("albedo_map",old.albedo_texture);m.set_shader_parameter("albedo_tint",old.albedo_color);m.set_shader_parameter("wardrobe_cloth",WARDROBE.PALETTES[3][0]);m.set_shader_parameter("wardrobe_trim",WARDROBE.PALETTES[3][2]);var outline=ShaderMaterial.new();outline.shader=OUTLINE;m.next_pass=outline;mesh.set_surface_override_material(s,m)
	var camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2.85;world.add_child(camera);camera.current=true;var angle=deg_to_rad(27.0);camera.position=Vector3(sin(angle)*5,3.1,cos(angle)*5);camera.look_at(Vector3(0,0.98,0))
	await process_frame
	var folder=ProjectSettings.globalize_path("res://design/animation-lab/combat-presentation/pose-only")
	DirAccess.make_dir_recursive_absolute(folder)
	var count=0
	for id in LIB.LABELS:
		assert(player.has_animation("fantasy_combat/"+id))
		player.stop();player.play("fantasy_combat/"+id);player.advance(0.0)
		var clip=player.get_animation("fantasy_combat/"+id)
		for phase in [0.25,0.5,0.75]:
			player.seek(clip.length*phase,true);rig.force_update_all_bone_transforms();await process_frame;await RenderingServer.frame_post_draw
			var img=root.get_texture().get_image().get_region(Rect2i(210,30,540,480))
			assert(img.save_png(folder.path_join(id+"_%d.png"%int(phase*100)))==OK)
			count+=1
	print("FANTASY POSE VISUAL PASS|",count," frames");quit(0)

func _mesh(parent:Node3D,mesh:Mesh,pos:Vector3,tint:Color)->void:
	var obj=MeshInstance3D.new();obj.mesh=mesh;var mat=StandardMaterial3D.new();mat.albedo_color=tint;mat.roughness=1.0;obj.material_override=mat;parent.add_child(obj);obj.position=pos
