extends RefCounted
## Presentation-only lighting profile for the original Sanctuary of Eclipse.
## Warm stone/gold, a cool sky separation and finite local accents. Apply
## after desktop_graphics.apply(), which continues to own resolution/MSAA/atlas.
## No camera, avatar transform, gameplay clock, floor or scene logic changes.
const ROOT_NAME := "AstralSanctuaryAccentLights"
static var _directional_filter:int=-1

const ENV_PROPERTIES := [
	"background_color","ambient_light_source","ambient_light_color","ambient_light_energy","tonemap_mode","tonemap_exposure","tonemap_white","tonemap_agx_white","tonemap_agx_contrast",
	"ssao_enabled","ssao_radius","ssao_intensity","ssao_power","ssao_detail",
	"glow_enabled","glow_intensity","glow_strength","glow_bloom","glow_blend_mode","glow_hdr_threshold","glow_hdr_scale","glow_hdr_luminance_cap",
	"fog_enabled","fog_mode","fog_light_color","fog_light_energy","fog_density","fog_depth_begin","fog_depth_end","fog_depth_curve","fog_sky_affect","fog_sun_scatter","fog_aerial_perspective",
	"adjustment_enabled","adjustment_brightness","adjustment_contrast","adjustment_saturation"
]
const LIGHT_PROPERTIES := [
	"rotation","visible","light_color","light_energy","light_angular_distance","shadow_enabled","shadow_opacity","shadow_blur","shadow_bias","shadow_normal_bias",
	"directional_shadow_mode","directional_shadow_split_1","directional_shadow_split_2","directional_shadow_split_3","directional_shadow_blend_splits","directional_shadow_fade_start","directional_shadow_max_distance"
]

# These coincide with the existing crystal or lantern sources rather than
# introducing floating video-game lighting that tracks the player's body.
const ACCENTS := [
	{"name":"AquamarineCrystal","position":Vector3(0,0.86,-3),"color":Color("90e2d4"),"range":2.70,"energy":1.38},
	{"name":"AmberWestLantern","position":Vector3(-5.0,1.08,-1.8),"color":Color("ffc978"),"range":2.80,"energy":2.05},
	{"name":"CyanNorthLantern","position":Vector3(1.78,1.08,-5.55),"color":Color("80d6e5"),"range":2.70,"energy":1.85},
	{"name":"AmberEchoGarden","position":Vector3(5,1.40,28),"color":Color("eec984"),"range":3.25,"energy":2.05}
]

static func is_advanced() -> bool:
	return RenderingServer.get_current_rendering_method()=="forward_plus"

## RenderingServer exposes a setter, not a getter for this filter. Sharing
## this setter with desktop_graphics keeps F9, rollback and A/B synchronized.
static func configure_directional_filter(quality:int) -> void:
	if is_advanced() and quality>=0 and _directional_filter!=quality:
		RenderingServer.directional_soft_shadow_filter_set_quality(quality)
		_directional_filter=quality

static func active_local_limit(preset: int, advanced: bool) -> int:
	return [2,3,4][clampi(preset,0,2)] if advanced else [1,2,2][clampi(preset,0,2)]

## A/B and opt-out can restore the actual pre-profile values, not a guessed
## approximation of the prior renderer. No resource objects are replaced.
static func snapshot(arena: Node3D, environment: Environment, sun: DirectionalLight3D, fill: DirectionalLight3D) -> Dictionary:
	var result := {"environment":_properties(environment,ENV_PROPERTIES),"sun":_properties(sun,LIGHT_PROPERTIES),"fill":_properties(fill,LIGHT_PROPERTIES),"local":{},"base_casters":{},"shadow_filter":_directional_filter if is_advanced() else -1}
	for ground in _base_shadow_casters(arena):
		result.base_casters[String(arena.get_path_to(ground))]=ground.cast_shadow
	var local: Node3D=arena.get_node_or_null(ROOT_NAME) as Node3D if is_instance_valid(arena) else null
	if is_instance_valid(local):
		result.local.visible=local.visible
		var lights := {}
		for child in local.get_children():
			if child is OmniLight3D:
				lights[String(child.name)]=_properties(child,["position","visible","light_color","light_energy","omni_range","omni_attenuation","shadow_enabled"])
		result.local.lights=lights
	return result

static func restore(arena: Node3D, environment: Environment, sun: DirectionalLight3D, fill: DirectionalLight3D, previous: Dictionary) -> void:
	_restore_properties(environment,previous.get("environment",{}))
	_restore_properties(sun,previous.get("sun",{}))
	_restore_properties(fill,previous.get("fill",{}))
	configure_directional_filter(int(previous.get("shadow_filter",-1)))
	if not is_instance_valid(arena):
		return
	for path in previous.get("base_casters",{}):
		var ground:=arena.get_node_or_null(NodePath(path)) as GeometryInstance3D
		if is_instance_valid(ground):ground.cast_shadow=int(previous.base_casters[path])
	var local: Node3D=arena.get_node_or_null(ROOT_NAME) as Node3D
	if previous.get("local",{}).is_empty():
		clear_local_accents(arena)
	elif is_instance_valid(local):
		local.visible=bool(previous.local.visible)
		for child in local.get_children():
			_restore_properties(child,previous.local.lights.get(String(child.name),{}))

static func clear_local_accents(arena: Node3D) -> void:
	if not is_instance_valid(arena):
		return
	var local := arena.get_node_or_null(ROOT_NAME)
	if is_instance_valid(local):
		arena.remove_child(local)
		local.queue_free()

static func apply(arena: Node3D, environment: Environment, sun: DirectionalLight3D, fill: DirectionalLight3D, preset: int=1) -> Node3D:
	preset=clampi(preset,0,2)
	var advanced := is_advanced()
	if is_instance_valid(environment):
		_apply_environment(environment,preset,advanced)
	# The old 96 m underlay was casting shadow onto the new continuous
	# receiver only centimetres away. With an orthographic camera this
	# generated repeating light-space bands in Vulkan, then increasing the
	# normal bias to hide them erased genuine projected actor shadows.
	# Remove ONLY the redundant base from the caster set; it still receives
	# light and keeps its geometry, navigation and physics untouched.
	for ground in _base_shadow_casters(arena):
		ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if advanced:
		# A native A/B found the hard filter was cleaner than stochastic PCF
		# on this orthographic scene. At 4096px and the tight two-split range
		# it yields a smooth readable cast without a screen-space effect.
		configure_directional_filter(RenderingServer.SHADOW_QUALITY_HARD)
	if is_instance_valid(sun):
		# A lateral warm key defines stone relief and leaves a visible shadow
		# on the paving; the profile does not alter the orthographic camera.
		sun.rotation_degrees=Vector3(-48,-52,0)
		sun.light_color=Color("ffdfba")
		sun.light_energy=1.58 if advanced else 0.94
		sun.shadow_enabled=true
		sun.shadow_opacity=0.95
		sun.shadow_bias=0.015 if advanced else 0.065
		sun.shadow_normal_bias=0.12 if advanced else 0.78
		sun.shadow_blur=[0.95,1.15,1.30][preset]
		sun.light_angular_distance=0.0
		# Retain the validated GL single-frustum path. Vulkan can now use the
		# genuine two-split caster setup without the old self-shadow bands.
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if advanced else DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_split_1=0.30
		sun.directional_shadow_split_2=0.55
		sun.directional_shadow_split_3=0.78
		sun.directional_shadow_blend_splits=advanced
		sun.directional_shadow_fade_start=0.92 if advanced else 0.89
		sun.directional_shadow_max_distance=36.0 if advanced else 27.5
	if is_instance_valid(fill):
		# A cool opposite light gives dark cloth and silhouettes a clean sky
		# edge without an added screen outline or a moving character lamp.
		fill.rotation_degrees=Vector3(-23,128,0)
		fill.light_color=Color("98cbea")
		fill.light_energy=0.37 if advanced else 0.29
		fill.shadow_enabled=false
		fill.visible=true
	return _apply_accents(arena,preset,advanced)

static func _apply_environment(env: Environment, preset: int, advanced: bool) -> void:
	env.background_color=Color("172b3c")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("a5c0e2")
	env.ambient_light_energy=0.49 if advanced else 0.42
	# Preserve highlight detail in Forward+'s HDR render, while the fallback
	# retains familiar linear output and never enables unsupported RD passes.
	env.tonemap_mode=Environment.TONE_MAPPER_AGX if advanced else Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure=1.15 if advanced else 1.0
	env.tonemap_white=1.0
	env.tonemap_agx_white=12.0
	env.tonemap_agx_contrast=1.16
	env.adjustment_enabled=advanced
	env.adjustment_brightness=1.03
	env.adjustment_contrast=1.05
	env.adjustment_saturation=1.04
	# Only the native premium render path gets SSAO, HDR glow or depth haze.
	# Fog begins behind the normal avatar plane to keep the central action
	# sharp, and no volumetric buffer or GI pass is requested.
	var rich := advanced and preset>0
	env.ssao_enabled=rich
	env.ssao_radius=0.80 if preset==1 else 0.94
	env.ssao_intensity=0.68 if preset==1 else 0.82
	env.ssao_power=1.10
	env.ssao_detail=0.35
	env.glow_enabled=rich
	env.glow_bloom=0.0
	env.glow_intensity=0.30 if preset==1 else 0.36
	env.glow_strength=0.92 if preset==1 else 1.02
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold=1.0
	env.glow_hdr_scale=1.6
	env.glow_hdr_luminance_cap=4.0
	env.fog_enabled=rich
	env.fog_mode=Environment.FOG_MODE_DEPTH
	env.fog_light_color=Color("7596b8")
	env.fog_light_energy=0.40
	env.fog_density=0.01
	env.fog_depth_begin=19.5
	env.fog_depth_end=36.0
	env.fog_depth_curve=1.70
	env.fog_sky_affect=0.25
	env.fog_sun_scatter=0.0
	env.fog_aerial_perspective=0.0

static func _apply_accents(arena: Node3D, preset: int, advanced: bool) -> Node3D:
	if not is_instance_valid(arena):
		return null
	var group := arena.get_node_or_null(ROOT_NAME) as Node3D
	if not is_instance_valid(group):
		group=Node3D.new()
		group.name=ROOT_NAME
		arena.add_child(group)
	group.visible=true
	var limit := active_local_limit(preset,advanced)
	for i in range(ACCENTS.size()):
		var spec: Dictionary=ACCENTS[i]
		var light := group.get_node_or_null(String(spec.name)) as OmniLight3D
		if not is_instance_valid(light):
			light=OmniLight3D.new()
			light.name=String(spec.name)
			group.add_child(light)
		light.position=spec.position
		light.light_color=spec.color
		light.light_energy=float(spec.energy)*(1.0 if advanced else 0.34)
		light.omni_range=spec.range
		light.omni_attenuation=1.65
		light.shadow_enabled=false
		light.light_volumetric_fog_energy=0.0
		light.visible=i<limit
	return group

static func _base_shadow_casters(arena:Node3D) -> Array[MeshInstance3D]:
	var targets:Array[MeshInstance3D]=[]
	if not is_instance_valid(arena):return targets
	for child in arena.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var size:Vector3=child.mesh.size
			if size.x>=40.0 and size.z>=40.0 and size.y<0.50 and child.position.y<0.02:
				targets.append(child as MeshInstance3D)
	return targets

static func _properties(object: Object, keys: Array) -> Dictionary:
	var result := {}
	if is_instance_valid(object):
		for key in keys:
			result[key]=object.get(key)
	return result

static func _restore_properties(object: Object, state: Dictionary) -> void:
	if is_instance_valid(object):
		for key in state:
			object.set(key,state[key])
