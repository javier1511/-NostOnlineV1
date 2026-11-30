extends RefCounted
## Original graphic shadow synchronized to the displayed atlas frame.
## The scene/rig and all collision state remain unchanged.
const CAST=preload("res://arcade_sprite_cast_shadow.gdshader")
const CONTACT=preload("res://arcade_contact_shadow.gdshader")
var projection:MeshInstance3D
var contact:MeshInstance3D
var cast_material:ShaderMaterial
var contact_material:ShaderMaterial
var _host:Node3D

func sync(host:Node3D,anchor:Node3D,cell:Vector2,pivot:Vector2,pixel_size:float,masks:Array[Dictionary],blend:Vector2)->void:
	if not is_instance_valid(host) or not is_instance_valid(anchor) or masks.size()!=4:
		hide();return
	if _host!=host or not is_instance_valid(projection):
		dispose();_host=host
		cast_material=ShaderMaterial.new();cast_material.shader=CAST
		contact_material=ShaderMaterial.new();contact_material.shader=CONTACT
		contact_material.set_shader_parameter("opacity",0.59)
		projection=_plane("SpriteSilhouetteProjection",cast_material)
		contact=_plane("SpriteContactProjection",contact_material)
	for i in range(4):
		var mask:Dictionary=masks[i]
		var atlas:Texture2D=mask.texture
		var region:Rect2=mask.rect
		var crop:Vector2=mask.crop
		var atlas_size:Vector2=atlas.get_size()
		cast_material.set_shader_parameter("silhouette_%d"%i,atlas)
		cast_material.set_shader_parameter("atlas_%d"%i,Vector4(region.position.x/atlas_size.x,region.position.y/atlas_size.y,region.size.x/atlas_size.x,region.size.y/atlas_size.y))
		cast_material.set_shader_parameter("crop_%d"%i,Vector4(crop.x/cell.x,crop.y/cell.y,region.size.x/cell.x,region.size.y/cell.y))
	cast_material.set_shader_parameter("blend_amount",blend)
	# The alpha silhouette is compressed onto the ground away from the
	# sanctuary key light. Its origin is the exact atlas support pixel.
	var down:=Vector3(-0.72,0.0,0.69).normalized()
	var across:=Vector3.UP.cross(down).normalized()
	var width:float=cell.x*pixel_size*0.74
	var length:float=cell.y*pixel_size*0.74
	var offset_x:float=(0.5-pivot.x/cell.x)*width
	var offset_z:float=(0.5-pivot.y/cell.y)*length
	var basis:=Basis(across*width,Vector3.UP,down*length)
	projection.global_transform=Transform3D(basis,anchor.global_position+across*offset_x+down*offset_z+Vector3.UP*0.021)
	contact.global_transform=Transform3D(Basis.from_euler(Vector3(0.0,anchor.global_rotation.y,0.0)).scaled(Vector3(0.82,1.0,0.68)),anchor.global_position+Vector3.UP*0.028)
	projection.visible=true;contact.visible=true

func _plane(name:String,material:ShaderMaterial)->MeshInstance3D:
	var instance:=MeshInstance3D.new();instance.name=name
	var plane:=PlaneMesh.new();plane.size=Vector2.ONE
	instance.mesh=plane;instance.material_override=material
	instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.set_meta("sprite_contact_only",true)
	_host.add_child(instance);instance.top_level=true
	instance.visible=false
	return instance

func hide()->void:
	if is_instance_valid(projection):projection.visible=false
	if is_instance_valid(contact):contact.visible=false

func dispose()->void:
	hide()
	if is_instance_valid(projection):projection.queue_free()
	if is_instance_valid(contact):contact.queue_free()
	projection=null;contact=null;_host=null
