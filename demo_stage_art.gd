extends RefCounted
## Original 2.5D sanctuary props with the same native pixel density as the bestiary.
const HEIGHTS := [3.2,3.1,2.6,2.5,1.1,2.1]
const SHADOW := preload("res://demo_monster_shadow.gdshader")
static func place(parent:Node3D,kind:int,position:Vector3,scale_value:=1.0):
	var tex:=load("res://assets/demo-almas/sanctuary_prop_%02d.png" % (kind+1)) as Texture2D
	var height:float=HEIGHTS[kind]*scale_value
	var sprite:=Sprite3D.new()
	sprite.texture=tex
	sprite.pixel_size=height/float(tex.get_height())
	sprite.position=position+Vector3.UP*height*0.5
	sprite.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded=true
	parent.add_child(sprite)
	var mesh:=PlaneMesh.new()
	mesh.size=Vector2(height*float(tex.get_width())/float(tex.get_height())*0.70,height*0.62)
	var shade:=MeshInstance3D.new()
	shade.mesh=mesh
	var mat:=ShaderMaterial.new()
	mat.shader=SHADOW
	mat.set_shader_parameter("silhouette",tex)
	mat.set_shader_parameter("source_px",Vector2(1.0/tex.get_width(),1.0/tex.get_height()))
	shade.material_override=mat
	shade.position=position+Vector3(height*0.21,0.018,-height*0.21)
	shade.rotation.y=-PI/4
	shade.set_meta("preserve_arcade_material",true)
	parent.add_child(shade)
static func install(parent:Node3D):
	var root:=Node3D.new()
	root.name="SantuarioArteOriginal"
	parent.add_child(root)
	var centers:=[Vector3(-6,0,-5),Vector3(5,0,-6),Vector3(-9,0,8),Vector3(8,0,9),Vector3(-8,0,-20),Vector3(7,0,-18),Vector3(-10,0,24),Vector3(9,0,25)]
	for i in range(centers.size()):
		place(root,i%2,centers[i],0.92+float(i%3)*0.07)
		place(root,4,centers[i]+Vector3(-1.3,0,0.8),0.75)
	for pos in [Vector3(-17,0,10),Vector3(14,0,10),Vector3(-17,0,22),Vector3(14,0,29),Vector3(-3,0,29)]:
		place(root,2,pos,0.90)
	for pos in [Vector3(-7,0,10),Vector3(8,0,20),Vector3(-17,0,28)]:
		place(root,3,pos,0.86)
	for pos in [Vector3(-10,0,17),Vector3(5,0,28),Vector3(15,0,19)]:
		place(root,5,pos,0.83)
