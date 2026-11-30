extends RefCounted
## Original, purely decorative 3D geometry for the Sanctuary of the Eclipse.
## No physics bodies, scene changes, targets or controls are installed here.
## The legacy billboard arts and Inmutable remain untouched; the view can hide
## the old decorative root only while this replacement layer is active.

class Builder extends RefCounted:
	var root := Node3D.new()
	var meshes: Dictionary = {}
	var mats: Dictionary = {}
	var palettes: Dictionary = {}
	var batches: Dictionary = {}
	var instance_count := 0
	var spawn_count := 0
	var spawn_max_height := 0.0

	func _init() -> void:
		root.name = "SantuarioDetalle3D"
		# Shared opaque materials keep the ornamented scene inexpensive on WebGL.
		_material("slate", Color("42525b"), 0.93)
		_material("edge", Color("74858a"), 0.84)
		_material("deep", Color("30434d"), 0.95)
		_material("gold", Color("aa8a56"), 0.50, 0.28)
		_material("bronze", Color("725f43"), 0.70, 0.18)
		_material("earth", Color("393e2e"), 1.0)
		_material("bark", Color("625341"), 0.97)
		_material("leaf_dark", Color("344b31"), 0.96)
		_material("leaf", Color("546f40"), 0.93)
		_material("leaf_light", Color("7f8d4c"), 0.82)
		_material("leaf_gold", Color("b59b50"), 0.87)
		_material("leaf_amber", Color("91703c"), 0.90)
		_material("glass", Color("62b4b7"), 0.33, 0.07, Color("4fccc6"), 0.38)
		_material("amber", Color("dbbd79"), 0.40, 0.04, Color("e9bb59"), 0.32)

		var block := BoxMesh.new()
		block.size = Vector3.ONE
		meshes["box"] = block
		meshes["column"] = _cylinder(0.5,0.5,12)
		meshes["octagon"] = _cylinder(0.5,0.5,8)
		meshes["taper"] = _cylinder(0.35,0.5,12)
		meshes["flared"] = _cylinder(0.5,0.32,12)
		meshes["tip"] = _cylinder(0.0,0.5,8)
		meshes["prism"] = _cylinder(0.5,0.5,6)
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 12
		ball.rings = 6
		meshes["ball"] = ball
		meshes["leaf_mass"] = _irregular_shell()
		meshes["crown"] = _leaf_crown()
		meshes["tuft"] = _plant_tuft()
		meshes["blossom"] = _blossom()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.40
		torus.outer_radius = 0.5
		torus.rings = 24
		torus.ring_segments = 6
		meshes["ring"] = torus

	func _material(id: String, color: Color, roughness: float, metallic := 0.0, emission := Color.BLACK, energy := 0.0) -> void:
		# Use one vertex-color material per surface family, rather than a draw
		# call for every stone/leaf pigment. Lamp emitters stay individually tinted.
		var family := id if energy > 0.0 else ("alloy" if metallic > 0.01 else "matte")
		palettes[id] = {"family":family,"color":Color.WHITE if energy > 0.0 else color}
		if mats.has(family):
			return
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color if energy > 0.0 else Color.WHITE
		mat.roughness = roughness if energy > 0.0 else (0.60 if metallic > 0.01 else 0.92)
		mat.metallic = metallic if energy > 0.0 else (0.22 if metallic > 0.01 else 0.0)
		if energy > 0.0:
			mat.emission_enabled = true
			mat.emission = emission
			mat.emission_energy_multiplier = energy
		else:
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
		mats[family] = mat

	func _cylinder(top: float, bottom: float, sides: int) -> CylinderMesh:
		var mesh := CylinderMesh.new()
		mesh.top_radius = top
		mesh.bottom_radius = bottom
		mesh.height = 1.0
		mesh.radial_segments = sides
		mesh.rings = 0
		return mesh

	func _irregular_shell() -> ArrayMesh:
		# Slightly asymmetric broad foliage volume behind sculpted leaves.
		var source := SphereMesh.new()
		source.radius = 0.44
		source.height = 0.82
		source.radial_segments = 16
		source.rings = 9
		var arrays := source.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors := PackedColorArray()
		for i in range(points.size()):
			var q := points[i]
			var n := q.normalized()
			var factor := 1.0 + 0.12*sin(n.x*13.0+n.z*5.0)*cos(n.y*9.0-n.z*7.0)
			q *= factor
			q.y -= 0.03*absf(n.x)
			points[i] = q
			var value := 0.88+0.09*clampf(n.y,0.0,1.0)
			colors.append(Color(value,value,value))
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_COLOR] = colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		return mesh

	func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
		for v in [a,b,c]:
			st.set_color(tint)
			st.add_vertex(v)

	func _leaf(st: SurfaceTool, base: Vector3, apex: Vector3, width: float, normal: Vector3, tint: Color) -> void:
		# Six-point closed, faceted leaf with a small central rib.
		var along := (apex-base).normalized()
		var side := along.cross(normal).normalized()
		if side.length_squared() < 0.001: side = along.cross(Vector3.RIGHT).normalized()
		normal = side.cross(along).normalized()
		var center := base.lerp(apex,0.50)
		var l := center+side*width*0.52
		var r := center-side*width*0.52
		var u := center+normal*width*0.19
		var d := center-normal*width*0.065
		var shade := tint.darkened(0.12)
		var tint2 := tint.darkened(0.06)
		for tri in [[base,l,u],[l,apex,u],[apex,r,u],[r,base,u]]:
			_triangle(st,tri[0],tri[1],tri[2],tint if tri[0]==base or tri[0]==l else tint2)
		for tri in [[l,base,d],[apex,l,d],[r,apex,d],[base,r,d]]:
			_triangle(st,tri[0],tri[1],tri[2],shade)

	func _leaf_crown() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for i in range(40):
			var y := lerpf(-0.48,0.99,(float(i)+0.5)/40.0)
			var phi := TAU*fposmod(float(i)*0.61803398875,1.0)
			var r := sqrt(maxf(0.0,1.0-y*y))
			var v := Vector3(cos(phi)*r,y,sin(phi)*r)
			var center := v*0.35
			var tangent := Vector3(-sin(phi),0.0,cos(phi))
			var start := center-v*0.13-tangent*0.05
			var end := center+v*(0.15+0.032*(i%4))+tangent*0.08
			var value := 0.76+0.075*(i%4)
			_leaf(st,start,end,0.16+0.025*(i%3),v.cross(tangent).normalized(),Color(value,value,value))
		st.generate_normals()
		return st.commit()

	func _plant_tuft() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for i in range(8):
			var angle := TAU*i/8.0
			var v := Vector3(cos(angle),0,sin(angle))
			var base := v*0.04
			var end := v*(0.28+0.12*(i%3))+Vector3.UP*(0.40+0.075*(i%3))
			var value := 0.79+0.063*(i%4)
			_leaf(st,base,end,0.18+0.016*(i%2),Vector3.UP,Color(value,value,value))
		st.generate_normals()
		return st.commit()

	func _blossom() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for i in range(6):
			var angle := TAU*i/6.0
			var v := Vector3(cos(angle),0,sin(angle))
			_leaf(st,Vector3.ZERO,v*0.50+Vector3.UP*0.22,0.32,Vector3.UP,Color.WHITE)
		st.generate_normals()
		return st.commit()

	func shape(mesh_id: String, mat_id: String, pos: Vector3, dimensions: Vector3, rot := Vector3.ZERO) -> void:
		_add(mesh_id,mat_id,Transform3D(Basis.from_euler(rot)*Basis.from_scale(dimensions),pos))

	func rod(mat_id: String, start: Vector3, finish: Vector3, diameter: float, taper := true) -> void:
		var offset := finish-start
		if offset.length() < 0.001:
			return
		var rotation := Basis(Quaternion(Vector3.UP,offset.normalized()))
		var dimensions := Vector3(diameter,offset.length(),diameter)
		_add("taper" if taper else "column",mat_id,Transform3D(rotation*Basis.from_scale(dimensions),(start+finish)*0.5))

	func _add(mesh_id: String, mat_id: String, transform: Transform3D) -> void:
		# 16 m batches retain useful frustum culling on the 96 m training map.
		var zone := Vector2i(floori(transform.origin.x/16.0),floori(transform.origin.z/16.0))
		var palette: Dictionary = palettes[mat_id]
		var family: String = palette.family
		var key := "%s_%s_%d_%d" % [mesh_id,family,zone.x,zone.y]
		if not batches.has(key):
			batches[key] = {"mesh":meshes[mesh_id],"mat":mats[family],"transforms":[],"colors":[]}
		batches[key].transforms.append(transform)
		batches[key].colors.append(palette.color)
		assert(transform.origin.is_finite() and transform.basis.is_finite())
		var local := Vector2(transform.origin.x,transform.origin.z)
		if local.length() < 6.3:
			spawn_count += 1
			spawn_max_height = maxf(spawn_max_height,transform.origin.y)
		instance_count += 1

	func finish() -> Node3D:
		for key in batches:
			var data: Dictionary = batches[key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = data.mesh
			mm.use_colors = true
			mm.instance_count = data.transforms.size()
			for index in range(mm.instance_count):
				mm.set_instance_transform(index,data.transforms[index])
				mm.set_instance_color(index,data.colors[index])
			var instance := MultiMeshInstance3D.new()
			instance.name = "Arte3D_"+key
			instance.multimesh = mm
			instance.material_override = data.mat
			instance.set_meta("preserve_arcade_material",true)
			root.add_child(instance)
		root.set_meta("decorative_instances",instance_count)
		root.set_meta("decorative_batches",batches.size())
		root.set_meta("spawn_count",spawn_count)
		root.set_meta("spawn_max_height",spawn_max_height)
		return root

	func pedestal(p: Vector3, scale_value: float) -> void:
		var s := scale_value
		shape("octagon","deep",p+Vector3.UP*0.07*s,Vector3(1.18,0.14,1.18)*s)
		shape("octagon","edge",p+Vector3.UP*0.17*s,Vector3(1.08,0.08,1.08)*s)
		shape("octagon","slate",p+Vector3.UP*0.27*s,Vector3(0.80,0.14,0.80)*s)
		shape("octagon","gold",p+Vector3.UP*0.35*s,Vector3(0.84,0.045,0.84)*s)

	func ground_dais(p: Vector3) -> void:
		# Decorative, shallow disk under an existing collectible. It cannot
		# displace the orb, avatar or collision plane.
		shape("octagon","deep",p+Vector3.UP*0.024,Vector3(1.34,0.038,1.34))
		shape("octagon","edge",p+Vector3.UP*0.045,Vector3(1.21,0.032,1.21))
		shape("octagon","slate",p+Vector3.UP*0.062,Vector3(1.08,0.018,1.08))
		shape("ring","gold",p+Vector3.UP*0.079,Vector3(1.05,0.12,1.05))

	func lamp(p: Vector3, s: float, warm := false) -> void:
		pedestal(p,s*0.50)
		shape("taper","slate",p+Vector3.UP*0.60*s,Vector3(0.18,0.89,0.18)*s)
		shape("column","gold",p+Vector3.UP*1.02*s,Vector3(0.20,0.09,0.20)*s)
		shape("flared","deep",p+Vector3.UP*1.12*s,Vector3(0.37,0.16,0.37)*s)
		shape("prism","amber" if warm else "glass",p+Vector3.UP*1.32*s,Vector3(0.28,0.33,0.28)*s)
		for i in range(4):
			var angle := PI*0.25+TAU*i/4.0
			var radial := Vector3(cos(angle),0.0,sin(angle))*0.145*s
			rod("bronze",p+radial+Vector3.UP*1.17*s,p+radial+Vector3.UP*1.52*s,0.048*s,false)
		shape("tip","deep",p+Vector3.UP*1.62*s,Vector3(0.50,0.23,0.50)*s)
		shape("ball","gold",p+Vector3.UP*1.75*s,Vector3.ONE*0.09*s)

	func planter(p: Vector3, s: float, seed: int, foliage := true) -> void:
		shape("octagon","deep",p+Vector3.UP*0.09*s,Vector3(1.48,0.18,1.48)*s)
		shape("flared","slate",p+Vector3.UP*0.23*s,Vector3(1.42,0.18,1.42)*s)
		shape("octagon","edge",p+Vector3.UP*0.34*s,Vector3(1.48,0.07,1.48)*s)
		shape("octagon","earth",p+Vector3.UP*0.381*s,Vector3(1.22,0.035,1.22)*s)
		if not foliage:
			return
		for i in range(5):
			var angle := TAU*i/5.0+float(seed)*0.29
			var center := p+Vector3(cos(angle)*0.40,0.40,sin(angle)*0.40)*s
			shape("tuft","leaf_dark",center,Vector3(0.67,0.51,0.67)*s,Vector3(0,angle,0))
			shape("tuft","leaf" if i%3!=0 else "leaf_light",center+Vector3.UP*0.04*s,Vector3(0.45,0.69+0.05*(i%2),0.45)*s,Vector3(0,angle+0.6,0))
		# Three upright pale golden blossoms give the sculptural plants detail
		# at the standard isometric distance without transparent billboards.
		for i in range(3):
			var angle := TAU*i/3.0+float(seed)
			var base := p+Vector3(cos(angle)*0.19,0.42,sin(angle)*0.19)*s
			var tip := base+Vector3(cos(angle)*0.12,0.33+0.035*i,sin(angle)*0.12)*s
			rod("leaf_dark",base,tip,0.035*s,false)
			shape("blossom","leaf_gold",tip,Vector3(0.24,0.18,0.24)*s)

	func tree(p: Vector3, s: float, seed: int, amber := false) -> void:
		planter(p,s*1.05,seed,false)
		var trunk_bottom := p+Vector3.UP*0.36*s
		var trunk_middle := p+Vector3(0.08,1.24,-0.06)*s
		var fork := p+Vector3(-0.13,1.94,0.14)*s
		rod("bark",trunk_bottom,trunk_middle,0.35*s)
		rod("bark",trunk_middle,fork,0.25*s)
		var leaves := ["leaf_amber","leaf_gold","leaf_light"] if amber else ["leaf_dark","leaf","leaf_light"]
		for i in range(5):
			var angle := TAU*i/5.0+seed*0.17
			var tip := p+Vector3(cos(angle)*(0.67+0.07*(i%3)),2.03+0.17*(i%3),sin(angle)*(0.67+0.07*(i%3)))*s
			rod("bark",trunk_middle.lerp(fork,0.50),tip,0.15*s)
			shape("leaf_mass",leaves[0],tip,Vector3(1.32,0.87,1.18)*s,Vector3(0,angle,0.12))
			shape("crown",leaves[1],tip+Vector3.UP*0.045*s,Vector3(1.40,0.96,1.24)*s,Vector3(0,angle+0.20,-0.12))
			shape("crown",leaves[2],tip+Vector3(cos(angle)*0.16,0.27,sin(angle)*0.16)*s,Vector3(0.70,0.45,0.65)*s)
		shape("leaf_mass",leaves[0],fork+Vector3.UP*0.54*s,Vector3(1.35,0.90,1.25)*s)
		shape("crown",leaves[1],fork+Vector3.UP*0.63*s,Vector3(1.40,1.00,1.28)*s)
		# A few low, nonblocking plants frame the root.
		for i in range(3):
			var angle := TAU*i/3.0+0.3
			shape("tuft",leaves[0],p+Vector3(cos(angle)*0.43,0.40,sin(angle)*0.43)*s,Vector3(0.45,0.70,0.45)*s)

	func pillar(p: Vector3, s: float, seed: int, worn := false) -> void:
		pedestal(p,s)
		shape("column","deep",p+Vector3.UP*0.42*s,Vector3(0.60,0.12,0.60)*s)
		var height := 1.15 if worn else 1.85
		shape("taper","slate",p+Vector3.UP*(0.46+height*0.5)*s,Vector3(0.48,height,0.48)*s)
		for i in range(6):
			var angle := TAU*i/6.0+0.15*seed
			var d := Vector3(cos(angle)*0.229,0.0,sin(angle)*0.229)*s
			shape("column","edge",p+d+Vector3.UP*(0.56+height*0.5)*s,Vector3(0.071,height*0.88,0.071)*s)
		shape("flared","edge",p+Vector3.UP*(0.49+height)*s,Vector3(0.67,0.16,0.67)*s)
		shape("octagon","gold",p+Vector3.UP*(0.59+height)*s,Vector3(0.70,0.05,0.70)*s)
		shape("octagon","deep",p+Vector3.UP*(0.67+height)*s,Vector3(0.78,0.11,0.78)*s)
		if not worn:
			shape("tip","edge",p+Vector3.UP*(0.82+height)*s,Vector3(0.54,0.22,0.54)*s)
			shape("ball","glass",p+Vector3.UP*(0.97+height)*s,Vector3.ONE*0.23*s)

	func relief(p: Vector3, s: float, seed: int) -> void:
		# Low relief (under 1.25 m), suitable beside a movement lane.
		pedestal(p,0.85*s)
		shape("octagon","slate",p+Vector3.UP*0.58*s,Vector3(0.60,0.55,0.60)*s)
		shape("octagon","edge",p+Vector3.UP*0.88*s,Vector3(0.78,0.10,0.78)*s)
		shape("tip","deep",p+Vector3.UP*1.06*s,Vector3(0.64,0.24,0.64)*s)
		shape("ball","glass",p+Vector3.UP*1.24*s,Vector3.ONE*0.28*s)
		for i in range(4):
			var angle := TAU*i/4.0+float(seed)*0.1
			shape("box","gold",p+Vector3(cos(angle)*0.305,0.61,sin(angle)*0.305)*s,Vector3(0.11,0.26,0.035)*s,Vector3(0,PI/2-angle,0))

static func install(arena: Node3D, omit_refined:=false, root_name:="SantuarioDetalle3D") -> Node3D:
	var current := arena.get_node_or_null(root_name) as Node3D
	if is_instance_valid(current):
		return current
	var b := Builder.new()
	b.root.name=root_name
	# Original spawn ornaments preserve the arena's combat/collection space.
	# Low shapes sit at the periphery of the orthographic camera's initial
	# window (hero at 0,0,0). No tall meshes cross the near central view.
	if not omit_refined:
		b.planter(Vector3(-4.45,0,-1.38),0.76,1)
		b.planter(Vector3(1.20,0,-5.25),0.72,2)
		b.planter(Vector3(-3.65,0,3.0),0.67,3)
		b.planter(Vector3(4.75,0,-1.72),0.63,4)
		b.lamp(Vector3(-5.0,0,-1.8),0.68,true)
		b.lamp(Vector3(1.78,0,-5.55),0.68,false)
		for x in [-4.0,0.0,4.0]:
			b.ground_dais(Vector3(x,0.0,-3.0))
	# Reinterpret the old decorative billboard locations as actual volumetric
	# gardens and masonry. Existing targets and sentinel remain always visible.
	var centers := [Vector3(-6,0,-5),Vector3(5,0,-6),Vector3(-9,0,8),Vector3(8,0,9),Vector3(-8,0,-20),Vector3(7,0,-18),Vector3(-11.4,0,25.5),Vector3(10.8,0,26.7)]
	for i in range(centers.size()):
		if not omit_refined:
			b.tree(centers[i],0.90+0.035*(i%3),i,i%2==1)
			b.planter(centers[i]+Vector3(-1.3,0,0.8),0.68,i+8)
	for pos in [Vector3(-17,0,10),Vector3(14,0,10),Vector3(-17,0,22),Vector3(14,0,29),Vector3(-3,0,29)]:
		if not omit_refined:
			b.pillar(pos,0.80,2,true)
			b.planter(pos+Vector3(-0.7,0,0.5),0.43,2)
	for pos in [Vector3(-7,0,10),Vector3(8,0,20),Vector3(-17,0,28)]:
		b.relief(pos,0.88,3)
	for pos in [Vector3(-10,0,17),Vector3(5,0,28),Vector3(15,0,19)]:
		if not omit_refined:b.lamp(pos,0.91,true)
	# An original distant rhythm of columns at the existing traversal landmark
	# positions. No wall/gate blocks the open traversal lanes.
	for pos in [Vector3(-11,0,-23),Vector3(11,0,-23),Vector3(-16,0,-33),Vector3(11,0,-33)]:
		if not omit_refined:b.pillar(pos,0.93,1,false)
	var result := b.finish()
	arena.add_child(result)
	return result
