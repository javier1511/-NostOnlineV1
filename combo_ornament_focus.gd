extends RefCounted
## Optional presentation-only controller for peripheral decor.
## Restricts edits to materials of explicitly supplied essence-crystal visuals
## and the text/outline alpha of explicitly supplied peripheral world labels.
## Never changes node visibility, mesh transforms, collectibility or game state.
const CRYSTAL_LIGHT_LOSS := 0.28
const CRYSTAL_RING_LIGHT_LOSS := 0.22
const EMISSION_LOSS := 0.54
const RESPONSE_RATE := 9.0
const ESSENCE_CLEAR_DISTANCE := 1.7
const ESSENCE_REMOTE_DISTANCE := 2.7
const LABEL_CLEAR_DISTANCE := 2.7
const LABEL_REMOTE_DISTANCE := 3.8

var _crystals: Array[Dictionary] = []
var _titles: Array[Dictionary] = []

func bind(orb_roots: Array, peripheral_titles: Array) -> void:
	# Rebinding is safe after a presentation-scene reset; never nest duplicates.
	reset()
	_crystals.clear()
	_titles.clear()
	for orb in orb_roots:
		if not is_instance_valid(orb) or not orb is Node3D:
			continue
		var ornaments: Array[Dictionary] = []
		for child in orb.find_children("*","MeshInstance3D",true,false):
			var visual := child as MeshInstance3D
			# The current crystal surfaces all use dedicated one-surface meshes.
			# Leave unknown shader/multi-surface resources untouched.
			if not visual.mesh or visual.mesh.get_surface_count() != 1:
				continue
			var active := visual.get_active_material(0)
			if not active is BaseMaterial3D:
				continue
			var local_material := active.duplicate() as BaseMaterial3D
			ornaments.append({
				"visual":visual,
				"old_override":visual.material_override,
				"material":local_material,
				"color":active.albedo_color,
				"emission_strength":active.emission_energy_multiplier,
				"light_loss":CRYSTAL_RING_LIGHT_LOSS if visual.mesh is TorusMesh else CRYSTAL_LIGHT_LOSS,
			})
			visual.material_override = local_material
		_crystals.append({"root":orb,"members":ornaments,"amount":0.0})
	for title in peripheral_titles:
		if not is_instance_valid(title) or not title is Label3D:
			continue
		_titles.append({"node":title,"color":title.modulate,"outline":title.outline_modulate,"amount":0.0})

func update(delta: float, focus_weight: float, hero_position: Vector3) -> void:
	var t := 1.0-exp(-RESPONSE_RATE*maxf(delta,0.0))
	var emphasis := smoothstep(0.18,0.80,clampf(focus_weight,0.0,1.0))
	for entry in _crystals:
		if not is_instance_valid(entry.root):
			continue
		# A nearby collectible is gameplay-relevant: retain full luminance at
		# collection distance (1.1m) and a generous surrounding margin.
		var distance: float = entry.root.global_position.distance_to(hero_position+Vector3.UP*0.85)
		var remote := smoothstep(ESSENCE_CLEAR_DISTANCE,ESSENCE_REMOTE_DISTANCE,distance)
		var desired := emphasis*remote
		var before: float = entry.amount
		var amount := lerpf(before,desired,t)
		if absf(amount-desired) < 0.0001:
			amount = desired
		entry.amount = amount
		if amount == before:
			continue
		for member in entry.members:
			if not is_instance_valid(member.visual):
				continue
			var material: BaseMaterial3D = member.material
			var base: Color = member.color
			var luminance: float = 1.0-float(member.light_loss)*amount
			material.albedo_color = Color(base.r*luminance,base.g*luminance,base.b*luminance,base.a)
			material.emission_energy_multiplier = float(member.emission_strength)*(1.0-EMISSION_LOSS*amount)
	for entry in _titles:
		if not is_instance_valid(entry.node):
			continue
		var title: Label3D = entry.node
		var relative := title.global_position-hero_position
		# Height of the title is not the sentinel's horizontal proximity.
		var distance := Vector2(relative.x, relative.z).length()
		var remote := smoothstep(LABEL_CLEAR_DISTANCE,LABEL_REMOTE_DISTANCE,distance)
		var desired := smoothstep(0.25,0.75,focus_weight)*remote
		var before: float = entry.amount
		var amount := lerpf(before,desired,t)
		if absf(amount-desired) < 0.0001:
			amount = desired
		entry.amount = amount
		if amount == before:
			continue
		# The Label3D contour is independent; fading only glyphs leaves black
		# outline fragments at frame edges. Both retain their original alpha.
		var color: Color = entry.color
		var outline: Color = entry.outline
		color.a *= 1.0-amount
		outline.a *= 1.0-amount
		title.modulate = color
		title.outline_modulate = outline

func reset() -> void:
	# Restore exact original resources and colors at disposal/rebind.
	for entry in _crystals:
		for member in entry.members:
			if is_instance_valid(member.visual):
				member.visual.material_override = member.old_override
	for entry in _titles:
		if is_instance_valid(entry.node):
			entry.node.modulate = entry.color
			entry.node.outline_modulate = entry.outline
	_crystals.clear()
	_titles.clear()
