extends RefCounted
## A deterministic, original arcade chain of close-range actions. All time values are
## local real seconds, so the arena can suspend its world actors without changing
## the game's global time scale or interrupting the player's controls.

signal action_started(action: String, step: int)
signal impact(action: String, step: int, power: float)
signal combo_ended()
signal input_buffer_changed(pattern: String)
signal chain_window_opened(remaining: float)
signal time_stop_started(duration: float)
signal time_stop_ended()
signal slow_started(duration: float)
signal slow_ended()

const MAX_CHAIN := 3
const CHAIN_WINDOW := 0.45
const MAX_METER := 100.0
const TIME_STOP_COST := 60.0
const TIME_STOP_DURATION := 2.4
const TIME_STOP_COOLDOWN := 9.0
const SLOW_COST := 30.0
const SLOW_DURATION := 4.0
const SLOW_COOLDOWN := 8.0
const SLOW_WORLD_RATE := 0.28
const LIGHT_TOTALS := [0.44, 0.48, 0.62]
const LIGHT_PULSES := [0.16, 0.19, 0.24]
const HEAVY_TOTAL := 0.76
const HEAVY_PULSE := 0.28
const HITSTOP_LIGHT := 0.067
const HITSTOP_ACCENT := 0.095
const EPSILON := 0.000001

var phase := "idle"
var phase_remaining := 0.0
var combo_count := 0
var meter := 80.0
var time_stop_remaining := 0.0
var time_stop_cooldown := 0.0
var hitstop_remaining := 0.0
var slow_remaining := 0.0
var slow_cooldown := 0.0
var chain_pattern := ""
var last_chain_pattern := ""
var active_action := ""
var queued_action := ""
var queued_second := ""
var light_duration_override := 0.0

var _action_duration := 0.0
var _contact_time := 0.0
var _recovery_duration := 0.0
var _action_power := 0.0
var _impact_confirmed := false
var _contact_times: Array[float] = []
var _contact_index := 0
var _segment_end := 0.0
var _stage_charged := false

func reset() -> void:
	var was_frozen := time_stop_remaining > 0.0
	var was_slow := slow_remaining > 0.0
	var had_chain := combo_count > 0
	var had_buffer := not queued_action.is_empty() or not queued_second.is_empty()
	phase = "idle"
	phase_remaining = 0.0
	combo_count = 0
	meter = 80.0
	time_stop_remaining = 0.0
	time_stop_cooldown = 0.0
	hitstop_remaining = 0.0
	slow_remaining = 0.0
	slow_cooldown = 0.0
	chain_pattern = ""
	last_chain_pattern = ""
	active_action = ""
	queued_action = ""
	queued_second = ""
	_action_duration = 0.0
	_contact_time = 0.0
	_recovery_duration = 0.0
	_action_power = 0.0
	_impact_confirmed = false
	_contact_times.clear()
	_contact_index = 0
	_segment_end = 0.0
	_stage_charged = false
	if had_buffer:
		input_buffer_changed.emit("")
	if had_chain:
		combo_ended.emit()
	if was_frozen:
		time_stop_ended.emit()
	if was_slow:
		slow_ended.emit()

func is_executing() -> bool:
	return phase == "windup" or phase == "recovery"

func action_locked() -> bool:
	return is_executing()

func current_action_duration() -> float:
	return _action_duration

## Authoritative presentation clock. It stays fixed while hitstop is active,
## reaches the precise contact marker, and holds its endpoint during a chain window.
func current_action_elapsed() -> float:
	match phase:
		"windup":
			return clampf(_contact_time-phase_remaining,0.0,_action_duration)
		"recovery":
			return clampf(_segment_end-phase_remaining,0.0,_action_duration)
		"chain_window":
			return _action_duration
	return 0.0

func current_contact_time() -> float:
	return _contact_time

func current_contact_index() -> int:
	return _contact_index

func current_contact_count() -> int:
	return _contact_times.size()

## Called synchronously by the presentation when an actor chooses a real
## imported combo. One action plays its entire animation at its native cadence;
## its authored visual accents share the action's power and temporal charge.
func use_animation_timing(duration: float, contact_phases: Array) -> void:
	if phase != "windup" or not is_equal_approx(phase_remaining,_contact_time):
		return
	var markers: Array[float] = []
	var total := maxf(0.20,duration)
	for fraction in contact_phases:
		var instant := clampf(float(fraction)*total,0.07,total-0.07)
		if markers.is_empty() or instant>markers.back()+0.045:
			markers.append(instant)
	if markers.is_empty():
		markers.append(total*0.40)
	_contact_times=markers
	_action_duration=total
	_contact_time=markers[0]
	phase_remaining=_contact_time
	_contact_index=0
	_segment_end=markers[1] if markers.size()>1 else total
	_recovery_duration=_segment_end-_contact_time

func action_progress() -> float:
	if _action_duration <= EPSILON:
		return 0.0
	return current_action_elapsed()/_action_duration

func queued_pattern() -> String:
	return _action_symbol(queued_action)+_action_symbol(queued_second)

func planned_pattern() -> String:
	return chain_pattern+queued_pattern()

func _action_symbol(action: String) -> String:
	return "J" if action == "light" else ("K" if action == "heavy" else "")

func chain_window_progress() -> float:
	return clampf(phase_remaining/CHAIN_WINDOW,0.0,1.0) if phase == "chain_window" else 0.0

func world_frozen() -> bool:
	return time_stop_remaining > 0.0 or hitstop_remaining > 0.0

func can_time_stop() -> bool:
	return slow_remaining <= 0.0 and time_stop_remaining <= 0.0 and time_stop_cooldown <= 0.0 and meter >= TIME_STOP_COST

func world_rate() -> float:
	return 0.0 if world_frozen() else (SLOW_WORLD_RATE if slow_remaining > 0.0 else 1.0)

func request_action(action: String) -> bool:
	if action == "time_stop":
		return _activate_time_stop()
	if action == "slow":
		if slow_remaining > 0.0 or time_stop_remaining > 0.0 or slow_cooldown > 0.0 or meter < SLOW_COST:
			return false
		meter -= SLOW_COST
		slow_remaining = SLOW_DURATION
		slow_cooldown = SLOW_COOLDOWN
		slow_started.emit(SLOW_DURATION)
		return true
	if action != "light" and action != "heavy":
		return false
	if phase == "idle" or phase == "chain_window":
		_begin_action(action)
		return true
	# Buffer at most the remaining stages, so rapid triple taps are not lost.
	if combo_count < MAX_CHAIN and queued_action.is_empty():
		queued_action = action
		input_buffer_changed.emit(queued_pattern())
		return true
	if MAX_CHAIN-combo_count >= 2 and not queued_action.is_empty() and queued_second.is_empty():
		queued_second = action
		input_buffer_changed.emit(queued_pattern())
		return true
	return false

func _activate_time_stop() -> bool:
	if not can_time_stop():
		return false
	meter = maxf(0.0, meter - TIME_STOP_COST)
	time_stop_remaining = TIME_STOP_DURATION
	time_stop_cooldown = TIME_STOP_COOLDOWN
	time_stop_started.emit(TIME_STOP_DURATION)
	return true

func _begin_action(action: String) -> void:
	combo_count += 1
	chain_pattern += _action_symbol(action)
	active_action = action
	var is_heavy := action == "heavy"
	_action_duration = HEAVY_TOTAL if is_heavy else float(LIGHT_TOTALS[combo_count-1])
	if not is_heavy and light_duration_override > 0.0:
		_action_duration = light_duration_override
	_contact_time = HEAVY_PULSE if is_heavy else float(LIGHT_PULSES[combo_count-1])
	_recovery_duration = _action_duration - _contact_time
	_action_power = (18.0 + 5.0 * float(combo_count-1)) if is_heavy else (10.0 + 4.0 * float(combo_count-1))
	_impact_confirmed = false
	_stage_charged = false
	_contact_times = [_contact_time]
	_contact_index = 0
	_segment_end = _action_duration
	phase = "windup"
	phase_remaining = _contact_time
	action_started.emit(active_action, combo_count)

func _complete_phase() -> void:
	match phase:
		"windup":
			phase = "recovery"
			phase_remaining = _recovery_duration
			impact.emit(active_action, combo_count, _action_power/maxi(1,_contact_times.size()))
		"recovery":
			if _contact_index+1 < _contact_times.size():
				_contact_index += 1
				_contact_time=_contact_times[_contact_index]
				_segment_end=_contact_times[_contact_index+1] if _contact_index+1<_contact_times.size() else _action_duration
				_recovery_duration=_segment_end-_contact_time
				_impact_confirmed=false
				phase="windup"
				phase_remaining=0.0
				_complete_phase()
			elif combo_count >= MAX_CHAIN:
				_finish_chain()
			elif not queued_action.is_empty():
				var next := queued_action
				# Promote BEFORE announcing the next logical stage. A presentation
				# observer sees the remaining queue and active pattern atomically.
				queued_action = queued_second
				queued_second = ""
				_begin_action(next)
				input_buffer_changed.emit(queued_pattern())
			else:
				phase = "chain_window"
				phase_remaining = CHAIN_WINDOW
				chain_window_opened.emit(CHAIN_WINDOW)
		"chain_window":
			_finish_chain()

## Only contact confirmed by the arena gets hitstop and temporal charge.
func confirm_impact() -> void:
	if phase != "recovery" or _impact_confirmed:
		return
	_impact_confirmed = true
	# Brief virtual animation punctuation, visible on both 30 and 60 FPS
	# displays; the chain/energy rules and action durations are unchanged.
	hitstop_remaining = minf(0.044,HITSTOP_LIGHT) if current_contact_count()>1 and _contact_index+1<current_contact_count() else (HITSTOP_ACCENT if active_action == "heavy" or combo_count == MAX_CHAIN else HITSTOP_LIGHT)
	if _stage_charged:
		return
	_stage_charged=true
	var charge := 12.0 if active_action == "heavy" else 8.0
	if combo_count == MAX_CHAIN:
		charge += 8.0
	meter = minf(MAX_METER,meter+charge)

func _finish_chain() -> void:
	last_chain_pattern = chain_pattern
	var had_buffer := not queued_pattern().is_empty()
	phase = "idle"
	phase_remaining = 0.0
	combo_count = 0
	chain_pattern = ""
	active_action = ""
	queued_action = ""
	queued_second = ""
	_action_duration = 0.0
	_contact_time = 0.0
	_recovery_duration = 0.0
	_action_power = 0.0
	_impact_confirmed = false
	_contact_times.clear()
	_contact_index=0
	_segment_end=0.0
	_stage_charged=false
	if had_buffer:
		input_buffer_changed.emit("")
	combo_ended.emit()

func advance(delta: float) -> void:
	var was_slow := slow_remaining > 0.0
	slow_remaining = maxf(0.0,slow_remaining-delta)
	slow_cooldown = maxf(0.0,slow_cooldown-delta)
	if was_slow and slow_remaining <= 0.0:
		slow_ended.emit()
	# Split a frame at timing boundaries rather than dropping its remainder. The
	# pulse and chain timing are therefore stable even on a slower web client.
	var remaining := maxf(delta, 0.0)
	while remaining > EPSILON:
		var slice := remaining
		var impact_paused := hitstop_remaining > 0.0
		var time_stopped := time_stop_remaining > 0.0
		if impact_paused:
			slice = minf(slice, hitstop_remaining)
		elif phase != "idle":
			slice = minf(slice, phase_remaining)
		if time_stopped:
			slice = minf(slice, time_stop_remaining)
		if slice <= EPSILON:
			# Normalize tiny residuals before selecting the next timing boundary.
			if impact_paused and hitstop_remaining <= EPSILON:
				hitstop_remaining = 0.0
			elif time_stopped and time_stop_remaining <= EPSILON:
				time_stop_remaining = 0.0
				time_stop_ended.emit()
			elif phase != "idle" and phase_remaining <= EPSILON:
				_complete_phase()
			else:
				break
			continue
		remaining -= slice
		time_stop_cooldown = maxf(0.0, time_stop_cooldown - slice)
		if time_stopped:
			time_stop_remaining = maxf(0.0, time_stop_remaining - slice)
		if impact_paused:
			hitstop_remaining = maxf(0.0, hitstop_remaining - slice)
		elif phase != "idle":
			phase_remaining = maxf(0.0, phase_remaining - slice)
		if time_stopped and time_stop_remaining <= EPSILON:
			time_stop_remaining = 0.0
			time_stop_ended.emit()
		if not impact_paused and phase != "idle" and phase_remaining <= EPSILON:
			_complete_phase()
