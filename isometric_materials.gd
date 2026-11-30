extends RefCounted
## Two presentation materials share the same original geometry and textures.
const PIXEL = preload("res://arcade_character.gdshader")
const SMOOTH = preload("res://isometric_character.gdshader")
const OUTLINE = preload("res://arcade_outline.gdshader")
const WARDROBE = preload("res://demo_wardrobe.gd")
## Original local companion maps; detecting the real source texture path keeps
## the same material selection in the arena, class display and animation lab.
const PBR_MAPS = {
	"monk":[preload("res://assets/art/astral-sanctuary-v2/character-materials/monk_roles.png"),preload("res://assets/art/astral-sanctuary-v2/character-materials/monk_orm.png"),preload("res://assets/art/astral-sanctuary-v2/character-materials/monk_detail_normal.png")],
	"impulso":[preload("res://assets/art/astral-sanctuary-v2/character-materials/impulso_roles.png"),preload("res://assets/art/astral-sanctuary-v2/character-materials/impulso_orm.png"),preload("res://assets/art/astral-sanctuary-v2/character-materials/impulso_detail_normal.png")],
	"espectro":[preload("res://assets/art/astral-sanctuary-v2/character-materials/espectro_roles.png"),preload("res://assets/art/astral-sanctuary-v2/character-materials/espectro_orm.png"),preload("res://assets/art/astral-sanctuary-v2/character-materials/espectro_detail_normal.png")],
	"arcanista":[preload("res://assets/art/astral-sanctuary-v2/character-materials/arcanista_roles.png"),preload("res://assets/art/astral-sanctuary-v2/character-materials/arcanista_orm.png"),preload("res://assets/art/astral-sanctuary-v2/character-materials/arcanista_detail_normal.png")],
	"centinela":[preload("res://assets/art/astral-sanctuary-v2/character-materials/centinela_roles.png"),preload("res://assets/art/astral-sanctuary-v2/character-materials/centinela_orm.png"),preload("res://assets/art/astral-sanctuary-v2/character-materials/centinela_detail_normal.png")]
}

static func _profile_for_texture(texture:Texture2D)->String:
	if not texture:return ""
	var source:=texture.resource_path.to_lower()
	if source.contains("monk_mobility_digits_v2"):return "monk"
	for name in ["impulso","espectro","arcanista","centinela"]:
		if source.contains(name):return name
	return ""

static func character_pair(previous: BaseMaterial3D, properties: Dictionary = {}, external := false) -> Dictionary:
	var pixel := ShaderMaterial.new()
	pixel.shader=PIXEL
	var smooth := ShaderMaterial.new()
	smooth.shader=SMOOTH
	for mat in [pixel,smooth]:
		mat.set_shader_parameter("albedo_map",previous.albedo_texture)
		mat.set_shader_parameter("albedo_tint",previous.albedo_color)
		for parameter in properties:
			mat.set_shader_parameter(parameter,properties[parameter])
	if previous.normal_enabled and previous.normal_texture:
		smooth.set_shader_parameter("use_normal_map",true)
		smooth.set_shader_parameter("normal_map",previous.normal_texture)
		smooth.set_shader_parameter("normal_strength",clampf(previous.normal_scale*0.82,0.15,1.15))
	var profile:=_profile_for_texture(previous.albedo_texture)
	if PBR_MAPS.has(profile):
		var maps:Array=PBR_MAPS[profile]
		smooth.set_shader_parameter("use_surface_maps",true)
		smooth.set_shader_parameter("surface_roles",maps[0])
		smooth.set_shader_parameter("surface_orm",maps[1])
		smooth.set_shader_parameter("surface_detail_normal",maps[2])
		smooth.set_shader_parameter("detail_normal_strength",0.60 if profile=="monk" else 0.88)
		smooth.set_meta("pbr_profile",profile)
	# Preserve the already authored GLB roughness/metallic channels on the
	# original base model. Unlike the older shader these are now actually used.
	if previous.roughness_texture and previous.roughness_texture==previous.metallic_texture and previous.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_GREEN and previous.metallic_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_BLUE:
		smooth.set_shader_parameter("use_authored_orm",true)
		smooth.set_shader_parameter("authored_orm",previous.roughness_texture)
		smooth.set_shader_parameter("authored_roughness_factor",previous.roughness)
		smooth.set_shader_parameter("authored_metallic_factor",previous.metallic)
	var line := ShaderMaterial.new()
	line.shader=OUTLINE
	if external:
		line.set_shader_parameter("thickness",0.011)
		line.set_shader_parameter("ink",Color("20252f"))
		pixel.set_shader_parameter("texture_smoothing",2.65)
	smooth.set_shader_parameter("texture_smoothing",0.10)
	pixel.next_pass=line
	return {"pixel":pixel,"smooth":smooth}

static func apply_pairs(rows: Array, use_smooth: bool) -> void:
	for row in rows:
		if is_instance_valid(row.mesh):
			row.mesh.set_surface_override_material(row.surface,row.smooth if use_smooth else row.pixel)

static func style_wardrobe(root: Node3D, use_smooth: bool) -> void:
	if not is_instance_valid(root):return
	var palette:Array=[]
	for child in root.find_children("*","MeshInstance3D",true,false):
		var mesh:=child as MeshInstance3D
		# Once created, both materials must be switchable even when the active
		# smooth material is a ShaderMaterial instead of StandardMaterial3D.
		if mesh.has_meta("visual_pixel_material") and mesh.has_meta("visual_smooth_material"):
			mesh.material_override=mesh.get_meta("visual_smooth_material" if use_smooth else "visual_pixel_material")
			continue
		if not mesh.material_override is BaseMaterial3D:continue
		var current:=mesh.material_override as BaseMaterial3D
		if not current.vertex_color_use_as_albedo:continue
		if palette.is_empty():palette=_infer_palette(root)
		mesh.set_meta("visual_pixel_material",current)
		var detail:=ShaderMaterial.new()
		detail.shader=SMOOTH
		detail.set_shader_parameter("use_vertex_color",true)
		detail.set_shader_parameter("vertex_color_srgb",current.vertex_color_is_srgb)
		detail.set_shader_parameter("albedo_tint",current.albedo_color)
		detail.set_shader_parameter("wardrobe_strength",0.0)
		detail.set_shader_parameter("wardrobe_cloth",palette[0])
		detail.set_shader_parameter("wardrobe_trim",palette[2])
		detail.set_shader_parameter("material_detail",0.94)
		detail.set_shader_parameter("silhouette_rim",0.30)
		detail.set_shader_parameter("ambient_fill",0.17)
		detail.set_shader_parameter("attached_detail_scale",0.64)
		var p:Node=mesh
		while p!=null and p!=root:
			if String(p.name)=="EspadonB":
				# Existing decorative plate geometry: only visual PBR response.
				detail.set_shader_parameter("material_role_override",1)
				break
			p=p.get_parent()
		detail.set_meta("pbr_profile","wardrobe_geometry")
		mesh.set_meta("visual_smooth_material",detail)
		mesh.material_override=mesh.get_meta("visual_smooth_material" if use_smooth else "visual_pixel_material")

static func _hue(color:Color)->Vector3:
	var c:=Vector3(color.r,color.g,color.b)
	return c/maxf(maxf(c.x,c.y),maxf(c.z,0.001))

static func _infer_palette(root:Node3D)->Array:
	# Attachments are generated in vertex colors by the existing wardrobe.
	# Identify which of the already-authored palettes they use, without
	# touching meshes, vertices, attachment nodes or class logic.
	var scores:Array[float]=[]
	scores.resize(WARDROBE.PALETTES.size())
	scores.fill(0.0)
	var samples:=0
	for child in root.find_children("*","MeshInstance3D",true,false):
		var mesh:=child as MeshInstance3D
		var mat:Material=mesh.get_meta("visual_pixel_material",mesh.material_override)
		if not mat is BaseMaterial3D or not mat.vertex_color_use_as_albedo or not mesh.mesh:continue
		for surface in range(mesh.mesh.get_surface_count()):
			var arrays:Array=mesh.mesh.surface_get_arrays(surface)
			if arrays.size()<=Mesh.ARRAY_COLOR or not arrays[Mesh.ARRAY_COLOR] is PackedColorArray:continue
			var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
			for i in range(0,colors.size(),maxi(1,colors.size()/38)):
				var hue:=_hue(colors[i])
				for k in range(WARDROBE.PALETTES.size()):
					var distance:=INF
					for candidate:Color in WARDROBE.PALETTES[k]:
						distance=minf(distance,hue.distance_squared_to(_hue(candidate)))
					scores[k]+=distance
				samples+=1
	if samples==0:return WARDROBE.PALETTES[3]
	var best:=0
	for i in range(1,scores.size()):
		if scores[i]<scores[best]:best=i
	return WARDROBE.PALETTES[best]
