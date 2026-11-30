extends RefCounted
## Original geometry for planted margins and pathways. Shared batched leaf
## mesh, no physics; flowers and tufts only outside the main movement court.
static var tuft_mesh: ArrayMesh

static func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color)->void:
	st.set_color(ca);st.add_vertex(a);st.set_color(cb);st.add_vertex(b);st.set_color(cc);st.add_vertex(c)

static func _make_tuft()->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rand:=RandomNumberGenerator.new();rand.seed=291126
	for i in range(19):
		var theta:=rand.randf_range(0.0,TAU)
		var d:=Vector3(cos(theta),0,sin(theta))
		var side:=Vector3(-d.z,0,d.x)
		var root:=d*rand.randf_range(0.01,0.12)
		var h:=rand.randf_range(0.12,0.32)
		var width:=rand.randf_range(0.017,0.038)
		var bend:=rand.randf_range(0.06,0.21)
		var m:=root+Vector3.UP*h*0.56+d*bend*0.35
		var tip:=root+Vector3.UP*h+d*bend
		var dark:=Color("344926").lerp(Color("5c6434"),rand.randf()*0.46)
		var middle:=Color("697d3d").lerp(Color("426631"),rand.randf())
		var bright:=middle.lightened(rand.randf_range(0.10,0.27))
		_tri(st,root-side*width*0.65,root+side*width*0.65,m+side*width,dark,dark,middle)
		_tri(st,root-side*width*0.65,m+side*width,m-side*width,dark,middle,middle)
		_tri(st,m-side*width,m+side*width,tip,middle,middle,bright)
	st.generate_normals()
	var mesh:=st.commit();var mat:=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mat.roughness=0.92
	mesh.surface_set_material(0,mat)
	return mesh

static func _garden_position(p:Vector3)->bool:
	if p.length()<6.7 or absf(p.x)<4.8 or absf(p.z)<3.3:return false
	if p.z>10.0 and p.z<25.8 and absf(p.x)<16.0:return false
	return true

static func install(root:Node3D,centers:Array)->int:
	if tuft_mesh==null:tuft_mesh=_make_tuft()
	var rnd:=RandomNumberGenerator.new();rnd.seed=271126
	var placements:Array[Vector3]=[]
	for center in centers:
		for i in range(130):
			var a:=rnd.randf()*TAU;var r:=sqrt(rnd.randf())*3.2
			var p:Vector3=center+Vector3(cos(a)*r,0.023,sin(a)*r)
			if _garden_position(p):placements.append(p)
	# A few sparse clumps frame lane edges rather than covering walk space.
	for z in range(-39,40,3):
		for side in [-1.0,1.0]:
			for j in range(8):
				var p:=Vector3(side*rnd.randf_range(5.2,7.4),0.023,z+rnd.randf_range(-1.4,1.4))
				if _garden_position(p):placements.append(p)
	var sectors:Dictionary={}
	for p in placements:
		var key:=Vector2i(floori(p.x/8.0),floori(p.z/8.0))
		if not sectors.has(key):sectors[key]=[]
		sectors[key].append(p)
	for key in sectors:
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=tuft_mesh
		mm.instance_count=sectors[key].size()
		for i in range(mm.instance_count):
			var size:=rnd.randf_range(0.72,1.36)
			mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rnd.randf()*TAU)*Basis.from_scale(Vector3(size,size*rnd.randf_range(0.68,1.05),size)),sectors[key][i]))
		var batch:=MultiMeshInstance3D.new();batch.name="HierbaJardinV3_%d_%d"%[key.x,key.y];batch.multimesh=mm
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;root.add_child(batch)
	return placements.size()
