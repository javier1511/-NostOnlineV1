extends RefCounted
## Rendering-only original relic construct. Installation retains the original
## animated body, gem, halo and label objects; no gameplay state is replaced.
## Two shared static mesh surfaces cover all of the ornamented body parts.

const DARK := Color("2d3540")
const GRAPHITE := Color("455261")
const BRONZE := Color("916944")
const GOLD := Color("b89459")
const EDGE := Color("d0ad70")
const SEAM := Color("524439")
const TURQUOISE := Color("69d9d3")
const TEAL := Color("3b9fa6")
static var _body_mesh: ArrayMesh
static var _gem_mesh: ArrayMesh
static var _halo_mesh: TorusMesh
static var _halo_material: StandardMaterial3D

static func install(target: Dictionary) -> void:
	var body: Node3D = target.body
	var gem: MeshInstance3D = target.gem
	var halo: MeshInstance3D = target.halo
	if body.has_node("RelicConstruct"):
		return
	_ensure_assets()
	# Keep the old simple props available for diagnostics. Only the visual layer
	# is hidden; the game continues recoloring/rotating gem and moving body.
	for child in body.get_children():
		if child is MeshInstance3D and child != gem and child != halo:
			child.visible = false
	var visual := MeshInstance3D.new()
	visual.name = "RelicConstruct"
	visual.mesh = _body_mesh
	visual.set_meta("preserve_arcade_material",true)
	body.add_child(visual)
	gem.mesh = _gem_mesh
	gem.material_override = null
	halo.mesh = _halo_mesh
	halo.material_override = _halo_material

static func _ensure_assets() -> void:
	if _body_mesh != null:
		return
	var stone := SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var light := SurfaceTool.new()
	light.begin(Mesh.PRIMITIVE_TRIANGLES)
	_build_legs(stone,light)
	_build_torso(stone,light)
	_build_arms(stone,light)
	_build_head(stone,light)
	_body_mesh = stone.commit()
	light.commit(_body_mesh)
	_body_mesh.surface_set_material(0,_stone_material())
	_body_mesh.surface_set_material(1,_light_material())
	_gem_mesh = _make_core()
	_halo_mesh = TorusMesh.new()
	_halo_mesh.inner_radius = 0.136
	_halo_mesh.outer_radius = 0.171
	_halo_mesh.rings = 16
	_halo_mesh.ring_segments = 6
	_halo_material = StandardMaterial3D.new()
	_halo_material.albedo_color = Color("c09659")
	_halo_material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	_halo_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_halo_material.roughness = 1.0

static func _stone_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.roughness = 1.0
	return material

static func _light_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material

static func _build_legs(stone: SurfaceTool, light: SurfaceTool) -> void:
	for sign_value in [-1.0,1.0]:
		var side := float(sign_value)
		var x := side*0.17
		# Boots have a dark plinth, bevelled sides and a contrasting upper plate.
		_box(stone,Vector3(x,0.035,0.04),Vector3(0.25,0.07,0.33),DARK,0.013)
		_profile(stone,Vector3(x,0,0.038),[
			Vector4(0.060,0.25,0.32,0.20),
			Vector4(0.105,0.24,0.32,0.21),
			Vector4(0.162,0.20,0.22,0.24)],BRONZE)
		_box(stone,Vector3(x,0.101,0.175),Vector3(0.16,0.038,0.043),EDGE,0.009)
		# Shins built as faceted supporting stone with engraved slim edge rails.
		_profile(stone,Vector3(x,0,0),[
			Vector4(0.115,0.19,0.19,0.23),
			Vector4(0.18,0.22,0.22,0.27),
			Vector4(0.29,0.20,0.19,0.25),
			Vector4(0.33,0.15,0.15,0.28)],BRONZE)
		_box(stone,Vector3(x,0.23,0.112),Vector3(0.11,0.16,0.035),GOLD,0.014)
		_box(light,Vector3(x,0.245,0.134),Vector3(0.024,0.08,0.012),TEAL,0.006)
		_joint(stone,Vector3(x,0.345,0),0.108,DARK)
		_box(stone,Vector3(x,0.345,0.098),Vector3(0.152,0.13,0.052),EDGE,0.027)
		_box(stone,Vector3(x,0.345,0.130),Vector3(0.078,0.067,0.022),GRAPHITE,0.012)
		# Layered thigh stone, separated by graphite joint sockets.
		_profile(stone,Vector3(x,0,0),[
			Vector4(0.38,0.15,0.16,0.22),
			Vector4(0.46,0.20,0.21,0.20),
			Vector4(0.645,0.22,0.23,0.21),
			Vector4(0.72,0.16,0.16,0.24)],BRONZE)
		_box(stone,Vector3(x,0.56,0.104),Vector3(0.132,0.18,0.035),GOLD,0.017)
		_joint(stone,Vector3(x,0.715,0),0.095,GRAPHITE)

static func _build_torso(stone: SurfaceTool, light: SurfaceTool) -> void:
	# The waist is a compact keystone, clearly separating the torso and legs.
	_profile(stone,Vector3.ZERO,[
		Vector4(0.68,0.33,0.23,0.28),
		Vector4(0.73,0.42,0.30,0.27),
		Vector4(0.83,0.43,0.31,0.25),
		Vector4(0.89,0.34,0.26,0.27)],DARK)
	_box(stone,Vector3(0,0.82,0),Vector3(0.44,0.11,0.33),BRONZE,0.029)
	_box(stone,Vector3(0,0.82,0.175),Vector3(0.16,0.115,0.052),EDGE,0.024)
	_box(light,Vector3(0,0.82,0.205),Vector3(0.037,0.042,0.014),TEAL,0.008)
	# Main torso narrows towards the waist and shoulders, avoiding the box silhouette.
	_profile(stone,Vector3.ZERO,[
		Vector4(0.875,0.32,0.25,0.30),
		Vector4(0.97,0.39,0.30,0.26),
		Vector4(1.24,0.54,0.38,0.22),
		Vector4(1.35,0.53,0.36,0.24),
		Vector4(1.41,0.34,0.29,0.26)],BRONZE)
	# A recessed slate receptacle frames the existing rotating turquoise core.
	_box(stone,Vector3(0,1.18,0.183),Vector3(0.40,0.35,0.053),DARK,0.038)
	for sign_value in [-1.0,1.0]:
		var side := float(sign_value)
		var tilt := Basis(Vector3.BACK,side*0.17)
		_box(stone,Vector3(side*0.209,1.235,0.145),Vector3(0.081,0.27,0.077),GOLD,0.017,tilt)
		_box(stone,Vector3(side*0.155,0.992,0.150),Vector3(0.115,0.12,0.048),EDGE,0.016)
		_box(stone,Vector3(side*0.208,1.18,-0.136),Vector3(0.078,0.27,0.063),GOLD,0.018)
	_box(stone,Vector3(0,1.135,-0.174),Vector3(0.29,0.36,0.05),GRAPHITE,0.040)
	_box(stone,Vector3(0,1.23,-0.202),Vector3(0.18,0.075,0.022),EDGE,0.013)
	_box(light,Vector3(0,1.13,-0.203),Vector3(0.025,0.14,0.012),TEAL,0.005)
	# Neck pivot and a bronze collar.
	_joint(stone,Vector3(0,1.435,0),0.082,DARK)
	_box(stone,Vector3(0,1.401,0),Vector3(0.24,0.072,0.221),GOLD,0.018)

static func _build_arms(stone: SurfaceTool, light: SurfaceTool) -> void:
	for sign_value in [-1.0,1.0]:
		var side := float(sign_value)
		_joint(stone,Vector3(side*0.338,1.30,0),0.129,GRAPHITE)
		# Squat angular shoulder cap with a clearly lit rim and dark gasket.
		_profile(stone,Vector3(side*0.367,0,0),[
			Vector4(1.215,0.207,0.24,0.25),
			Vector4(1.30,0.30,0.31,0.25),
			Vector4(1.38,0.26,0.28,0.27),
			Vector4(1.43,0.17,0.19,0.28)],GOLD)
		_box(stone,Vector3(side*0.389,1.31,0.147),Vector3(0.16,0.095,0.036),EDGE,0.018)
		_box(stone,Vector3(side*0.437,1.09,0),Vector3(0.188,0.35,0.21),BRONZE,0.028,Basis(Vector3.BACK,side*0.10))
		_box(stone,Vector3(side*0.437,1.09,0.113),Vector3(0.105,0.22,0.033),GOLD,0.018)
		_joint(stone,Vector3(side*0.457,0.872,0.025),0.107,DARK)
		_box(stone,Vector3(side*0.457,0.875,0.112),Vector3(0.13,0.106,0.04),EDGE,0.021)
		# Stone gauntlets are ornamental curved slabs, with carved seams.
		_profile(stone,Vector3(side*0.458,0,0.073),[
			Vector4(0.55,0.16,0.17,0.27),
			Vector4(0.63,0.20,0.23,0.22),
			Vector4(0.77,0.20,0.24,0.23),
			Vector4(0.82,0.165,0.18,0.29)],BRONZE)
		_box(stone,Vector3(side*0.458,0.702,0.191),Vector3(0.13,0.17,0.045),GOLD,0.025)
		_box(light,Vector3(side*0.458,0.722,0.219),Vector3(0.023,0.082,0.016),TEAL,0.006)
		_box(stone,Vector3(side*0.458,0.535,0.09),Vector3(0.158,0.115,0.155),DARK,0.019)
		_box(stone,Vector3(side*0.458,0.509,0.160),Vector3(0.13,0.046,0.035),BRONZE,0.009)
		for i in range(2):
			var offset := (-0.025+float(i)*0.05)
			_box(stone,Vector3(side*0.458+offset,0.51,0.182),Vector3(0.011,0.06,0.008),SEAM,0.002)

static func _build_head(stone: SurfaceTool, light: SurfaceTool) -> void:
	# An original faceted guardian mask: broad brow, recessed dark face,
	# split turquoise light apertures and a small central crest.
	_profile(stone,Vector3.ZERO,[
		Vector4(1.46,0.22,0.22,0.32),
		Vector4(1.52,0.30,0.30,0.27),
		Vector4(1.64,0.35,0.32,0.25),
		Vector4(1.73,0.33,0.30,0.27),
		Vector4(1.785,0.20,0.20,0.30)],BRONZE)
	_box(stone,Vector3(0,1.632,0.157),Vector3(0.278,0.163,0.042),DARK,0.029)
	_box(stone,Vector3(0,1.72,0.155),Vector3(0.292,0.071,0.061),EDGE,0.019)
	for sign_value in [-1.0,1.0]:
		var side := float(sign_value)
		_box(light,Vector3(side*0.078,1.65,0.187),Vector3(0.103,0.038,0.017),TURQUOISE,0.012,Basis(Vector3.BACK,-side*0.10))
		_box(stone,Vector3(side*0.113,1.548,0.144),Vector3(0.066,0.092,0.04),GOLD,0.013)
		_box(stone,Vector3(side*0.162,1.65,-0.001),Vector3(0.039,0.10,0.13),GRAPHITE,0.013)
	_box(stone,Vector3(0,1.55,0.149),Vector3(0.117,0.055,0.026),SEAM,0.012)
	_box(stone,Vector3(0,1.761,0.028),Vector3(0.084,0.04,0.177),GOLD,0.010)
	_box(light,Vector3(0,1.776,0.083),Vector3(0.023,0.013,0.044),TEAL,0.004)
	_box(stone,Vector3(0,1.638,-0.157),Vector3(0.11,0.13,0.022),GRAPHITE,0.012)

static func _joint(st: SurfaceTool, at: Vector3, radius: float, tint: Color) -> void:
	_profile(st,at,[
		Vector4(-radius,radius*0.7,radius*0.7,0.35),
		Vector4(-radius*0.52,radius*1.75,radius*1.75,0.36),
		Vector4(0,radius*2.0,radius*2.0,0.38),
		Vector4(radius*0.52,radius*1.75,radius*1.75,0.36),
		Vector4(radius,radius*0.7,radius*0.7,0.35)],tint)

static func _box(st: SurfaceTool, center: Vector3, dims: Vector3, tint: Color, bevel: float, rotation: Basis = Basis.IDENTITY) -> void:
	var b := minf(bevel,minf(dims.x,minf(dims.y,dims.z))*0.4)
	var half := dims.y*0.5
	_profile(st,center,[
		Vector4(-half,dims.x-b*2.0,dims.z-b*2.0,0.20),
		Vector4(-half+b,dims.x,dims.z,0.26),
		Vector4(half-b,dims.x,dims.z,0.26),
		Vector4(half,dims.x-b*2.0,dims.z-b*2.0,0.20)],tint,rotation)

static func _ring_points(profile: Vector4) -> PackedVector3Array:
	var y := profile.x
	var x := profile.y*0.5
	var z := profile.z*0.5
	var cut := minf(x,z)*profile.w
	return PackedVector3Array([
		Vector3(-x+cut,y,-z),Vector3(x-cut,y,-z),
		Vector3(x,y,-z+cut),Vector3(x,y,z-cut),
		Vector3(x-cut,y,z),Vector3(-x+cut,y,z),
		Vector3(-x,y,z-cut),Vector3(-x,y,-z+cut)])

static func _profile(st: SurfaceTool, origin: Vector3, profiles: Array, tint: Color, rotation: Basis = Basis.IDENTITY) -> void:
	var rings: Array[PackedVector3Array] = []
	for p in profiles:
		var ring := _ring_points(p)
		for i in range(ring.size()):
			ring[i] = origin+rotation*ring[i]
		rings.append(ring)
	for row in range(rings.size()-1):
		var a := rings[row]
		var b := rings[row+1]
		var mid_y: float = (profiles[row].x+profiles[row+1].x)*0.5
		for col in range(8):
			var next := (col+1)%8
			var normal := (a[col]+a[next]+b[col]+b[next])*0.25-origin-rotation*Vector3.UP*mid_y
			_triangle(st,a[col],a[next],b[next],normal,tint)
			_triangle(st,a[col],b[next],b[col],normal,tint)
	for end in [0,rings.size()-1]:
		var ring := rings[end]
		var direction := rotation*Vector3.UP*(-1.0 if end==0 else 1.0)
		for i in range(1,7):
			_triangle(st,ring[0],ring[i],ring[i+1],direction,tint)

static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3, tint: Color) -> void:
	# Godot meshes use clockwise winding for front faces.
	var normal := (b-a).cross(c-a)
	if normal.length_squared() < 0.000000001:
		return
	if normal.dot(outward)>0.0:
		var swap := b
		b=c
		c=swap
		normal=-normal
	normal=-normal.normalized()
	var shade := tint
	if normal.y>0.4:
		shade=shade.lightened(0.11)
	elif normal.y< -0.4:
		shade=shade.darkened(0.14)
	elif absf(normal.x)>0.64:
		shade=shade.darkened(0.05)
	for point in [a,b,c]:
		st.set_color(shade)
		st.set_normal(normal)
		st.add_vertex(point)

static func _make_core() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(6):
		var a := TAU*float(i)/6.0
		var b := TAU*float(i+1)/6.0
		var p := Vector3(cos(a)*0.115,0,sin(a)*0.115)
		var q := Vector3(cos(b)*0.115,0,sin(b)*0.115)
		var tint := Color("a2f2e8") if i%3==0 else (TURQUOISE if i%3==1 else TEAL)
		_triangle(st,p,q,Vector3.UP*0.13,p+q,tint)
		_triangle(st,q,p,Vector3.DOWN*0.13,p+q,tint.darkened(0.11))
	var mesh := st.commit()
	mesh.surface_set_material(0,_light_material())
	return mesh
