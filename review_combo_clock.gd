extends SceneTree
const MODEL = preload("res://eclipse_combo.gd")

func _initialize() -> void:
	call_deferred("run")

func pattern_check(pattern: String, step: float) -> void:
	var combo = MODEL.new()
	var contacts: Array = []
	var started: Array = []
	var observed_queues: Array = []
	var on_started := func(action, idx):
		started.append([action,idx])
		observed_queues.append(combo.queued_pattern())
		assert(combo.current_action_elapsed()==0.0)
		assert(combo.action_progress()==0.0)
	var on_impact := func(action, idx, power):
		var expected: float = 18.0+5*(idx-1) if action=="heavy" else 10.0+4*(idx-1)
		assert(is_equal_approx(power,expected))
		assert(is_equal_approx(combo.current_action_elapsed(),combo.current_contact_time()))
		assert(combo.action_progress()>0.0 and combo.action_progress()<1.0)
		combo.confirm_impact()
		var meter = combo.meter
		combo.confirm_impact()
		assert(meter==combo.meter)
		contacts.append([action,idx,power])
	combo.action_started.connect(on_started)
	combo.impact.connect(on_impact)
	for char in pattern:
		assert(combo.request_action("light" if char=="J" else "heavy"))
	assert(combo.planned_pattern()==pattern)
	assert(combo.queued_pattern()==pattern.substr(1))
	assert(not combo.request_action("light"))
	var time := 0.0
	while combo.phase!="idle" and time<4.0:
		combo.advance(step)
		time += step
	assert(combo.phase=="idle")
	assert(started.size()==3 and contacts.size()==3)
	assert(combo.last_chain_pattern==pattern)
	assert(observed_queues==["",pattern.substr(2),""])
	assert(combo.queued_pattern().is_empty() and combo.chain_pattern.is_empty())
	assert(combo.current_action_elapsed()==0.0 and combo.action_progress()==0.0)
	combo.action_started.disconnect(on_started)
	combo.impact.disconnect(on_impact)

func run() -> void:
	for pattern in ["JJJ","JJK","JKJ","JKK","KJJ","KJK","KKJ","KKK"]:
		for step in [1.0/120,1.0/60,1.0/30,1.0/15,0.217]:
			pattern_check(pattern,step)
	var combo = MODEL.new()
	var on_impact := func(_a,_s,_p): combo.confirm_impact()
	combo.impact.connect(on_impact)
	assert(combo.request_action("light"))
	combo.advance(combo.current_contact_time())
	var exact = combo.current_action_elapsed()
	combo.advance(0.025)
	assert(is_equal_approx(combo.current_action_elapsed(),exact))
	assert(combo.hitstop_remaining>0.0)
	combo.advance(combo.hitstop_remaining + combo.current_action_duration()-combo.current_contact_time())
	assert(combo.phase=="chain_window")
	assert(combo.action_progress()==1.0)
	assert(is_equal_approx(combo.current_action_elapsed(),combo.current_action_duration()))
	assert(is_equal_approx(combo.chain_window_progress(),1.0))
	combo.advance(0.39)
	assert(combo.phase=="chain_window")
	assert(combo.request_action("heavy"))
	assert(combo.chain_pattern=="JK" and combo.combo_count==2)
	assert(combo.current_action_elapsed()==0.0)
	var before = combo.meter
	combo.advance(0.1)
	assert(before==combo.meter)
	combo.reset()
	assert(combo.phase=="idle" and combo.queued_pattern().is_empty() and combo.last_chain_pattern.is_empty())
	combo.impact.disconnect(on_impact)
	print("PRESENTATION CLOCK QA: 8 chains at 5 frame steps, deterministic markers, no duplicate rewards, atomic queue, hitstop hold, .45s continuation and reset.")
	quit()
