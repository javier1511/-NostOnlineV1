extends RefCounted
## PC-only quality profiles. The renderer and game simulation are independent.
const PATH:="user://desktop_graphics_v1.cfg"
const LIGHT_PROFILE=preload("res://astral_sanctuary_lighting.gd")
const PROFILES:=[
	{"name":"Ligero","scale":0.82,"max_width":1600,"msaa":Viewport.MSAA_DISABLED,"atlas":2048,"ao":false,"glow":false},
	{"name":"Equilibrado","scale":1.0,"max_width":1920,"msaa":Viewport.MSAA_2X,"atlas":4096,"ao":true,"glow":true},
	{"name":"Alto","scale":1.0,"max_width":2560,"msaa":Viewport.MSAA_4X,"atlas":4096,"ao":true,"glow":true}
]
var preset:=1
var renderer:=""
var advanced:=false
var storage_path:=PATH
var _atlas_applied:=0
var _shadow_filter_applied:=-1

func setup(read_user:=true) -> void:
	renderer=String(RenderingServer.get_current_rendering_method())
	advanced=renderer=="forward_plus"
	if read_user:
		var cfg:=ConfigFile.new()
		if cfg.load(storage_path)==OK:preset=clampi(int(cfg.get_value("graphics","preset",1)),0,PROFILES.size()-1)

func label()->String:
	return String(PROFILES[preset].name)

func renderer_name()->String:
	return "Forward+ / Vulkan o Direct3D" if advanced else ("Mobile" if renderer=="mobile" else "Compatibilidad OpenGL")

func choose(index:int, persist:=true) -> bool:
	preset=clampi(index,0,PROFILES.size()-1)
	if not persist:return true
	var cfg:=ConfigFile.new()
	cfg.set_value("graphics","preset",preset)
	return cfg.save(storage_path)==OK

func render_size(display_size:Vector2)->Vector2i:
	var p:Dictionary=PROFILES[preset]
	var w:=minf(display_size.x*float(p.scale),float(p.max_width))
	w=maxf(320.0,w)
	return Vector2i(roundi(w),maxi(180,roundi(w*display_size.y/maxf(display_size.x,1.0))))

func apply(viewport:SubViewport,environment:Environment,sun:DirectionalLight3D)->void:
	if not is_instance_valid(viewport):return
	var p:Dictionary=PROFILES[preset]
	viewport.msaa_3d=p.msaa
	if is_instance_valid(environment):
		# WebGL/Compatibility fallback never asks for unsupported RD effects.
		environment.ssao_enabled=advanced and p.ao
		environment.glow_enabled=advanced and p.glow
		environment.ssao_radius=0.90 if preset<2 else 1.05
		environment.ssao_intensity=0.83 if preset<2 else 1.02
		environment.ssao_power=1.15
		environment.ssao_detail=0.35
		environment.glow_intensity=0.22 if preset<2 else 0.30
		environment.glow_bloom=0.0
		environment.glow_hdr_threshold=1.4
		environment.glow_strength=0.78 if preset<2 else 0.94
		if advanced:environment.ambient_light_energy=0.57
	if is_instance_valid(sun):
		sun.shadow_blur=1.25 if preset==0 else 1.8
		sun.light_angular_distance=0.0
	if advanced:
		var filter:=RenderingServer.SHADOW_QUALITY_SOFT_LOW if preset==0 else RenderingServer.SHADOW_QUALITY_SOFT_ULTRA
		# The sanctuary may override the filter after this baseline. Its
		# shared setter avoids a stale cache when F9 or private A/B restores it.
		LIGHT_PROFILE.configure_directional_filter(filter)
		_shadow_filter_applied=filter
	if advanced and _atlas_applied!=int(p.atlas):
		RenderingServer.directional_shadow_atlas_set_size(int(p.atlas),true)
		_atlas_applied=int(p.atlas)
