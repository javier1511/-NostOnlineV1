extends RefCounted
## Per-class animation choices. Logical movement/gameplay states keep their
## original IDs, clocks, rules and physics; only the displayed clip is resolved.
## Source resources are never overwritten. Retimed private aliases use the
## same skeleton and disappear from the public catalogue.

signal assignment_changed(class_id: int, slot_id: String, clip_id: String)

const CLASSES = preload("res://demo_classes.gd")
const CATALOG = preload("res://meshy_animation_catalog.gd")
const RUNTIME_ALIASES = preload("res://fantasy_runtime_aliases.gd")
const PRIVATE_LIBRARY := "class_motion"
const DEFAULT_PATH := "user://class_motion_assignments_v1.cfg"

const SLOTS = CATALOG.SLOTS
const DIRECT_LOOPS := ["idle", "walk", "ground", "fast_run", "sprint", "glide", "hover", "boost"]
const RUNNING_PACK := {
	"walk":"meshy_mobility/walk", "ground":"meshy_mobility/run",
	"fast_run":"style/runfast", "sprint":"meshy_mobility/sprint",
	"brake":"meshy_mobility/stop", "glide":"meshy_mobility/glide",
}
# Generated transition takes are nearly two seconds long. The playable
# controller's transitions last only .22-.52 seconds, so preserve the
# relevant portion of each real take instead of accelerating it by 4-9x.
const TRANSITION_WINDOWS := {
	"start": Vector2(0.0, 0.24),
	"brake": Vector2(0.74, 1.0),
	"takeoff": Vector2(0.0, 0.50),
	"landing": Vector2(0.55, 1.0),
}

var player: AnimationPlayer
var storage_path := DEFAULT_PATH
var mappings: Dictionary = {}
var source_bank: Dictionary = {}
var sources_ready := false
var library: AnimationLibrary
var archive_required := false
var archived_sections: Dictionary = {}

func setup(animation_player: AnimationPlayer, path: String = DEFAULT_PATH) -> void:
	if player != animation_player:
		source_bank.clear()
		sources_ready = false
		library = null
	player = animation_player
	storage_path = path
	load_assignments()

func _slot(id: String) -> Dictionary:
	for slot in SLOTS:
		if slot.id == id:
			return slot
	return {}

func _valid_class(id: int) -> bool:
	return CLASSES.is_active(id)

func _ensure_sources() -> void:
	if sources_ready or not is_instance_valid(player):
		return
	# Never create procedural candidates when opening the player's selector.
	# Only authenticated downloaded Meshy entries already installed in the rig.
	for name in CATALOG.available(player,true):
		source_bank[name] = player.get_animation(name)
	sources_ready = true

func get_class_choices() -> Array:
	var result: Array = []
	for i in CLASSES.ACTIVE_IDS:
		result.append({"id":i, "label":String(CLASSES.CLASSES[i].name)})
	return result

func get_slot_choices() -> Array:
	_ensure_sources()
	var slots := []
	for slot in SLOTS:
		var available := []
		for id in slot.choices:
			if source_bank.has(id) and not CATALOG.is_hidden(id):
				available.append(id)
		if available.is_empty():
			continue
		var row: Dictionary = slot.duplicate(true)
		row.choices = available
		slots.append(row)
	return slots

func _label(id: String) -> String:
	return CATALOG.label(id)

func get_clip_choices(slot_id: String) -> Array:
	_ensure_sources()
	var result: Array = []
	var slot := _slot(slot_id)
	if slot.is_empty():
		return result
	for id in slot.choices:
		if not source_bank.has(id) or CATALOG.is_hidden(id):
			continue
		var clip: Animation = source_bank[id]
		result.append({"id":String(id), "label":_label(id), "description":"%.2f s · %s · %s" % [clip.length, "Bucle" if clip.loop_mode != Animation.LOOP_NONE else "Una toma", CATALOG.provenance(id)]})
	return result

func get_assignment(class_id: int, slot_id: String) -> String:
	if not _valid_class(class_id) or _slot(slot_id).is_empty():
		return ""
	return String(mappings.get(str(class_id), {}).get(slot_id, ""))

func get_effective_clip(class_id: int, slot_id: String) -> String:
	if not _valid_class(class_id):return ""
	_ensure_sources()
	var assigned := get_assignment(class_id, slot_id)
	if not assigned.is_empty() and not CATALOG.is_hidden(assigned):return assigned
	var slot:=_slot(slot_id)
	var fallback:=String(slot.get("default_clip",""))
	if fallback.is_empty():return fallback
	if source_bank.has(fallback) and not CATALOG.is_hidden(fallback):return fallback
	for id in slot.get("choices",[]):
		if source_bank.has(id) and not CATALOG.is_hidden(id):return String(id)
	# Required gameplay states retain a technical fallback, not a public listing.
	return fallback

func _is_allowed(slot_id: String, id: String) -> bool:
	if id.is_empty():
		return true
	_ensure_sources()
	return _slot(slot_id).get("choices", []).has(id) and source_bank.has(id) and not CATALOG.is_hidden(id)

func assign(class_id: int, slot_id: String, clip_id: String) -> bool:
	if not _valid_class(class_id) or _slot(slot_id).is_empty() or not _is_allowed(slot_id, clip_id):
		return false
	var previous := mappings.duplicate(true)
	var key := str(class_id)
	var choices: Dictionary = mappings.get(key, {}).duplicate(true)
	if clip_id.is_empty():
		choices.erase(slot_id)
	else:
		choices[slot_id] = clip_id
	if choices.is_empty():
		mappings.erase(key)
	else:
		mappings[key] = choices
	if not save_assignments():
		mappings = previous
		return false
	assignment_changed.emit(class_id, slot_id, clip_id)
	return true

func reset_class(class_id: int) -> bool:
	if not _valid_class(class_id):
		return false
	var previous := mappings.duplicate(true)
	mappings.erase(str(class_id))
	if not save_assignments():
		mappings = previous
		return false
	assignment_changed.emit(class_id, "", "")
	return true

func apply_running_pack(class_id:int)->bool:
	# This is an intentional opt-in on one selected class. Preserve all combat,
	# launch/landing and other class assignments, and write once atomically.
	if not _valid_class(class_id):return false
	for slot_id in RUNNING_PACK:
		if not _is_allowed(slot_id,RUNNING_PACK[slot_id]):return false
	var previous:=mappings.duplicate(true)
	var key:=str(class_id)
	var choices:Dictionary=mappings.get(key,{}).duplicate(true)
	for slot_id in RUNNING_PACK:choices[slot_id]=RUNNING_PACK[slot_id]
	mappings[key]=choices
	if not save_assignments():
		mappings=previous
		return false
	assignment_changed.emit(class_id,"","")
	return true

func load_assignments() -> void:
	mappings.clear()
	archived_sections.clear()
	archive_required = false
	var cfg := ConfigFile.new()
	if cfg.load(storage_path) != OK:
		return
	var old_schema := int(cfg.get_value("version", "schema", 1)) < 2
	for section in cfg.get_sections():
		if not section.begins_with("class_"):
			continue
		var raw := section.trim_prefix("class_")
		# Preserve archived retired classes, while activating only genuine Meshy
		# choices on playable classes. Historical incompatible preferences are
		# retained in an exact backup before the next save, never rewritten here.
		if not raw.is_valid_int() or not CLASSES.is_known(raw.to_int()):
			continue
		if not _valid_class(raw.to_int()):
			var section_values := {}
			for slot_id in cfg.get_section_keys(section):
				section_values[slot_id] = cfg.get_value(section, slot_id)
			archived_sections[section] = section_values
			continue
		var picks := {}
		for slot_id in cfg.get_section_keys(section):
			var id := String(cfg.get_value(section, slot_id, ""))
			# V5 assigned its aggressive RunFast pose to normal WASD. The
			# player subsequently rejected that pairing; migrate both old IDs
			# to the natural Meshy gait only for legacy saved profiles. Keep
			# RunFast on Shift, and honor any new schema-2 choice unchanged.
			if old_schema and slot_id == "ground" and id in ["style/normal", "style/runfast"]:
				id = "v4_monk_run_normal"
				archive_required = true
			elif id == "style/normal" and slot_id == "sprint":
				id = "style/runfast"
				archive_required = true
			if not id.is_empty() and _slot(slot_id).get("choices", []).has(id):
				picks[slot_id] = id
			elif not id.is_empty():
				archive_required = true
		if not picks.is_empty():
			mappings[str(raw.to_int())] = picks

func save_assignments() -> bool:
	if archive_required and FileAccess.file_exists(storage_path):
		var contents := FileAccess.get_file_as_bytes(storage_path)
		var backup_path := storage_path + ".pre-meshy-%d-%d.bak" % [int(Time.get_unix_time_from_system()), Time.get_ticks_usec()]
		var backup := FileAccess.open(backup_path, FileAccess.WRITE)
		if backup == null:
			return false
		backup.store_buffer(contents)
		backup.close()
		if FileAccess.get_file_as_bytes(backup_path) != contents:
			return false
		archive_required = false
	var cfg := ConfigFile.new()
	cfg.set_value("version", "schema", 2)
	for section in archived_sections:
		for slot_id in archived_sections[section]:
			cfg.set_value(section, slot_id, archived_sections[section][slot_id])
	for class_id in mappings:
		for slot_id in mappings[class_id]:
			cfg.set_value("class_" + String(class_id), slot_id, mappings[class_id][slot_id])
	return cfg.save(storage_path) == OK

func slot_for_motion(logical_clip: String) -> String:
	if logical_clip == "Idle": return "idle"
	if logical_clip == "style/walk": return "walk"
	if logical_clip == "style/normal" or logical_clip.begins_with("style/running_arc"): return "ground"
	if logical_clip == "style/fast_run": return "fast_run"
	if logical_clip == "style/sprint": return "sprint"
	if logical_clip == "style/step_start" or logical_clip.begins_with("style/arc_start"): return "start"
	if logical_clip.begins_with("style/brake") or logical_clip.begins_with("style/arc_brake"): return "brake"
	if logical_clip.begins_with("style/takeoff"): return "takeoff"
	if logical_clip == "style/glide": return "glide"
	if logical_clip == "style/hover": return "hover"
	if logical_clip == "style/boost": return "boost"
	if logical_clip == "style/land_prepare": return "landing_prepare"
	if logical_clip in ["style/land","style/land_run"]: return "landing"
	if logical_clip == "combo/guard": return "guard"
	if logical_clip in ["combo/guard1","combo/guard2"]: return "guard_feedback"
	if logical_clip == "combo/time_stop": return "time"
	if logical_clip == "soul/communion": return "soul"
	return ""

func resolve_clip(class_id: int, slot_id: String, base_clip: String) -> String:
	var choice := resolve_full_clip(class_id, slot_id, base_clip)
	if choice.is_empty() or choice == base_clip or not is_instance_valid(player) or not player.has_animation(base_clip):
		return base_clip
	# RunFast already owns the normal gameplay alias, including its corrected
	# contact cadence and source metadata. Avoid duplicate re-sampling.
	if choice == "style/runfast" and base_clip == "style/normal":
		return base_clip
	if slot_id in DIRECT_LOOPS:
		return choice
	var source: Animation = source_bank[choice]
	var canonical: Animation = player.get_animation(base_clip)
	if source.length <= 0.001 or canonical.length <= 0.001:
		return base_clip
	if library == null:
		if player.has_animation_library(PRIVATE_LIBRARY):
			library = player.get_animation_library(PRIVATE_LIBRARY)
		else:
			library = AnimationLibrary.new()
			player.add_animation_library(PRIVATE_LIBRARY, library)
	# Detenerse is a dedicated authored brake, not a generic transition.
	# Use its complete motion; old transitions retain their curated windows.
	var window: Vector2 = Vector2(0.0, 1.0) if choice=="meshy_mobility/stop" else TRANSITION_WINDOWS.get(slot_id, Vector2(0.0, 1.0))
	var preserve_full_clock:=choice=="meshy_mobility/stop"
	var duration:=source.length if preserve_full_clock else canonical.length
	var cache_key := (slot_id + "|" + choice + "|" + base_clip + "|" + str(duration) + "|" + str(canonical.loop_mode) + "|" + str(window)).sha256_text().substr(0,24)
	if not library.has_animation(cache_key):
		# Full original 60fps samples: braking's animation clock is adjusted by
		# the controller to its measured physical stop, not downsampled here.
		var alias: Animation = source.duplicate(true) if preserve_full_clock else _retime_window(source, duration, canonical.loop_mode, window)
		for meta in source.get_meta_list():
			alias.set_meta(meta, source.get_meta(meta))
		alias.set_meta("meshy_provenance", CATALOG.provenance(choice))
		alias.set_meta("meshy_source_window", window)
		alias.set_meta("motion_assignment_source", choice)
		alias.set_meta("motion_assignment_slot", slot_id)
		alias.set_meta("motion_assignment_base", base_clip)
		library.add_animation(cache_key, alias)
	return PRIVATE_LIBRARY + "/" + cache_key

func _retime_window(source: Animation, duration: float, mode: Animation.LoopMode, window: Vector2) -> Animation:
	if window.is_equal_approx(Vector2(0.0, 1.0)):
		return RUNTIME_ALIASES._retime(source, duration, mode)
	var clip := Animation.new()
	clip.length = duration
	clip.loop_mode = mode
	clip.step = 1.0/60.0
	var count := maxi(2, ceili(duration * 60.0))
	for i in range(source.get_track_count()):
		var kind := source.track_get_type(i)
		if not kind in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D] or source.track_get_key_count(i)==0:
			continue
		var t := clip.add_track(kind)
		clip.track_set_path(t, source.track_get_path(i))
		clip.track_set_interpolation_type(t, source.track_get_interpolation_type(i))
		for j in range(count+1):
			var phase := float(j)/float(count)
			var key_time := phase*duration
			var source_time := lerpf(window.x, window.y, phase)*source.length
			match kind:
				Animation.TYPE_POSITION_3D:
					clip.position_track_insert_key(t, key_time, source.position_track_interpolate(i, source_time))
				Animation.TYPE_ROTATION_3D:
					clip.rotation_track_insert_key(t, key_time, source.rotation_track_interpolate(i, source_time).normalized())
				Animation.TYPE_SCALE_3D:
					clip.scale_track_insert_key(t, key_time, source.scale_track_interpolate(i, source_time))
	return clip

func resolve_full_clip(class_id: int, slot_id: String, base_clip: String) -> String:
	# Full takes (combos) use the real Meshy clip and its own clock. Continuous
	# traversal uses resolve_clip(); loops keep their true duration, one-shot
	# movement transitions preserve the controller's established timing.
	var choice := get_effective_clip(class_id, slot_id)
	if choice.is_empty():
		return base_clip
	_ensure_sources()
	if not source_bank.has(choice):
		return base_clip
	return choice

func resolve_motion(class_id: int, logical_clip: String, visual_clip: String) -> String:
	return resolve_clip(class_id, slot_for_motion(logical_clip), visual_clip)

func is_override_animation(clip: String) -> bool:
	return clip.begins_with(PRIVATE_LIBRARY + "/")
