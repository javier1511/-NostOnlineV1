extends RefCounted
## Visual-only, reversible 2D sprite experiment for the retained 3D Monje rig.
## AnimationPlayer/control/rig/collisions stay untouched. Unsupported states
## or classes immediately return to their normal 3D presentation.

const MANIFEST_PATH:="res://assets/demo-almas/sprite-prototype/manifest.json"
const ATLAS_DIRECTORY:="res://assets/demo-almas/sprite-prototype/"
const V16_MANIFEST_PATH:="res://assets/demo-almas/sprite-pilot-v16/manifest.json"
const V24_MANIFEST_PATH:="res://assets/demo-almas/sprite-pilot-v24/manifest.json"
const MONK_CLASS:=3
const DIRECTIONS:=["000","045","090","135","180","225","270","315"]

var enabled:=true:
	set(value):
		enabled=value
		if not value:deactivate()
## Master preference for paged/trimmed atlases. False forces the legacy V8.
## Existing exports containing only V8 or V16 keep working unchanged.
var prefer_v16:=true:
	set(value):
		if value==prefer_v16:return
		prefer_v16=value
		_release_host();_reset_manifest()
## Highest-density atlas first; false selects V16 when the master preference
## is enabled. Missing or invalid pages recover through V16 to V8.
var prefer_v24:=true:
	set(value):
		if value==prefer_v24:return
		prefer_v24=value
		_release_host();_reset_manifest()
## Optional retention of the hidden geometry's 3D cast shadow. The default
## uses the arena's preexisting contact shadow, without duplicate silhouette.
var preserve_cast_shadows:=false
## Paged atlases only: snap the support to the canvas shader's logical lattice.
## Keeping it optional permits exact-anchor comparison against V1.
var snap_v16_support:=true
var direction_hysteresis_degrees:=3.0
var active:=false
var displayed_state:=""
var displayed_direction:=""
var displayed_frame:=-1
var last_error:=""
var fallback_reason:=""
var manifest_version:=0
var manifest_path:=""
var direction_keys:Array[String]=[]
var direction_angles:Array[float]=[]
var sprite:Sprite3D
var _contact_shadow:MeshInstance3D
var use_baked_shadow_v24:=false
var _projected_shadow=preload("res://sprite_projected_shadow.gd").new()
var _host:Node3D
var _mesh_snapshot:Dictionary={}
var _manifest_ready:=false
var _manifest_attempted:=false
var _cell_size:=Vector2i.ZERO
var _pivot:=Vector2.ZERO
var _local_pivot:=Vector2.ZERO
var _pixel_size:=0.01
var _unsnapped_draw_origin:=Vector3.ZERO
var _page_paths:Dictionary={}
var _page_sizes:Dictionary={}
var _page_cache:Dictionary={}
var _displayed_page:=""
var _frames:Dictionary={}
var _regions:Dictionary={}
var _direction_index:=-1

## clip_override and normalized phase_override support paused/manual lab clips.
## anchor is the world-space foot origin and yaw source (arena.hero), if the
## visual host has local style pitch/roll. For a lab model, omit anchor.
func sync(model:Node3D,player:AnimationPlayer,class_id:int,camera:Camera3D,clip_override:String="",phase_override:float=-1.0,anchor:Node3D=null)->bool:
	if not enabled or not is_instance_valid(model) or not is_instance_valid(player) or not is_instance_valid(camera):
		deactivate();return false
	if class_id!=MONK_CLASS:
		# A B-class selector may already have hidden the original monk meshes
		# before sync runs. Preserve that external visibility in this fallback.
		# Call deactivate() BEFORE class selection to restore the exact snapshot.
		_deactivate_with_restore(class_id<4);return false
	var clip:=clip_override if not clip_override.is_empty() else String(player.current_animation)
	var state:=_state_for_clip(clip)
	if state.is_empty() or not _ensure_assets():
		deactivate();return false
	if model!=_host or not is_instance_valid(sprite):
		_release_host()
		_host=model
		_create_sprite()
	var root_node:=anchor if is_instance_valid(anchor) else model
	var direction_angle:=_view_angle(root_node,camera)
	var direction_index:=_select_direction(direction_angle)
	var direction:String=direction_keys[direction_index]
	var frames:Array=_frames[state][direction]
	if frames.is_empty():
		deactivate();return false
	var phase:=_phase_for_player(player,clip,phase_override)
	var frame:=clampi(floori(phase*frames.size()),0,frames.size()-1)
	var record:Dictionary=frames[frame]
	var page:int=record.page
	var page_path:String=_page_paths[state][page]
	var texture:=_texture_for(state,page)
	if texture==null:
		deactivate()
		# Metadata can be valid while a page fails to decode at first use.
		# Recover through the remaining lower-density pilots, rather than
		# leaving the rig hidden after a lazy texture failure.
		if manifest_version==2 and _fallback_after_page_error(last_error):
			return sync(model,player,class_id,camera,clip_override,phase_override,anchor)
		return false
	if not active:
		_hide_host_meshes()
		active=true
	if _displayed_page!=page_path:sprite.texture=texture;_displayed_page=page_path
	if displayed_state!=state or displayed_direction!=direction or displayed_frame!=frame:
		var region:Rect2=record.rect
		_local_pivot=_pivot-record.crop
		sprite.region_rect=region
		# Each trimmed frame carries its original-cell crop origin. A changing
		# transparent margin must never move the actual projected support point.
		sprite.offset=Vector2(region.size.x*0.5-_local_pivot.x,_local_pivot.y-region.size.y*0.5)
		displayed_state=state;displayed_direction=direction;displayed_frame=frame
	# Fixed projected support: direction/phase may change trimmed geometry and
	# its compensating offset together. Orthographic ray depth compensation prevents the bottom of a
	# camera-facing quad meeting the terrain plane before its foot texels.
	# The origin travels exclusively along the view ray; projected support is
	# unchanged and ordinary scene depth testing remains enabled.
	var draw_origin:=root_node.global_position
	if camera.projection==Camera3D.PROJECTION_ORTHOGONAL:
		var towards:=camera.global_basis.z.normalized()
		if towards.y>0.01:
			var below:float=(float(_cell_size.y)-_pivot.y)*_pixel_size*absf(camera.global_basis.y.y)
			var depth:float=(below+0.02)/maxf(towards.y,0.15)
			draw_origin+=towards*depth
	_unsnapped_draw_origin=draw_origin
	sprite.global_transform=Transform3D(Basis.IDENTITY,draw_origin)
	sprite.visible=true
	if _uses_baked_shadow():
		if is_instance_valid(_contact_shadow):_contact_shadow.visible=false
		_sync_projected_shadow(root_node,state,direction_angle,phase,record,texture)
	else:
		_projected_shadow.hide()
		_update_sprite_contact(root_node)
	return true

func _uses_baked_shadow()->bool:
	return use_baked_shadow_v24 and manifest_version==2 and direction_keys.size()==24

func _sync_projected_shadow(anchor:Node3D,state:String,angle:float,phase:float,current:Dictionary,current_tex:Texture2D)->void:
	var sector:=angle/(360.0/float(direction_keys.size()))
	var base:=posmod(floori(sector),direction_keys.size())
	var masks:Array[Dictionary]=[]
	var time_mix:=0.0
	for d in [base,posmod(base+1,direction_keys.size())]:
		var seq:Array=_frames[state][direction_keys[d]]
		var sample_position:=phase*float(seq.size())
		var f0:=posmod(floori(sample_position),seq.size())
		var f1:=posmod(f0+1,seq.size())
		time_mix=fposmod(sample_position,1.0)
		for f in [f0,f1]:
			var sample:Dictionary=seq[f]
			var page_texture:=_texture_for(state,int(sample.page))
			if page_texture==null:
				sample=current;page_texture=current_tex
			masks.append({"texture":page_texture,"rect":sample.rect,"crop":sample.crop})
	_projected_shadow.sync(_host,anchor,Vector2(_cell_size),_pivot,_pixel_size,masks,Vector2(time_mix,fposmod(sector,1.0)))

func _update_sprite_contact(anchor:Node3D)->void:
	# The original projected cast shadow remains. Add only a restrained
	# contact layer below the baked sprite, not another long cast silhouette.
	# It is presentation-only and participates in ordinary scene depth testing.
	if manifest_version!=2:
		if is_instance_valid(_contact_shadow):_contact_shadow.visible=false
		return
	if not is_instance_valid(_contact_shadow):
		_contact_shadow=MeshInstance3D.new()
		_contact_shadow.name="SpriteContactShade"
		var footprint:=PlaneMesh.new()
		footprint.size=Vector2(0.88,0.76)
		_contact_shadow.mesh=footprint
		_contact_shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_contact_shadow.set_meta("sprite_contact_only",true)
		var surface:=ShaderMaterial.new()
		surface.shader=preload("res://arcade_contact_shadow.gdshader")
		surface.set_shader_parameter("opacity",0.47)
		_contact_shadow.material_override=surface
		_host.add_child(_contact_shadow)
		_contact_shadow.top_level=true
	_contact_shadow.global_position=anchor.global_position+Vector3.UP*0.029
	_contact_shadow.global_rotation=Vector3(0.0,anchor.global_rotation.y,0.0)
	_contact_shadow.visible=true

func deactivate()->void:
	_deactivate_with_restore(true)

func dispose()->void:
	_release_host()

## Keep baked palette handling inside this sprite's opaque texels. The canvas
## shader receives only normalized viewport and texture rectangles, so the
## ordinary world tone/edge processing is unaffected by the experiment.
func apply_canvas_palette(material:ShaderMaterial,camera:Camera3D)->void:
	if material==null:return
	var use_mask:=active and is_instance_valid(sprite) and sprite.texture!=null and is_instance_valid(camera) and camera.projection==Camera3D.PROJECTION_ORTHOGONAL
	material.set_shader_parameter("baked_sprite_palette",use_mask)
	if not use_mask:return
	var viewport_rect:Rect2=camera.get_viewport().get_visible_rect()
	var viewport_size:=viewport_rect.size
	var texture_size:=sprite.texture.get_size()
	if viewport_size.x<=0.0 or viewport_size.y<=0.0 or texture_size.x<=0.0 or texture_size.y<=0.0 or camera.size<=0.0:
		material.set_shader_parameter("baked_sprite_palette",false);return
	var support:Vector2=camera.unproject_position(sprite.global_position)-viewport_rect.position
	if manifest_version==2:
		# Recompute from sync's exact, unsnapped origin every call: reapplying
		# after a material/zoom change cannot accumulate spatial drift.
		sprite.global_position=_unsnapped_draw_origin
		var projected:Vector2=camera.unproject_position(_unsnapped_draw_origin)-viewport_rect.position
		var logical_grid:Variant=material.get_shader_parameter("logical_size")
		if snap_v16_support and logical_grid is Vector2 and logical_grid.is_finite() and logical_grid.x>0.0 and logical_grid.y>0.0:
			var snapped:Vector2=(projected/viewport_size*logical_grid).round()/logical_grid*viewport_size
			var delta:=snapped-projected
			var world_per_view_pixel:=camera.size/viewport_size.y
			sprite.global_position=_unsnapped_draw_origin+camera.global_basis.x.normalized()*delta.x*world_per_view_pixel-camera.global_basis.y.normalized()*delta.y*world_per_view_pixel
		support=camera.unproject_position(sprite.global_position)-viewport_rect.position
	var scale:float=_pixel_size*viewport_size.y/camera.size
	var region:Rect2=sprite.region_rect
	var rect_top_left:Vector2=support-_local_pivot*scale
	var rect_size:Vector2=region.size*scale
	material.set_shader_parameter("baked_sprite_mask",sprite.texture)
	material.set_shader_parameter("sprite_screen_rect",Vector4(rect_top_left.x/viewport_size.x,rect_top_left.y/viewport_size.y,rect_size.x/viewport_size.x,rect_size.y/viewport_size.y))
	material.set_shader_parameter("sprite_atlas_rect",Vector4(region.position.x/texture_size.x,region.position.y/texture_size.y,region.size.x/texture_size.x,region.size.y/texture_size.y))

func _deactivate_with_restore(restore_visibility:bool)->void:
	if is_instance_valid(sprite):sprite.visible=false
	if is_instance_valid(_contact_shadow):_contact_shadow.visible=false
	_projected_shadow.hide()
	for mesh in _mesh_snapshot:
		if not is_instance_valid(mesh):continue
		var previous:Dictionary=_mesh_snapshot[mesh]
		mesh.cast_shadow=previous.cast_shadow
		if restore_visibility:mesh.visible=previous.visible
	_mesh_snapshot.clear()
	active=false;displayed_state="";displayed_direction="";displayed_frame=-1;_direction_index=-1;_displayed_page=""

func _release_host()->void:
	deactivate()
	if is_instance_valid(sprite):sprite.queue_free()
	if is_instance_valid(_contact_shadow):_contact_shadow.queue_free()
	_projected_shadow.dispose()
	_contact_shadow=null
	sprite=null;_host=null

func _create_sprite()->void:
	sprite=Sprite3D.new()
	sprite.name="MonkSpritePrototype"
	sprite.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded=false
	sprite.double_sided=true
	sprite.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.alpha_scissor_threshold=0.5
	sprite.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.region_enabled=true
	sprite.centered=true
	sprite.pixel_size=_pixel_size
	# Sprite3D offset is in +Y-up geometry, unlike a 2D image's +Y-down
	# pivot. The support pixel is below center, so the quad moves UP.
	sprite.offset=Vector2(float(_cell_size.x)*0.5-_pivot.x,_pivot.y-float(_cell_size.y)*0.5)
	sprite.visible=false
	_host.add_child(sprite)
	sprite.top_level=true

func _hide_host_meshes()->void:
	# Hide only the visual descendant MeshInstance3D nodes. This includes
	# wardrobe meshes, but excludes the skeleton, game-world nodes and effects
	# attached to the actor rather than the visual host.
	for node in _host.find_children("*","MeshInstance3D",true,false):
		var mesh:=node as MeshInstance3D
		if mesh.has_meta("sprite_contact_only"):continue
		_mesh_snapshot[mesh]={"visible":mesh.visible,"cast_shadow":mesh.cast_shadow}
		if preserve_cast_shadows and not _uses_baked_shadow() and mesh.visible and mesh.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		else:mesh.visible=false

func _state_for_clip(clip:String)->String:
	if clip in ["Idle","idle"]:return "idle"
	if clip in ["style/normal","custom/walk","Walk","Walk_inplace","walk"]:return "walk"
	return ""

func _phase_for_player(player:AnimationPlayer,clip:String,override:float)->float:
	if override>=0.0:return fposmod(override,1.0)
	if not player.has_animation(clip):return 0.0
	var length:=player.get_animation(clip).length
	if length<=0.00001:return 0.0
	# Drive from the actual rig phase, not a separate independent timer.
	return fposmod(player.current_animation_position/length,1.0)

func _view_angle(anchor:Node3D,camera:Camera3D)->float:
	# Orthographic atlas direction represents camera azimuth toward +Z of the
	# model, positive toward +X; use camera basis rather than camera position so
	# moving through an orthographic sanctuary does not change view direction.
	var heading:=anchor.global_basis.z
	var view:=camera.global_basis.z if camera.projection==Camera3D.PROJECTION_ORTHOGONAL else camera.global_position-anchor.global_position
	if Vector2(heading.x,heading.z).length_squared()<0.000001:heading=Vector3.FORWARD*-1
	if Vector2(view.x,view.z).length_squared()<0.000001:return 0.0
	return fposmod(rad_to_deg(atan2(view.x,view.z)-atan2(heading.x,heading.z)),360.0)

func _select_direction(angle:float)->int:
	var step:=360.0/float(direction_keys.size())
	if _direction_index>=0:
		var delta:=absf(rad_to_deg(angle_difference(deg_to_rad(direction_angles[_direction_index]),deg_to_rad(angle))))
		var hysteresis:=clampf(direction_hysteresis_degrees,0.0,8.0)*(step/45.0)
		if delta<=step*0.5+hysteresis:return _direction_index
	_direction_index=posmod(roundi(angle/step),direction_keys.size())
	return _direction_index

func _ensure_assets()->bool:
	if _manifest_ready:return true
	if _manifest_attempted:return false
	_manifest_attempted=true
	if prefer_v16:
		if prefer_v24 and _try_paged_manifest(V24_MANIFEST_PATH):return true
		if _try_paged_manifest(V16_MANIFEST_PATH):return true
	return _load_manifest(MANIFEST_PATH,1)

func loaded_page_count()->int:
	return _page_cache.size()

func _try_paged_manifest(path:String)->bool:
	if not FileAccess.file_exists(path):
		_note_fallback(path,"Manifiesto no encontrado")
		return false
	if _load_manifest(path,2):return true
	_note_fallback(path,last_error)
	_clear_manifest_data()
	return false

func _note_fallback(path:String,reason:String)->void:
	if not fallback_reason.is_empty():fallback_reason+=" | "
	fallback_reason+=path.get_base_dir().get_file()+": "+reason

func _fallback_after_page_error(reason:String)->bool:
	var previous:=manifest_path
	_release_host();_clear_manifest_data()
	_note_fallback(previous,reason)
	if previous==V24_MANIFEST_PATH and prefer_v16 and _try_paged_manifest(V16_MANIFEST_PATH):return true
	return _load_manifest(MANIFEST_PATH,1)

func _reset_manifest()->void:
	_clear_manifest_data();_manifest_attempted=false;last_error="";fallback_reason=""

func _clear_manifest_data()->void:
	_manifest_ready=false;manifest_version=0;manifest_path=""
	_cell_size=Vector2i.ZERO;_pivot=Vector2.ZERO;_local_pivot=Vector2.ZERO
	direction_keys.clear();direction_angles.clear();_direction_index=-1
	_page_paths.clear();_page_sizes.clear();_page_cache.clear();_frames.clear();_regions.clear();_displayed_page=""

func _load_manifest(path:String,expected_version:int)->bool:
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null:return _asset_error("No se encontró el manifiesto de sprites")
	var parsed:Variant=JSON.parse_string(f.get_as_text());f.close()
	if not parsed is Dictionary:return _asset_error("Manifiesto de sprites inválido")
	var data:Dictionary=parsed
	if int(data.get("version",0))!=expected_version:return _asset_error("Versión de sprites no compatible")
	_cell_size=Vector2i(int(data.get("cell_width",0)),int(data.get("cell_height",0)))
	var pivot_data:Variant=data.get("pivot",[])
	if _cell_size.x<1 or _cell_size.y<1 or not pivot_data is Array or pivot_data.size()!=2:
		return _asset_error("Celda o pivote de sprites inválidos")
	_pivot=Vector2(float(pivot_data[0]),float(pivot_data[1]))
	_local_pivot=_pivot
	_pixel_size=float(data.get("pixel_size",0.0))
	if _pivot.x<0.0 or _pivot.x>_cell_size.x or _pivot.y<0.0 or _pivot.y>_cell_size.y or not is_finite(_pixel_size) or _pixel_size<=0.0:
		return _asset_error("Pivote o escala de sprites inválidos")
	var dirs:Variant=data.get("directions",[])
	var angles:Variant=data.get("direction_angles",[])
	var count_dirs:=8
	if expected_version==2:
		match path:
			V24_MANIFEST_PATH:count_dirs=24
			V16_MANIFEST_PATH:count_dirs=16
			_:return _asset_error("Ruta de atlas paginado no compatible")
	if not dirs is Array or dirs.size()!=count_dirs:return _asset_error("Direcciones de sprites incompletas")
	if expected_version==2 and (not angles is Array or angles.size()!=count_dirs):return _asset_error("Ángulos del atlas paginado incompletos")
	direction_keys.clear();direction_angles.clear()
	for i in range(count_dirs):
		var angle:=float(i)*360.0/float(count_dirs)
		var key:String=("%04d"%roundi(angle*10.0)) if expected_version==2 else DIRECTIONS[i]
		if String(dirs[i])!=key:return _asset_error("Dirección del atlas fuera de secuencia: "+String(dirs[i]))
		if angles is Array and angles.size()==count_dirs and not is_equal_approx(float(angles[i]),angle):return _asset_error("Ángulo del atlas fuera de secuencia")
		direction_keys.append(key);direction_angles.append(angle)
	var states:Variant=data.get("states",{})
	if not states is Dictionary:return _asset_error("Estados de sprites incompletos")
	for state in ["idle","walk"]:
		var info:Variant=states.get(state,{})
		if not info is Dictionary:return _asset_error("Estado de sprite inválido: "+state)
		var names:Variant=info.get("pages",[]) if expected_version==2 else [String(info.get("atlas",""))]
		var declared_sizes:Variant=info.get("page_sizes",[])
		if not names is Array or names.is_empty():return _asset_error("Páginas del atlas incompletas")
		if expected_version==2 and (not declared_sizes is Array or declared_sizes.size()!=names.size()):return _asset_error("Tamaños de páginas inválidos")
		var paths:Array[String]=[]
		var sizes:Array[Vector2i]=[]
		for page in range(names.size()):
			var atlas_name:=String(names[page])
			if atlas_name.is_empty() or atlas_name.get_file()!=atlas_name:return _asset_error("Nombre de atlas inválido")
			var atlas_path:=path.get_base_dir().path_join(atlas_name)
			if not ResourceLoader.exists(atlas_path):return _asset_error("Atlas de sprites ausente: "+atlas_name)
			var dimensions:=Vector2i.ZERO
			if expected_version==2:
				var declared:Variant=declared_sizes[page]
				if not declared is Array or declared.size()!=2:return _asset_error("Dimensiones de página inválidas")
				dimensions=Vector2i(int(declared[0]),int(declared[1]))
			else:
				# v1 lacks page_sizes; read its two legacy textures once to verify UVs.
				var tex:=load(atlas_path) as Texture2D
				if tex==null:return _asset_error("No se pudo cargar atlas de sprites: "+atlas_name)
				dimensions=Vector2i(tex.get_size());_page_cache[atlas_path]=tex
			if dimensions.x<1 or dimensions.y<1 or dimensions.x>4096 or dimensions.y>4096:return _asset_error("Dimensiones de atlas fuera de rango")
			paths.append(atlas_path);sizes.append(dimensions)
		var count:=int(info.get("frame_count",0))
		var frames:Variant=info.get("frames",{})
		if count<1 or not frames is Dictionary:return _asset_error("Fotogramas de sprites inválidos")
		if expected_version==2 and not is_equal_approx(float(info.get("fps",0.0)),12.0 if state=="idle" else 24.0):return _asset_error("FPS del atlas paginado inválidos")
		var direction_regions:Dictionary={}
		var direction_frames:Dictionary={}
		for direction in direction_keys:
			var cells:Variant=frames.get(direction,[])
			if not cells is Array or cells.size()!=count:return _asset_error("Faltan fotogramas de "+state+"/"+direction)
			var rects:Array[Rect2]=[]
			var records:Array[Dictionary]=[]
			for cell in cells:
				if not cell is Array or cell.size()!=(7 if expected_version==2 else 4):return _asset_error("Rectángulo de atlas inválido")
				var page_idx:=int(cell[0]) if expected_version==2 else 0
				var start:=1 if expected_version==2 else 0
				var rect:=Rect2(float(cell[start]),float(cell[start+1]),float(cell[start+2]),float(cell[start+3]))
				var crop:=Vector2(float(cell[5]),float(cell[6])) if expected_version==2 else Vector2.ZERO
				if page_idx<0 or page_idx>=sizes.size():return _asset_error("Página de fotograma fuera de rango")
				var dimensions:Vector2i=sizes[page_idx]
				if not rect.position.is_finite() or not rect.size.is_finite() or not crop.is_finite() or rect.position.x<0.0 or rect.position.y<0.0 or rect.size.x<1.0 or rect.size.y<1.0 or rect.end.x>dimensions.x or rect.end.y>dimensions.y:
					return _asset_error("Rectángulo fuera del atlas de sprites")
				if crop.x<0.0 or crop.y<0.0 or crop.x+rect.size.x>_cell_size.x or crop.y+rect.size.y>_cell_size.y:return _asset_error("Recorte de celda fuera del marco original")
				if expected_version==1 and rect.size!=Vector2(_cell_size):return _asset_error("Celda v1 fuera del tamaño original")
				rects.append(rect)
				records.append({"page":page_idx,"rect":rect,"crop":crop})
			direction_regions[direction]=rects
			direction_frames[direction]=records
		_page_paths[state]=paths;_page_sizes[state]=sizes;_regions[state]=direction_regions;_frames[state]=direction_frames
	manifest_version=expected_version;manifest_path=path;_manifest_ready=true;last_error=""
	return true

func _texture_for(state:String,page:int)->Texture2D:
	var path:String=_page_paths[state][page]
	if _page_cache.has(path):return _page_cache[path]
	var tex:=load(path) as Texture2D
	if tex==null:
		last_error="No se pudo cargar página de sprites: "+path.get_file();return null
	var expected:Vector2i=_page_sizes[state][page]
	if Vector2i(tex.get_size())!=expected:
		last_error="Página de sprites no coincide con manifiesto: "+path.get_file();return null
	_page_cache[path]=tex
	return tex

func _asset_error(message:String)->bool:
	last_error=message
	return false
