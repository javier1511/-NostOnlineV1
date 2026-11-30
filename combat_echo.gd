extends Node3D
## Low-cost visual echoes only: no duplicated physics, rig or gameplay entity.
## Native 3D uses drifting spectral wisps; archival pixel view retains sprites.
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
		# Authored procedural luminance masks, with feathered irregular currents.
		# A single textured quad per echo replaces the two opaque torus rims.
		var glyph:=MeshInstance3D.new()
		glyph.name="EchoWisp%02d"%i
		var quad:=QuadMesh.new()
		quad.size=Vector2.ONE
		glyph.mesh=quad
		var material:=StandardMaterial3D.new()
		material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		material.cull_mode=BaseMaterial3D.CULL_DISABLED
		material.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
		material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
		material.billboard_keep_scale=true
		material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
		material.albedo_texture=_wisp_texture(i)
		material.albedo_color=Color("83d9d0")
		glyph.material_override=material
		glyph.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glyph.visible=false
		add_child(glyph);_glyph_pool.append(glyph)

func _wisp_texture(seed:int)->Texture2D:
	# The mask has three uneven, tapered luminous trails plus a few pinpricks.
	# Both axes fade to transparent at the texture border; no glyph outline.
	var image:=Image.create(160,96,false,Image.FORMAT_RGBA8)
	var shift:=float(seed)*0.73
	var stars:Array[Vector2]=[]
	for k in range(7):
		stars.append(Vector2(0.16+0.67*fposmod(sin(float(k+1)*5.12+shift)*17.48,1.0),0.19+0.60*fposmod(sin(float(k+1)*9.61-shift)*21.63,1.0)))
	for yy in range(96):
		for xx in range(160):
			var x:=float(xx)/159.0
			var y:=float(yy)/95.0
			var u:=pow(maxf(0.0,sin(PI*x)),0.84)*(1.0-smoothstep(0.80,1.0,x))
			var value:=0.0
			for j in range(3):
				var jt:=float(j)
				var curve:=0.22+jt*0.24+0.11*sin(x*5.7+jt*1.7+shift)+0.045*sin(x*11.5+shift*1.5+jt*3.1)
				var taper:=0.012+(0.028+jt*0.002)*u
				var dist:=(y-curve)/taper
				var core:=exp(-dist*dist*1.8)*0.73
				var halo:=exp(-dist*dist*0.25)*0.24
				var density:=0.62+0.38*(0.5+0.5*sin(x*17.4+jt*7.1+shift))
				value=maxf(value,(core+halo)*density*u*(1.0-jt*0.12))
			for star in stars:
				var d:=Vector2((x-star.x)*94.0,(y-star.y)*72.0)
				value=maxf(value,exp(-d.length_squared())*0.65*u)
			var edge:=smoothstep(0.0,0.10,y)*(1.0-smoothstep(0.90,1.0,y))
			image.set_pixel(xx,yy,Color(1.0,1.0,1.0,clampf(value*edge,0.0,1.0)))
	return ImageTexture.create_from_image(image)

func set_render_style(use_smooth:bool)->void:
	if smooth_render==use_smooth:return
	smooth_render=use_smooth
	clear()

func clear()->void:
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
		var alpha:=0.50-float(i)*0.105
		var heading:=Vector3(hero.global_basis.z.x,0,hero.global_basis.z.z).normalized()
		glyph.global_position=hero.global_position-heading*(0.42+float(i)*0.34)+Vector3.UP*(0.52+float(i)*0.13)
		glyph.rotation_degrees=Vector3.ZERO
		glyph.scale=Vector3(1.42+float(i)*0.20,0.62+float(i)*0.06,1.0)
		glyph.material_override.albedo_color=Color(tint.lerp(Color("e6fffa"),0.20),alpha)
		glyph.visible=true
		echoes.append({"glyph":glyph,"age":0.0,"life":0.27+float(i)*0.025,"direction":-heading,"alpha":alpha,"initial_scale":glyph.scale})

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
			glyph.global_position+=item.direction*delta*0.56+Vector3.UP*delta*0.09
			var initial:Vector3=item.initial_scale
			# Long, narrowing current loses energy and disappears completely.
			glyph.scale=Vector3(initial.x*(1.0+0.34*t),initial.y*(1.0-0.33*t),1.0)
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
