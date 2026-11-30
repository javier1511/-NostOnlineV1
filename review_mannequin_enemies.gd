extends SceneTree
## Original non-contact enemy mannequin studio. This isolated preview never
## changes a game scene or copies a third-party character/animation.

const FPS := 15
const L1 := 0.43
const L2 := 0.43
const BASE_Y := 0.94
const STATES := [
	["reposo", 2.4],
	["ronda", 1.6],
	["giro", 3.2],
	["observacion", 2.8],
	["suspension", 2.8],
	["aparicion", 2.8],
	["aura", 2.4],
	["barrera_astral", 2.8],
	["recomposicion", 2.4],
	["desmaterializacion", 2.8],
	["presencia", 3.2],
	["retorno", 2.8],
]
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
	out_dir=ProjectSettings.globalize_path("res://design/animation-lab/mannequin-delivery/enemies/_frames")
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
		print("ENEMY PREVIEW ",id," ",frames," frames")
	print("MANNEQUIN ENEMY RENDER PASS | ",count," frames")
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
	haze=_material(Color(0.28,0.75,0.84,0.09),0,0.5)
	haze.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	orbit_root=_node(world,"AstralPhenomena",Vector3.ZERO)
	for i in range(3):
		rings.append(_ring(orbit_root,0.58+float(i)*0.095,0.021,energy,Vector3(0,0.82,0)))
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
	orbit_root.visible=false
	for r in rings:r.visible=false
	for m in dust:m.visible=false
	shield.visible=false
	floor_ring.visible=false
	floor_ring.scale=Vector3.ONE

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
	match id:
		"reposo":
			pass
		"ronda":
			_walk(p)
		"giro":
			construct.rotation.y=TAU*p
			_walk(fposmod(p*4.0,1.0),0.06)
		"observacion":
			head.rotation.y=0.62*sin(TAU*p)
			head.rotation.x=0.075*cos(TAU*p*2.0)
			torso.rotation.y=0.1*sin(TAU*p)
			gem.emission_energy_multiplier=0.95+0.32*sin(TAU*p*2.0)
		"suspension":
			construct.position.y=BASE_Y+0.33+0.105*sin(TAU*p)
			for i in range(2):
				_foot(i,construct.position.y-0.69,0.08*(-1.0 if i==0 else 1.0))
				upper[i].rotation.z=(-1.0 if i==0 else 1.0)*(0.22+0.04*sin(TAU*p))
			_field(p,8,0.43,1.62)
		"aparicion":
			var reveal:=smoothstep(0.05,0.72,p)
			construct.scale=Vector3.ONE*(0.02+0.98*reveal)
			construct.position.y=BASE_Y*(0.02+0.98*reveal)
			_field(p,14,0.76*(1.0-reveal)+0.15,1.8*maxf(0.1,reveal))
			floor_ring.visible=true
			floor_ring.scale=Vector3.ONE*(0.35+0.85*sin(PI*p))
			gem.emission_energy_multiplier=1.4-0.7*reveal
		"aura":
			var intensity:=0.5+0.5*sin(TAU*p-PI/2.0)
			for i in range(2):
				upper[i].rotation.z=(-1.0 if i==0 else 1.0)*(0.16+0.20*intensity)
				elbow[i].rotation.x=-0.14-0.1*intensity
			_field(p,12,0.34+0.26*intensity,1.55)
			floor_ring.visible=true
			rings[0].visible=true; ribbons(0,p,0.22,0.45+0.27*intensity)
			gem.emission_energy_multiplier=0.7+1.1*intensity
		"barrera_astral":
			_field(p,10,0.7,1.65)
			shield.visible=true
			shield.scale=Vector3(1.44,2.18,1.44)*(0.98+0.02*sin(TAU*p))
			for i in range(3):
				rings[i].visible=true
				ribbons(i,p,0.27+float(i)*0.68,0.97)
			floor_ring.visible=true
			gem.emission_energy_multiplier=0.9+0.20*sin(TAU*p)
		"recomposicion":
			var pulse:=sin(PI*p)
			construct.scale=Vector3(1.0-0.035*pulse,1.0-0.10*pulse,1.0-0.035*pulse)
			construct.position.y=BASE_Y*construct.scale.y
			torso.rotation.y=0.11*sin(TAU*p)
			_field(p,10,0.40+0.30*pulse,1.3)
			gem.emission_energy_multiplier=1.6*pulse+0.7
		"desmaterializacion":
			var restore:=1.0-smoothstep(0.14,0.86,p)
			construct.scale=Vector3.ONE*(0.015+0.985*restore)
			construct.position.y=BASE_Y*construct.scale.y
			_field(p,14,0.22+0.64*(1.0-restore),1.7)
			floor_ring.visible=true
			floor_ring.scale=Vector3.ONE*(1.1-0.85*p)
		"presencia":
			torso.rotation.x=0.04*sin(TAU*p)
			head.rotation.y=0.14*sin(TAU*p)
			_field(p,10,0.61,1.68)
			for i in range(2):
				rings[i].visible=true
				ribbons(i,p,0.26+1.13*float(i),0.82+0.04*sin(TAU*p))
			gem.emission_energy_multiplier=1.0+0.25*sin(TAU*p*2.0)
		"retorno":
			var cycle:=absf(cos(PI*p))
			var amount:=smoothstep(0.0,0.73,cycle)
			construct.scale=Vector3.ONE*(0.025+0.975*amount)
			construct.position.y=BASE_Y*construct.scale.y
			_field(p,14,0.28+0.48*(1.0-amount),1.48)
			floor_ring.visible=true
			floor_ring.scale=Vector3.ONE*(0.43+0.54*cycle)
			gem.emission_energy_multiplier=0.75+1.1*(1.0-amount)

func ribbons(index:int,p:float,y:float,scale_value:float)->void:
	var a:=TAU*(p+0.23*float(index))
	rings[index].position=Vector3(0,y,0)
	rings[index].rotation=Vector3(index*0.28+0.10*sin(a),a,0.12*cos(a))
	rings[index].scale=Vector3.ONE*scale_value
