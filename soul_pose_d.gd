extends Node3D
## Option D: the original fantasy communion sigil, purely presentation.
var motes:Array[Node3D]=[]
var sigil:Node3D
var ground_stars:Array[MeshInstance3D]=[]
var aura_sparks:Array[Node3D]=[]
var floor_fx_nodes:Array[Node3D]=[]
var glow_materials:Array[ShaderMaterial]=[]
func _ready():
	visible=false
	sigil=Node3D.new()
	add_child(sigil)
	var mandala:=Sprite3D.new()
	mandala.texture=preload("res://assets/demo-almas/soul_mandala.svg")
	mandala.pixel_size=2.02/256.0
	mandala.rotation.x=-PI/2
	mandala.position.y=0.019
	mandala.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mandala.shaded=false
	mandala.modulate=Color(1,1,1,0.94)
	sigil.add_child(mandala)
	floor_fx_nodes.append(mandala)
	for direction in [-1.0,1.0]:
		var back_layer:=Node3D.new()
		back_layer.rotation.y=direction*0.36
		back_layer.position.z=-0.16
		sigil.add_child(back_layer)
		_torus(back_layer,0.68,0.010,Vector3(0,1.07,0),Vector3(PI/2,0,0),Vector3(0.90,1,1.47),Color("438e9a"))
	_glow(Vector2(1.95,2.75),Vector3(0,1.13,-0.22),Vector3.ZERO,Color("58cabe"))
	floor_fx_nodes.append(_glow(Vector2(1.8,1.8),Vector3(0,0.020,0),Vector3(-PI/2,0,0),Color("ebc979")))
	_torus(sigil,0.76,0.022,Vector3(0,1.07,0),Vector3(PI/2,0,0),Vector3(0.92,1,1.50),Color("eaca75"))
	_torus(sigil,0.67,0.015,Vector3(0,1.07,0.02),Vector3(PI/2,0,0),Vector3(0.91,1,1.50),Color("85cfc6"))
	floor_fx_nodes.append(_torus(sigil,0.76,0.020,Vector3(0,0.024,0),Vector3.ZERO,Vector3.ONE,Color("85cfc6")))
	floor_fx_nodes.append(_torus(sigil,0.58,0.016,Vector3(0,0.028,0),Vector3.ZERO,Vector3.ONE,Color("d9b96c")))
	# Fixed geometric runes on the floor and a crown of luminous diamonds.
	var runes:=SurfaceTool.new()
	runes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(16):
		var angle:=float(i)*TAU/16.0
		var dir:=Vector3(cos(angle),0,sin(angle))
		var cross:=Vector3(-dir.z,0,dir.x)
		var mid:=dir*0.66+Vector3.UP*0.041
		_rune(runes,mid-dir*0.07,mid+cross*0.025,mid+dir*0.07,mid-cross*0.025,Color("f7db8a"))
		var peak:=Vector3(cos(angle)*0.72,1.07+sin(angle)*1.10,0.025)
		_rune(runes,peak+Vector3(-0.032,0,0),peak+Vector3(0,0.058,0),peak+Vector3(0.032,0,0),peak-Vector3(0,0.058,0),Color("93f5dd"))
	_rune(runes,Vector3(-0.12,2.18,0),Vector3(0,2.35,0),Vector3(0.12,2.18,0),Vector3(0,2.01,0),Color("ffe7a6"))
	var rune_mesh:=MeshInstance3D.new()
	rune_mesh.mesh=runes.commit()
	var rune_mat:=_light(Color.WHITE)
	rune_mat.vertex_color_use_as_albedo=true
	rune_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	rune_mesh.material_override=rune_mat
	rune_mesh.set_meta("preserve_arcade_material",true)
	sigil.add_child(rune_mesh)
	for i in range(28):
		var m:=MeshInstance3D.new()
		var gem:=BoxMesh.new()
		gem.size=Vector3(0.035,0.12,0.035)
		m.mesh=gem
		m.material_override=_light(Color("b0eae1") if i%2==0 else Color("ffc97c"))
		m.rotation.z=PI/4
		sigil.add_child(m)
		motes.append(m)
	for i in range(16):
		var star:=MeshInstance3D.new()
		var shape:=BoxMesh.new();shape.size=Vector3(0.035,0.035,0.035)
		star.mesh=shape
		star.material_override=_light(Color("ffe0a0") if i%3==0 else Color("9af6e2"))
		star.rotation=Vector3(0,PI/4,PI/4)
		sigil.add_child(star)
		ground_stars.append(star)
	for i in range(12):
		var sparkle:=Node3D.new()
		sigil.add_child(sparkle)
		for dims in [Vector3(0.024,0.13,0.022),Vector3(0.11,0.022,0.022)]:
			var star:=MeshInstance3D.new()
			var shape:=BoxMesh.new();shape.size=dims
			star.mesh=shape
			star.material_override=_light(Color("fff0b4") if i%2==0 else Color("a4ded1"))
			sparkle.add_child(star)
		aura_sparks.append(sparkle)
func _glow(dim:Vector2,pos:Vector3,rot:Vector3,color:Color)->MeshInstance3D:
	var square:=QuadMesh.new()
	square.size=dim
	var mesh:=MeshInstance3D.new()
	mesh.mesh=square
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://soul_aura_glow.gdshader")
	mat.set_shader_parameter("tone",color)
	mesh.material_override=mat
	mesh.position=pos;mesh.rotation=rot
	mesh.set_meta("preserve_arcade_material",true)
	sigil.add_child(mesh)
	glow_materials.append(mat)
	return mesh
func _rune(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color):
	for p in [a,b,c,a,c,d]:
		st.set_color(color)
		st.add_vertex(p)
func _light(color:Color)->StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=color
	mat.emission_enabled=true
	mat.emission=color*0.36
	return mat
func _torus(parent:Node3D,r:float,thickness:float,pos:Vector3,rot:Vector3,scale_value:Vector3,color:Color)->MeshInstance3D:
	var mesh:=TorusMesh.new()
	mesh.inner_radius=r-thickness
	mesh.outer_radius=r
	mesh.rings=48
	mesh.ring_segments=5
	var m:=MeshInstance3D.new()
	m.mesh=mesh
	m.material_override=_light(color)
	m.position=pos
	m.rotation=rot
	m.scale=scale_value
	m.set_meta("preserve_arcade_material",true)
	parent.add_child(m)
	return m
func set_ground_projection(enabled:bool):
	for n in floor_fx_nodes:
		n.visible=not enabled
func update(progress:float):
	visible=progress>=0.0 and progress<=1.0
	if not visible:return
	sigil.scale=Vector3.ONE*(0.92+0.08*sin(progress*PI))
	# Always face the view without changing the avatar's orientation.
	var camera:=get_viewport().get_camera_3d()
	if is_instance_valid(camera):
		var aim:=camera.global_position-global_position
		sigil.rotation.y=atan2(aim.x,aim.z)-global_rotation.y
	for i in range(glow_materials.size()):
		glow_materials[i].set_shader_parameter("intensity",(0.68+0.20*sin(progress*PI))*(0.36 if i==1 else 0.82))
	for i in range(ground_stars.size()):
		var t:=TAU*float(i)/float(ground_stars.size())+progress*0.42
		var phase:=fposmod(progress*1.3+float(i)*0.17,1.0)
		ground_stars[i].position=Vector3(cos(t)*0.64,0.025+phase*0.46,sin(t)*0.64)
		ground_stars[i].scale=Vector3.ONE*(0.35+sin(phase*PI)*0.85)
	for i in range(aura_sparks.size()):
		var p:=fposmod(progress*0.55+float(i)/float(aura_sparks.size()),1.0)
		var t:=p*TAU
		aura_sparks[i].position=Vector3(cos(t)*0.76,1.11+sin(t)*1.13,sin(t*2.1)*0.34)
		aura_sparks[i].scale=Vector3.ONE*(0.48+0.58*absf(sin(p*TAU*3.0)))
	for i in range(motes.size()):
		var t:=float(i)/float(motes.size())*TAU+progress*1.8
		motes[i].position=Vector3(cos(t)*0.69,1.07+sin(t)*1.05,0.34*sin(t*3))
