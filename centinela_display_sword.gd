extends RefCounted
## Decorative fantasy espadon for the approved Centinela B appearance.
## All geometry is visual game art; it is never a collision or damage object.
static func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,color:Color):
	for p in [a,b,c]:st.set_color(color);st.add_vertex(p)
static func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color):
	_tri(st,a,b,c,color);_tri(st,a,c,d,color)
static func attach(s:Skeleton3D):
	var attach:=BoneAttachment3D.new()
	attach.name="EspadonB"
	attach.bone_name="Spine"
	s.add_child(attach)
	# Model in a local illustrative axis; carried diagonally on the back.
	var anchor:=Node3D.new()
	anchor.position=Vector3(-16,10,-22)
	anchor.rotation.z=deg_to_rad(24)
	attach.add_child(anchor)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel:=Color("a8a69f")
	var edge:=Color("e1d4b6")
	var dark:=Color("454957")
	var gold:=Color("bd9864")
	# Faceted weathered blade silhouette with a contrasting bevel and central etched panel.
	var outline:=[Vector2(-7,0),Vector2(-10,-12),Vector2(-9,-76),Vector2(-6,-109),Vector2(0,-125),Vector2(6,-109),Vector2(9,-76),Vector2(10,-12),Vector2(7,0)]
	for i in range(outline.size()-1):
		var a:Vector2=outline[i];var b:Vector2=outline[i+1]
		_tri(st,Vector3(a.x,a.y,0),Vector3(b.x,b.y,0),Vector3(0,-48,3.0),steel if i%2==0 else dark.lightened(0.25))
		_tri(st,Vector3(b.x,b.y,0),Vector3(a.x,a.y,0),Vector3(0,-48,-3.0),steel.darkened(0.15))
		var inner_a:=Vector3(a.x*0.78,a.y*0.98,0.5)
		var inner_b:=Vector3(b.x*0.78,b.y*0.98,0.5)
		_quad(st,Vector3(a.x,a.y,0),Vector3(b.x,b.y,0),inner_b,inner_a,edge)
	# Pale ornamental inlay, gold filigree and chipped guard.
	for j in range(6):
		var y:float=-12.0-float(j)*15.0
		_tri(st,Vector3(-2,y,3.1),Vector3(0,y+4.5,3.1),Vector3(2,y,3.1),gold)
	for side in [-1.0,1.0]:
		var x:float=side
		_quad(st,Vector3(x*3,2,0),Vector3(x*18,9,0),Vector3(x*19,4,2),Vector3(x*6,-2,3),gold)
		_tri(st,Vector3(x*10,5,3),Vector3(x*16,12,1),Vector3(x*18,6,3),edge)
	var mesh:=MeshInstance3D.new()
	st.generate_normals()
	mesh.mesh=st.commit()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.diffuse_mode=BaseMaterial3D.DIFFUSE_TOON
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=0.75
	mesh.material_override=mat
	anchor.add_child(mesh)
	var hilt:=CylinderMesh.new()
	hilt.height=23
	hilt.top_radius=2.7
	hilt.bottom_radius=3.2
	hilt.radial_segments=8
	var grip:=MeshInstance3D.new()
	grip.mesh=hilt
	var leather:=StandardMaterial3D.new()
	leather.albedo_color=Color("423b32")
	grip.material_override=leather
	grip.position.y=14
	anchor.add_child(grip)
	for j in range(5):
		var ridge:=TorusMesh.new()
		ridge.inner_radius=2.6;ridge.outer_radius=3.6;ridge.rings=8;ridge.ring_segments=5
		var wrap:=MeshInstance3D.new();wrap.mesh=ridge
		var color:=StandardMaterial3D.new();color.albedo_color=gold if j in [0,4] else Color("786750")
		wrap.material_override=color
		wrap.position.y=5+float(j)*4
		anchor.add_child(wrap)
	var pommel:=SphereMesh.new();pommel.radius=4;pommel.height=7;pommel.radial_segments=6;pommel.rings=4
	var crown:=MeshInstance3D.new();crown.mesh=pommel
	var corona:=StandardMaterial3D.new();corona.albedo_color=gold
	crown.material_override=corona;crown.position.y=27;anchor.add_child(crown)
