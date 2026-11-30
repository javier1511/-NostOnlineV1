extends Node3D
var soul_tint:=Color.WHITE
var soul_tint_weight:=0.0
## Thin, original astral filaments attached to individual animated extremities.
## Samples are anchored in space and age independently, never rigid body-side rails.
var history: Array[Vector3] = [] # Compatibility with the original test and reset hook.
var trail := ImmediateMesh.new()
var display: MeshInstance3D
var sparks_mesh := ImmediateMesh.new()
var sparks_display: MeshInstance3D
var wind_mesh := ImmediateMesh.new()
var wind_display: MeshInstance3D
var wind_lines: Array[Dictionary] = []
var wind_elapsed := 0.0
var phase_time := 0.0
var spark_elapsed := 0.0
var streams: Array = [[],[],[],[]]
var sparks: Array[Dictionary] = []
var stream_count := 0
var flow_velocity := Vector3.ZERO
var flow_heading := Vector3.FORWARD
var was_active := false
var next_spark_stream := 0
var ground_peak_time := 0.0
var foot_shadows: Array[MeshInstance3D] = []
var rng := RandomNumberGenerator.new()
const CINEMATIC_FX_SCRIPT := preload("res://blender_mobility_fx.gd")
var cinematic_fx: Node3D
const MAX_SAMPLES := 40
const MAX_SPARKS := 40
const MAX_WIND_LINES := 28

func _ready() -> void:
	rng.seed = 437591
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	display = _mesh_display(trail,mat)
	sparks_display = _mesh_display(sparks_mesh,mat)
	wind_display = _mesh_display(wind_mesh,mat)
	var shadow_texture := GradientTexture2D.new()
	shadow_texture.width = 32
	shadow_texture.height = 32
	shadow_texture.fill = GradientTexture2D.FILL_RADIAL
	shadow_texture.fill_from = Vector2(0.5,0.5)
	shadow_texture.fill_to = Vector2(0.5,0.0)
	shadow_texture.gradient = Gradient.new()
	shadow_texture.gradient.set_color(0,Color.WHITE)
	shadow_texture.gradient.set_color(1,Color(1.0,1.0,1.0,0.0))
	var sole := PlaneMesh.new()
	sole.size = Vector2(0.39,0.60)
	for i in range(2):
		var contact := mat.duplicate() as StandardMaterial3D
		contact.vertex_color_use_as_albedo = false
		contact.albedo_texture = shadow_texture
		contact.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		var shadow := _mesh_display(sole,contact)
		shadow.visible = false
		foot_shadows.append(shadow)
	cinematic_fx = CINEMATIC_FX_SCRIPT.new()
	add_child(cinematic_fx)

func update_cinematic(hero_world: Vector3, direction: Vector3, speed: float, moving: bool, flight: bool, boost: bool, delta: float) -> void:
	cinematic_fx.update_effects(hero_world, direction, speed, moving, flight, boost, delta, soul_tint, soul_tint_weight)

func set_foot_shadow(foot: int, point: Vector3, heading: float, amount: float) -> void:
	var shadow := foot_shadows[foot]
	shadow.visible = amount > 0.005
	if shadow.visible:
		shadow.global_position = point
		shadow.global_rotation.y = heading
		var mat := shadow.material_override as StandardMaterial3D
		mat.albedo_color = Color(0.022,0.035,0.047,amount*0.54)

func _mesh_display(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("preserve_arcade_material",true)
	add_child(node)
	return node

func _palette(flight: bool, boost: bool) -> Color:
	var color:=Color("d8c4ff") if boost else (Color("a8c7ee") if flight else Color("8ce7db"))
	return color.lerp(soul_tint,soul_tint_weight)

## A brief directional wake at launch, acceleration or an astral resonance.
func emit_pulse(position_world: Vector3, direction: Vector3 = Vector3.FORWARD, boosted: bool = false) -> void:
	var heading := Vector3(direction.x,0.0,direction.z).normalized()
	if heading.length_squared() < 0.01:
		heading = Vector3.FORWARD
	var side := Vector3.UP.cross(heading).normalized()
	for i in range(10 if boosted else 7):
		var offset := rng.randf_range(-0.38,0.38)
		var lift := rng.randf_range(-0.06,0.20)
		var start := position_world+side*offset+Vector3.UP*lift-heading*rng.randf_range(0.0,0.16)
		var speed := rng.randf_range(3.0,5.8) if boosted else rng.randf_range(1.7,3.6)
		var drift := -heading*speed+side*offset*1.65+Vector3.UP*(lift*1.7 if boosted else 0.5)
		var tint := Color("edf8ff") if i%3==0 else _palette(true,boosted)
		_add_spark(start,drift,tint,rng.randf_range(0.18,0.30),rng.randf_range(0.025,0.052))

func _add_spark(world_pos: Vector3, world_velocity: Vector3, tint: Color, life: float, size: float) -> void:
	sparks.append({"p":to_local(world_pos),"v":global_basis.inverse()*world_velocity,"stamp":phase_time,"life":life,"size":size,"tint":tint})
	if sparks.size()>MAX_SPARKS:
		sparks.pop_front()

func emit_footfall(point: Vector3, heading: Vector3, strength: float) -> void:
	if is_instance_valid(cinematic_fx):
		cinematic_fx.emit_dust(point,heading,maxf(strength,0.24))
	var side := Vector3.UP.cross(heading)
	for i in range(2 if strength<0.50 else 5):
		var scatter := side*rng.randf_range(-0.85,0.85)
		var drift := (-heading*rng.randf_range(0.8,2.25)+scatter)*strength
		drift.y = rng.randf_range(0.24,0.78)
		var tint := Color("c9b59b") if i < 4 else Color("c5e9dc")
		_add_spark(point+scatter*0.10,drift,tint,rng.randf_range(0.12,0.25),rng.randf_range(0.030,0.059))

## Legacy callers may omit emitters (two thin traces). For the articulated character,
## pass four world positions: left hand, right hand, left foot, right foot.
func update_trail(position_world: Vector3, active: bool, flight: bool, delta: float, boost := false, emitters: Array = [], released_sprint := false, sharp_ground_turn := false) -> void:
	phase_time += delta*(1.15 if released_sprint else 1.0)
	spark_elapsed += delta
	wind_elapsed += delta
	var articulated := emitters.size() >= 4
	var count := 4 if articulated else 2
	if history.is_empty() or count != stream_count:
		for stream in streams:
			stream.clear()
		stream_count = count
		flow_velocity = Vector3.ZERO
	var local_center := to_local(position_world)
	if not active or flight:
		ground_peak_time = 0.0
	if active:
		if was_active and not history.is_empty():
			var movement := local_center-history[0]
			if movement.length()>maxf(2.4,delta*30.0):
				# A reset or teleport cannot leave a ribbon across the whole arena.
				for stream in streams:
					stream.clear()
				flow_velocity = Vector3.ZERO
			else:
				var tracking_rate := 26.0 if sharp_ground_turn else 15.0
				flow_velocity = flow_velocity.lerp(movement/maxf(delta,0.001),1.0-exp(-delta*tracking_rate))
		var flat_velocity := Vector3(flow_velocity.x,0.0,flow_velocity.z)
		var speed := flat_velocity.length()
		ground_peak_time = minf(ground_peak_time+delta,0.11) if not flight and speed >= 11.65 else 0.0
		var wake_gain := 1.0 if flight else lerpf(0.86,1.0,smoothstep(0.0,0.11,ground_peak_time))
		if speed>0.15:
			flow_heading = flat_velocity/speed
		var lateral := Vector3.UP.cross(flow_heading).normalized()
		var intensity := clampf(speed/(15.0 if boost else 10.0),0.3,1.0)
		# Fine wind marks flow past the body, independent of the limb ribbons.
		var rapid := speed > (9.0 if flight else 7.0)
		if articulated and speed > 3.8 and wind_elapsed >= (0.045 if rapid else 0.11):
			wind_elapsed = 0.0
			for side_sign in [-1.0,1.0]:
				var s := float(side_sign)
				var p := local_center+lateral*s*rng.randf_range(0.62,1.18)+flow_heading*rng.randf_range(0.1,0.7)
				p.y += rng.randf_range(-0.6,0.55) if flight else rng.randf_range(-0.55,0.15)
				var length := rng.randf_range(1.2,2.35) if rapid else rng.randf_range(0.55,1.1)
				var tint := Color("f5fbff") if flight else Color("d7fff0")
				tint.a *= wake_gain
				wind_lines.append({"p":p,"h":flow_heading,"side":lateral*s,"stamp":phase_time,"life":rng.randf_range(0.22,0.34),"length":length,"width":rng.randf_range(0.013,0.024),"tint":tint,"flight":flight})
				if rapid and rng.randf()>0.3:
					_add_spark(to_global(p),global_basis*(-flow_heading*rng.randf_range(3.5,6.0)+lateral*s*1.6+Vector3.UP*0.7),Color("fff3c2"),rng.randf_range(0.12,0.23),0.038)
			while wind_lines.size()>MAX_WIND_LINES:
				wind_lines.pop_front()
		history.push_front(local_center)
		if history.size()>20:
			history.pop_back()
		for i in range(count):
			var p: Vector3 = to_local(emitters[i]) if articulated else local_center+lateral*(0.26 if i==0 else -0.26)
			var foot := articulated and i>=2
			var tint := _palette(flight,boost)
			var life := (0.38 if boost else 0.25) if flight else 0.17
			var width := (0.040 if boost else 0.026) if flight else 0.024
			life *= lerpf(0.72,1.0,intensity)
			width *= lerpf(0.70,1.0,intensity)
			tint.a = lerpf(0.60,1.0,intensity)*wake_gain
			if foot:
				life *= 0.74 if flight else 0.58
				width *= 0.72 if flight else 0.54
				tint.a *= 0.80 if flight else 0.62
			var points: Array = streams[i]
			if not was_active and not points.is_empty() and p.distance_to(points[0]["p"])>0.6:
				points.clear()
			# Every physics step retains its real animated endpoint. Intermediate
			# points are filtered during rendering, so foot/hand attachment is precise.
			if points.is_empty() or p.distance_squared_to(points[0]["p"])>0.000008:
				points.push_front({"p":p,"stamp":phase_time,"life":life,"width":width,"tint":tint,"heading":flow_heading})
				if points.size()>MAX_SAMPLES:
					points.pop_back()
		if articulated and spark_elapsed >= (0.055 if boost else 0.095):
			spark_elapsed=0.0
			var idx := next_spark_stream%count
			next_spark_stream += 1
			var world_point: Vector3 = emitters[idx]
			var spark_velocity := global_basis*(-flow_heading*rng.randf_range(1.8,4.2)*(1.0 if boost else 0.58)+Vector3.UP*rng.randf_range(-0.13,0.20)+lateral*rng.randf_range(-0.25,0.25))
			_add_spark(world_point,spark_velocity,Color("ebfff8") if not flight else Color("e3e6ff"),rng.randf_range(0.16,0.28),rng.randf_range(0.025,0.045))
			# Speed streaks outside the silhouette, with ground dust vs. aerial wind.
			if speed > (9.0 if flight else 7.0):
				for side_sign in [-1.0,1.0]:
					var offset := lateral*float(side_sign)*rng.randf_range(0.42,0.86)
					var streak := position_world+global_basis*offset-Vector3.UP*(0.10 if flight else 0.58)
					var drift := global_basis*(-flow_heading*rng.randf_range(5.0,9.5)+lateral*float(side_sign)*0.65+Vector3.UP*(0.15 if flight else 0.85))
					var wind_tint := Color("d8edff") if flight else Color("b6f6d7")
					_add_spark(streak,drift,wind_tint,rng.randf_range(0.23,0.34),rng.randf_range(0.045,0.067))
	else:
		flow_velocity = flow_velocity.lerp(Vector3.ZERO,1.0-exp(-delta*15.0))
	was_active = active
	_render_trails(count)
	_render_sparks()
	_render_wind(delta*0.37 if sharp_ground_turn else 0.0)

func _render_wind(turn_aging: float) -> void:
	wind_mesh.clear_surfaces()
	for i in range(wind_lines.size()-1,-1,-1):
		if turn_aging > 0.0 and not wind_lines[i].flight:
			wind_lines[i].stamp -= turn_aging
		if phase_time-float(wind_lines[i].stamp)>=float(wind_lines[i].life):
			wind_lines.remove_at(i)
	if wind_lines.is_empty():
		return
	var facing := _view_basis().z.normalized()
	wind_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for line in wind_lines:
		var age := phase_time-float(line.stamp)
		var t := age/float(line.life)
		var h: Vector3 = line.h
		var side: Vector3 = line.side
		var head: Vector3 = line.p-h*age*3.0+side*age*0.85
		var tail := head-h*float(line.length)*(0.75+0.4*t)+side*0.15
		var mid := head.lerp(tail,0.30)
		var width := float(line.width)*(1.0-t*0.65)
		var edge := h.cross(facing).normalized()*width
		var bright: Color = line.tint
		bright.a *= sin(PI*clampf(t,0.04,0.96))*0.82
		var transparent := bright
		transparent.a = 0.0
		for vertex in [[head,transparent],[mid+edge,bright],[mid-edge,bright],[mid+edge,bright],[tail,transparent],[mid-edge,bright]]:
			wind_mesh.surface_set_color(vertex[1])
			wind_mesh.surface_add_vertex(vertex[0])
	wind_mesh.surface_end()

func _view_basis() -> Basis:
	var camera := get_viewport().get_camera_3d()
	if camera:
		return global_basis.inverse()*camera.global_basis
	return Basis.IDENTITY

func _render_trails(count: int) -> void:
	trail.clear_surfaces()
	var facing := _view_basis().z.normalized()
	for i in range(count):
		var points: Array = streams[i]
		while not points.is_empty() and phase_time-float(points.back()["stamp"]) >= float(points.back()["life"]):
			points.pop_back()
		if points.size()<2:
			continue
		trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for k in range(points.size()):
			var sample: Dictionary = points[k]
			var center: Vector3 = sample["p"]
			var older: Vector3 = points[mini(k+1,points.size()-1)]["p"]
			var newer: Vector3 = points[maxi(k-1,0)]["p"]
			var direction := (newer-older).normalized()
			var side := direction.cross(facing).normalized()
			if side.length_squared()<0.01:
				side = Vector3.RIGHT
			var age := clampf((phase_time-float(sample["stamp"]))/float(sample["life"]),0.0,1.0)
			var fade := pow(1.0-age,1.55)
			if k>0 and k<points.size()-1:
				center = center.lerp((newer+older)*0.5,0.32)
			# The wake barely drifts back along each sample's own heading. During
			# curved flight the ribbon preserves the path instead of pivoting rigidly.
			var heading: Vector3 = sample["heading"]
			center -= heading*age*age*0.12
			var width := float(sample["width"])*pow(1.0-age,0.72)
			var tint: Color = sample["tint"]
			tint = tint.lerp(Color.WHITE,0.38*(1.0-age))
			tint.a = fade*0.88*float(sample["tint"].a)
			trail.surface_set_color(tint)
			trail.surface_add_vertex(center-side*width)
			trail.surface_set_color(tint)
			trail.surface_add_vertex(center+side*width)
		trail.surface_end()

func _render_sparks() -> void:
	sparks_mesh.clear_surfaces()
	for i in range(sparks.size()-1,-1,-1):
		if phase_time-float(sparks[i]["stamp"]) >= float(sparks[i]["life"]):
			sparks.remove_at(i)
	if sparks.is_empty():
		return
	var view := _view_basis()
	var facing := view.z.normalized()
	sparks_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for spark in sparks:
		var age := phase_time-float(spark["stamp"])
		var t := age/float(spark["life"])
		var center: Vector3 = spark["p"]+spark["v"]*age+Vector3.UP*age*0.05
		var velocity: Vector3 = spark["v"]
		var tangent := velocity-facing*velocity.dot(facing)
		var projected_speed := tangent.length()
		tangent = tangent.normalized() if projected_speed>0.01 else view.y.normalized()
		var side := tangent.cross(facing).normalized()
		var r := float(spark["size"])*pow(1.0-t,0.6)
		var length := r*(1.5+minf(projected_speed*0.65,3.3))
		var col: Color = spark["tint"]
		col.a = pow(1.0-t,1.4)*0.85
		for p in [center+tangent*r,center+side*r,center-tangent*length,center+tangent*r,center-tangent*length,center-side*r]:
			sparks_mesh.surface_set_color(col)
			sparks_mesh.surface_add_vertex(p)
	sparks_mesh.surface_end()
