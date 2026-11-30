extends SceneTree
const FOCUS = preload("res://combo_camera_focus.gd")
const BASE_SIZE := 6.2
const ASPECT := 16.0 / 9.0
const AVATAR_HEIGHT := 1.80
const AVATAR_RADIUS := 0.42
const LOOK_HEIGHT := 0.85

func _initialize() -> void:
	var view_basis := Basis.looking_at(Vector3(-10,-10,-10))
	var low := Vector2.ONE
	var high := Vector2.ZERO
	var hero_screen_height := 0.0
	for direction in range(8):
		var angle := TAU * float(direction) / 8.0
		var target := Vector3(cos(angle),0.0,sin(angle))*1.85
		var focus = FOCUS.new()
		var previous_zoom := 0.0
		var sample: Dictionary
		for frame in range(120):
			sample = focus.update(1.0/60.0,view_basis,Vector3.ZERO,target,true,0.0,false,false)
			assert(absf(sample.zoom_delta-previous_zoom) <= 0.15,"Zoom must not snap")
			previous_zoom = sample.zoom_delta
		assert(absf(sample.zoom_delta - FOCUS.FOCUS_ZOOM)<0.0001)
		var size := BASE_SIZE + float(sample.zoom_delta)
		var center:Vector3 = Vector3.UP*LOOK_HEIGHT + sample.offset
		# Project conservative avatar/target envelopes. These are composition
		# bounds, not gameplay dimensions or colliders.
		for actor_position in [Vector3.ZERO,target]:
			for y in [0.0,AVATAR_HEIGHT]:
				for x in [-AVATAR_RADIUS,AVATAR_RADIUS]:
					for z in [-AVATAR_RADIUS,AVATAR_RADIUS]:
						var relative:Vector3 = actor_position + Vector3(x,y,z) - center
						var projected := Vector2(0.5+relative.dot(view_basis.x)/(ASPECT*size),0.5-relative.dot(view_basis.y)/size)
						low=Vector2(minf(low.x,projected.x),minf(low.y,projected.y))
						high=Vector2(maxf(high.x,projected.x),maxf(high.y,projected.y))
		hero_screen_height = AVATAR_HEIGHT * absf(Vector3.UP.dot(view_basis.y)) / size
		assert(hero_screen_height>=0.28,"Targeted 28 percent height")
		assert(low.x>0.31 and high.x<0.79 and low.y>0.16 and high.y<0.85,"Both avatars must fit inside a HUD-safe composition")
		# Leave focus to ensure the existing travel and temporal framing are
		# fully recovered. Grounded neutral, invalid, flying and fast all release.
		for frame in range(120):
			sample=focus.update(1.0/60.0,view_basis,Vector3.ZERO,target,false,0.0,false,false)
		assert(absf(sample.zoom_delta)<0.0001 and sample.offset.length()<0.0001)
		for frame in range(120):
			sample=focus.update(1.0/60.0,view_basis,Vector3.ZERO,target,true,0.0,false,true)
		assert(absf(sample.zoom_delta-FOCUS.FOCUS_ZOOM_TEMPORAL)<0.0001)
		for frame in range(120):
			sample=focus.update(1.0/60.0,view_basis,Vector3.ZERO,target,true,13.0,true,false)
		assert(absf(sample.zoom_delta)<0.0001 and sample.offset.length()<0.0001)
	var focus30=FOCUS.new()
	var focus60=FOCUS.new()
	for frame in range(15):
		focus30.update(1.0/30.0,view_basis,Vector3.ZERO,Vector3.RIGHT,true,0.0,false,false)
	for frame in range(30):
		focus60.update(1.0/60.0,view_basis,Vector3.ZERO,Vector3.RIGHT,true,0.0,false,false)
	assert(absf(focus30.zoom_delta-focus60.zoom_delta)<0.00001 and focus30.offset.distance_to(focus60.offset)<0.00001)
	print("PRESENTATION FOCUS QA: avatar ", snappedf(hero_screen_height*100.0,0.01),"% height; envelope normalized ",low," to ",high,"; 8 directions; smooth release; travel, flight and temporal safeguards; 30/60 fps independent.")
	quit()
