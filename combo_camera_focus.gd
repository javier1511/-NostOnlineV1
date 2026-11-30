extends RefCounted
## Cosmetic orthographic framing for the original arcade arena.
## Returns additive presentation offsets only: never changes nodes, projection,
## controls, game clocks, player or target positions, roll, or orientation.
const FOCUS_DISTANCE := 2.10
const FOCUS_ZOOM := -1.0
const FOCUS_ZOOM_TEMPORAL := -0.68
const ENTER_RATE := 9.0
const EXIT_RATE := 5.0
const TRACK_RATE := 10.5
const OFFSET_LIMIT := 1.0

var weight := 0.0
var offset := Vector3.ZERO
var zoom_delta := 0.0

func reset() -> void:
	weight = 0.0
	offset = Vector3.ZERO
	zoom_delta = 0.0

func update(delta: float, view_basis: Basis, avatar_position: Vector3, target_position: Vector3, focus_active: bool, horizontal_speed: float, airborne: bool, temporal_active: bool) -> Dictionary:
	var dt := maxf(delta, 0.0)
	var to_target := target_position - avatar_position
	var valid_pair := to_target.length() > 0.01 and to_target.length() <= FOCUS_DISTANCE
	var eligible := focus_active and valid_pair and not airborne
	# Motion beyond the local arena presentation smoothly loses focus rather
	# than fighting the existing travel lead and flight framing.
	var travel_weight := 1.0 - smoothstep(3.8, 7.0, maxf(horizontal_speed, 0.0))
	var desired_weight := travel_weight if eligible else 0.0
	var weight_rate := ENTER_RATE if desired_weight > weight else EXIT_RATE
	weight = lerpf(weight, desired_weight, 1.0 - exp(-weight_rate * dt))
	if weight < 0.0001 and desired_weight <= 0.0:
		weight = 0.0
	# Project the group midpoint into the camera's existing horizontal/up
	# plane. A translation along its depth axis is unnecessary in orthographic.
	# The small screen-plane framing adjustment leaves room for labels.
	var right := view_basis.x.normalized()
	var up := view_basis.y.normalized()
	var midpoint := to_target * 0.50
	var projected := right * midpoint.dot(right) + up * midpoint.dot(up)
	var desired_offset := Vector3.ZERO
	if eligible:
		desired_offset = (projected + up * 0.045).limit_length(OFFSET_LIMIT) * travel_weight
	# Separate target tracking from weight, so losing or changing the target
	# fades the last composition out smoothly instead of snapping to a new origin.
	var tracking_rate := TRACK_RATE if eligible else EXIT_RATE
	offset = offset.lerp(desired_offset, 1.0 - exp(-tracking_rate * dt))
	var desired_zoom := (FOCUS_ZOOM_TEMPORAL if temporal_active else FOCUS_ZOOM) * desired_weight
	zoom_delta = lerpf(zoom_delta, desired_zoom, 1.0 - exp(-weight_rate * dt))
	if weight == 0.0 and offset.length() < 0.0001:
		offset = Vector3.ZERO
	if weight == 0.0 and absf(zoom_delta) < 0.0001:
		zoom_delta = 0.0
	return {"offset":offset,"zoom_delta":zoom_delta,"weight":weight}
