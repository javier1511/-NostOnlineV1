extends RefCounted
## Timing and expressive blending of the retained fantasy-game clips. The virtual contact
## clock, rather than a video or a physical fighting technique, determines the
## accent frame. No new game-world movement or real-world choreography is authored.
const STAGES := ["echo1","echo2","echo3","heavy1","heavy2","burst"]
const CONTACTS := {"echo1":0.16/0.44,"echo2":0.19/0.48,"echo3":0.24/0.62,"heavy1":0.28/0.76,"heavy2":0.28/0.76,"burst":0.28/0.76}
const DURATIONS := {"echo1":0.44,"echo2":0.48,"echo3":0.62,"heavy1":0.76,"heavy2":0.76,"burst":0.76}
# Visual review of the retained fantasy avatar clips: the third cyan gesture
# reaches its readable accent earlier than its nominal catalog cue. The gold
# finisher retains its original timing with the original game's spell accent.
const CATALOG_ANCHORS := {"echo1":0.38,"echo2":0.38,"echo3":0.17,"heavy1":0.38,"heavy2":0.38,"burst":0.38}
# Two simple pace parameters per individual signature. +/- controls only the
# relative clock speed on either side of the in-game accent; source poses
# and the beginning and end of the catalog clip remain intact.
const FINAL_TEMPO := {
	"JJJ":Vector2(-0.16,0.12), "JJK":Vector2(-0.49,0.30),
	"JKJ":Vector2(0.19,-0.23), "JKK":Vector2(-0.30,-0.32),
	"KJJ":Vector2(0.30,0.18), "KJK":Vector2(0.10,-0.52),
	"KKJ":Vector2(-0.29,0.45), "KKK":Vector2(-0.50,-0.35),
}
const STAGE_TEMPO := {"echo1":Vector2(-0.08,0.04),"echo2":Vector2(0.08,0.05),"echo3":Vector2(-0.08,0.05),"heavy1":Vector2(-0.24,0.12),"heavy2":Vector2(-0.14,-0.10),"burst":Vector2(-0.22,-0.16)}
## Merge retained original fantasy gesture keys into the existing catalog
## finisher envelope, to vary each visual signature without new roots or mechanics.
const GESTURE_MIX := {"JJJ":0.0,"JJK":0.68,"JKJ":0.32,"JKK":0.83,"KJJ":0.53,"KJK":0.57,"KKJ":0.16,"KKK":1.0}
const TEMPO_BINS := 30
const ARC_BLEND := 0.48

static func install(lib: AnimationLibrary, catalog_mode: bool, stylized: AnimationLibrary = null) -> void:
	var originals := {}
	for name in STAGES:
		if not lib.has_animation(name):
			continue
		originals[name] = lib.get_animation(name)
		var retimed := _create_variant(originals[name],name,STAGE_TEMPO[name],catalog_mode)
		lib.remove_animation(name)
		lib.add_animation(name,retimed)
	for pattern in FINAL_TEMPO:
		var basename := "burst" if pattern.ends_with("K") else "echo3"
		if not originals.has(basename):
			continue
		var gesture: Animation = stylized.get_animation(basename) if catalog_mode and stylized and stylized.has_animation(basename) else null
		lib.add_animation("finish_"+pattern,_create_variant(originals[basename],basename,FINAL_TEMPO[pattern],catalog_mode,gesture,GESTURE_MIX[pattern]))

static func normalized_source_time(t: float, contact: float, anchor: float, tempo: Vector2) -> float:
	if t <= contact:
		var u := clampf(t/maxf(contact,0.001),0,1)
		return anchor*(u+tempo.x*u*(1.0-u))
	var u := clampf((t-contact)/maxf(1.0-contact,0.001),0,1)
	return anchor+(1.0-anchor)*(u+tempo.y*u*(1.0-u))

static func _motion_curve(source: Animation, start: float, finish: float) -> PackedFloat32Array:
	# Generic animation editor metric: aggregate visual pose change, not a
	# physical movement model. Reallocate sample time away from abrupt peaks.
	var curve := PackedFloat32Array([0.0])
	var cumulative := 0.0
	for i in range(TEMPO_BINS):
		var a := source.length*lerpf(start,finish,float(i)/TEMPO_BINS)
		var b := source.length*lerpf(start,finish,float(i+1)/TEMPO_BINS)
		var energy := 0.0
		var count := 0
		for track in range(source.get_track_count()):
			if source.track_get_type(track)==Animation.TYPE_ROTATION_3D:
				var x := source.rotation_track_interpolate(track,a)
				var y := source.rotation_track_interpolate(track,b)
				energy+=pow(x.angle_to(y),2.0)
				count+=1
		cumulative+=sqrt(energy/maxi(1,count))
		curve.append(cumulative)
	for i in range(curve.size()):
		var linear := float(i)/TEMPO_BINS
		curve[i] = lerpf(linear,curve[i]/maxf(cumulative,0.0001),ARC_BLEND) if cumulative>0.0001 else linear
	curve[curve.size()-1]=1.0
	return curve

static func _curve_inverse(curve: PackedFloat32Array, progress: float) -> float:
	var u := clampf(progress,0.0,1.0)
	for i in range(1,curve.size()):
		if u<=curve[i]:
			var f := (u-curve[i-1])/maxf(0.000001,curve[i]-curve[i-1])
			return (float(i-1)+f)/TEMPO_BINS
	return 1.0

static func _visual_warp(t: float, contact: float, anchor: float, tempo: Vector2, before: PackedFloat32Array, after: PackedFloat32Array) -> float:
	# Hold the source endpoints and accent exactly, while gently rounding
	# the motion-clock transitions and distributing the existing pose keys.
	var mapped := normalized_source_time(t,contact,anchor,tempo)
	if t<=contact:
		var u := mapped/maxf(anchor,0.001)
		u=lerpf(u,smoothstep(0.0,1.0,u),0.16)
		return anchor*_curve_inverse(before,u)
	var u := (mapped-anchor)/maxf(1.0-anchor,0.001)
	u=lerpf(u,smoothstep(0.0,1.0,u),0.16)
	return anchor+(1.0-anchor)*_curve_inverse(after,u)

static func _create_variant(source: Animation, basename: String, tempo: Vector2, catalog_mode: bool, gesture: Animation = null, gesture_strength: float = 0.0) -> Animation:
	var clip := source.duplicate() as Animation
	var pulse: float = CONTACTS[basename]
	# The earlier original fantasy animation has a broad accent window.
	var anchor: float = CATALOG_ANCHORS[basename] if catalog_mode else pulse
	var before := _motion_curve(source,0.0,anchor)
	var after := _motion_curve(source,anchor,1.0)
	var duration: float = DURATIONS[basename]
	clip.length = duration
	clip.loop_mode = Animation.LOOP_NONE
	var total_steps := maxi(2,ceili(duration*60.0))
	var times: Array[float] = []
	for i in range(total_steps+1):
		times.append(duration*float(i)/float(total_steps))
	# The gameplay contact always has its own explicit animation key.
	var contact_time := duration*pulse
	if not times.any(func(t): return absf(t-contact_time)<0.00001):
		times.append(contact_time)
		times.sort()
	for track in range(source.get_track_count()):
		var kind := source.track_get_type(track)
		if not kind in [Animation.TYPE_ROTATION_3D,Animation.TYPE_POSITION_3D,Animation.TYPE_SCALE_3D]:
			continue
		for old_key in range(clip.track_get_key_count(track)-1,-1,-1):
			clip.track_remove_key(track,old_key)
		var gesture_track := gesture.find_track(source.track_get_path(track),kind) if gesture and kind==Animation.TYPE_ROTATION_3D else -1
		for t in times:
			var src_t := source.length*_visual_warp(t/duration,pulse,anchor,tempo,before,after)
			var value: Variant
			match kind:
				Animation.TYPE_ROTATION_3D:
					value = source.rotation_track_interpolate(track,src_t).normalized()
					if gesture_track>=0 and gesture_strength>0.0:
						var progress := t/duration
						var envelope := smoothstep(0.04,pulse,progress)*(1.0-smoothstep(pulse,0.91,progress))*gesture_strength
						var style_rotation := gesture.rotation_track_interpolate(gesture_track,progress*gesture.length).normalized()
						value = value.slerp(style_rotation,envelope).normalized()
				Animation.TYPE_POSITION_3D:
					value = source.position_track_interpolate(track,src_t)
				Animation.TYPE_SCALE_3D:
					value = source.scale_track_interpolate(track,src_t)
			clip.track_insert_key(track,t,value)
	return clip
