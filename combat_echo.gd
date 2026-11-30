extends Node3D
## Low-cost original avatar outlines captured offline at eight isometric angles.
## These are visual echoes only: no duplicated physics, rig or gameplay entity.
const IMAGES = [
	preload("res://assets/characters/eclipse-monk/combat/echo-sprites/echo_0.png"),
	preload("res://assets/characters/eclipse-monk/combat/echo-sprites/echo_1.png"),
	preload("res://assets/characters/eclipse-monk/combat/echo-sprites/echo_2.png"),
	preload("res://assets/characters/eclipse-monk/combat/echo-sprites/echo_3.png"),
	preload("res://assets/characters/eclipse-monk/combat/echo-sprites/echo_4.png"),
	preload("res://assets/characters/eclipse-monk/combat/echo-sprites/echo_5.png"),
	preload("res://assets/characters/eclipse-monk/combat/echo-sprites/echo_6.png"),
	preload("res://assets/characters/eclipse-monk/combat/echo-sprites/echo_7.png")
]
const MAX_ECHOES := 3
var echoes: Array[Dictionary] = []
var _echo_pool: Array[Sprite3D] = []
var _glyph_pool:Array[MeshInstance3D]=[]
var smooth_render:=false

func _ready() -> void:
	# Retain three reusable display nodes. This removes scene-tree churn when
	# activating the graphical echo repeatedly; hidden silhouettes cost no draw.
	for i in range(MAX_ECHOES):
		var sprite := Sprite3D.new()
		sprite.name = "Echo%02d" % i
		sprite.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		sprite.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.pixel_size=2.35/128.0
		sprite.shaded=false
		sprite.transparent=true
		sprite.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sprite.visible=false
		add_child(sprite)
		_echo_pool.append(sprite)
		# Transparent volumetric runic afterimage for the native 3D direction.
		var glyph:=MeshInstance3D.new()
		glyph.name="EchoGlyph%02d"%i
		var halo:=TorusMesh.new();halo.inner_radius=0.37;halo.outer_radius=0.405;halo.rings=48;halo.ring_segments=8
		glyph.mesh=halo;glyph.rotation_degrees.x=90
		var material:=StandardMaterial3D.new()
		material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode=BaseMaterial3D.CULL_DISABLED
		material.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
		material.albedo_color=Color("83d9d0")
		glyph.material_override=material
		glyph.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glyph.visible=false
		add_child(glyph);_glyph_pool.append(glyph)

func set_render_style(use_smooth:bool)->void:
	if smooth_render==use_smooth:return
	smooth_render=use_smooth
	for item in echoes:
		if item.has("glyph"):item.glyph.visible=false
		else:item.sprite.visible=false
	echoes.clear()

func _emit_glyphs(hero:Node3D,amount:int,class_index:int)->void:
	var tint:Color=preload("res://demo_classes.gd").CLASSES[class_index].tint
	if class_index==3:tint=Color("8de8e0")
	for i in range(clampi(amount,1,MAX_ECHOES)):
		var glyph:MeshInstance3D
		if echoes.size()>=MAX_ECHOES:
			var old:Dictionary=echoes.pop_front();glyph=old.glyph
		else:
			for entry in _glyph_pool:
				if not entry.visible:glyph=entry;break
		if not is_instance_valid(glyph):continue
		var alpha:=0.54-float(i)*0.12
		var heading:=Vector3(hero.global_basis.z.x,0,hero.global_basis.z.z).normalized()
		glyph.global_position=hero.global_position-heading*(0.36+float(i)*0.28)+Vector3.UP*0.82
		glyph.rotation_degrees=Vector3(72.0,hero.rotation_degrees.y,0)
		glyph.scale=Vector3.ONE*(1.0+float(i)*0.10)
		glyph.material_override.albedo_color=Color(tint,alpha)
		glyph.visible=true
		echoes.append({"glyph":glyph,"age":0.0,"life":0.27+float(i)*0.025,"direction":-heading,"alpha":alpha})

func _acquire_echo() -> Sprite3D:
	if echoes.size()>=MAX_ECHOES:
		var old: Dictionary = echoes.pop_front()
		return old.sprite as Sprite3D
	for sprite in _echo_pool:
		if not sprite.visible:
			return sprite
	return null

func emit_echo(hero: Node3D, camera: Camera3D, amount: int, class_index:=3) -> void:
	if not is_instance_valid(hero) or not is_instance_valid(camera):
		return
	if smooth_render:
		_emit_glyphs(hero,amount,class_index)
		return
	var toward_camera := hero.global_basis.inverse()*(camera.global_position-hero.global_position)
	var view_angle := atan2(toward_camera.x,toward_camera.z)
	var index := posmod(roundi(view_angle/(PI*0.25)),8)
	var heading := Vector3(hero.global_basis.z.x,0.0,hero.global_basis.z.z).normalized()
	for i in range(clampi(amount,1,MAX_ECHOES)):
		var sprite := _acquire_echo()
		if not is_instance_valid(sprite):
			continue
		sprite.texture=IMAGES[index]
		if class_index>=4:
			var path:="res://assets/demo-almas/class_echoes/echo_%02d_%d.png" % [class_index+1,index]
			if ResourceLoader.exists(path):
				sprite.texture=load(path)
		# The echo is deliberately secondary to the actual avatar pose. It
		# reads as a short pale residual print rather than a second actor.
		var a := 0.46-float(i)*0.13
		var echo_tint:=Color(0.8,1.0,1.0,a)
		if class_index>=4:
			var color:Color=preload("res://demo_classes.gd").CLASSES[class_index].tint
			echo_tint=Color(color.r,color.g,color.b,a)
		sprite.modulate=echo_tint
		sprite.global_position=hero.global_position-heading*(0.35+float(i)*0.31)+Vector3.UP*0.88
		sprite.visible=true
		echoes.append({"sprite":sprite,"age":0.0,"life":0.27+float(i)*0.025,"direction":-heading,"alpha":a})

func advance(delta: float) -> void:
	for i in range(echoes.size()-1,-1,-1):
		var item: Dictionary = echoes[i]
		item.age += delta
		if item.has("glyph"):
			var glyph:MeshInstance3D=item.glyph
			if item.age>=item.life:
				glyph.visible=false;echoes.remove_at(i);continue
			var t:=float(item.age/item.life)
			glyph.global_position+=item.direction*delta*0.38
			glyph.scale+=Vector3.ONE*delta*0.68
			var mat:=glyph.material_override as StandardMaterial3D
			var col:=mat.albedo_color;col.a=float(item.alpha)*(1-t)*(1-t);mat.albedo_color=col
			continue
		if item.age >= item.life:
			item.sprite.visible=false
			item.sprite.modulate.a=0.0
			echoes.remove_at(i)
			continue
		var t := float(item.age/item.life)
		item.sprite.global_position += item.direction*delta*0.38
		item.sprite.modulate.a=float(item.alpha)*(1.0-t)*(1.0-t)
