extends SceneTree
## Original Eidon fantasy-state studio. Effects are ornamental light,
## resource/status glyphs, and fictional temporal ambience only.

const FPS := 15
const L1 := 0.43
const L2 := 0.43
const BASE_Y := 0.94
const STATES := [
	["soul_gather",2.8],
	["soul_hold",3.2],
	["soul_release",2.4],
	["seal_bloom",2.8],
	["shield_appear",2.4],
	["shield_hold",3.2],
	["shield_dissolve",2.4],
	["guard_confirm",2.0],
	["guard_depleted",2.4],
	["guard_recharge",2.8],
	["time_enter",2.8],
	["time_hold",3.2],
	["time_frozen",3.2],
	["time_exit",2.8],
	["light_reaction",2.0],
	["soul_fade",2.8],
	["soul_restore",2.8],
]
const AQUA:=Color("6ee1dc")
const GOLD:=Color("ffd589")
const PURPLE:=Color("a398ef")
const MINT:=Color("8debc5")
const DUSK:=Color("7e98a5")
var stage:SubViewport
var world:Node3D
var construct:Node3D
var torso:Node3D
var head:Node3D
var upper:Array[Node3D]=[]
var elbow:Array[Node3D]=[]
var thigh:Array[Node3D]=[]
var knee:Array[Node3D]=[]
var ankle:Array[Node3D]=[]
var orbit_root:Node3D
var rings:Array[MeshInstance3D]=[]
var dust:Array[MeshInstance3D]=[]
var shield:MeshInstance3D
var floor_ring:MeshInstance3D
var metal:StandardMaterial3D
var bronze:StandardMaterial3D
var seam:StandardMaterial3D
var gem:StandardMaterial3D
var haze:StandardMaterial3D
var energy:StandardMaterial3D
var foot_contact:Array[MeshInstance3D]=[]
var glyph:Node3D
var markers:Array[MeshInstance3D]=[]
var pips:Array[MeshInstance3D]=[]
var pip_mats:Array[StandardMaterial3D]=[]
var second_energy:StandardMaterial3D
var out_dir:String

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size=Vector2i(384,384)
	stage=SubViewport.new()
	stage.size=Vector2i(512,512)
	stage.own_world_3d=true
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	stage.msaa_3d=Viewport.MSAA_4X
	root.add_child(stage)
	world=Node3D.new()
	stage.add_child(world)
	_studio()
	_build_construct()
	_build_contact_shadows()
	_build_phenomena()
	out_dir=ProjectSettings.globalize_path("res://design/animation-lab/astral-gif-library/enemigos/_frames")
	DirAccess.make_dir_recursive_absolute(out_dir)
	await process_frame
	await RenderingServer.frame_post_draw
	var count:=0
	var selected:=OS.get_cmdline_user_args()
	for entry in STATES:
		var id:String=entry[0]
		if not selected.is_empty() and not selected.has(id):
			continue
		var frames:=roundi(float(entry[1])*FPS)
		var subdir:=out_dir.path_join(id)
		DirAccess.make_dir_recursive_absolute(subdir)
		for i in range(frames):
			_pose(id,float(i)/float(frames))
			_update_contact_shadows()
			await process_frame
			await RenderingServer.frame_post_draw
			var image:=stage.get_texture().get_image()
			var result:=image.save_png(subdir.path_join("%04d.png"%i))
			if result!=OK:
				push_error("Could not save "+id+" "+str(i))
				quit(1);return
			count+=1
		print("ASTRAL ENEMY ",id," ",frames," frames")
	print("ASTRAL ENEMY RENDER PASS | ",count," frames")
	quit()

func _material(color:Color,metallic:float=0.0,roughness:float=0.5)->StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.metallic=metallic
	mat.roughness=roughness
	return mat

func _studio()->void:
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("a6a9aa")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("d9e4eb")
	env.ambient_light_energy=0.48
	var environment:=WorldEnvironment.new()
	environment.environment=env
	world.add_child(environment)
	var floor_mesh:=BoxMesh.new()
	# A finite studio floor, aligned with the camera's horizontal view, defines
	# a level horizon without changing character scale or projection.
	floor_mesh.size=Vector3(40,0.12,22.0)
	var camera_axis:=Vector3(3.15,0,5.55).normalized()
	var floor:=_mesh(world,floor_mesh,_material(Color("62696b"),0,0.94),camera_axis*6.0+Vector3(0,-0.066,0))
	floor.rotation.y=atan2(camera_axis.x,camera_axis.z)
	floor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var key:=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-58,-35,-8)
	key.light_color=Color("fff1e2")
	key.light_energy=1.05
	key.shadow_enabled=true
	key.shadow_blur=0.48
	key.shadow_bias=0.035
	key.shadow_normal_bias=0.8
	key.directional_shadow_max_distance=8.0
	world.add_child(key)
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-25,130,10)
	fill.light_color=Color("ccddfb")
	fill.light_energy=0.38
	world.add_child(fill)
	var rim:=DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-50,155,-10)
	rim.light_color=Color("f4e9cf")
	rim.light_energy=0.32
	world.add_child(rim)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.85
	world.add_child(camera)
	camera.position=Vector3(3.15,2.15,5.55)
	camera.look_at(Vector3(0,1.05,0))
	camera.current=true

func _node(parent:Node3D,name:String,p:Vector3)->Node3D:
	var node:=Node3D.new()
	node.name=name
	parent.add_child(node)
	node.position=p
	return node

func _mesh(parent:Node3D,shape:Mesh,mat:Material,p:Vector3,sc:Vector3=Vector3.ONE)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=shape
	node.material_override=mat
	parent.add_child(node)
	node.position=p
	node.scale=sc
	return node

func _ball(parent:Node3D,p:Vector3,dimensions:Vector3,mat:Material)->MeshInstance3D:
	var shape:=SphereMesh.new()
	shape.radius=0.5
	shape.height=1.0
	shape.radial_segments=20
	shape.rings=10
	return _mesh(parent,shape,mat,p,dimensions)

func _bar(parent:Node3D,p:Vector3,top:float,bottom:float,length:float,mat:Material)->MeshInstance3D:
	var shape:=CylinderMesh.new()
	shape.top_radius=top
	shape.bottom_radius=bottom
	shape.height=length
	shape.radial_segments=16
	return _mesh(parent,shape,mat,p)

func _ring(parent:Node3D,r:float,width:float,mat:Material,p:Vector3)->MeshInstance3D:
	var shape:=TorusMesh.new()
	shape.inner_radius=r-width
	shape.outer_radius=r
	shape.rings=48
	shape.ring_segments=10
	var node:=_mesh(parent,shape,mat,p)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _build_construct()->void:
	metal=_material(Color("486572"),0.40,0.42)
	seam=_material(Color("263a43"),0.22,0.54)
	bronze=_material(Color("bc9362"),0.43,0.53)
	gem=_material(Color("62d6cb"),0.15,0.28)
	gem.emission_enabled=true
	gem.emission=Color("279b99")
	gem.emission_energy_multiplier=0.8
	construct=_node(world,"EidonOriginal",Vector3(0,BASE_Y,0))
	_ball(construct,Vector3(0,0.025,0),Vector3(0.42,0.24,0.31),seam)
	_ball(construct,Vector3(0,0.065,0.09),Vector3(0.38,0.18,0.23),metal)
	torso=_node(construct,"Torso",Vector3(0,0.105,0))
	_bar(torso,Vector3(0,0.10,0),0.135,0.15,0.18,seam)
	_ball(torso,Vector3(0,0.30,0),Vector3(0.55,0.46,0.34),metal)
	_ball(torso,Vector3(0,0.28,0.125),Vector3(0.45,0.30,0.15),bronze)
	_ball(torso,Vector3(0,0.29,0.205),Vector3(0.145,0.145,0.065),seam)
	_ball(torso,Vector3(0,0.29,0.242),Vector3(0.098,0.098,0.037),gem)
	_bar(torso,Vector3(0,0.52,0),0.074,0.094,0.12,seam)
	head=_node(torso,"Head",Vector3(0,0.55,0))
	_ball(head,Vector3(0,0.14,0),Vector3(0.275,0.30,0.25),metal)
	_ball(head,Vector3(0,0.135,0.108),Vector3(0.23,0.15,0.079),seam)
	_ball(head,Vector3(0,0.148,0.15),Vector3(0.163,0.050,0.033),gem)
	_ball(head,Vector3(0,0.025,0.044),Vector3(0.14,0.077,0.16),bronze)
	for i in range(2):
		var s:float=-1.0 if i==0 else 1.0
		var shoulder:=_node(torso,"Shoulder"+str(i),Vector3(s*0.292,0.385,0))
		upper.append(shoulder)
		_ball(shoulder,Vector3.ZERO,Vector3(0.205,0.174,0.207),bronze)
		_bar(shoulder,Vector3(0,-0.159,0),0.075,0.059,0.265,metal)
		var lower:=_node(shoulder,"Elbow"+str(i),Vector3(0,-0.307,0))
		elbow.append(lower)
		_ball(lower,Vector3.ZERO,Vector3(0.124,0.124,0.124),seam)
		_bar(lower,Vector3(0,-0.135,0),0.059,0.087,0.225,metal)
		_bar(lower,Vector3(0,-0.235,0),0.085,0.074,0.035,bronze)
		_ball(lower,Vector3(0,-0.30,0.02),Vector3(0.113,0.142,0.083),seam)
		var hip:=_node(construct,"Hip"+str(i),Vector3(s*0.144,0,0))
		thigh.append(hip)
		_ball(hip,Vector3.ZERO,Vector3(0.193,0.188,0.19),seam)
		_bar(hip,Vector3(0,-0.215,0),0.115,0.075,0.36,metal)
		_ball(hip,Vector3(0,-0.13,0.048),Vector3(0.193,0.23,0.12),bronze)
		var lower_leg:=_node(hip,"Knee"+str(i),Vector3(0,-L1,0))
		knee.append(lower_leg)
		_ball(lower_leg,Vector3.ZERO,Vector3(0.15,0.15,0.15),seam)
		_ball(lower_leg,Vector3(0,0,0.072),Vector3(0.129,0.127,0.075),bronze)
		_bar(lower_leg,Vector3(0,-0.214,0),0.077,0.105,0.357,metal)
		_bar(lower_leg,Vector3(0,-0.36,0),0.082,0.087,0.058,bronze)
		var foot:=_node(lower_leg,"Ankle"+str(i),Vector3(0,-L2,0))
		ankle.append(foot)
		_ball(foot,Vector3(0,-0.038,0.079),Vector3(0.194,0.108,0.31),metal)
		_ball(foot,Vector3(0,-0.070,0.092),Vector3(0.194,0.047,0.31),seam)

func _build_contact_shadows()->void:
	# Tiny dedicated graphic contacts travel under the actual soles. They are
	# not animation cues: only a readable, fixed studio floor reference.
	var shader:=Shader.new()
	shader.code="""shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, blend_mix;
uniform float amount : hint_range(0.0, 1.0)=1.0;
void fragment() {
	float r=length((UV-vec2(0.5))*2.0);
	float core=1.0-smoothstep(0.46,0.71,r);
	float fringe=1.0-smoothstep(0.7,0.98,r);
	ALBEDO=vec3(0.055,0.065,0.075);
	ALPHA=(core*0.34+fringe*0.18)*amount;
}
"""
	for i in range(2):
		var material:=ShaderMaterial.new()
		material.shader=shader
		var plane:=PlaneMesh.new()
		plane.size=Vector2(0.245,0.355)
		var contact:=_mesh(world,plane,material,Vector3(0,0.002,0))
		contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		foot_contact.append(contact)

func _update_contact_shadows()->void:
	for i in range(2):
		var sole:Vector3=ankle[i].to_global(Vector3(0,-0.093,0.088))
		var amount:=1.0-smoothstep(0.018,0.19,maxf(0.0,sole.y))
		var contact:=foot_contact[i]
		contact.position=Vector3(sole.x,0.002,sole.z)
		contact.rotation.y=construct.rotation.y
		contact.scale=Vector3(maxf(0.01,construct.scale.x),1,maxf(0.01,construct.scale.z))
		contact.visible=amount>0.02 and construct.scale.x>0.06
		(contact.material_override as ShaderMaterial).set_shader_parameter("amount",amount*minf(1.0,construct.scale.x*1.4))

func _build_phenomena()->void:
	energy=_material(Color(0.32,0.86,0.82,0.82),0,0.35)
	energy.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	energy.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	energy.emission_enabled=true
	energy.emission=Color("249f9c")
	energy.emission_energy_multiplier=0.45
	second_energy=energy.duplicate() as StandardMaterial3D
	haze=_material(Color(0.28,0.75,0.84,0.09),0,0.5)
	haze.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	orbit_root=_node(world,"AstralPhenomena",Vector3.ZERO)
	for i in range(3):
		rings.append(_ring(orbit_root,0.58+float(i)*0.095,0.021,energy if i!=1 else second_energy,Vector3(0,0.82,0)))
	floor_ring=_ring(orbit_root,0.67,0.026,energy,Vector3(0,0.025,0))
	var shield_shape:=SphereMesh.new()
	shield_shape.radial_segments=40
	shield_shape.rings=20
	shield_shape.radius=0.5
	shield_shape.height=1.0
	shield=_mesh(orbit_root,shield_shape,haze,Vector3(0,0.97,0),Vector3(1.44,2.18,1.44))
	shield.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(14):
		var m:=_ball(orbit_root,Vector3.ZERO,Vector3(0.046,0.046,0.046),energy)
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dust.append(m)
	glyph=_node(orbit_root,"OrnamentalDial",Vector3(0,0.032,0))
	_ring(glyph,0.65,0.016,second_energy,Vector3.ZERO)
	_ring(glyph,0.54,0.012,energy,Vector3.ZERO)
	for j in range(12):
		var a:=TAU*float(j)/12.0
		var mark:=BoxMesh.new()
		mark.size=Vector3(0.12 if j%3==0 else 0.055,0.012,0.020)
		var m:=_mesh(glyph,mark,second_energy if j%3==0 else energy,Vector3(0.595*cos(a),0.008,0.595*sin(a)))
		m.rotation.y=-a
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		markers.append(m)
	for i in range(2):
		var mat:=second_energy.duplicate() as StandardMaterial3D
		pip_mats.append(mat)
		var shape:=SphereMesh.new()
		shape.radius=0.054
		shape.height=0.108
		shape.radial_segments=14
		shape.rings=8
		var pip:=_mesh(orbit_root,shape,mat,Vector3(0,1.76,0))
		pip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pips.append(pip)

func _foot(i:int,target_y:float,target_z:float)->void:
	# Two-link planar pose of neutral walking/standing only, grounded ankles.
	var dy:=target_y-construct.position.y
	var dz:=target_z
	var distance:=clampf(Vector2(dy,dz).length(),0.05,L1+L2-0.004)
	var base:=atan2(-dz,-dy)
	var alpha:=acos(clampf((L1*L1+distance*distance-L2*L2)/(2.0*L1*distance),-1.0,1.0))
	var b:=PI-acos(clampf((L1*L1+L2*L2-distance*distance)/(2.0*L1*L2),-1.0,1.0))
	thigh[i].rotation=Vector3(base-alpha,0,0)
	knee[i].rotation=Vector3(b,0,0)
	ankle[i].rotation=Vector3(-base+alpha-b,0,0)

func _walk(p:float,extent:float=0.23)->void:
	construct.position.y=BASE_Y-0.065+0.021*cos(TAU*p*2.0)
	for i in range(2):
		var q:=fposmod(p+0.5*float(i),1.0)
		var y:=0.096
		var z:=0.0
		if q<0.58:
			z=lerpf(extent,-extent,q/0.58)
		else:
			var q2:float=(q-0.58)/0.42
			z=lerpf(-extent,extent,smoothstep(0.0,1.0,q2))
			y+=0.095*sin(PI*q2)
		_foot(i,y,z)
		upper[i].rotation.x=sin(TAU*q)*0.25
		elbow[i].rotation.x=-0.18-0.07*cos(TAU*q)
	torso.rotation.z=0.022*sin(TAU*p)
	torso.rotation.y=0.06*sin(TAU*p)

func _base_pose(p:float)->void:
	construct.position=Vector3(0,BASE_Y+0.005*sin(TAU*p),0)
	construct.rotation=Vector3.ZERO
	construct.scale=Vector3.ONE
	torso.rotation=Vector3(0.014*sin(TAU*p),0,0)
	head.rotation=Vector3(0.018*sin(TAU*p),0.026*sin(TAU*p),0)
	for i in range(2):
		var s:float=-1.0 if i==0 else 1.0
		_foot(i,0.096,0.045*s)
		upper[i].rotation=Vector3(-0.04,0,s*0.12)
		elbow[i].rotation=Vector3(-0.13,0,0)
	gem.emission_energy_multiplier=0.75+0.15*sin(TAU*p)
	gem.albedo_color=Color("62d6cb")
	gem.emission=Color("279b99")
	metal.albedo_color=Color("486572")
	bronze.albedo_color=Color("bc9362")
	orbit_root.visible=false
	for r in rings:r.visible=false
	for m in dust:m.visible=false
	shield.visible=false
	floor_ring.visible=false
	floor_ring.scale=Vector3.ONE
	glyph.visible=false
	glyph.scale=Vector3.ONE
	glyph.rotation=Vector3.ZERO
	for pp in pips:pp.visible=false
	for mm in markers:mm.visible=true

func _field(p:float,count:int=14,radius:float=0.65,spread:float=1.45)->void:
	orbit_root.visible=true
	orbit_root.position=Vector3.ZERO
	for i in range(dust.size()):
		var m:=dust[i]
		m.visible=i<count
		var a:=TAU*(p+float(i)/float(dust.size()))
		var y:=0.29+spread*fposmod(float(i)*0.2718+p,1.0)
		m.position=Vector3(cos(a)*radius,y,sin(a)*radius)
		m.scale=Vector3.ONE*0.046*(0.65+0.30*cos(a*2.0))

func _pose(id:String,p:float)->void:
	_base_pose(p)
	var wave:float=0.5-0.5*cos(TAU*p)
	var reveal:float=smoothstep(0.04,0.82,p)
	var fade:float=1.0-reveal
	match id:
		"soul_gather":
			_palette(AQUA,GOLD,0.30+0.65*reveal)
			_field(p,14,0.94-0.48*reveal,1.55)
			glyph.visible=true
			glyph.rotation.y=TAU*0.18*p
			glyph.scale=Vector3.ONE*(0.4+0.6*reveal)
			_show_ring(0,p,0.87,0.95-0.37*reveal)
			_open_arms(0.5*reveal)
			gem.emission_energy_multiplier=0.45+1.2*reveal
		"soul_hold":
			_palette(AQUA,GOLD,0.82)
			_field(p,14,0.45+0.025*sin(TAU*p),1.35)
			_open_arms(0.48+0.04*wave)
			_show_ring(0,p,0.87,0.64)
			_show_ring(1,1.0-p,1.18,0.74)
			glyph.visible=true;glyph.rotation.y=TAU*p
			gem.emission_energy_multiplier=1.15+0.30*wave
		"soul_release":
			_palette(AQUA,GOLD,0.9*fade)
			_field(p,14,0.40+0.62*reveal,1.4)
			_show_ring(0,p,0.93,0.62+0.90*reveal)
			_show_ring(1,p,0.98,0.83+0.55*reveal)
			_open_arms(0.44*fade)
			glyph.visible=true;glyph.scale=Vector3.ONE*(0.9+0.28*reveal)
			gem.emission_energy_multiplier=0.7+0.8*fade
		"seal_bloom":
			_palette(GOLD,PURPLE,0.28+0.65*reveal)
			_field(p,8,0.60,0.95)
			glyph.visible=true
			glyph.scale=Vector3.ONE*(0.30+1.03*reveal)
			glyph.rotation.y=TAU*0.35*reveal
			_show_ring(1,p,0.20+0.60*reveal,0.5+0.42*reveal)
			_show_ring(0,p,0.08+0.58*reveal,0.6+0.45*reveal)
			gem.emission_energy_multiplier=0.65+0.55*reveal
		"shield_appear":
			_palette(AQUA,Color("68b4fa"),0.30+0.60*reveal)
			_field(p,10,0.59+0.13*reveal,1.55)
			_shield(0.44+0.56*reveal,0.13*reveal)
			_show_ring(0,p,0.18+0.55*reveal,0.50+0.46*reveal)
			_show_ring(1,p,1.62-0.46*reveal,0.50+0.45*reveal)
			glyph.visible=true;glyph.scale=Vector3.ONE*(0.55+0.45*reveal)
		"shield_hold":
			_palette(AQUA,Color("68b4fa"),0.76)
			_field(p,10,0.72,1.52)
			_shield(1.0+0.015*sin(TAU*p),0.12+0.018*wave)
			_show_ring(0,p,0.29,0.98)
			_show_ring(1,1.0-p,0.96,0.96)
			_show_ring(2,p,1.52,0.91)
			glyph.visible=true;glyph.rotation.y=TAU*p
			_status_pips(1.0,1.0,AQUA,0.1*wave)
		"shield_dissolve":
			_palette(AQUA,Color("68b4fa"),0.84*fade)
			_field(p,10,0.70+0.22*reveal,1.66)
			_shield(1.0+0.12*reveal,0.13*fade)
			_show_ring(0,p,0.29+1.15*reveal,0.99+0.12*reveal)
			_show_ring(1,p,1.04+0.56*reveal,0.95)
			glyph.visible=true;glyph.scale=Vector3.ONE*(1.0-0.25*reveal)
		"guard_confirm":
			# An abstract charge-indicator acknowledgement: no contact or motion sequence.
			_palette(AQUA,GOLD,0.29+0.7*wave)
			_field(p,6,0.42+0.12*wave,1.08)
			_status_pips(1.0,1.0-0.82*reveal,AQUA,0.22*wave)
			_show_ring(0,p,1.27,0.48+0.36*wave)
			gem.emission_energy_multiplier=0.65+0.9*wave
		"guard_depleted":
			_palette(DUSK,Color("e2bc84"),0.12+0.55*fade)
			_field(p,6,0.55+0.2*reveal,0.9)
			_status_pips(0.13,0.13,DUSK,0.0)
			_show_ring(0,p,0.90-0.64*reveal,0.8)
			gem.albedo_color=AQUA.lerp(DUSK,reveal)
			gem.emission_energy_multiplier=0.2+0.55*fade
		"guard_recharge":
			_palette(MINT,GOLD,0.37+0.52*reveal)
			_field(p,14,0.60,1.6)
			_status_pips(smoothstep(0.0,0.52,p),smoothstep(0.48,1.0,p),MINT,0.15*wave)
			glyph.visible=true;glyph.rotation.y=TAU*p
			_show_ring(0,p,0.18+1.35*reveal,0.69+0.12*wave)
			gem.emission_energy_multiplier=0.35+0.95*reveal
		"time_enter":
			_palette(PURPLE,Color("7fc5f1"),0.28+0.62*reveal)
			_field(p,14,0.87-0.2*reveal,1.62)
			glyph.visible=true;glyph.rotation.y=TAU*0.45*reveal
			glyph.scale=Vector3.ONE*(0.60+0.54*reveal)
			_show_ring(0,p,0.45+0.51*reveal,0.78+0.16*reveal)
			_show_ring(1,p,1.45-0.37*reveal,1.0)
			_tint_core(PURPLE,1.0)
		"time_hold":
			_palette(PURPLE,Color("7fc5f1"),0.82)
			_field(p,14,0.69,1.64)
			glyph.visible=true;glyph.rotation.y=-TAU*p
			_show_ring(0,p,0.46,0.98)
			_show_ring(1,1.0-p,1.35,1.03)
			_tint_core(PURPLE,1.1+0.17*wave)
		"time_frozen":
			# Hold the pose exactly. Only the fictional ambient motes shimmer.
			_base_pose(0.22)
			_palette(Color("becef8"),PURPLE,0.79)
			_field(0.35,12,0.75,1.58)
			for i in range(dust.size()):
				dust[i].scale=Vector3.ONE*0.046*(0.53+0.25*sin(TAU*p+float(i)*0.71))
			glyph.visible=true;glyph.rotation.y=0.18
			_shield(1.03,0.045+0.022*wave)
			_show_ring(0,0.28,0.54,1.05)
			_show_ring(1,0.62,1.37,0.99)
			_tint_core(Color("becef8"),0.8+0.25*wave)
		"time_exit":
			_palette(PURPLE,Color("7fc5f1"),0.84*fade)
			_field(p,14,0.70+0.22*reveal,1.62)
			glyph.visible=true;glyph.rotation.y=TAU*0.65*reveal
			glyph.scale=Vector3.ONE*(1.12-0.38*reveal)
			_show_ring(0,p,0.90-0.70*reveal,1.0+0.14*reveal)
			_show_ring(1,p,1.30+0.27*reveal,1.03)
			_tint_core(PURPLE.lerp(AQUA,reveal),0.65+0.35*fade)
		"light_reaction":
			_palette(GOLD,AQUA,0.25+0.62*wave)
			_field(p,10,0.54,1.36)
			_show_ring(0,p,1.35,0.52+0.39*wave)
			_tint_core(AQUA.lerp(GOLD,wave),0.65+1.4*wave)
		"soul_fade":
			_palette(GOLD,DUSK,0.86*fade)
			_field(p,14,0.46+0.42*reveal,1.6)
			_show_ring(0,p,1.34,0.62+0.43*reveal)
			_show_ring(1,p,0.65,0.72+0.22*reveal)
			_tint_core(AQUA.lerp(DUSK,reveal),0.18+0.95*fade)
			metal.albedo_color=Color("486572").lerp(Color("394952"),reveal)
			bronze.albedo_color=Color("bc9362").lerp(Color("837a69"),reveal)
		"soul_restore":
			_palette(MINT,GOLD,0.25+0.65*reveal)
			_field(p,14,0.90-0.38*reveal,1.55)
			_show_ring(0,p,0.20+1.10*reveal,0.84)
			_show_ring(1,p,1.43,0.74+0.12*reveal)
			glyph.visible=true;glyph.rotation.y=TAU*reveal
			_tint_core(DUSK.lerp(AQUA,reveal),0.22+1.0*reveal)
			metal.albedo_color=Color("394952").lerp(Color("486572"),reveal)
			bronze.albedo_color=Color("837a69").lerp(Color("bc9362"),reveal)

func _palette(primary:Color,secondary:Color,opacity:float)->void:
	var alpha:=clampf(opacity,0.0,1.0)
	energy.albedo_color=Color(primary.r,primary.g,primary.b,alpha)
	energy.emission=primary
	energy.emission_energy_multiplier=0.23
	second_energy.albedo_color=Color(secondary.r,secondary.g,secondary.b,alpha)
	second_energy.emission=secondary
	second_energy.emission_energy_multiplier=0.23
	orbit_root.visible=true

func _open_arms(amount:float)->void:
	for i in range(2):
		upper[i].rotation.z=(-1.0 if i==0 else 1.0)*(0.12+0.45*amount)
		elbow[i].rotation.x=-0.13-0.17*amount

func _show_ring(index:int,p:float,y:float,scale_value:float)->void:
	rings[index].visible=true
	ribbons(index,p,y,scale_value)

func _tint_core(color:Color,power:float)->void:
	gem.albedo_color=color
	gem.emission=color
	gem.emission_energy_multiplier=power

func _shield(scale_value:float,opacity:float)->void:
	shield.visible=opacity>0.002
	shield.scale=Vector3(1.44,2.18,1.44)*scale_value
	haze.albedo_color=Color(0.40,0.82,0.92,opacity)

func _status_pips(a:float,b:float,col:Color,bump:float)->void:
	for i in range(2):
		var level:float=a if i==0 else b
		var mat:=pip_mats[i]
		var c:=DUSK.lerp(col,clampf(level,0.0,1.0))
		mat.albedo_color=Color(c.r,c.g,c.b,0.35+0.63*clampf(level,0.0,1.0))
		mat.emission=c
		mat.emission_energy_multiplier=0.1+level*0.5
		pips[i].visible=true
		pips[i].position=Vector3(-0.235+float(i)*0.47,2.08,0.04)
		pips[i].scale=Vector3.ONE*(0.78+0.26*level+bump)

func ribbons(index:int,p:float,y:float,scale_value:float)->void:
	var a:=TAU*(p+0.23*float(index))
	rings[index].position=Vector3(0,y,0)
	rings[index].rotation=Vector3(index*0.28+0.10*sin(a),a,0.12*cos(a))
	rings[index].scale=Vector3.ONE*scale_value
