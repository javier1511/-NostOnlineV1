extends SceneTree
const VIEW = preload("res://arcade_view.tscn")
func _initialize() -> void:
	call_deferred("run_qa")
func tick(arena: Node, count: int, movement := Vector3.ZERO, running := false) -> void:
	for i in range(count):
		arena.advance_combo(1.0/60.0)
		arena.step_mobility(1.0/60.0,movement,running,0.0)
		arena.anim.advance(1.0/60.0)
func press(view: Node, key: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.pressed = true
	view._unhandled_key_input(e)
func changed(arena: Node) -> int:
	var skeleton: Skeleton3D = arena.hero_skeleton
	var count := 0
	for i in range(skeleton.get_bone_count()):
		var n := skeleton.get_bone_name(i)
		if n.begins_with("LeftHand") or n.begins_with("RightHand"):
			if n.length()>9 and skeleton.get_bone_pose_rotation(i).angle_to(skeleton.get_bone_rest(i).basis.get_rotation_quaternion())>0.005:
				count+=1
	return count
func run_qa() -> void:
	var view := VIEW.instantiate()
	root.add_child(view)
	var a = view.arena
	a.set_physics_process(false)
	a.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	assert(a.hero_skeleton.get_bone_count()==54 and a.hand_expression.bound_count==30)
	tick(a,45)
	assert(changed(a)==30 and a.combat_hand_weight==0)
	press(view,KEY_Q)
	tick(a,20)
	assert(changed(a)==30 and a.hand_expression.current_angles().y>15.0)
	press(view,KEY_J)
	for i in range(20):
		tick(a,1)
		if a.combat_hand_weight>0:
			assert(changed(a)==0,"Finger expression must never stack over closed morph")
	tick(a,100)
	assert(a.combat_hand_weight==0 and changed(a)==30)
	a.set_flight(true)
	tick(a,37,Vector3.FORWARD)
	assert(a.flying and changed(a)==30 and a.hand_expression.current_angles().y<9.5)
	print("HAND EXPRESSION QA: 54 bones; 30 articulated in idle, astral and glide; no doubled shape deformation.")
	quit()
