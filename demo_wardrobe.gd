extends RefCounted
## Original class wardrobe V2. All pieces are shallow decorative meshes on
## existing bones; no rig, skin, gameplay, collision or animation is changed.
## Cloth is curved and folded; metal has raised beveled borders and filigree.
## The four independent GLB avatars receive small class-specific adornments,
## preserving their existing bespoke silhouettes, not another full overcoat.

const PALETTES := [
	[Color("423f42"),Color("b6a88f"),Color("c2a16d")],
	[Color("612c48"),Color("c8b99f"),Color("c4aa68")],
	[Color("48515d"),Color("b6b7b1"),Color("3c9d95")],
	[Color("152a50"),Color("34476a"),Color("d2aa55")],
	[Color("384555"),Color("82909b"),Color("b38a55")],
	[Color("665d85"),Color("b9b1ae"),Color("bb9bcb")],
	[Color("6a2d42"),Color("a66f63"),Color("dab96b")],
	[Color("39383f"),Color("a6a49d"),Color("b2a07a")]
]
const GEMS := [Color("d4a96e"),Color("79b6a9"),Color("62d0cf"),Color("79cdd3"),Color("ebad74"),Color("c9a1e5"),Color("99c9e6"),Color("e7c984")]

class Kit extends RefCounted:
	var cloth:=SurfaceTool.new()
	var metal:=SurfaceTool.new()
	var cloth_faces:=0
	var metal_faces:=0

	func _init()->void:
		cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
		cloth.set_smooth_group(0)
		metal.begin(Mesh.PRIMITIVE_TRIANGLES)
		metal.set_smooth_group(-1)

	func tri(a:Vector3,b:Vector3,c:Vector3,color:Color,hard:=false)->void:
		if not a.is_finite() or not b.is_finite() or not c.is_finite() or (b-a).cross(c-a).length_squared()<0.000001:return
		var s:=metal if hard else cloth
		for p in [a,b,c]:
			s.set_color(color)
			s.add_vertex(p)
		if hard:metal_faces+=1
		else:cloth_faces+=1

	func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color,hard:=false)->void:
		tri(a,b,c,color,hard);tri(a,c,d,color,hard)

	func surface(parent:Node3D,s:SurfaceTool,count:int,hard:bool,label:String)->void:
		if count==0:return
		s.generate_normals()
		var item:=MeshInstance3D.new()
		item.name=label+("Metal" if hard else "Tela")
		item.mesh=s.commit()
		var pixel:=StandardMaterial3D.new()
		pixel.vertex_color_use_as_albedo=true
		pixel.vertex_color_is_srgb=true
		pixel.cull_mode=BaseMaterial3D.CULL_DISABLED
		pixel.diffuse_mode=BaseMaterial3D.DIFFUSE_TOON
		pixel.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
		pixel.roughness=1.0
		var smooth:=pixel.duplicate() as StandardMaterial3D
		smooth.diffuse_mode=BaseMaterial3D.DIFFUSE_BURLEY
		smooth.specular_mode=BaseMaterial3D.SPECULAR_SCHLICK_GGX
		smooth.roughness=0.47 if hard else 0.87
		smooth.metallic=0.32 if hard else 0.0
		item.material_override=smooth
		# Existing presentation style_wardrobe uses these exact material keys.
		# Keep the physically different cloth/metal roughness instead of one
		# default matte material for every piece.
		item.set_meta("visual_pixel_material",pixel)
		item.set_meta("visual_smooth_material",smooth)
		item.set_meta("wardrobe_v2",true)
		item.set_meta("wardrobe_triangles",count)
		parent.add_child(item)

	func finish(parent:Node3D,label:String)->void:
		surface(parent,cloth,cloth_faces,false,label)
		surface(parent,metal,metal_faces,true,label)

	func tube(points:Array,width:float,color:Color,closed:=false,hard:=true,sides:=5)->void:
		if points.size()<2:return
		var rings:Array[Array]=[]
		for i in range(points.size()):
			var center:Vector3=points[i]
			var prev:Vector3=points[(i-1+points.size())%points.size()] if closed or i>0 else points[i]
			var next:Vector3=points[(i+1)%points.size()] if closed or i<points.size()-1 else points[i]
			var forward:Vector3=(next-prev).normalized()
			if forward.length_squared()<0.1:forward=Vector3.UP
			var axis:=Vector3.UP if absf(forward.dot(Vector3.UP))<0.87 else Vector3.RIGHT
			var u:Vector3=forward.cross(axis).normalized()
			var v:Vector3=forward.cross(u).normalized()
			var ring:Array[Vector3]=[]
			for k in range(sides):
				var t:=TAU*k/sides
				ring.append(center+(u*cos(t)+v*sin(t))*width)
			rings.append(ring)
		var end:=rings.size() if closed else rings.size()-1
		for i in range(end):
			var next: int=(i+1)%rings.size()
			for k in range(sides):
				var j: int=(k+1)%sides
				quad(rings[i][k],rings[i][j],rings[next][j],rings[next][k],color,hard)

	func ring_xy(center:Vector3,rx:float,ry:float,width:float,color:Color,segments:=20)->void:
		var pts:Array[Vector3]=[]
		for i in range(segments):
			var angle:=TAU*i/segments
			pts.append(center+Vector3(cos(angle)*rx,sin(angle)*ry,0.0))
		tube(pts,width,color,true,true)

	func jewel(center:Vector3,rx:float,ry:float,depth:float,color:Color,sides:=6)->void:
		var apex:=center+Vector3(0,0,depth)
		var low:=center-Vector3(0,0,depth*0.30)
		for i in range(sides):
			var a:=TAU*i/sides+PI*0.5
			var b:=TAU*(i+1)/sides+PI*0.5
			var p:=center+Vector3(cos(a)*rx,sin(a)*ry,0)
			var q:=center+Vector3(cos(b)*rx,sin(b)*ry,0)
			tri(p,q,apex,color.lightened(0.12 if i%2==0 else 0.0),true)
			tri(q,p,low,color.darkened(0.22),true)

	# Convex, layered dress/armor plate facing local +Z. Its sloping rim is
	# geometry, not a flat texture; a shallow depth avoids arm intersections.
	func plate(center:Vector3,outline:Array,face:Color,trim:Color,depth:=1.0,scale_value:=1.0)->void:
		var outer:Array[Vector3]=[]
		var inner:Array[Vector3]=[]
		for v:Vector2 in outline:
			outer.append(center+Vector3(v.x,v.y,0)*scale_value)
			inner.append(center+Vector3(v.x*0.86,v.y*0.86,depth)*scale_value)
		for i in range(outer.size()):
			var j: int=(i+1)%outer.size()
			quad(outer[i],outer[j],inner[j],inner[i],trim.darkened(0.07 if i%2==0 else 0.20),true)
			tri(inner[i],inner[j],center+Vector3(0,0,depth*1.25*scale_value),face.lightened(0.035 if i%2==0 else 0.0),true)
			var a:Vector3=outer[i]-Vector3(0,0,depth*0.45*scale_value)
			var b:Vector3=outer[j]-Vector3(0,0,depth*0.45*scale_value)
			quad(a,b,outer[j],outer[i],face.darkened(0.30),true)

	# Armor at the torso and hips conforms to an elliptical garment profile,
	# so its outer edges do not float in space when seen from above/side.
	func fitted_z(x:float,rx:float,rz:float)->float:
		return rz*sqrt(maxf(0.045,1.0-pow(x/rx,2.0)))

	func fitted_plate(cx:float,cy:float,outline:Array,rx:float,rz:float,face:Color,trim:Color,depth:=1.0)->void:
		var outer:Array[Vector3]=[]
		var inner:Array[Vector3]=[]
		var center:=Vector3(cx,cy,fitted_z(cx,rx,rz)+depth+0.75)
		for point:Vector2 in outline:
			var x:=clampf(cx+point.x,-rx+0.65,rx-0.65)
			var xi:=clampf(cx+point.x*0.85,-rx+0.65,rx-0.65)
			outer.append(Vector3(x,cy+point.y,fitted_z(x,rx,rz)+0.55))
			inner.append(Vector3(xi,cy+point.y*0.86,fitted_z(xi,rx,rz)+depth+0.7))
		for i in range(outer.size()):
			var j:int=(i+1)%outer.size()
			quad(outer[i],outer[j],inner[j],inner[i],trim.darkened(0.06 if i%2==0 else 0.19),true)
			tri(inner[i],inner[j],center,face.lightened(0.04 if i%2==0 else 0.0),true)
			quad(outer[i]-Vector3.BACK*0.75,outer[j]-Vector3.BACK*0.75,outer[j],outer[i],face.darkened(0.25),true)

	func contour(level:Vector4,t:float,folds:float=0.0)->Vector3:
		var wave:=sin(t*7.0)*folds
		return Vector3(cos(t)*(level.y+wave),level.x,sin(t)*(level.z+wave)+level.w)

	# Profile with optional opening and small stitched relief. The local Y axis
	# is the direction of the attached bone (arms point down their own Y).
	func sleeve(levels:Array,color:Color,trim:Color,folds:=0.3,start:=0.0,sweep:=TAU,hard:=false,segments:=24,band_ends:=true)->void:
		for j in range(levels.size()-1):
			var a:Vector4=levels[j];var b:Vector4=levels[j+1]
			for i in range(segments):
				var t0:=start+sweep*i/segments
				var t1:=start+sweep*(i+1)/segments
				var p:=contour(a,t0,folds);var q:=contour(a,t1,folds)
				var r:=contour(b,t1,folds);var w:=contour(b,t0,folds)
				var shade:=color.lerp(color.lightened(0.08),0.5+0.5*cos(t0*4.0))
				if j%2==1:shade=shade.darkened(0.025)
				var is_band:bool=band_ends and (j==0 or j==levels.size()-2)
				quad(p,q,r,w,trim if is_band else shade,hard or is_band)
		# Raised piping on the shell's visible circumference.
		for j in [0,levels.size()-1]:
			var l:Vector4=levels[j]
			var pts:Array[Vector3]=[]
			var count:=segments if is_equal_approx(sweep,TAU) else segments+1
			for i in range(count):
				var angle:=start+sweep*i/segments
				pts.append(contour(l,angle,folds))
			tube(pts,0.38 if hard else 0.28,trim,is_equal_approx(sweep,TAU),true,5)

	func fabric_point(t:float,u:float,top_l:Vector3,top_r:Vector3,hem_l:Vector3,hem_r:Vector3,fold:float,reverse:bool)->Vector3:
		var p:=top_l.lerp(top_r,u).lerp(hem_l.lerp(hem_r,u),t)
		var wave:=sin(u*TAU*3.0+0.25)*fold*(0.25+0.75*t)
		var hem_curve:float=(sin(u*PI)*3.2+sin(u*TAU*2.0)*1.35)*t*t
		p.z+=wave*(-1.0 if reverse else 1.0)
		p.y+=hem_curve
		return p

	# Folded, edged textile panels have ten rows rather than flat triangular
	# sheets. Keep hems above the knee and the cape away from swinging arms.
	func fabric(top_l:Vector3,top_r:Vector3,hem_l:Vector3,hem_r:Vector3,color:Color,trim:Color,fold:=2.1,reverse:=false,embroider:=true)->void:
		var points:Array[Array]=[]
		var out:=Vector3(0,0,-0.30 if reverse else 0.30)
		for j in range(10):
			var row:Array[Vector3]=[]
			for i in range(13):row.append(fabric_point(j/9.0,i/12.0,top_l,top_r,hem_l,hem_r,fold,reverse))
			points.append(row)
		for j in range(9):
			for i in range(12):
				var shade:=color.lightened(maxf(0.0,sin(i*1.5))*0.065).darkened(0.05*(j/9.0))
				quad(points[j][i],points[j][i+1],points[j+1][i+1],points[j+1][i],shade)
		for col in [0,12]:
			var edge:Array[Vector3]=[]
			for j in range(10):edge.append(points[j][col]+out)
			tube(edge,0.48,trim,false,true)
		var hem:Array[Vector3]=[]
		for i in range(13):hem.append(points[9][i]+out)
		tube(hem,0.55,trim,false,true)
		var second:Array[Vector3]=[]
		for i in range(13):second.append(points[8][i]+out)
		tube(second,0.22,trim.darkened(0.12),false,true)
		if embroider:
			# Small petal/diamond embroidery grouped into the hem panel.
			for i in [2,6,10]:
				var a:Vector3=points[6][i]+out
				var b:Vector3=points[7][i-1]+out
				var c:Vector3=points[8][i]+out
				var d:Vector3=points[7][i+1]+out
				tube([a,b,c,d],0.24,trim.darkened(0.05),true)
			for i in [2,4,8,10]:
				var a:Vector3=points[5][i]+out
				var b:Vector3=points[6][i]+out
				tube([a,b],0.18,trim,false)

	func emblem(center:Vector3,size_value:float,id:int,trim:Color,gems:Color,face:Color)->void:
		# Eight original motifs: mountain strata, seed, wind, eclipse,
		# twin pulse, crescent, star and oath. They are ornament, not weapons.
		var outline:Array[Vector2]=[]
		for i in range(8):
			var a:=TAU*i/8+PI/8
			outline.append(Vector2(cos(a),sin(a))*size_value)
		plate(center,outline,face,trim,0.7)
		var c:=center+Vector3(0,0,1.05)
		var r:=size_value*0.70
		match id:
			0:
				for y in [-0.32,0.05,0.41]:
					tube([c+Vector3(-r*0.78,r*y,0),c+Vector3(0,r*(y+0.33),0),c+Vector3(r*0.78,r*y,0)],0.22,trim)
			1:
				jewel(c,r*0.30,r*0.56,0.8,gems)
				for side in [-1.0,1.0]:tube([c+Vector3(0,-r*.64,0),c+Vector3(side*r*.72,0,0),c+Vector3(0,r*.64,0)],0.22,trim)
			2:
				for j in range(3):
					var y:=(-0.50+0.43*j)*r
					tube([c+Vector3(-r*.8,y,0),c+Vector3(-r*.25,y+r*.12,0),c+Vector3(r*.52,y+r*.17,0),c+Vector3(r*.78,y+r*.35,0)],0.20,trim)
			3:
				ring_xy(c,r*.75,r*.75,0.25,trim,18)
				jewel(c,r*.37,r*.37,0.7,gems)
				for angle in [0.0,PI*0.5,PI,PI*1.5]:
					tube([c+Vector3(cos(angle)*r*.56,sin(angle)*r*.56,0),c+Vector3(cos(angle)*r*.82,sin(angle)*r*.82,0)],0.21,trim)
			4:
				for side in [-1.0,1.0]:
					tube([c+Vector3(side*r*.28,r*.72,0),c+Vector3(side*r*.56,-r*.04,0),c+Vector3(side*r*.18,-r*.04,0),c+Vector3(side*r*.44,-r*.70,0)],0.24,trim)
				jewel(c,r*.18,r*.23,0.6,gems)
			5:
				var arc:Array[Vector3]=[]
				for i in range(13):
					var a:=deg_to_rad(46.0+268.0*i/12)
					arc.append(c+Vector3(cos(a)*r*.80,sin(a)*r*.80,0))
				tube(arc,0.24,trim)
				jewel(c+Vector3(r*.15,0,0),r*.23,r*.33,0.8,gems)
			6:
				for i in range(6):
					var a:=TAU*i/6
					tube([c+Vector3(cos(a)*r*.30,sin(a)*r*.30,0),c+Vector3(cos(a)*r*.84,sin(a)*r*.84,0)],0.19,trim)
				jewel(c,r*.31,r*.31,0.8,gems)
			7:
				tube([c+Vector3(-r*.62,r*.62,0),c+Vector3(r*.62,r*.62,0),c+Vector3(r*.52,-r*.27,0),c+Vector3(0,-r*.74,0),c+Vector3(-r*.52,-r*.27,0)],0.23,trim,true)
				jewel(c,r*.23,r*.29,0.7,gems)

static func _clear(s:Skeleton3D)->void:
	for child in s.get_children():
		if child.name.begins_with("VestuarioB"):
			s.remove_child(child)
			child.queue_free()

static func _attach(s:Skeleton3D,bone:String,name:String)->BoneAttachment3D:
	if s.find_bone(bone)<0:return null
	var node:=BoneAttachment3D.new()
	node.name="VestuarioB_"+name
	node.bone_name=bone
	s.add_child(node)
	return node

static func _silhouette(index:int)->Dictionary:
	match index:
		0:return {"chest":Color("4b5053"),"plate":Color("56626b"),"soft":Color("484440"),"width":26.0,"hem":-54.0,"cape":Color("373b43"),"sleeve":10.4}
		1:return {"chest":Color("582b45"),"plate":Color("6b4354"),"soft":Color("5a303f"),"width":24.0,"hem":-66.0,"cape":Color("652e4b"),"sleeve":9.6}
		2:return {"chest":Color("384d5b"),"plate":Color("3f777a"),"soft":Color("334c58"),"width":22.8,"hem":-72.0,"cape":Color("274d59"),"sleeve":8.9}
		_:return {"chest":Color("1c3357"),"plate":Color("253f63"),"soft":Color("1e3456"),"width":23.8,"hem":-69.0,"cape":Color("213a62"),"sleeve":9.5}

static func _torso(s:Skeleton3D,index:int,body:Dictionary,trim:Color,cloth:Color,mantle:Color)->void:
	var chest:=_attach(s,"Spine","Torso")
	if chest==null:return
	var k:=Kit.new()
	var w:float=body.width
	var profile:Array=[Vector4(-29,18.4,13.5,0),Vector4(-26,19.5,14.7,0),Vector4(-14,w-1.6,18.0,0),Vector4(-5,w,16.5,0),Vector4(1,w-1,14.5,0),Vector4(5,15.4,11.0,0)]
	# Open upper front leaves a believable neckline; ends have molded piping.
	k.sleeve(profile,body.chest,trim,0.38,deg_to_rad(125),deg_to_rad(290),false,32,true)
	for side in [-1.0,1.0]:
		var c:=Vector3(side*12.0,-12,17.1)
		var contour:Array[Vector2]=[Vector2(-9,12),Vector2(2,14),Vector2(9,6),Vector2(8,-9),Vector2(-5,-14),Vector2(-10,-4)]
		if side<0:
			for i in range(contour.size()):contour[i].x=-contour[i].x
		if index==0:
			k.fitted_plate(c.x,c.y,contour,w+1.2,18.2,body.plate,trim,1.35)
			for j in range(2):
				k.fitted_plate(side*12,-18-j*5,[Vector2(-7,2),Vector2(7,2),Vector2(5,-3),Vector2(-5,-3)],w,17.1,body.plate.darkened(0.12*j),trim,0.75)
		else:
			# Tailored folded lapel, less rigid than the heavy woven armor.
			k.fabric(Vector3(side*9,4,12),Vector3(side*22,-2,12.6),Vector3(side*5,-23,19.1),Vector3(side*17,-26,15.8),body.chest.lightened(0.11),trim,0.8,false,false)
	# Wide V gorget with an original braided band rather than a generic collar.
	for side in [-1.0,1.0]:
		var path:Array[Vector3]=[Vector3(side*12,4,13),Vector3(side*8,-2,16.5),Vector3(side*5,-8,18.0),Vector3(0,-13,20.0)]
		k.tube(path,0.67,trim,false,true,6)
		k.tube([Vector3(side*14,3,13),Vector3(side*10,-3,16.5),Vector3(side*7,-9,18.6)],0.35,mantle.lightened(0.08))
	var sigil_size:float=5.4 if index==0 else 4.5
	k.emblem(Vector3(0,-15,20.2),sigil_size,index,trim,GEMS[index],body.plate.darkened(0.18))
	# Class-specific rear silhouettes: wide mountain mantle, asymmetric petal,
	# divided wind ribbons, and the ceremonial Monje double lapel cape.
	var hem:float=body.hem
	var color:Color=body.cape
	match index:
		0:
			k.fabric(Vector3(-20,3,-13),Vector3(20,3,-13),Vector3(-28,-45,-28),Vector3(28,-45,-28),color,trim,2.7,true)
			k.fabric(Vector3(-22,-1,-14),Vector3(22,-1,-14),Vector3(-29,-24,-23),Vector3(29,-24,-23),color.lightened(0.09),trim,1.5,true)
			k.emblem(Vector3(0,-13,-21),4.8,index,trim,GEMS[index],color) # rear inside embroidery is mirrored by the sculpted bands
		1:
			k.fabric(Vector3(-18,2,-12),Vector3(4,2,-14),Vector3(-30,hem,-29),Vector3(-3,hem+12,-30),color,trim,3.0,true)
			k.fabric(Vector3(3,3,-15),Vector3(21,-1,-12),Vector3(7,hem+28,-25),Vector3(30,hem+22,-26),color.darkened(0.12),trim,2.6,true)
		2:
			for side in [-1.0,1.0]:
				var x:float=side
				k.fabric(Vector3(x*5,2,-13),Vector3(x*18,2,-14),Vector3(x*10,hem,-30),Vector3(x*26,hem+10,-33),color,trim,3.0,true)
			k.fabric(Vector3(-19,3,-12),Vector3(19,3,-12),Vector3(-22,-21,-25),Vector3(22,-21,-25),color.lightened(0.10),trim,2.2,true)
		_:
			k.fabric(Vector3(-19,4,-13),Vector3(19,4,-13),Vector3(-26,hem,-31),Vector3(26,hem+5,-30),color,trim,3.1,true)
			k.fabric(Vector3(-15,4,-14),Vector3(15,4,-14),Vector3(-20,-25,-24),Vector3(20,-25,-24),color.lightened(0.11),trim,1.8,true)
	k.finish(chest,"Torso")

static func _waist(s:Skeleton3D,index:int,body:Dictionary,trim:Color,cloth:Color,mantle:Color)->void:
	var hips:=_attach(s,"Hips","Faja")
	if hips==null:return
	var k:=Kit.new()
	var belt:Color=cloth.darkened(0.15)
	k.sleeve([Vector4(-3,22.2,15.4,0),Vector4(-5,24.1,16.4,0),Vector4(-12,25.0,17.0,0),Vector4(-16,25.3,17.4,0)],belt,trim,0.15,0,TAU,false,28,true)
	k.sleeve([Vector4(-7,24.8,17.4,0),Vector4(-8.4,25.0,17.8,0),Vector4(-9.5,25.0,17.8,0)],trim.darkened(0.18),trim,0.0,0,TAU,true,24,false)
	k.emblem(Vector3(0,-9.0,19.9),4.1,index,trim,GEMS[index],body.plate.darkened(0.13))
	for side in [-1.0,1.0]:
		var x:float=side
		var asym:float=9.0 if index==1 and side==1.0 else 0.0
		var hem:float=-39.0 if index==0 else (-46.0 if index==2 else -42.0)
		# Split short front and lateral layers keep the thighs' swept volume clear.
		k.fabric(Vector3(x*5,-12,17),Vector3(x*17,-12,15.4),Vector3(x*6,hem+asym,21),Vector3(x*21,hem+5+asym,18),cloth.lightened(0.10),trim,1.65,false)
		k.fabric(Vector3(x*16,-11,8),Vector3(x*23,-11,1),Vector3(x*25,-33-asym*0.4,11),Vector3(x*30,-29-asym*0.4,2),body.soft,trim,1.20,false)
		if index==0:
			for j in range(2):
				k.fitted_plate(x*16,-22-j*8,[Vector2(-6,5),Vector2(6,5),Vector2(5,-4),Vector2(-5,-4)],28.0,19.3,body.plate,trim,0.8)
		elif index==1 or index==3:
			k.jewel(Vector3(x*14,-18,21),1.7,2.8,0.8,GEMS[index])
	k.finish(hips,"Cintura")

static func _limbs(s:Skeleton3D,index:int,body:Dictionary,trim:Color,cloth:Color,mantle:Color)->void:
	for side in ["Left","Right"]:
		var left:bool=side=="Left"
		var upper:=_attach(s,side+"Arm",side+"Upper")
		if upper==null:continue
		var k:=Kit.new()
		var r:float=body.sleeve
		k.sleeve([Vector4(-1,r+1,r+0.9,0),Vector4(2,r+1.2,r+0.9,0),Vector4(9,r+0.5,r,0),Vector4(17,r,r-.35,0),Vector4(22,8.9,8.5,0)],body.soft,trim,0.47,0,TAU,false,24,true)
		var outer:float=deg_to_rad(135.0 if left else 45.0)
		var broad:float=deg_to_rad(142 if index==0 else (136 if index==1 and left else 107))
		var shoulder:float=12.6 if index==0 else (11.8 if index==1 and left else 10.6)
		var shell_color:Color=body.plate if index==0 else mantle.darkened(0.32)
		# A small exterior, multi-lamed shoulder follows the upper-arm bone.
		# The inward radius remains the fitted sleeve, not a full oversized disk.
		var lamella_count:int=3 if index==0 or index==1 else (2 if index==3 else 1)
		for j in range(lamella_count):
			var y:float=1.0+j*4.2
			var rr:float=shoulder-j*0.78
			k.sleeve([Vector4(y-1,rr-.75,rr-.9,0),Vector4(y,rr+.5,rr+.3,0),Vector4(y+3.4,rr,rr-.1,0),Vector4(y+4.6,rr-.7,rr-.50,0)],shell_color.darkened(j*0.08),trim,0.14,outer-broad*0.5,broad,index==0 or (index==1 and left),12,true)
		if index==1 and left:
			k.plate(Vector3(0,7,shoulder+1.5),[Vector2(-5.8,-5.7),Vector2(0,-8.2),Vector2(5.8,-5.7),Vector2(4.1,5.0),Vector2(0,8.0),Vector2(-4.1,5.0)],body.plate,trim,0.9)
			k.jewel(Vector3(0,7,shoulder+2.8),2.0,3.5,0.6,GEMS[index])
		elif index==2:
			k.plate(Vector3(0,8,shoulder+1.1),[Vector2(-5,-7),Vector2(4,-5),Vector2(5,4),Vector2(0,10),Vector2(-4,5)],body.plate,trim,0.65)
			for j in range(2):k.tube([Vector3(-3.0,6+j*2,shoulder+2),Vector3(0,7+j*2,shoulder+2.0),Vector3(3.0,8+j*2,shoulder+2)],0.19,GEMS[index])
		elif index==3:
			k.emblem(Vector3(0,8,shoulder+0.9),3.2,3,trim,GEMS[index],body.chest)
		k.finish(upper,"Hombro")
		var lower:=_attach(s,side+"ForeArm",side+"Lower")
		if lower:
			var b:=Kit.new()
			var taper:float=10.1 if index==0 else (9.2 if index==1 or index==3 else 8.2)
			b.sleeve([Vector4(-1,8.5,8.2,0),Vector4(3,taper,taper-0.3,0),Vector4(14,taper-.4,taper-.8,0),Vector4(20,taper+.1,taper-.1,0),Vector4(23,taper,taper-.3,0)],body.soft,trim,0.37,0,TAU,false,22,true)
			b.plate(Vector3(0,13,taper+0.65),[Vector2(-4.5,-8),Vector2(4.5,-8),Vector2(5.5,5),Vector2(0,9),Vector2(-5.5,5)],body.plate,trim,0.65)
			b.jewel(Vector3(0,13,taper+1.65),1.55,2.4,0.6,GEMS[index])
			b.finish(lower,"Brazal")
		if index==0:
			var leg:=_attach(s,side+"Leg",side+"Greave")
			if leg:
				var g:=Kit.new()
				g.sleeve([Vector4(0,10.4,10.4,0),Vector4(4,11.4,10.5,0),Vector4(18,10.2,9.4,0),Vector4(28,8.8,8.0,0)],body.chest,trim,0.1,0,TAU,false,20,true)
				g.plate(Vector3(0,15,10.7),[Vector2(-5,-10),Vector2(5,-10),Vector2(4,9),Vector2(0,12),Vector2(-4,9)],body.plate,trim,0.8)
				g.finish(leg,"Greba")

# The canonical head is in centimetre-style rig units. The upper front hair
# contour was measured from our own GLB rest mesh (not a foreign reference).
# All new ornaments remain above y=15, outside the eye/face zone; Monje keeps
# his original uncovered hair. These are fitted, shallow pieces, not helmets.
static func _headband(k:Kit,path:Array[Vector3],width:float,face:Color,trim:Color,armored:bool)->void:
	var top:Array[Vector3]=[]
	var low:Array[Vector3]=[]
	for p in path:
		top.append(p+Vector3.UP*width*0.5)
		low.append(p-Vector3.UP*width*0.5)
	for i in range(path.size()-1):
		k.quad(low[i],low[i+1],top[i+1],top[i],face.lightened(0.035 if i%2==0 else 0.0),armored)
		k.quad(top[i],top[i+1],top[i+1]-Vector3.BACK*0.30,top[i]-Vector3.BACK*0.30,face.darkened(0.13),armored)
		k.quad(low[i]-Vector3.BACK*0.30,low[i+1]-Vector3.BACK*0.30,low[i+1],low[i],face.darkened(0.13),armored)
	k.tube(top,0.22,trim,false,true)
	k.tube(low,0.22,trim,false,true)

static func _headwear(s:Skeleton3D,index:int,trim:Color)->void:
	if index<0 or index>2:return
	var head:=_attach(s,"Head","TocadoV2")
	if head==null:return
	var k:=Kit.new()
	var path:Array[Vector3]=[Vector3(-12.0,18.6,4.2),Vector3(-10.0,18.4,8.3),Vector3(-6.5,17.6,11.2),Vector3(-2.7,17.1,11.8),Vector3(2.7,17.1,11.5),Vector3(6.6,17.6,8.5),Vector3(9.8,18.4,4.8),Vector3(10.6,18.8,0.8)]
	if index==0:
		# Architectural stepped diadem and amber mountain relief.
		_headband(k,path,2.45,Color("48535a"),trim,true)
		var center:=Vector3(0,20.5,12.0)
		k.plate(center,[Vector2(-5.4,-2.9),Vector2(-5.4,0.3),Vector2(-3.7,0.3),Vector2(-3.7,1.9),Vector2(-1.8,1.9),Vector2(0,4.0),Vector2(1.8,1.9),Vector2(3.7,1.9),Vector2(3.7,0.3),Vector2(5.4,0.3),Vector2(5.4,-2.9)],Color("354249"),trim,0.55)
		k.tube([center+Vector3(-2.9,-0.5,0.9),center+Vector3(0,1.55,0.9),center+Vector3(2.9,-0.5,0.9)],0.26,trim)
		k.jewel(center+Vector3(0,-0.75,1.1),1.2,1.25,0.7,GEMS[0])
	elif index==1:
		# Asymmetric, layered seed/leaf comb, worn along the right temple.
		var crescent:Array[Vector3]=[Vector3(-3,21.7,10.0),Vector3(1,21.4,10.2),Vector3(4.5,20.4,8.5),Vector3(7.6,19.7,7.1),Vector3(9.7,19.9,3.9)]
		_headband(k,crescent,1.65,Color("6b314e"),trim,true)
		var c:=Vector3(7.6,22.2,7.6)
		k.plate(c,[Vector2(-3.6,-4.1),Vector2(1.0,-3.3),Vector2(4.6,0.5),Vector2(4.0,4.8),Vector2(0.2,5.7),Vector2(-2.6,1.8)],Color("683a54"),trim,0.65)
		k.plate(c+Vector3(2.8,3.5,-1.25),[Vector2(-1.9,-2.8),Vector2(1.8,-0.9),Vector2(3.0,3.7),Vector2(-0.3,3.45)],Color("435e59"),trim,0.5)
		k.jewel(c+Vector3(0.4,0.25,0.95),1.4,2.8,0.75,GEMS[1])
	elif index==2:
		# Thin, flowing teal textile band with silver wind leaf, no crown.
		_headband(k,path,1.95,Color("2b7076"),Color("9dc5bf"),false)
		var c:=Vector3(0,17.35,12.0)
		k.plate(c+Vector3(0,0.85,0),[Vector2(-3.9,0.0),Vector2(0,2.65),Vector2(3.9,0),Vector2(0,-1.25)],Color("23535d"),Color("8ec6c4"),0.48)
		k.jewel(c+Vector3(0,0.8,0.75),1.25,1.4,0.60,GEMS[2])
		var leaf:=Vector3(9.15,20.8,5.2)
		k.plate(leaf,[Vector2(-2.2,-3.0),Vector2(1.2,-1.65),Vector2(3.3,4.8),Vector2(-1.1,2.6)],Color("3b777d"),Color("a1c9c5"),0.52)
		k.tube([leaf+Vector3(-0.75,-1.3,0.65),leaf+Vector3(0.4,0.9,0.65),leaf+Vector3(1.6,2.7,0.65)],0.20,GEMS[2])
	k.finish(head,"Tocado")

static func apply(s:Skeleton3D,index:int)->void:
	if not is_instance_valid(s) or index<0 or index>=PALETTES.size():return
	_clear(s)
	# The original base rig still serves motion and fallback for all classes.
	# Models 4–7 hide this rig; apply_visible_model adds fitted details to them.
	var palette:Array=PALETTES[index]
	var cloth:Color=palette[0]
	var mantle:Color=palette[1]
	var trim:Color=palette[2]
	var body:=_silhouette(index)
	_torso(s,index,body,trim,cloth,mantle)
	_waist(s,index,body,trim,cloth,mantle)
	_limbs(s,index,body,trim,cloth,mantle)
	_headwear(s,index,trim)

# Attach a shallow dress ornament in the displayed model's rest-frame axes.
# The target rig is independent and may have very different spine angles.
static func _display_attach(s:Skeleton3D,bone:String,name:String)->Node3D:
	var anchor:=_attach(s,bone,name)
	if anchor==null:return null
	var carrier:=Node3D.new()
	carrier.name="AjusteAlModelo"
	anchor.add_child(carrier)
	var rest:=s.get_bone_global_rest(s.find_bone(bone))
	carrier.basis=rest.basis.orthonormalized().inverse()
	return carrier

static func apply_visible_model(s:Skeleton3D,index:int)->void:
	if not is_instance_valid(s) or index<4 or index>=8:return
	_clear(s)
	var palette:Array=PALETTES[index]
	var trim:Color=palette[2]
	var tint:Color=palette[0]
	var gem:Color=GEMS[index]
	var chest:=_display_attach(s,"Spine01","Insignia")
	if chest:
		var k:=Kit.new()
		# Class-specific centre position: measured against the actual original
		# concept model, rather than applying the canonical rig's whole garment.
		var center:Vector3=[Vector3(0,5.0,15.0),Vector3(0,7.5,19.5),Vector3(0,5.5,14.8),Vector3(0,4.4,17.2)][index-4]
		var r:float=[4.9,4.7,5.0,5.4][index-4]
		k.emblem(center,r,index,trim.lightened(0.06),gem,tint.darkened(0.30))
		if index==4 or index==6:
			for side in [-1.0,1.0]:
				k.tube([center+Vector3(side*r*0.60,r*0.41,-0.2),center+Vector3(side*r*0.87,r*0.56,-0.5)],0.25,trim)
		elif index==5:
			k.jewel(center+Vector3(0,-r-1.8,0),1.5,2.5,0.7,gem)
			k.tube([center+Vector3(0,-r*.75,0),center+Vector3(0,-r-1.6,0)],0.25,trim)
		elif index==7:
			for side in [-1.0,1.0]:k.plate(center+Vector3(side*7.2,1.8,-.8),[Vector2(-1.5,2.2),Vector2(1.6,1.8),Vector2(1.2,-2.6),Vector2(-1.2,-2.6)],tint,trim,0.7)
		k.finish(chest,"Insignia")
	var hips:=_display_attach(s,"Hips","Talisman")
	if hips:
		var b:=Kit.new()
		var offset:Vector3=[Vector3(-7,-2,13.8),Vector3(3,-6,19.5),Vector3(6,-5,15.8),Vector3(0,-3,18.5)][index-4]
		if index==6:
			# Closed folio talisman, held against the belt so it never crosses
			# hands during the animations.
			b.plate(offset,[Vector2(-4.1,6),Vector2(4.1,6),Vector2(4.1,-6),Vector2(-4.1,-6)],Color("47333e"),trim,1.1)
			b.emblem(offset+Vector3(0,1,1.4),2.7,index,trim,gem,tint)
			b.tube([offset+Vector3(-3.2,5.0,1.3),offset+Vector3(-3.2,-5.0,1.3)],0.23,trim)
		else:
			b.plate(offset,[Vector2(-3.2,3.8),Vector2(3.2,3.8),Vector2(2.8,-4.1),Vector2(0,-7),Vector2(-2.8,-4.1)],tint.darkened(0.12),trim,0.8)
			b.jewel(offset+Vector3(0,-1.6,1.15),1.45,2.1,0.7,gem)
		b.finish(hips,"Talisman")
