extends RefCounted
## Original sculpted volumetric creatures of NostOnline's training bestiary.
## Geometry only: existing target dictionaries, labels, simulation, collision,
## resource rules and sprite artwork remain untouched, and the view may switch
## between either representation. Each model consists of at most three opaque
## material surfaces with authored vertex colors.
const DEMO = preload("res://demo_monsters.gd")
const SURFACE = preload("res://bestiary_surface_v3.gdshader")
const MESHY_BESTIARY = preload("res://meshy_bestiary_v7.gd")
# Zero-based IDs of imported Meshy replacements that have passed skin,
# locomotion and actual rendered-pose review. Other creatures retain V3.
const MESHY_APPROVED := [0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17]

class Builder extends RefCounted:
	var pieces: Dictionary = {}
	var batches: Dictionary = {}
	var shared: Dictionary = {}
	var refined:=true
	func _init(use_refined:=true) -> void:
		refined=use_refined
		var sphere := SphereMesh.new()
		sphere.radius=0.5
		sphere.height=1.0
		sphere.radial_segments=20 if refined else 12
		sphere.rings=10 if refined else 6
		pieces["ball"]=sphere
		var box:=BoxMesh.new()
		box.size=Vector3.ONE
		pieces["box"]=_rounded_box() if refined else box
		pieces["rod"]=_turned(0.5,0.5,18) if refined else _cylinder(0.5,0.5,10)
		pieces["taper"]=_turned(0.28,0.5,14) if refined else _cylinder(0.28,0.5,9)
		pieces["oct"]=_turned(0.5,0.5,12) if refined else _cylinder(0.5,0.5,8)
		pieces["cone"]=_turned(0.045,0.5,12) if refined else _cylinder(0.0,0.5,8)
		pieces["gem"]=_jewel(8) if refined else _crystal(6)
		pieces["rock"]=_organic(false) if refined else _crystal(5)
		pieces["leaf"]=_organic(true) if refined else _crystal(4)
		var torus:=TorusMesh.new()
		torus.inner_radius=0.37
		torus.outer_radius=0.5
		torus.rings=28 if refined else 20
		torus.ring_segments=8 if refined else 6
		pieces["ring"]=torus
		for family in ["matte","metal","glow"]:
			if refined:
				var finish:=ShaderMaterial.new()
				finish.shader=SURFACE
				finish.set_shader_parameter("surface_family",["matte","metal","glow"].find(family))
				finish.resource_name="Bestiario V3 · "+family
				shared[family]=finish
				continue
			var m:=StandardMaterial3D.new()
			m.vertex_color_use_as_albedo=true
			m.vertex_color_is_srgb=true
			m.roughness=0.87 if family=="matte" else (0.48 if family=="metal" else 0.45)
			m.metallic=0.30 if family=="metal" else 0.0
			if family=="glow":
				m.emission_enabled=true
				m.emission=Color("9fc6ca")
				m.emission_energy_multiplier=0.23
			shared[family]=m

	func _rounded_box()->ArrayMesh:
		# A rounded cuboid retains its nominal extents and core facets, but
		# smoothly curved bevels catch the real scene light along every edge.
		var source:=BoxMesh.new()
		source.size=Vector3.ONE
		source.subdivide_width=5;source.subdivide_height=5;source.subdivide_depth=5
		var array:=source.surface_get_arrays(0)
		var v:PackedVector3Array=array[Mesh.ARRAY_VERTEX]
		var n:PackedVector3Array=array[Mesh.ARRAY_NORMAL]
		var radius:=0.13
		var bound:=Vector3.ONE*(0.5-radius)
		for i in range(v.size()):
			var inner:=v[i].clamp(-bound,bound)
			var direction:Vector3=(v[i]-inner).normalized()
			v[i]=inner+direction*radius;n[i]=direction
		return _geometry(v,n,array[Mesh.ARRAY_INDEX])

	func _organic(petal:bool)->ArrayMesh:
		# True smooth volumes instead of pointed proxy octahedra. The rock is a
		# slightly irregular superellipsoid; the petal has a curved, tapered rib.
		var source:=SphereMesh.new()
		source.radius=0.5;source.height=1.0
		source.radial_segments=16 if petal else 18;source.rings=8 if petal else 9
		var array:=source.surface_get_arrays(0)
		var v:PackedVector3Array=array[Mesh.ARRAY_VERTEX]
		var n:PackedVector3Array=array[Mesh.ARRAY_NORMAL]
		for i in range(v.size()):
			var p:=v[i]
			if petal:
				p.x*=0.92+0.20*p.y
				p.z=p.z*0.76+0.10*(1.0-4.0*p.y*p.y)+0.11*p.y
				v[i]=p
				n[i]=Vector3(n[i].x,n[i].y,n[i].z*1.18).normalized()
			else:
				var q:=Vector3(signf(p.x)*pow(absf(p.x)*2.0,0.72),signf(p.y)*pow(absf(p.y)*2.0,0.72),signf(p.z)*pow(absf(p.z)*2.0,0.72))*0.5
				var variation:=0.95+0.045*sin(p.x*19.0+p.z*8.0)*cos(p.y*14.0-p.z*9.0)
				v[i]=q*variation
				n[i]=Vector3(signf(q.x)*pow(absf(q.x)*2.0,1.78),signf(q.y)*pow(absf(q.y)*2.0,1.78),signf(q.z)*pow(absf(q.z)*2.0,1.78)).normalized()
		return _geometry(v,n,array[Mesh.ARRAY_INDEX])

	func _turned(top:float,bottom:float,sides:int)->ArrayMesh:
		# Six-ring lathed profile with softened terminal collars. Rounded
		# junctions are actual geometry, so cast shadows and silhouettes agree.
		var ys:=[-0.5,-0.465,-0.40,0.40,0.465,0.5]
		var radii:=[bottom*0.82,bottom*0.96,bottom,top,top*0.96,top*0.82]
		var v:=PackedVector3Array();var n:=PackedVector3Array();var tri:=PackedInt32Array()
		for ring in range(ys.size()):
			var before:=maxi(0,ring-1);var after:=mini(ys.size()-1,ring+1)
			var slope:float=(radii[after]-radii[before])/(ys[after]-ys[before])
			for k in range(sides):
				var a:=TAU*float(k)/sides
				var radial:=Vector3(cos(a),0,sin(a))
				v.append(radial*float(radii[ring])+Vector3.UP*float(ys[ring]))
				n.append(Vector3(radial.x,-slope,radial.z).normalized())
		for ring in range(ys.size()-1):
			for k in range(sides):
				var a:=ring*sides+k;var b:=ring*sides+(k+1)%sides
				var c:=b+sides;var d:=a+sides
				tri.append_array(PackedInt32Array([a,b,c,a,c,d]))
		for cap in [0,ys.size()-1]:
			var center:=v.size();v.append(Vector3.UP*float(ys[cap]));n.append(Vector3.DOWN if cap==0 else Vector3.UP)
			var start:=v.size()
			for k in range(sides):
				v.append(v[cap*sides+k]);n.append(Vector3.DOWN if cap==0 else Vector3.UP)
			for k in range(sides):
				var b:=start+k;var c:=start+(k+1)%sides
				tri.append_array(PackedInt32Array([center,c,b] if cap==0 else [center,b,c]))
		return _geometry(v,n,tri)

	func _jewel(sides:int)->ArrayMesh:
		# Retain the faceted crystal identity while beveling the tip shoulders.
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(-1)
		var ys:=[-0.50,-0.39,-0.20,0.20,0.40,0.50]
		var radius:=[0.075,0.31,0.43,0.50,0.28,0.075]
		var points:Array[Vector3]=[]
		for j in range(ys.size()):
			for k in range(sides):
				var a:=TAU*k/sides
				points.append(Vector3(cos(a)*radius[j],ys[j],sin(a)*radius[j]))
		for j in range(ys.size()-1):
			for k in range(sides):
				var a:=j*sides+k;var b:=j*sides+(k+1)%sides
				for i in [a,b,b+sides,a,b+sides,a+sides]:st.add_vertex(points[i])
		for j in [0,ys.size()-1]:
			for k in range(sides):
				var a:int=int(j)*sides+k;var b:int=int(j)*sides+(k+1)%sides
				for p in ([Vector3.UP*ys[j],points[b],points[a]] if j==0 else [Vector3.UP*ys[j],points[a],points[b]]):st.add_vertex(p)
		st.generate_normals()
		return st.commit()

	func _geometry(v:PackedVector3Array,n:PackedVector3Array,indices:PackedInt32Array)->ArrayMesh:
		var array:=[];array.resize(Mesh.ARRAY_MAX)
		array[Mesh.ARRAY_VERTEX]=v;array[Mesh.ARRAY_NORMAL]=n;array[Mesh.ARRAY_INDEX]=indices
		var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,array)
		return mesh
	func _cylinder(top:float,bottom:float,sides:int)->CylinderMesh:
		var m:=CylinderMesh.new()
		m.top_radius=top
		m.bottom_radius=bottom
		m.height=1.0
		m.radial_segments=sides
		m.rings=0
		return m
	func _crystal(sides:int)->ArrayMesh:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		var rings: Array[Vector3]=[]
		for ring in [-0.21,0.18]:
			for i in range(sides):
				var a:=TAU*i/sides
				var radius:=0.40 if ring<0 else 0.5
				rings.append(Vector3(cos(a)*radius,ring,sin(a)*radius))
		for i in range(sides):
			var j:=(i+1)%sides
			for tri in [[Vector3.DOWN*0.5,rings[i],rings[j]],[rings[i],rings[i+sides],rings[j+sides]],[rings[i],rings[j+sides],rings[j]],[rings[i+sides],Vector3.UP*0.5,rings[j+sides]]]:
				for vertex in tri:st.add_vertex(vertex)
		st.generate_normals()
		return st.commit()
	func part(kind:String,tint:Color,p:Vector3,size:Vector3,rot:=Vector3.ZERO,family:="matte")->void:
		_append(kind,tint,Transform3D(Basis.from_euler(rot)*Basis.from_scale(size),p),family)
	func span(kind:String,tint:Color,a:Vector3,b:Vector3,width:float,depth:float=0.0,family:="matte")->void:
		var d:=b-a
		if d.length()<0.0001:return
		var basis:=Basis(Quaternion(Vector3.UP,d.normalized()))*Basis.from_scale(Vector3(width,d.length(),width if depth==0.0 else depth))
		_append(kind,tint,Transform3D(basis,(a+b)*0.5),family)
	func _append(kind:String,tint:Color,t:Transform3D,family:String)->void:
		if not batches.has(family):
			batches[family]={"v":PackedVector3Array(),"n":PackedVector3Array(),"c":PackedColorArray(),"tri":PackedInt32Array()}
		var data:Dictionary=batches[family]
		var arrays:Array=pieces[kind].surface_get_arrays(0)
		var v:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var tris:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var offset:int=data.v.size()
		var norm_basis:=t.basis.inverse().transposed()
		for i in range(v.size()):
			data.v.append(t*v[i])
			data.n.append((norm_basis*normals[i]).normalized())
			# Gentle pigment shading follows the surface itself, never the
			# camera. This retains each named species' original palette.
			var pigment:=tint
			if refined:
				var blend:=clampf((v[i].y+0.5)*0.15+0.035*sin(v[i].x*17.0+v[i].z*9.0),0.0,0.18)
				pigment=tint.darkened(0.055).lerp(tint.lightened(0.12),blend*3.0)
			data.c.append(pigment)
		if tris.is_empty():
			for i in range(v.size()):data.tri.append(offset+i)
		else:
			for i in tris:data.tri.append(offset+i)
		batches[family]=data
	func finish(name:String)->MeshInstance3D:
		var mesh:=ArrayMesh.new()
		for family in batches:
			var d:Dictionary=batches[family]
			var array:=[];array.resize(Mesh.ARRAY_MAX)
			array[Mesh.ARRAY_VERTEX]=d.v
			array[Mesh.ARRAY_NORMAL]=d.n
			array[Mesh.ARRAY_COLOR]=d.c
			array[Mesh.ARRAY_INDEX]=d.tri
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,array)
			mesh.surface_set_material(mesh.get_surface_count()-1,shared[family])
		batches.clear()
		var visual:=MeshInstance3D.new()
		visual.name=name
		visual.mesh=mesh
		visual.set_meta("preserve_arcade_material",true)
		if refined:visual.set_meta("bestiary_surface_version",3)
		return visual

	func eye_pair(c:Color,y:float,z:float,separation:float,scale_value:float)->void:
		for side in [-1.0,1.0]:
			part("ball",Color("23383d"),Vector3(side*separation,y,z),Vector3.ONE*scale_value*1.43)
			part("ball",c,Vector3(side*separation,y,z+scale_value*0.43),Vector3.ONE*scale_value,Vector3.ZERO,"glow")
			if refined:
				part("ball",c.lightened(0.55),Vector3(side*separation-side*scale_value*0.10,y+scale_value*0.18,z+scale_value*0.84),Vector3.ONE*scale_value*0.28,Vector3.ZERO,"glow")

	func insect(core:Color,shell:Color,light:Color,mode:int)->void:
		# 0/1/4/10/14: differently proportioned fantasy arthropod silhouettes.
		var flying:=mode in [0,14]
		var tall:=mode in [1,10]
		var belly_y:=0.61 if flying else (0.65 if tall else 0.33)
		var width:=0.38 if mode==4 else (0.22 if tall else 0.27)
		var front:=0.18 if mode!=14 else 0.22
		part("ball",shell,Vector3(0,belly_y,-0.13),Vector3(width*1.5,0.30 if not tall else 0.22,0.61))
		part("ball",core,Vector3(0,belly_y+0.09,0.03),Vector3(width,0.28,0.38),Vector3.ZERO,"metal" if mode==4 else "matte")
		part("ball",core,Vector3(0,belly_y+0.14,front),Vector3(width*0.88,0.22,0.24))
		eye_pair(light,belly_y+0.17,front+0.10,width*0.23,0.045)
		if refined:
			# Overlapping chitin panels make the family read as real volumes.
			# The abdomen retains its rounded organic silhouette.
			for j in range(4):
				var z:float=-0.36+j*0.13
				var spread:=sin(PI*(float(j)+0.55)/4.6)
				part("rock",shell.lightened(0.075+0.045*(j%2)),Vector3(0,belly_y+0.10,z),Vector3(width*(0.65+0.78*spread),0.13 if tall else 0.17,0.18),Vector3(-0.18+0.12*j,0,0),"metal" if mode==4 else "matte")
			for side in [-1.0,1.0]:
				span("taper",shell.lightened(0.13),Vector3(side*width*0.18,belly_y+0.13,front+0.025),Vector3(side*width*0.36,belly_y+0.18,front+0.065),0.045)
		for side in [-1.0,1.0]:
			for k in range(3):
				var z:float=-0.23+k*0.16
				var a:=Vector3(side*width*0.43,belly_y,z)
				var b:=Vector3(side*(width+0.11),belly_y-0.06+(0.03 if k==1 else 0.0),z-0.07)
				var c:=Vector3(side*(width+0.18),0.22 if flying else 0.06,z+(k-1)*0.10)
				span("taper",core,a,b,0.085 if mode==4 else 0.055)
				part("ball",shell,b,Vector3.ONE*(0.080 if mode==4 else 0.05))
				span("taper",shell,b,c,0.068 if mode==4 else 0.042)
				if refined:
					part("ball",core.lightened(0.14),b,Vector3.ONE*(0.074 if mode==4 else 0.046),Vector3.ZERO,"metal" if mode==4 else "matte")
					part("ball",shell.darkened(0.14),c+Vector3.UP*0.012,Vector3(0.075 if mode==4 else 0.048,0.045,0.10 if mode==4 else 0.065))
			span("taper",shell,Vector3(side*0.07,belly_y+0.24,front),Vector3(side*0.15,0.96,front+0.08),0.032)
			if refined:
				part("ball",light,Vector3(side*0.15,0.945,front+0.08),Vector3.ONE*0.046,Vector3.ZERO,"glow" if flying else "matte")
		if flying:
			for side in [-1.0,1.0]:
				for j in range(2):
					var tip:=Vector3(side*(0.57 if mode==0 else 0.45),0.92-0.16*j,-0.35+0.32*j)
					span("leaf",light.lightened(0.14),Vector3(side*0.075,belly_y+0.1,-0.01),tip,0.25,0.025,"metal")
					span("taper",core,Vector3(side*0.075,belly_y+0.1,-0.01),tip,0.025)
					if refined:
						var root:=Vector3(side*0.075,belly_y+0.1,-0.01)
						var joint:=root.lerp(tip,0.50)
						span("rod",shell.lightened(0.14),joint,joint.lerp(tip,0.56)+Vector3(0,0.07,-0.09),0.012)
						span("rod",shell.lightened(0.16),joint,joint.lerp(tip,0.62)+Vector3(0,-0.065,0.08),0.012)
			if mode==14:
				for j in range(3):part("ring",light,Vector3(0,belly_y,-0.07-0.15*j),Vector3(0.36-j*0.042,0.12,0.36-j*0.042),Vector3(PI/2,0,0),"metal")
		elif mode==4:
			for side in [-1.0,1.0]:
				part("rock",shell.lightened(0.08),Vector3(side*0.13,belly_y+0.11,-0.22),Vector3(0.31,0.41,0.49),Vector3(PI/2,side*0.2,0),"metal")
				part("gem",light,Vector3(side*0.20,belly_y+0.08,-0.1),Vector3(0.035,0.16,0.035),Vector3(0,0,side*0.8),"glow")
		elif mode==10:
			for side in [-1.0,1.0]:
				span("leaf",shell,Vector3(side*0.06,belly_y,-0.05),Vector3(side*0.25,0.38,-0.43),0.20,0.04)
				if refined:span("rod",light.darkened(0.20),Vector3(side*0.065,belly_y+0.015,-0.04),Vector3(side*0.25,0.40,-0.43),0.023)
		elif mode==1:
			part("gem",light,Vector3(0,belly_y+0.27,-0.12),Vector3(0.13,0.27,0.13),Vector3.ZERO,"glow")

	func bulb(wood:Color,leaf:Color,accent:Color,mode:int)->void:
		# Plant spirits: squat walking sprout, mushroom, or branching tall form.
		if mode==8:
			part("ball",wood,Vector3(0,0.38,0),Vector3(0.28,0.58,0.32))
			part("ball",leaf,Vector3(0,0.72,0),Vector3(0.87,0.35,0.81))
			part("ball",wood.lightened(0.08),Vector3(0,0.61,0),Vector3(0.66,0.13,0.64))
			for i in range(7):
				var a:=TAU*i/7.0
				part("ball",accent,Vector3(cos(a)*0.29,0.84,sin(a)*0.28),Vector3(0.11,0.048,0.10),Vector3.ZERO,"glow")
			eye_pair(accent,0.42,0.15,0.076,0.055)
			if refined:
				# The mushroom cap has a rounded layered rim and a scalloped
				# underside rather than a single flat ellipsoid.
				part("ring",leaf.lightened(0.20),Vector3(0,0.65,0),Vector3(0.68,0.065,0.64))
				for j in range(10):
					var a:=TAU*(j+0.4)/10.0
					var radial:=Vector3(cos(a),0,sin(a))
					span("leaf",wood.lightened(0.16),Vector3(0,0.608,0),radial*0.30+Vector3.UP*0.596,0.045,0.022)
					part("ball",accent.darkened(0.25),radial*0.18+Vector3.UP*(0.86+0.015*(j%2)),Vector3(0.068,0.028,0.067))
		else:
			var top:=0.81 if mode==15 else 0.50
			part("taper",wood,Vector3(0,top*0.52,0),Vector3(0.34,top*0.94,0.37))
			part("ball",wood.lightened(0.10),Vector3(0,top*0.80,0.03),Vector3(0.43,0.30,0.36))
			eye_pair(accent,top*0.9,0.20,0.11,0.06)
			for i in range(7):
				var a:=TAU*i/7.0
				var v:=Vector3(cos(a),0,sin(a))
				span("leaf",leaf if i%2==0 else leaf.lightened(0.15),Vector3(0,top*0.91,0),v*(0.32 if mode==15 else 0.45)+Vector3.UP*(0.87+0.09*(i%2)),0.23,0.05)
				if refined:
					var end:=v*(0.32 if mode==15 else 0.45)+Vector3.UP*(0.87+0.09*(i%2))
					span("rod",leaf.lightened(0.34),Vector3(0,top*0.91+0.019,0),end+Vector3.UP*0.012,0.014)
				if mode==15:
					part("ball",accent.darkened(0.13),v*0.28+Vector3.UP*0.88,Vector3(0.18,0.08,0.18))
			for side in [-1.0,1.0]:
				var base:=Vector3(side*0.13,top*0.56,0)
				var tip:=Vector3(side*0.39,top*0.79,0.1)
				span("taper",wood,base,tip,0.15)
				span("leaf",leaf,tip,tip+Vector3(side*0.14,0.12,0.16),0.18,0.055)
				if refined:
					part("rock",wood.lightened(0.16),base,Vector3(0.13,0.15,0.14))
					span("leaf",leaf.darkened(0.07),tip,tip+Vector3(side*0.13,0.18,-0.12),0.12,0.04)
			if refined:
				for i in range(5):
					var a:=TAU*i/5.0
					var radial:=Vector3(cos(a),0,sin(a))
					span("taper",wood.darkened(0.16),radial*0.12+Vector3.UP*0.19,radial*0.145+Vector3.UP*(top*0.58),0.035)
		for i in range(4):
			var a:=TAU*i/4.0+0.50
			var v:=Vector3(cos(a),0,sin(a))
			span("taper",wood,Vector3(0,0.23,0),v*0.32+Vector3.UP*0.035,0.17)
			part("gem",leaf,v*0.30+Vector3.UP*0.06,Vector3(0.18,0.12,0.24))
			if refined:part("ball",wood.lightened(0.10),v*0.27+Vector3.UP*0.075,Vector3(0.12,0.12,0.16))

	func spirit(core:Color,light:Color,mode:int)->void:
		# 3 ember, 6 resin sylph, 13 tide echo. Floating, non-human volumes.
		part("gem",core,Vector3(0,0.53,0),Vector3(0.39,0.68,0.35),Vector3(0,PI/7,0))
		part("gem",light,Vector3(0,0.63,0.16),Vector3(0.20,0.37,0.15),Vector3.ZERO,"glow")
		part("ball",light,Vector3(0,0.83,0.03),Vector3(0.19,0.19,0.19),Vector3.ZERO,"glow")
		for i in range(6):
			var a:=TAU*i/6.0
			var v:=Vector3(cos(a),0,sin(a))
			var lo:=v*0.17+Vector3.UP*0.28
			var hi:=v*(0.35 if mode==3 else 0.45)+Vector3.UP*(0.88 if i%2==0 else 0.70)
			if mode==13:
				lo=v*0.35+Vector3.UP*0.22
				hi=v*0.19+Vector3.UP*0.74
			span("leaf",core.lightened(0.20 if i%2==0 else 0.06),lo,hi,0.19,0.08)
			part("gem",light,v*0.46+Vector3.UP*(0.43+i%2*0.28),Vector3(0.08,0.14,0.08),Vector3(0,a,0.3),"glow")
		part("ring",light,Vector3(0,0.24 if mode==13 else 0.35,0),Vector3(0.64,0.20,0.64),Vector3(0.22,0,0.25),"metal")
		if refined:
			# Orbiting pearls and a tiny matching ridge define the spirit
			# as a crafted magical construct, not a stack of proxy prisms.
			for j in range(6):
				var a:=TAU*(j+0.5)/6.0
				var radial:=Vector3(cos(a),0,sin(a))
				part("ball",light.darkened(0.13),radial*(0.30 if mode==13 else 0.34)+Vector3.UP*(0.26+0.052*(j%2)),Vector3.ONE*0.065,Vector3.ZERO,"glow")
			var crown_y:=0.77 if mode!=13 else 0.68
			part("ring",light.lightened(0.14),Vector3(0,crown_y,0),Vector3(0.32,0.07,0.32),Vector3(-0.17,0,0.25),"metal")
		if mode==6:part("ring",core.lightened(0.2),Vector3(0,0.73,0),Vector3(0.55,0.16,0.55),Vector3(-0.35,0,0.10),"metal")
		if mode==13:
			for side in [-1.0,1.0]:
				span("leaf",light,Vector3(0,0.31,0),Vector3(side*0.53,0.24,-0.13),0.26,0.035,"metal")

	func beast(core:Color,trim:Color,light:Color,lizard:=false)->void:
		var y:=0.45 if lizard else 0.52
		part("ball",core,Vector3(0,y,-0.11),Vector3(0.43,0.43 if not lizard else 0.30,0.77 if not lizard else 0.90))
		part("rock",trim,Vector3(0,y+0.09,0.25),Vector3(0.33,0.36,0.37),Vector3(PI/2,0,0))
		part("ball",core,Vector3(0,y+0.19,0.50),Vector3(0.36,0.32,0.39))
		part("ball",trim,Vector3(0,y+0.12,0.67),Vector3(0.27,0.18,0.26))
		eye_pair(light,y+0.22,0.65,0.12,0.054)
		if refined:
			part("ball",trim.darkened(0.28),Vector3(0,y+0.15,0.77),Vector3(0.15 if not lizard else 0.19,0.10,0.09))
			for side in [-1.0,1.0]:
				part("ball",core.lightened(0.12),Vector3(side*0.12,y+0.125,0.55),Vector3(0.18,0.18,0.21))
				if not lizard:
					span("leaf",trim,Vector3(side*0.095,y+0.26,0.44),Vector3(side*0.17,0.95,0.38),0.13,0.075)
				else:
					part("rock",trim,Vector3(side*0.16,y+0.19,0.50),Vector3(0.12,0.15,0.26),Vector3(0,side*.2,0))
		for side in [-1.0,1.0]:
			for k in range(2):
				var z:= -0.34 if k==0 else 0.20
				var a:=Vector3(side*0.17,y,z)
				var b:=Vector3(side*0.30,y*0.45,z+0.05)
				span("taper",core,a,b,0.15)
				span("taper",trim,b,Vector3(side*0.30,0.055,z+0.13),0.105)
				part("ball",core,Vector3(side*0.30,0.06,z+0.18),Vector3(0.18,0.12,0.28))
				if refined:
					part("ball",core.lightened(0.07),b,Vector3(0.15,0.15,0.17))
					part("ball",trim.darkened(0.07),Vector3(side*0.30,0.052,z+0.24),Vector3(0.16,0.065,0.15))
			if not lizard:
				span("gem",core,Vector3(side*0.09,y+0.28,0.43),Vector3(side*0.16,0.97,0.46),0.095)
		var tail:=Vector3(0,y-0.08,-0.48)
		for i in range(4):
			var end:=Vector3(0.07*sin(i+1.0),y-0.09+0.11*i,-0.61-0.11*i)
			span("taper",core,tail,end,0.12-0.02*i)
			if refined:part("ball",core,tail,Vector3.ONE*(0.12-0.02*i))
			tail=end
		for i in range(5):
			var z:=-0.42+i*0.15
			part("gem",light if lizard else trim,Vector3(0,y+0.23,z),Vector3(0.11,0.20 if lizard else 0.12,0.12),Vector3(0,0,0),"glow" if lizard else "matte")
			if refined:
				for side in [-1.0,1.0]:
					part("rock",trim.darkened(0.06+0.04*(i%2)),Vector3(side*0.14,y+0.15,z),Vector3(0.095,0.09,0.17),Vector3(0.24,side*0.20,0))

	func golem(core:Color,plate:Color,light:Color,mode:int)->void:
		# 5 clockwork, 9 mica, 11 frost, 16 obsidian, 17 forge.
		var mechanical:=mode in [5,17]
		var frost:=mode==11
		var widest:=mode in [16,17]
		var width:=0.52 if widest else (0.37 if frost else 0.45)
		var kind:="box" if mechanical else "rock"
		var family:="metal" if mechanical else "matte"
		part(kind,core,Vector3(0,0.53,0),Vector3(width,0.41,0.31),Vector3.ZERO,family)
		part("oct" if mechanical else "gem",plate,Vector3(0,0.61,0.16),Vector3(width*0.72,0.16,0.08),Vector3(PI/2,0,0),family)
		part("gem",light,Vector3(0,0.59,0.21),Vector3(0.14,0.19,0.09),Vector3.ZERO,"glow")
		part(kind,plate,Vector3(0,0.85,0.03),Vector3(0.24,0.23,0.22),Vector3.ZERO,family)
		eye_pair(light,0.87,0.14,0.068,0.048)
		if refined:
			# Layered chest collar and a recessed-facing gem surround replace
			# the unadorned rectangular proxy body. The palette remains local.
			part("ring",plate.lightened(0.10),Vector3(0,0.59,0.206),Vector3(0.24,0.040,0.24),Vector3(PI/2,0,0),"metal")
			part("box" if mechanical else "rock",plate.darkened(0.13),Vector3(0,0.41,0.015),Vector3(width*0.84,0.065,0.33),Vector3.ZERO,family)
			part("box" if mechanical else "rock",core.darkened(0.15),Vector3(0,0.86,0.124),Vector3(0.205,0.087,0.045),Vector3.ZERO,family)
			for j in range(3):
				part("box" if mechanical else "rock",plate.darkened(0.06),Vector3(0,0.48-0.04*j,-0.153),Vector3(width*0.68,0.034,0.04),Vector3.ZERO,family)
		for side in [-1.0,1.0]:
			var shoulder:=Vector3(side*(width*0.56+0.06),0.68,0)
			var elbow:=Vector3(side*(width*0.66+0.11),0.44,0.03)
			part(kind,plate,shoulder,Vector3(width*0.40,0.23,0.25),Vector3(0.10,0,side*0.15),family)
			span("rod",core,shoulder,elbow,0.13,0.13,family)
			part("ball",light.darkened(0.28),elbow,Vector3.ONE*0.12,Vector3.ZERO,"metal")
			var palm:=elbow+Vector3(side*0.035,-0.15,0.04)
			span(kind,plate,elbow,palm,0.17,0.17,family)
			part(kind,core,palm,Vector3(0.17,0.15,0.19),Vector3.ZERO,family)
			var hip:=Vector3(side*width*0.25,0.40,0)
			var knee:=Vector3(side*width*0.32,0.19,0.01)
			span(kind,core,hip,knee,0.17,0.19,family)
			part(kind,plate,Vector3(side*width*0.34,0.12,0.04),Vector3(0.23,0.24,0.22),Vector3.ZERO,family)
			part("box",core,Vector3(side*width*0.34,0.055,0.12),Vector3(0.23,0.11,0.29),Vector3.ZERO,family)
			if refined:
				part("box" if mechanical else "rock",plate,Vector3(side*width*0.34,0.040,0.177),Vector3(0.235,0.075,0.19),Vector3.ZERO,family)
				part("ball",core.darkened(0.13),knee,Vector3(0.17,0.14,0.17),Vector3.ZERO,"metal" if mechanical else "matte")
				part("ring",plate.darkened(0.16),elbow,Vector3(0.145,0.055,0.145),Vector3(0.0,0,side*0.08),"metal")
				part("rock" if not mechanical else "box",plate.lightened(0.11),shoulder+Vector3(side*0.015,0.065,0.025),Vector3(width*0.35,0.12,0.21),Vector3(0,0,side*0.16),family)
				for j in range(2):
					part("ball",light.darkened(0.27),Vector3(side*width*0.33,0.47+0.07*j,0.151),Vector3.ONE*0.036,Vector3.ZERO,"metal")
			if frost or mode in [9,16]:
				span("gem",light.darkened(0.12),shoulder,shoulder+Vector3(side*0.12,0.25,0),0.14,0.13,"glow")
			else:
				part("ring",light.darkened(0.1),shoulder+Vector3(0,0,0.125),Vector3(0.19,0.13,0.19),Vector3(PI/2,0,0),"metal")
				part("oct",plate,elbow+Vector3(0,0,0.09),Vector3(0.13,0.045,0.13),Vector3(PI/2,0,0),"metal")
		if mode==17:
			for s in [-1.0,1.0]:
				span("rod",plate,Vector3(s*0.14,0.74,-0.18),Vector3(s*0.16,0.99,-0.19),0.11,0.11,"metal")
				if refined:part("ring",light.darkened(0.15),Vector3(s*0.16,0.928,-0.19),Vector3(0.115,0.045,0.115),Vector3.ZERO,"metal")
		if mode==11:
			part("gem",light,Vector3(0,0.96,0.03),Vector3(0.17,0.24,0.17),Vector3.ZERO,"glow")

	func creature(index:int)->MeshInstance3D:
		match index:
			0:insect(Color("55616a"),Color("d2ba87"),Color("75d2d4"),0)
			1:insect(Color("576d71"),Color("9dcebd"),Color("d0ec9b"),1)
			2:bulb(Color("797047"),Color("80a356"),Color("d9d57b"),2)
			3:spirit(Color("65515e"),Color("ef9d50"),3)
			4:insect(Color("586b7e"),Color("969897"),Color("a6d49c"),4)
			5:golem(Color("665e50"),Color("b29968"),Color("8bd4cc"),5)
			6:spirit(Color("80704f"),Color("dcc884"),6)
			7:beast(Color("555e66"),Color("979d9b"),Color("d99464"))
			8:bulb(Color("696378"),Color("555274"),Color("bd9fe3"),8)
			9:golem(Color("71727f"),Color("a1a6b3"),Color("e1ce99"),9)
			10:insect(Color("4f704f"),Color("85a665"),Color("c1d884"),10)
			11:golem(Color("658c9e"),Color("bbd7db"),Color("85d8ed"),11)
			12:beast(Color("6d5351"),Color("b07854"),Color("f2a05c"),true)
			13:spirit(Color("4d6f84"),Color("9bd9de"),13)
			14:insect(Color("504f4e"),Color("c1a466"),Color("a7d0d4"),14)
			15:bulb(Color("76664c"),Color("84946a"),Color("e1c780"),15)
			16:golem(Color("45485a"),Color("6d627e"),Color("b49ae0"),16)
			17:golem(Color("6c5450"),Color("b38359"),Color("f2bb74"),17)
		return finish("ModeladoVolumetrico")

	func shrine()->MeshInstance3D:
		var stone:=Color("49616d")
		var edge:=Color("899b9e")
		var deep:=Color("344650")
		var gold:=Color("b09464")
		var crystal:=Color("73d6cb")
		part("oct",deep,Vector3(0,0.10,0),Vector3(1.60,0.20,1.60))
		part("oct",edge,Vector3(0,0.23,0),Vector3(1.44,0.09,1.44))
		part("oct",stone,Vector3(0,0.38,0),Vector3(1.25,0.24,1.25))
		part("oct",gold,Vector3(0,0.52,0),Vector3(1.31,0.045,1.31),Vector3.ZERO,"metal")
		for i in range(4):
			var a:=TAU*i/4.0+PI/4.0
			var p:=Vector3(cos(a)*0.49,0,sin(a)*0.49)
			part("oct",deep,p+Vector3.UP*0.62,Vector3(0.23,0.15,0.23))
			part("taper",stone,p+Vector3.UP*1.11,Vector3(0.17,0.86,0.17))
			part("oct",gold,p+Vector3.UP*1.58,Vector3(0.24,0.10,0.24),Vector3.ZERO,"metal")
			span("taper",edge,p+Vector3.UP*1.66,Vector3(0,2.14,0),0.19)
			part("gem",gold,p+Vector3.UP*1.65,Vector3(0.17,0.25,0.17),Vector3.ZERO,"metal")
		part("ring",gold,Vector3(0,1.42,0),Vector3(0.91,0.18,0.91),Vector3.ZERO,"metal")
		part("gem",crystal,Vector3(0,1.30,0),Vector3(0.48,1.24,0.48),Vector3(0,0.23,0),"glow")
		part("gem",edge,Vector3(0,2.16,0),Vector3(0.42,0.39,0.42))
		part("gem",crystal,Vector3(0,2.43,0),Vector3(0.19,0.32,0.19),Vector3.ZERO,"glow")
		return finish("ObeliscoAstral")

static func install(arena:Node3D)->Dictionary:
	if arena.has_meta("isometric_bestiary"):
		return arena.get_meta("isometric_bestiary")
	var rows:Array[Dictionary]=[]
	var builder:=Builder.new()
	var driver=MESHY_BESTIARY.Driver.new()
	var driver_ready:=false
	for index:int in MESHY_APPROVED:
		if ResourceLoader.exists(MESHY_BESTIARY.asset_path(index)):
			driver_ready=driver.bind(arena)
			break
	for t in arena.training_echoes:
		if not t.has("monster_index"):continue
		var i:int=t.monster_index
		var height:float=DEMO.MONSTERS[i][1]
		if driver_ready and i in MESHY_APPROVED:
			var binding=MESHY_BESTIARY.attach(t.body,i,height,driver)
			if binding!=null:
				rows.append({"target":t,"model":binding.home,"sprite":t.sprite,"shadow":t.get("shadow_mesh"),"height":height,"binding":binding})
				continue
		var model:=builder.creature(i)
		var home:=Node3D.new()
		home.name="BestiarioVolumetrico"
		t.body.add_child(home)
		home.add_child(model)
		home.scale=Vector3.ONE*height
		# Existing target node rotation supplies the original cosmetic facing.
		home.visible=false
		rows.append({"target":t,"model":home,"sprite":t.sprite,"shadow":t.get("shadow_mesh"),"height":height})
	var sentinel_root:Node3D
	var sentinel_legacy:Array[Node3D]=[]
	if is_instance_valid(arena.sentinel):
		for child in arena.sentinel.get_children():
			if child is Sprite3D:
				sentinel_legacy.append(child)
			elif child is MeshInstance3D and child.material_override is ShaderMaterial:
				if child.material_override.shader.resource_path.ends_with("demo_monster_shadow.gdshader"):
					sentinel_legacy.append(child)
		sentinel_root=Node3D.new()
		sentinel_root.name="SantuarioVolumetrico"
		arena.sentinel.add_child(sentinel_root)
		# Retain the old fallback shrine with its original primitive builder.
		# The independently authored monolith belongs to sanctuary integration.
		sentinel_root.add_child(Builder.new(false).shrine())
		sentinel_root.visible=false
	var result:Dictionary={"beasts":rows,"sentinel":sentinel_root,"sentinel_legacy":sentinel_legacy}
	arena.set_meta("isometric_bestiary",result)
	return result

static func set_active(_arena:Node3D,result:Dictionary,show3d:bool)->void:
	for row in result.get("beasts",[]):
		if is_instance_valid(row.model):row.model.visible=show3d
		if is_instance_valid(row.sprite):row.sprite.visible=not show3d
		if is_instance_valid(row.shadow):row.shadow.visible=not show3d
	if is_instance_valid(result.get("sentinel")):result.sentinel.visible=show3d
	for node in result.get("sentinel_legacy",[]):
		if is_instance_valid(node):node.visible=not show3d

static func sync(result:Dictionary)->void:
	for row in result.get("beasts",[]):
		if not is_instance_valid(row.model) or not row.model.visible:continue
		if row.has("binding"):
			row.binding.advance(float(row.target.clock))
			continue
		var sprite:Sprite3D=row.sprite
		var body:Node3D=row.model
		body.position.y=maxf(0,sprite.position.y-row.height*0.5)
		body.scale=Vector3.ONE*row.height*sprite.scale
		body.rotation.z=sprite.rotation.z
