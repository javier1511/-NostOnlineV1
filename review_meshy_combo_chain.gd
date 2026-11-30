extends SceneTree
## Three rapid taps must play all three full authored takes, even when the
## same AnimationPlayer clip is selected on consecutive queued actions.
const GAME=preload("res://arcade_view.tscn")
const DT=1.0/60.0
func _initialize():call_deferred("run")
func run():
	var view=GAME.instantiate();root.add_child(view)
	var a=view.arena;a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	a.motion_assignments.storage_path="user://qa_meshy_chain_%d.cfg"%OS.get_process_id();a.motion_assignments.load_assignments()
	a.combo_audio.enabled=false
	var dummy=a.training_echoes[0]
	# Preserve the target's existing practice behavior; select a nearby actor.
	a.hero.position=dummy.node.position+Vector3(0.0,0.0,1.10);a.hero.position.y=0.0
	var starts:Array=[];var hits:Array=[]
	var total_power:=[0.0]
	a.combo.action_started.connect(func(_action,_stage):starts.append([String(a.combo_visual_clip),float(a.combo.current_action_duration())]))
	a.combo.impact.connect(func(_action,stage,power):hits.append([stage,a.combo.current_contact_time(),a.anim.current_animation_position]);total_power[0]+=power)
	assert(a.request_combo("light"));assert(a.request_combo("light"));assert(a.request_combo("heavy"))
	var clocks:Dictionary={}
	for i in range(700):
		a.advance_combo(DT);a.step_mobility(DT,Vector3.ZERO,false,0.0);a.anim.advance(DT)
		if a.combo.is_executing():
			var idx:int=a.combo.combo_count
			if not clocks.has(idx):clocks[idx]=[a.anim.current_animation_position,0.0]
			clocks[idx][1]=maxf(clocks[idx][1],a.anim.current_animation_position)
		if a.combo.phase=="idle":break
	assert(a.combo.phase=="idle" and a.combo.last_chain_pattern=="JJK")
	assert(starts.size()==3 and hits.size()==13 and is_equal_approx(total_power[0],52.0),str([starts.size(),hits.size(),total_power]))
	for stage in range(1,4):
		assert(clocks[stage][0]<0.12,"A queued clip did not begin at its start; stage "+str(stage))
		assert(clocks[stage][1]>float(starts[stage-1][1])-0.12,"Truncated take at stage "+str(stage))
	print("MESHY COMBO CHAIN PASS: JJK covers three complete takes and ",hits.size()," visual markers; power ",total_power[0],". Initial/end animation times ",clocks)
	view.free();quit()
