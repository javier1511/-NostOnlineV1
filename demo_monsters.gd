extends RefCounted
# Small, distinct visual idle envelopes for each approved creature.
const FLOATING := [0,3,6,13,14]
const HEAVY := [4,5,9,11,16,17]
const MONSTERS := [
	["Litoptero de Alba",1.35],["Zancudo de Brisa",1.85],["Brote Caminante",1.20],
	["Rescoldo Errante",1.75],["Escarabajo de Coraza",1.50],["Automata de Relojeria",2.20],
	["Silfo de Resina",1.40],["Mastin de Ceniza",1.95],["Espora Nocturna",1.65],
	["Golem de Mica",2.45],["Mantis de Pantano",1.70],["Centinela de Escarcha",2.15],
	["Salamandra de Escoria",1.80],["Espectro de Marea",1.90],["Avispon de Cumbre",1.60],
	["Arbolario de Esporas",2.60],["Titan de Obsidiana",2.70],["Coloso de Forja",2.80]
]
static func install(target:Dictionary,index:int):
	var body:Node3D=target.body
	for child in body.get_children():
		if child is Node3D:
			child.hide()
	var sprite:=Sprite3D.new()
	sprite.name="ArteBestiario"
	sprite.texture=load("res://assets/demo-almas/monster_clean_%02d.png" % (index+1))
	var height:float=MONSTERS[index][1]
	sprite.pixel_size=height/float(sprite.texture.get_height())
	sprite.position=Vector3.UP*height*0.5
	sprite.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded=true
	body.add_child(sprite)
	var label:Label3D=target.label
	label.position=Vector3.UP*(height+0.65)
	label.font_size=26
	label.pixel_size=0.0064
	label.outline_size=8
	target["monster_index"]=index
	target["monster_name"]=MONSTERS[index][0]
	target["sprite"]=sprite
	static_material(target,height,sprite.texture)
static func static_material(target:Dictionary,height:float,tex:Texture2D):
	# Project the actual sprite alpha into a consistent direction of scene lighting.
	var shadow:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	var width:=height*float(tex.get_width())/float(tex.get_height())
	plane.size=Vector2(width*0.81,height*0.87)
	shadow.mesh=plane
	var shadow_mat:=ShaderMaterial.new()
	shadow_mat.shader=preload("res://demo_monster_shadow.gdshader")
	shadow_mat.set_shader_parameter("silhouette",tex)
	shadow_mat.set_shader_parameter("source_px",Vector2(1.0/tex.get_width(),1.0/tex.get_height()))
	shadow.material_override=shadow_mat
	shadow.position=Vector3(0.33*height,0.018,-0.33*height)
	shadow.rotation.y=-PI/4.0
	shadow.set_meta("preserve_arcade_material",true)
	target.node.add_child(shadow)
	target["shadow_mesh"]=shadow
	var ring:=PlaneMesh.new()
	ring.size=Vector2.ONE*(1.30 if height<2.0 else 1.65)
	var m:=MeshInstance3D.new()
	m.mesh=ring
	var material:=ShaderMaterial.new()
	material.shader=preload("res://demo_target_ring.gdshader")
	material.set_shader_parameter("pigment",Color("c1a879"))
	m.material_override=material
	m.position.y=0.035
	m.set_meta("preserve_arcade_material",true)
	target.node.add_child(m)
	target["ring_visual"]=m

static func advance_visual(target:Dictionary):
	var index:int=target.monster_index
	var phase:float=target.clock
	var sprite:Sprite3D=target.sprite
	var h:float=MONSTERS[index][1]
	var amplitude:=0.065 if index in FLOATING else (0.006 if index in HEAVY else 0.024)
	var rate:=0.75+float(index%4)*0.11
	var lift:=amplitude*(0.5+0.5*sin(phase*rate*2.0))
	sprite.position.y=h*0.5+lift
	sprite.scale=Vector3(1.0+0.012*sin(phase*rate),1.0+0.010*sin(phase*rate+0.8),1.0)
	if index not in HEAVY:
		sprite.rotation.z=sin(phase*rate)*0.014
	var hit:=clampf(float(target.flicker)/0.19,0.0,1.0)
	sprite.modulate=Color(1.0+hit*0.30,1.0+hit*0.17,1.0+hit*0.09,1.0)
	if target.has("shadow_mesh"):
		var shadow:MeshInstance3D=target.shadow_mesh
		var shadow_mat:ShaderMaterial=shadow.material_override
		shadow_mat.set_shader_parameter("hover",lift)
	if target.has("ring_visual"):
		var ring:MeshInstance3D=target.ring_visual
		var mat:ShaderMaterial=ring.material_override
		mat.set_shader_parameter("pigment",Color("c1a879").lerp(Color("fff2bc"),hit))
