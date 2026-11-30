extends SceneTree
const VIEW = preload("res://arcade_view.tscn")
const FOCUS = preload("res://combo_ornament_focus.gd")

func _initialize() -> void:
	call_deferred("review")

func sample(orb: Node3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for visual in orb.find_children("*","MeshInstance3D",true,false):
		var material: BaseMaterial3D = visual.get_active_material(0)
		out.append({"node":visual,"resource":visual.material_override,"color":material.albedo_color,"emission":material.emission_energy_multiplier,"position":visual.position,"visible":visual.visible})
	return out

func verify_original(samples: Array[Dictionary], same_resource: bool = false) -> void:
	for old in samples:
		var material: BaseMaterial3D = old.node.get_active_material(0)
		assert(material.albedo_color.is_equal_approx(old.color))
		assert(is_equal_approx(material.emission_energy_multiplier, old.emission))
		assert(old.node.position.is_equal_approx(old.position))
		assert(old.node.visible==old.visible)
		if same_resource:
			assert(old.node.material_override==old.resource)

func review() -> void:
	root.size = Vector2i(1280,720)
	var view:=VIEW.instantiate()
	root.add_child(view)
	view.set_process(false)
	var arena = view.arena
	arena.set_physics_process(false)
	assert(arena.orbs.size()==3 and view.sentinel_titles.size()==1)
	var first: Node3D = arena.orbs[0]
	var second: Node3D = arena.orbs[1]
	var third: Node3D = arena.orbs[2]
	var title: Label3D = view.sentinel_titles[0]
	var baseline: Array[Dictionary] = sample(first)+sample(second)+sample(third)
	var first_baseline:=sample(first)
	var label_color:=title.modulate
	var label_outline:=title.outline_modulate
	var score:int=arena.scores
	var xp:int=arena.xp
	var focus=FOCUS.new()
	focus.bind(arena.orbs,view.sentinel_titles)
	assert(focus._crystals.size()==3)
	verify_original(baseline)
	for i in range(120):
		focus.update(1.0/60.0,1.0,Vector3.ZERO)
	for member in baseline:
		var mat: BaseMaterial3D=member.node.get_active_material(0)
		var expected:=0.78 if member.node.mesh is TorusMesh else 0.72
		assert(absf(mat.albedo_color.r/float(member.color.r)-expected)<0.0002)
		assert(absf(mat.emission_energy_multiplier-member.emission*0.46)<0.0002)
		assert(mat.albedo_color.a==member.color.a and member.node.visible)
		assert(member.node.position.is_equal_approx(member.position))
		assert(member.node.material_override!=member.resource,"Material must be local")
	assert(first.visible and second.visible and third.visible)
	assert(title.modulate.a<0.0001 and title.outline_modulate.a<0.0001 and title.visible,"Both glyph and outline must fade")
	# Moving to a nearby collectible must restore full visibility even with
	# camera focus active. The distant remainder may stay gently attenuated.
	for i in range(120):
		focus.update(1.0/60.0,1.0,first.global_position-Vector3.UP*0.85)
	verify_original(first_baseline)
	# Sentinel information remains fully readable when the sentinel is nearby.
	for i in range(120):
		focus.update(1.0/60.0,1.0,arena.sentinel.global_position)
	assert(title.modulate.is_equal_approx(label_color) and title.outline_modulate.is_equal_approx(label_outline))
	# Simulate a collected orb in this disposable scene; presentation changes
	# must never resurrect it or change actual resources/counters.
	third.visible=false
	for i in range(120):
		focus.update(1.0/60.0,0.0,Vector3.ZERO)
	verify_original(baseline)
	assert(not third.visible and arena.scores==score and arena.xp==xp)
	assert(title.modulate.is_equal_approx(label_color) and title.outline_modulate.is_equal_approx(label_outline))
	focus.reset()
	verify_original(baseline,true)
	assert(not third.visible and title.visible)
	view.free()
	print("ORNAMENT FOCUS QA: 9 local surfaces, dim 22/28%, emission dim 54%, near essence and sentinel retained, glyph/outline synchronized, exact resource restore, no visibility/counter changes.")
	quit()
