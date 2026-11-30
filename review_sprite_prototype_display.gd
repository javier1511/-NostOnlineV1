extends SceneTree
## Non-invasive test of all atlas directions, phase selection and fallback.
const PROTOTYPE=preload("res://sprite_prototype_display.gd")
func _initialize()->void:call_deferred("run")

func _animation_player(parent:Node3D)->AnimationPlayer:
	var player=AnimationPlayer.new();parent.add_child(player)
	var base=AnimationLibrary.new();var idle=Animation.new();idle.length=4.0;idle.loop_mode=Animation.LOOP_LINEAR;base.add_animation("Idle",idle);var other=Animation.new();other.length=1.0;base.add_animation("Special",other);player.add_animation_library("",base)
	var style=AnimationLibrary.new();var walk=Animation.new();walk.length=1.0;walk.loop_mode=Animation.LOOP_LINEAR;style.add_animation("normal",walk);player.add_animation_library("style",style)
	return player

func _mesh(parent:Node,visible_state:bool)->MeshInstance3D:
	var node=MeshInstance3D.new();node.mesh=BoxMesh.new();parent.add_child(node);node.visible=visible_state;return node

func _aim(camera:Camera3D,anchor:Node3D,angle:float)->void:
	var yaw:=deg_to_rad(angle)
	camera.global_position=anchor.global_position+Vector3(sin(yaw)*6.0,4.0,cos(yaw)*6.0)
	camera.look_at(anchor.global_position)

func run()->void:
	var proto=PROTOTYPE.new()
	var args:=OS.get_cmdline_user_args()
	if args.has("--legacy"):proto.prefer_v16=false
	elif args.has("--v16"):proto.prefer_v24=false
	assert(proto._state_for_clip("Idle")=="idle")
	assert(proto._state_for_clip("style/normal")=="walk")
	assert(proto._state_for_clip("Walk")=="walk")
	assert(proto._state_for_clip("style/sprint")=="")
	assert(proto._state_for_clip("fantasy_combat/soul_gather")=="")
	if args.has("--parse-only"):
		print("SPRITE PROTOTYPE PARSE PASS");quit(0);return
	if not proto._ensure_assets():
		push_error("Atlas validation failed: "+proto.last_error);quit(1);return
	if args.has("--v16") and proto.manifest_path!=proto.V16_MANIFEST_PATH:
		push_error("Requested atlas V16 not loaded: "+proto.fallback_reason);quit(1);return
	if args.has("--v24") and proto.manifest_path!=proto.V24_MANIFEST_PATH:
		push_error("Requested atlas V24 not loaded: "+proto.fallback_reason);quit(1);return
	if args.has("--legacy"):assert(proto.manifest_version==1)
	var version:int=proto.manifest_version
	var dir_count:int=proto.direction_keys.size()
	var expected_dirs:=24 if proto.manifest_path==proto.V24_MANIFEST_PATH else (16 if version==2 else 8)
	assert(dir_count==expected_dirs)
	if version==2:assert(proto.loaded_page_count()==0)
	var world=Node3D.new();root.add_child(world)
	var anchor=Node3D.new();world.add_child(anchor);anchor.position=Vector3(2.0,0.7,-3.0)
	var model=Node3D.new();anchor.add_child(model);model.rotation.x=0.18;model.rotation.z=0.15
	var mesh=_mesh(model,true);var skeleton=Skeleton3D.new();model.add_child(skeleton)
	var hidden=_mesh(skeleton,false);var outside=_mesh(world,true)
	var player=_animation_player(model);player.play("Idle");player.advance(0.0)
	var camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;world.add_child(camera);camera.current=true
	var palette:=ShaderMaterial.new();var palette_shader:=Shader.new()
	palette_shader.code="shader_type canvas_item; uniform bool baked_sprite_palette=false; uniform sampler2D baked_sprite_mask:filter_nearest; uniform vec4 sprite_screen_rect; uniform vec4 sprite_atlas_rect; uniform vec2 logical_size=vec2(640.0,360.0); void fragment(){if(baked_sprite_palette){vec2 p=(floor(UV*logical_size)+0.5)/logical_size; COLOR=texture(baked_sprite_mask,(p-sprite_screen_rect.xy)/max(sprite_screen_rect.zw,vec2(0.00001))*sprite_atlas_rect.zw+sprite_atlas_rect.xy);}}"
	palette.shader=palette_shader
	var logical:=Vector2(640,360);palette.set_shader_parameter("logical_size",logical)
	_aim(camera,anchor,0.0)
	assert(proto.sync(model,player,3,camera,"Idle",0.0,anchor))
	assert(proto.active and not mesh.visible and not hidden.visible and outside.visible)
	assert(skeleton.visible and is_instance_valid(player) and player.current_animation=="Idle")
	if version==2:assert(proto.loaded_page_count()==1)
	var initial_pixel_size:float=proto.sprite.pixel_size
	var checked:=0
	var pages_seen:Dictionary={}
	var cropped_count:=0
	for state in ["idle","walk"]:
		var clip:String="Idle" if state=="idle" else "style/normal"
		for i in range(dir_count):
			_aim(camera,anchor,proto.direction_angles[i])
			var id:String=proto.direction_keys[i]
			var regions:Array=proto._regions[state][id]
			for frame in range(regions.size()):
				var phase:float=(float(frame)+0.5)/regions.size()
				assert(proto.sync(model,player,3,camera,clip,phase,anchor))
				assert(proto.manifest_version==version)
				assert(proto.displayed_direction==id and proto.displayed_frame==frame)
				assert(proto.sprite.region_rect==regions[frame])
				var record:Dictionary=proto._frames[state][id][frame]
				var crop:Vector2=record.crop
				var region:Rect2=record.rect
				var local_pivot:Vector2=proto._pivot-crop
				var expected_offset:=Vector2(region.size.x*0.5-local_pivot.x,local_pivot.y-region.size.y*0.5)
				assert(proto._local_pivot==local_pivot and proto.sprite.offset.is_equal_approx(expected_offset))
				assert(proto.sprite.pixel_size==initial_pixel_size)
				var page_path:String=proto._page_paths[state][record.page]
				pages_seen[page_path]=true
				assert(proto._page_cache[page_path]==proto.sprite.texture)
				if region.size!=Vector2(proto._cell_size):cropped_count+=1
				assert(camera.unproject_position(proto.sprite.global_position).distance_to(camera.unproject_position(anchor.global_position))<0.01)
				assert((proto.sprite.global_position-anchor.global_position).dot(camera.global_basis.z)>0.0)
				proto.apply_canvas_palette(palette,camera)
				assert(palette.get_shader_parameter("baked_sprite_palette")==true)
				assert(palette.get_shader_parameter("baked_sprite_mask")==proto.sprite.texture)
				var view_rect:Rect2=camera.get_viewport().get_visible_rect()
				var screen:Vector4=palette.get_shader_parameter("sprite_screen_rect")
				var atlas:Vector4=palette.get_shader_parameter("sprite_atlas_rect")
				var top_left:=Vector2(screen.x,screen.y)*view_rect.size
				var screen_size:=Vector2(screen.z,screen.w)*view_rect.size
				var expected_support:Vector2=top_left+(local_pivot/region.size)*screen_size
				var actual_support:=camera.unproject_position(proto.sprite.global_position)-view_rect.position
				var anchor_support:=camera.unproject_position(anchor.global_position)-view_rect.position
				assert(expected_support.distance_to(actual_support)<0.01)
				if version==2:
					var lattice:=actual_support/view_rect.size*logical
					var shift:Vector2=(actual_support-anchor_support)/view_rect.size*logical
					assert(lattice.distance_to(lattice.round())<0.001)
					assert(absf(shift.x)<=0.5001 and absf(shift.y)<=0.5001)
					var previous_origin:Vector3=proto.sprite.global_position
					proto.apply_canvas_palette(palette,camera)
					assert(proto.sprite.global_position.is_equal_approx(previous_origin))
				else:assert(actual_support.distance_to(anchor_support)<0.01)
				assert(screen_size.is_equal_approx(region.size*initial_pixel_size*view_rect.size.y/camera.size))
				var texture_size:Vector2=proto.sprite.texture.get_size()
				assert((Vector2(atlas.x,atlas.y)*texture_size).is_equal_approx(proto.sprite.region_rect.position))
				assert((Vector2(atlas.z,atlas.w)*texture_size).is_equal_approx(proto.sprite.region_rect.size))
				checked+=1
	assert(proto.loaded_page_count()==pages_seen.size())
	assert(checked==(1656 if dir_count==24 else (1104 if dir_count==16 else 472)))
	if version==2:assert(cropped_count>0)
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE;proto.apply_canvas_palette(palette,camera);assert(palette.get_shader_parameter("baked_sprite_palette")==false)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	var step:=360.0/float(dir_count)
	var hys:float=proto.direction_hysteresis_degrees*step/45.0
	var first:String=proto.direction_keys[0]
	_aim(camera,anchor,0.0);proto.sync(model,player,3,camera,"Idle",0.0,anchor)
	_aim(camera,anchor,step*0.5+hys*0.4);proto.sync(model,player,3,camera,"Idle",0.0,anchor);assert(proto.displayed_direction==first)
	_aim(camera,anchor,step*0.5+hys+1.0);proto.sync(model,player,3,camera,"Idle",0.0,anchor);assert(proto.displayed_direction==proto.direction_keys[1])
	_aim(camera,anchor,0.0);anchor.rotation.y=deg_to_rad(step);proto.sync(model,player,3,camera,"Idle",0.0,anchor);assert(proto.displayed_direction==proto.direction_keys[dir_count-1])
	anchor.rotation.y=0.0;_aim(camera,anchor,0.0)
	player.seek(2.0,true);proto.sync(model,player,3,camera,"",-1.0,anchor);assert(proto.displayed_frame==floori(proto._regions.idle[first].size()*0.5))
	player.play("style/normal");player.advance(0.0);player.seek(0.5,true);proto.sync(model,player,3,camera,"",-1.0,anchor);assert(proto.displayed_state=="walk" and proto.displayed_frame==floori(proto._regions.walk[first].size()*0.5))
	# Orthographic panning and model translation must not cause azimuth or support jitter.
	camera.position+=Vector3(3.0,1.0,-2.0);anchor.position+=Vector3(-2.0,0.3,3.0)
	proto.sync(model,player,3,camera,"Idle",0.33,anchor);assert(proto.displayed_direction==first and camera.unproject_position(proto.sprite.global_position).distance_to(camera.unproject_position(anchor.global_position))<0.01)
	assert(not proto.sync(model,player,3,camera,"Special",0.0,anchor));assert(mesh.visible and not hidden.visible and outside.visible and not proto.sprite.visible)
	proto.apply_canvas_palette(palette,camera);assert(palette.get_shader_parameter("baked_sprite_palette")==false)
	assert(proto.sync(model,player,3,camera,"Idle",0.0,anchor));proto.enabled=false;assert(mesh.visible and not hidden.visible and not proto.active)
	proto.enabled=true;proto.preserve_cast_shadows=true;var original_shadow=mesh.cast_shadow
	assert(proto.sync(model,player,3,camera,"Idle",0.0,anchor));assert(mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	proto.deactivate();assert(mesh.visible and mesh.cast_shadow==original_shadow and not hidden.visible)
	proto.preserve_cast_shadows=false
	assert(proto.sync(model,player,3,camera,"Idle",0.0,anchor));mesh.visible=false
	assert(not proto.sync(model,player,4,camera,"Idle",0.0,anchor));assert(not mesh.visible and not hidden.visible and outside.visible)
	mesh.visible=true
	assert(proto.sync(model,player,3,camera,"Idle",0.0,anchor));proto.deactivate();assert(mesh.visible and not hidden.visible)
	# Switching the optional atlas at runtime is safe and retains V1 as a fallback.
	if version==2:
		proto.snap_v16_support=false
		assert(proto.sync(model,player,3,camera,"Idle",0.0,anchor))
		proto.apply_canvas_palette(palette,camera)
		assert(camera.unproject_position(proto.sprite.global_position).distance_to(camera.unproject_position(anchor.global_position))<0.01)
		if dir_count==24:
			# A simulated decode failure exercises the same automatic chain
			# without corrupting any real atlas or imported texture.
			assert(proto._fallback_after_page_error("QA simulated page decode failure") and proto.manifest_path==proto.V16_MANIFEST_PATH)
			assert(proto.sync(model,player,3,camera,"Idle",0.0,anchor))
			assert(proto._fallback_after_page_error("QA simulated V16 decode failure") and proto.manifest_version==1)
			assert(proto.sync(model,player,3,camera,"Idle",0.0,anchor))
			proto.deactivate();assert(mesh.visible and not hidden.visible)
			# Explicitly lower quality for matched V16 review, then force V8.
			proto.prefer_v24=false
			assert(proto.sync(model,player,3,camera,"Idle",0.0,anchor) and proto.manifest_path==proto.V16_MANIFEST_PATH)
			proto.deactivate();assert(mesh.visible and not hidden.visible)
		proto.prefer_v16=false
		assert(proto.sync(model,player,3,camera,"Idle",0.0,anchor) and proto.manifest_version==1)
		proto.deactivate();assert(mesh.visible and not hidden.visible)
	proto.dispose();await process_frame
	print("SPRITE PROTOTYPE PASS|manifest v",version,"|",checked," atlas cells and palette-mask rectangles|",dir_count," directions per state|",pages_seen.size()," pages|",cropped_count," trimmed cells|fixed pivot|manual and rig phase|hysteresis|class/clip/disabled fallback|visibility and shadows restored")
	quit(0)
