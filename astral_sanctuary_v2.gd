extends RefCounted
## Original Blender-authored art. It replaces presentation only; no collider,
## navigation, target identity, HP, resource position or AnimationPlayer.
const ASSET_DIR="res://assets/art/astral-sanctuary-v2/"
const WORLD_DIR="res://assets/art/astral-world-v3/"
const MATERIAL_DIR=ASSET_DIR+"materials/"
const CONTACT=preload("res://isometric_contact_shadow.gdshader")
const GARDENS=preload("res://astral_garden_detail.gd")
const WORLD_SURFACE=preload("res://astral_world_surface.gdshader")
static var shadow_material:ShaderMaterial
static var world_materials:Dictionary={}

static func configure_floor(material:ShaderMaterial)->void:
	material.set_shader_parameter("slate_albedo",load(MATERIAL_DIR+"slate_albedo.png"))
	material.set_shader_parameter("slate_normal",load(MATERIAL_DIR+"slate_normal.png"))
	material.set_shader_parameter("slate_orm",load(MATERIAL_DIR+"slate_orm.png"))
	material.set_shader_parameter("inlay_albedo",load(MATERIAL_DIR+"ancient_metal_albedo.png"))
	material.set_shader_parameter("inlay_orm",load(MATERIAL_DIR+"ancient_metal_orm.png"))
	material.set_shader_parameter("pbr_tile_m",1.25)
	material.set_shader_parameter("pbr_strength",0.50)
	material.set_shader_parameter("pbr_enabled",true)
	material.set_shader_parameter("nature_blend_enabled",true)

static func _shadow(parent:Node3D,point:Vector3,diameter:float)->MeshInstance3D:
	if shadow_material==null:
		shadow_material=ShaderMaterial.new()
		shadow_material.shader=CONTACT
		shadow_material.set_shader_parameter("opacity",0.57)
	var node:=MeshInstance3D.new()
	node.name="ContactoSuave"
	var plane:=PlaneMesh.new();plane.size=Vector2(diameter,diameter*0.82)
	node.mesh=plane;node.material_override=shadow_material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position=point+Vector3.UP*0.028
	return node

static func _place(parent:Node3D,resource:PackedScene,point:Vector3,amount:Vector3,yaw:=0.0,hide_crystal:=false)->Node3D:
	var model:=resource.instantiate() as Node3D
	parent.add_child(model)
	model.position=point;model.scale=amount;model.rotation.y=yaw
	var id:=resource.resource_path.get_file()
	if resource.resource_path.begins_with(WORLD_DIR):_refine_world_surfaces(model)
	var map:Dictionary={"jardinera_loto.glb":2.04,"farol_aurora.glb":1.03,"pilar_eclipse.glb":1.52,"altar_lucero.glb":1.95,"arbol_viento.glb":2.0,"monolito_inmutable.glb":2.0}
	if map.has(id):_shadow(parent,point,float(map[id])*amount.x)
	if hide_crystal:
		var core:=model.find_child("CrystalCore",true,false) as Node3D
		if is_instance_valid(core):core.hide()
	return model

static func _refine_world_surfaces(model:Node3D)->void:
	for child in model.find_children("*","MeshInstance3D",true,false):
		var mesh:=child as MeshInstance3D
		if mesh.mesh==null:continue
		for surface in range(mesh.mesh.get_surface_count()):
			var raw:=mesh.get_active_material(surface) as StandardMaterial3D
			if raw==null or raw.emission_enabled:continue
			var name:=String(raw.resource_name).to_lower()
			if name.contains("hoja"):continue
			var family:=2 if name.contains("corteza") or name.contains("surco") else (1 if raw.metallic>0.35 else 0)
			var key:=name+str(raw.albedo_color)+str(family)
			if not world_materials.has(key):
				var mat:=ShaderMaterial.new();mat.shader=WORLD_SURFACE
				mat.set_shader_parameter("base_color",raw.albedo_color);mat.set_shader_parameter("surface_roughness",raw.roughness)
				mat.set_shader_parameter("surface_metal",raw.metallic);mat.set_shader_parameter("family",family)
				world_materials[key]=mat
			mesh.set_surface_override_material(surface,world_materials[key])

static func install(arena:Node3D)->Dictionary:
	var root:=Node3D.new()
	root.name="SantuarioArteRefinado"
	arena.add_child(root)
	var planter:=load(ASSET_DIR+"jardinera_loto.glb") as PackedScene
	var lamp:=load(ASSET_DIR+"farol_aurora.glb") as PackedScene
	var altar:=load(ASSET_DIR+"altar_lucero.glb") as PackedScene
	var pillar:=load(ASSET_DIR+"pilar_eclipse.glb") as PackedScene
	var echo:=load(ASSET_DIR+"eco_astral_refined_v3.glb") as PackedScene
	var tree:=load(WORLD_DIR+"arbol_viento.glb") as PackedScene
	var monolith:=load(WORLD_DIR+"monolito_inmutable.glb") as PackedScene
	var count:=0
	var new_count:=0
	var old_visuals:Array[Dictionary]=[]
	var replacement_orbs:Array[Dictionary]=[]
	for entry in [[Vector3(-4.45,0,-1.38),0.76],[Vector3(1.20,0,-5.25),0.72],[Vector3(-3.65,0,3.0),0.67],[Vector3(4.75,0,-1.72),0.63]]:
		_place(root,planter,entry[0],Vector3.ONE*entry[1]);count+=1
	for entry in [[Vector3(-5.0,0,-1.8),0.68],[Vector3(1.78,0,-5.55),0.68]]:
		_place(root,lamp,entry[0],Vector3.ONE*entry[1]);count+=1
	# The authored crystal is attached to the existing collectible transform.
	# Collection/rotation remain exactly as before, and the gemstone fits
	# inside the carved enclosure instead of hovering over its claws.
	for orb in arena.orbs:
		var base:=_place(root,altar,Vector3(orb.position.x,0.0,orb.position.z),Vector3(1.02,0.70,1.02),0.0,true);count+=1
		var raw:=base.find_child("CrystalCore",true,false) as MeshInstance3D
		if is_instance_valid(raw):
			var old:Array[Dictionary]=[]
			for child in orb.get_children():
				if child is MeshInstance3D:old.append({"node":child,"visible":child.visible})
			var crystal:=raw.duplicate() as MeshInstance3D
			crystal.name="EsenciaTalladaV3"
			orb.add_child(crystal)
			crystal.transform=Transform3D(Basis.from_scale(Vector3(1.02,0.70,1.02)),Vector3.DOWN*orb.position.y)
			crystal.visible=true
			replacement_orbs.append({"node":crystal,"old":old})
	var centers:=[Vector3(-6,0,-5),Vector3(5,0,-6),Vector3(-9,0,8),Vector3(8,0,9),Vector3(-8,0,-20),Vector3(7,0,-18),Vector3(-11.4,0,25.5),Vector3(10.8,0,26.7)]
	for point in centers:
		_place(root,planter,point+Vector3(-1.3,0,0.8),Vector3.ONE*0.68);count+=1
		_place(root,tree,point,Vector3.ONE*(0.88+0.05*(new_count%3)),float(new_count)*2.39996);new_count+=1
	var grass_count:=GARDENS.install(root,centers)
	for point in [Vector3(-17,0,10),Vector3(14,0,10),Vector3(-17,0,22),Vector3(14,0,29),Vector3(-3,0,29)]:
		_place(root,pillar,point,Vector3.ONE*0.8,PI/8);_place(root,planter,point+Vector3(-0.7,0,0.5),Vector3.ONE*0.43);count+=2
	for point in [Vector3(-10,0,17),Vector3(5,0,28),Vector3(15,0,19)]:
		_place(root,lamp,point,Vector3.ONE*0.91);count+=1
	for point in [Vector3(-11,0,-23),Vector3(11,0,-23),Vector3(-16,0,-33),Vector3(11,0,-33)]:
		_place(root,pillar,point,Vector3.ONE*0.93,PI/8);count+=1
	# The old functional lane landmark positions are preserved. Only their
	# appearance is replaced, and the former geometry is available in A/B.
	for child in arena.get_children():
		if not child is MeshInstance3D or child.mesh==null:continue
		var p:Vector3=child.position
		var lane:=absf(absf(p.x)-6.0)<0.001 and absf(p.z-roundf(p.z/10.0)*10.0)<0.001
		var corner:=absf(absf(p.x)-45.0/sqrt(2.0))<0.01 and absf(absf(p.z)-45.0/sqrt(2.0))<0.01
		if child.mesh is BoxMesh:
			if lane and child.mesh.size.is_equal_approx(Vector3(0.16,0.9,0.16)):
				old_visuals.append({"node":child,"visible":child.visible})
				_place(root,lamp,Vector3(p.x,0,p.z),Vector3.ONE*0.63,float(p.z)*0.1);new_count+=1
			elif corner and child.mesh.size.is_equal_approx(Vector3(0.9,3,0.9)):
				old_visuals.append({"node":child,"visible":child.visible})
				_place(root,pillar,Vector3(p.x,0,p.z),Vector3.ONE*1.06,PI/8);new_count+=1
		elif child.mesh is SphereMesh and ((lane and is_equal_approx(child.mesh.radius,0.13)) or (corner and is_equal_approx(child.mesh.radius,0.35))):
			old_visuals.append({"node":child,"visible":child.visible})
	var sentinel_visual:Node3D=null
	if is_instance_valid(arena.sentinel):
		for child in arena.sentinel.get_children():
			# The bestiary controls its own old sprite and cast-shadow plane.
			if child is MeshInstance3D and not child.material_override is ShaderMaterial:old_visuals.append({"node":child,"visible":child.visible})
		sentinel_visual=Node3D.new();sentinel_visual.name="InmutableMonolitoV3"
		arena.sentinel.add_child(sentinel_visual)
		_place(sentinel_visual,monolith,Vector3.ZERO,Vector3.ONE*0.98,PI/8);new_count+=1
	var echoes:Array[Dictionary]=[]
	for target in arena.training_echoes:
		if target.has("monster_index"):continue
		var body:Node3D=target.body
		var previous:=body.get_node_or_null("RelicConstruct")
		var model:=_place(body,echo,Vector3.ZERO,Vector3.ONE)
		model.name="EcoAstralRefinado"
		var shadow:=_shadow(target.node,Vector3.ZERO,1.52)
		echoes.append({"model":model,"old":previous,"gem":target.gem,"halo":target.halo,"target":target,"shadow":shadow})
	root.set_meta("refined_prop_count",count)
	# Share edited copies of emission materials across repeated props.
	var emitters:Array[StandardMaterial3D]=[]
	var copies:Dictionary={}
	var material_roots:Array=[root]
	for row in echoes:material_roots.append(row.model)
	for row in replacement_orbs:material_roots.append(row.node)
	if is_instance_valid(sentinel_visual):material_roots.append(sentinel_visual)
	for model_root in material_roots:
		var material_meshes:Array=model_root.find_children("*","MeshInstance3D",true,false)
		if model_root is MeshInstance3D:material_meshes.append(model_root)
		for child in material_meshes:
			var mesh:=child as MeshInstance3D
			if mesh.mesh==null:continue
			for i in range(mesh.mesh.get_surface_count()):
				var raw:=mesh.get_active_material(i)
				if not raw is BaseMaterial3D or not raw.emission_enabled:continue
				if not copies.has(raw):
					var local:=raw.duplicate() as StandardMaterial3D
					copies[raw]=local
					emitters.append(local)
				mesh.set_surface_override_material(i,copies[raw])
	return {"root":root,"echoes":echoes,"emitters":emitters,"prop_count":count,"v3_prop_count":new_count,"grass_count":grass_count,"orbs_v3":replacement_orbs,"old_visuals_v3":old_visuals,"sentinel_v3":sentinel_visual}

static func set_active(data:Dictionary,show:bool,legacy_3d:bool)->void:
	if data.is_empty():return
	data.root.visible=show
	for row in data.get("old_visuals_v3",[]):row.node.visible=not show and row.visible
	for row in data.get("orbs_v3",[]):
		row.node.visible=show
		for old in row.old:old.node.visible=not show and old.visible
	if is_instance_valid(data.get("sentinel_v3")):data.sentinel_v3.visible=show
	for row in data.echoes:
		row.model.visible=show
		row.shadow.visible=show and row.target.body.visible
		if is_instance_valid(row.old):row.old.visible=legacy_3d and not show
		row.gem.visible=legacy_3d and not show
		row.halo.visible=legacy_3d and not show

static func sync(data:Dictionary,active:bool)->void:
	for row in data.get("echoes",[]):
		row.shadow.visible=active and row.target.body.visible

static func configure_emission(data:Dictionary,advanced:bool,preset:int)->void:
	for material in data.get("emitters",[]):
		var name:=String(material.resource_name).to_lower()
		var is_core:=name.contains("cristal_lucero") or name.contains("cristal_aurora") or name.contains("aether_crystal") or name.contains("corazon invulnerable")
		if name.contains("corazon invulnerable"):
			material.albedo_color=Color("39a5b5");material.emission=Color("39a5b5")
			material.emission_energy_multiplier=0.75 if advanced and preset>0 else 0.34
		elif is_core:material.emission_energy_multiplier=(1.8 if preset>0 else 0.9) if advanced else 0.60
