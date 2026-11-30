extends RefCounted
## Allowlist of animation sources actually downloaded from Meshy. The first
## three source sets have their original Meshy task manifests and GLBs under
## assets/characters/eclipse-monk. The three recent FBX downloads are supplied
## by the player and packaged as reversible, retargeted AnimationLibraries.
## Internal gameplay transitions and earlier prototypes are NOT public clips.

const GROUPS := ["Todos", "Reposo y giros", "Tierra", "Vuelo y planeo", "Combos", "Habilidades"]
const HIDDEN_PATH := "user://meshy_hidden_movements.cfg"
static var _hidden: Dictionary = {}
static var _loaded := false
const BASE := "Meshy · locomotion/meta.json"
const MOBILITY := "Meshy · mobility/download-manifest.json"
const MOBILITY_V4 := "Meshy · mobility_v4/download-manifest.json"
const USER_FBX := "Meshy · FBX 60 fps del usuario"
const RUNNING_ZIP := "Meshy · Running.zip · FBX 60 fps"

const CLIPS := {
	"Idle": ["Reposo", 1, BASE],
	"Idle_Turn_Left": ["Giro izquierdo", 1, BASE],
	"Idle_Turn_Right": ["Giro derecho", 1, BASE],
	"meshy_mobility/walk": ["Stage Walk · caminar", 2, RUNNING_ZIP],
	"meshy_mobility/run": ["Run · carrera natural", 2, RUNNING_ZIP],
	"style/runfast": ["RunFast · carrera rápida", 2, RUNNING_ZIP],
	"meshy_mobility/sprint": ["Sprint · máxima velocidad", 2, RUNNING_ZIP],
	"meshy_mobility/stop": ["Detenerse después de correr", 2, RUNNING_ZIP],
	"Walk_Backward_inplace": ["Paso hacia atrás", 2, BASE],
	"v4_monk_run_normal": ["Carrera natural", 2, MOBILITY_V4],
	"Lean_Forward_Sprint_inplace": ["Sprint inclinado", 2, BASE],
	"monk_astral_sprint": ["Sprint astral I", 2, MOBILITY],
	"v4_monk_run_astral": ["Sprint astral II", 2, MOBILITY_V4],
	"monk_walk_to_sprint_trans": ["Arranque", 2, MOBILITY],
	"monk_sprint_brake_trans": ["Frenado", 2, MOBILITY],
	"Run_to_Walk_Transition_inplace": ["Freno · alternativa", 2, BASE],
	"v4_monk_flight_takeoff": ["Despegue II", 3, MOBILITY_V4],
	"monk_flight_takeoff": ["Despegue I", 3, MOBILITY],
	"meshy_mobility/glide": ["Planear · vuelo libre", 3, RUNNING_ZIP],
	"v4_monk_flight_glide": ["Planeo II", 3, MOBILITY_V4],
	"monk_flight_glide": ["Planeo I", 3, MOBILITY],
	"monk_flight_hover": ["Suspensión", 3, MOBILITY],
	"v4_monk_flight_boost": ["Sprint aéreo", 3, MOBILITY_V4],
	"v4_monk_flight_land": ["Aterrizaje II", 3, MOBILITY_V4],
	"monk_flight_land": ["Aterrizaje I", 3, MOBILITY],
	"meshy_combat/combo_1_2": ["Combo 1-2", 4, USER_FBX],
	"meshy_combat/pata_combo_matrix": ["Combo de patadas", 4, USER_FBX],
	"meshy_skill/monje_luna_2": ["Monje de Luna II", 5, USER_FBX],
}

const SLOTS := [
	{"id":"idle", "section":"Tierra", "label":"Reposo", "default_clip":"Idle", "choices":["Idle"]},
	{"id":"walk", "section":"Tierra", "label":"Caminar (Alt + WASD)", "default_clip":"meshy_mobility/walk", "choices":["meshy_mobility/walk"]},
	{"id":"ground", "section":"Tierra", "label":"Correr (WASD)", "default_clip":"meshy_mobility/run", "choices":["meshy_mobility/run","v4_monk_run_normal","style/runfast"]},
	{"id":"fast_run", "section":"Tierra", "label":"RunFast (Ctrl + WASD)", "default_clip":"style/runfast", "choices":["style/runfast","meshy_mobility/run","meshy_mobility/sprint"]},
	{"id":"sprint", "section":"Tierra", "label":"Sprint terrestre (Shift)", "default_clip":"meshy_mobility/sprint", "choices":["meshy_mobility/sprint","style/runfast","Lean_Forward_Sprint_inplace","monk_astral_sprint","v4_monk_run_astral"]},
	{"id":"start", "section":"Tierra", "label":"Arranque", "default_clip":"monk_walk_to_sprint_trans", "choices":["monk_walk_to_sprint_trans"]},
	{"id":"brake", "section":"Tierra", "label":"Detenerse", "default_clip":"meshy_mobility/stop", "choices":["meshy_mobility/stop","monk_sprint_brake_trans","Run_to_Walk_Transition_inplace"]},
	{"id":"takeoff", "section":"Vuelo", "label":"Despegue (Espacio / F)", "default_clip":"monk_flight_takeoff", "choices":["monk_flight_takeoff","v4_monk_flight_takeoff"]},
	{"id":"glide", "section":"Vuelo", "label":"Planeo", "default_clip":"meshy_mobility/glide", "choices":["meshy_mobility/glide","monk_flight_glide","v4_monk_flight_glide"]},
	{"id":"hover", "section":"Vuelo", "label":"Suspensión", "default_clip":"monk_flight_hover", "choices":["monk_flight_hover"]},
	{"id":"boost", "section":"Vuelo", "label":"Sprint aéreo (Shift)", "default_clip":"v4_monk_flight_boost", "choices":["v4_monk_flight_boost"]},
	{"id":"landing", "section":"Vuelo", "label":"Aterrizaje", "default_clip":"monk_flight_land", "choices":["monk_flight_land","v4_monk_flight_land"]},
	{"id":"light", "section":"Combos", "label":"Combo principal (J)", "default_clip":"meshy_combat/combo_1_2", "choices":["meshy_combat/combo_1_2","meshy_combat/pata_combo_matrix"]},
	{"id":"heavy", "section":"Combos", "label":"Combo alternativo (K)", "default_clip":"meshy_combat/pata_combo_matrix", "choices":["meshy_combat/pata_combo_matrix","meshy_combat/combo_1_2"]},
	{"id":"finisher", "section":"Combos", "label":"Cierre de cadena", "default_clip":"", "choices":["meshy_combat/combo_1_2","meshy_combat/pata_combo_matrix"]},
]

static func has_clip(id: String) -> bool:
	return CLIPS.has(id)

static func label(id: String) -> String:
	return String(CLIPS[id][0]) if CLIPS.has(id) else ""

static func group_of(id: String) -> int:
	return int(CLIPS[id][1]) if CLIPS.has(id) else 0

static func provenance(id: String) -> String:
	return String(CLIPS[id][2]) if CLIPS.has(id) else ""

static func _load_hidden() -> void:
	if _loaded:return
	_loaded=true
	var cfg:=ConfigFile.new()
	if cfg.load(HIDDEN_PATH)==OK and cfg.has_section("hidden"):
		for id in cfg.get_section_keys("hidden"):
			if CLIPS.has(id) and bool(cfg.get_value("hidden",id,false)):_hidden[id]=true

static func is_hidden(id:String)->bool:
	_load_hidden()
	return _hidden.has(id)

static func set_hidden(id:String,hidden:bool)->bool:
	_load_hidden()
	if not CLIPS.has(id):return false
	var previous:=_hidden.duplicate()
	if hidden:_hidden[id]=true
	else:_hidden.erase(id)
	var cfg:=ConfigFile.new()
	for key in _hidden:cfg.set_value("hidden",key,true)
	if cfg.save(HIDDEN_PATH)!=OK:
		_hidden=previous;return false
	return true

static func available(player: AnimationPlayer, include_hidden:=false) -> PackedStringArray:
	var ids := PackedStringArray()
	if not is_instance_valid(player):
		return ids
	for id in CLIPS:
		if player.has_animation(id) and (include_hidden or not is_hidden(id)):
			ids.append(id)
	return ids

static func copy_for_preview(source: AnimationPlayer, target: AnimationPlayer) -> void:
	for library_name in target.get_animation_library_list():
		target.remove_animation_library(library_name)
	var libraries := {}
	for id in available(source,true):
		var library_name := id.get_slice("/",0) if id.contains("/") else ""
		var motion_name := id.get_file()
		if not libraries.has(library_name):
			libraries[library_name] = AnimationLibrary.new()
			target.add_animation_library(library_name, libraries[library_name])
		libraries[library_name].add_animation(motion_name, source.get_animation(id).duplicate(true))
