extends RefCounted
## Three configurable magical skills for each currently playable class. The
## controller owns loadouts, resource deltas and clocks, not arena entities:
## all effects are self-directed fictional auras, restorations or traversal.
signal loadout_changed(class_id:int)
signal cast_started(class_id:int,slot:int,skill_id:String)

const CLASSES=preload("res://demo_classes.gd")
const FANTASY=preload("res://fantasy_combat_state_library.gd")
const STYLE=preload("res://class_style_fantasy_library.gd")
const IMPACTS=preload("res://class_impact_library.gd")
const ALIASES=preload("res://fantasy_runtime_aliases.gd")
const MESHY_SKILL=preload("res://meshy_skill_runtime.gd")
const MESHY_CATALOG=preload("res://meshy_animation_catalog.gd")
const LUNAR_ID:="eclipse_luna_2"
const LUNAR_CLIMAX:=0.60
const DEFAULT_PATH:="user://class_skill_loadouts_v1.cfg"
const VISUAL_LIBRARY:="class_skill_visual"
const CLASS_IDS:=[3,4,5,6,7]
const SLOT_KEYS:=[KEY_4,KEY_5,KEY_6]
const SLOT_LABELS:=["4","5","6"]

## Explicit durations distinguish the one-shot visual cast from an ongoing
## boon. Every resource amount is in the existing game's 0..100 UI units.
## The fourth option per class is intentionally not assigned by default.
const CATALOGUE:={
	3:[
		{"id":"eclipse_lucero","label":"Comunión de lucero","summary":"Restaura hasta 16 de Vida con una flor de luz.","effect":"heal","amount":16.0,"cost":18.0,"cooldown":8.0,"duration":0.0,"cast_time":1.20,"visual":"soul_restore","animation":"class_style_fantasy/soul_bloom"},
		{"id":"eclipse_mandala","label":"Mandala sereno","summary":"Recupera una carga de protección (máximo 2).","effect":"guard","amount":1.0,"cost":18.0,"cooldown":9.0,"duration":0.0,"cast_time":1.20,"visual":"shield_appear","animation":"class_style_fantasy/seal_radiance"},
		{"id":"eclipse_claridad","label":"Pulso de meditación","summary":"Recupera hasta 20 de Alma, sin gasto de Alma.","effect":"soul","amount":20.0,"cost":0.0,"cooldown":12.0,"duration":0.0,"cast_time":1.25,"visual":"soul_gather","animation":"fantasy_combat/soul_gather"},
		{"id":"eclipse_orbita","label":"Órbita del presente","summary":"Añade hasta 18 al medidor temporal Q/T.","effect":"meter","amount":18.0,"cost":14.0,"cooldown":8.0,"duration":0.0,"cast_time":1.25,"visual":"class_impact/nebula_wreath","animation":"class_impact/nebula_wreath"},
		{"id":"eclipse_luna_2","label":"Monje de Luna II","summary":"Canaliza un eclipse lunar durante 7,2 s. En el clímax recupera hasta 30 de Ritmo; la canalización reduce el daño recibido de entrenamiento.","effect":"meter","amount":30.0,"cost":25.0,"cooldown":18.0,"duration":0.0,"cast_time":7.2,"visual":"meshy_skill/monje_luna_2","animation":"meshy_skill/monje_luna_2"}
	],
	4:[
		{"id":"spark_aurora","label":"Impulso de aurora","summary":"Aumenta la velocidad de viaje un 18% durante 4,5 s.","effect":"speed","amount":1.18,"cost":14.0,"cooldown":9.0,"duration":4.5,"cast_time":0.84,"visual":"class_impact/lumen_spark","animation":"class_impact/lumen_spark"},
		{"id":"spark_regen","label":"Chispa interior","summary":"Recupera 5 de Alma por segundo durante 4 s.","effect":"soul_flow","amount":5.0,"cost":5.0,"cooldown":11.0,"duration":4.0,"cast_time":0.96,"visual":"class_impact/prism_ripple","animation":"class_impact/prism_ripple"},
		{"id":"spark_tempo","label":"Eco de cometa","summary":"Añade hasta 22 al medidor temporal Q/T.","effect":"meter","amount":22.0,"cost":16.0,"cooldown":10.0,"duration":0.0,"cast_time":1.10,"visual":"class_impact/celestial_gate","animation":"class_impact/celestial_gate"},
		{"id":"spark_breeze","label":"Brisa luminosa","summary":"Recupera 3,5 de Vida por segundo durante 4 s.","effect":"heal_flow","amount":3.5,"cost":16.0,"cooldown":10.0,"duration":4.0,"cast_time":1.12,"visual":"class_impact/aurora_pillars","animation":"class_impact/aurora_pillars"}
	],
	5:[
		{"id":"veil_refuge","label":"Refugio lunar","summary":"Recupera una carga de protección (máximo 2).","effect":"guard","amount":1.0,"cost":17.0,"cooldown":9.0,"duration":0.0,"cast_time":1.08,"visual":"class_impact/moon_shards","animation":"class_impact/moon_shards"},
		{"id":"veil_second","label":"Segundo del umbral","summary":"Añade hasta 26 al medidor temporal Q/T.","effect":"meter","amount":26.0,"cost":18.0,"cooldown":10.0,"duration":0.0,"cast_time":1.18,"visual":"time_enter","animation":"class_style_fantasy/time_veil"},
		{"id":"veil_recompose","label":"Velo reparador","summary":"Recupera 3,5 de Vida por segundo durante 5 s.","effect":"heal_flow","amount":3.5,"cost":16.0,"cooldown":13.0,"duration":5.0,"cast_time":1.16,"visual":"class_impact/gravity_chime","animation":"class_impact/gravity_chime"},
		{"id":"veil_drift","label":"Deriva de medianoche","summary":"Aumenta la velocidad de viaje un 12% durante 5,5 s.","effect":"speed","amount":1.12,"cost":12.0,"cooldown":10.0,"duration":5.5,"cast_time":1.12,"visual":"time_exit","animation":"class_style_fantasy/time_veil"}
	],
	6:[
		{"id":"arc_constellation","label":"Constelación del cielo","summary":"Añade hasta 24 al medidor temporal Q/T.","effect":"meter","amount":24.0,"cost":16.0,"cooldown":10.0,"duration":0.0,"cast_time":1.30,"visual":"class_impact/nebula_wreath","animation":"class_impact/nebula_wreath"},
		{"id":"arc_circuit","label":"Circuito de luz","summary":"Recupera hasta 24 de Alma, sin gasto de Alma.","effect":"soul","amount":24.0,"cost":0.0,"cooldown":14.0,"duration":0.0,"cast_time":1.28,"visual":"class_impact/aurora_pillars","animation":"class_impact/aurora_pillars"},
		{"id":"arc_refraction","label":"Reflejo prismático","summary":"Recupera una carga de protección (máximo 2).","effect":"guard","amount":1.0,"cost":16.0,"cooldown":9.0,"duration":0.0,"cast_time":0.96,"visual":"class_impact/prism_ripple","animation":"class_impact/prism_ripple"},
		{"id":"arc_lumen","label":"Flor de los astros","summary":"Restaura hasta 18 de Vida con luz celeste.","effect":"heal","amount":18.0,"cost":18.0,"cooldown":11.0,"duration":0.0,"cast_time":1.24,"visual":"class_impact/eclipse_flower","animation":"class_impact/eclipse_flower"}
	],
	7:[
		{"id":"ward_signet","label":"Sello del juramento","summary":"Recupera hasta 2 cargas de protección (máximo 2).","effect":"guard","amount":2.0,"cost":28.0,"cooldown":15.0,"duration":0.0,"cast_time":1.25,"visual":"guard_recharge","animation":"class_style_fantasy/seal_radiance"},
		{"id":"ward_pledge","label":"Custodia serena","summary":"Recupera 4 de Vida por segundo durante 5 s.","effect":"heal_flow","amount":4.0,"cost":21.0,"cooldown":14.0,"duration":5.0,"cast_time":1.30,"visual":"shield_hold","animation":"class_style_fantasy/guard_constellation"},
		{"id":"ward_anchor","label":"Arco del horizonte","summary":"Añade hasta 20 al medidor temporal Q/T.","effect":"meter","amount":20.0,"cost":16.0,"cooldown":11.0,"duration":0.0,"cast_time":1.18,"visual":"class_impact/celestial_gate","animation":"class_impact/celestial_gate"},
		{"id":"ward_lantern","label":"Farol de vigilia","summary":"Recupera 4 de Alma por segundo durante 5 s.","effect":"soul_flow","amount":4.0,"cost":4.0,"cooldown":14.0,"duration":5.0,"cast_time":1.20,"visual":"soul_gather","animation":"fantasy_combat/soul_gather"}
	]
}

var storage_path:=DEFAULT_PATH
var assignments:Dictionary={}
var cooldowns:Dictionary={}
var active_effects:Dictionary={}
var cast_remaining:=0.0
var last_cast:Dictionary={}
var _pending_meter:=0.0

func setup(path:String=DEFAULT_PATH)->void:
	storage_path=path
	cooldowns.clear();active_effects.clear();cast_remaining=0.0;last_cast.clear();_pending_meter=0.0
	load_assignments()

func _valid_class(id:int)->bool:
	return CLASS_IDS.has(id)

func _valid_slot(slot:int)->bool:
	return slot>=0 and slot<SLOT_KEYS.size()

func get_class_choices()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for class_id in CLASS_IDS:
		result.append({"id":class_id,"label":String(CLASSES.CLASSES[class_id].name)})
	return result

func get_catalogue(class_id:int)->Array[Dictionary]:
	var results:Array[Dictionary]=[]
	for item in CATALOGUE.get(class_id,[]):
		if MESHY_CATALOG.is_hidden(String(item.animation)):continue
		var spec:Dictionary=item.duplicate(true)
		spec.class_id=class_id
		results.append(spec)
	return results

func get_skill(skill_id:String)->Dictionary:
	if skill_id.is_empty():return {}
	for class_id in CLASS_IDS:
		for item in CATALOGUE[class_id]:
			if item.id==skill_id:
				var spec:Dictionary=item.duplicate(true)
				spec.class_id=class_id
				return spec
	return {}

## Keep archived assignments in storage; only their availability changes.
func is_skill_available(skill_id:String)->bool:
	var spec:=get_skill(skill_id)
	return not spec.is_empty() and not MESHY_CATALOG.is_hidden(String(spec.animation))

func _default_slots(class_id:int)->Array[String]:
	var result:Array[String]=[]
	if _valid_class(class_id):
		for i in range(SLOT_KEYS.size()):result.append(String(CATALOGUE[class_id][i].id))
	return result

func get_slots(class_id:int)->Array[String]:
	var result:Array[String]=[]
	if _valid_class(class_id):
		for item in assignments.get(class_id,_default_slots(class_id)):result.append(String(item))
	return result

func get_assignment(class_id:int,slot:int)->String:
	if not _valid_class(class_id) or not _valid_slot(slot):return ""
	return get_slots(class_id)[slot]

func slot_for_key(key:int)->int:
	return SLOT_KEYS.find(key)

func assign(class_id:int,slot:int,skill_id:String)->bool:
	if not _valid_class(class_id) or not _valid_slot(slot):return false
	if not skill_id.is_empty() and (int(get_skill(skill_id).get("class_id",-1))!=class_id or not is_skill_available(skill_id)):return false
	var old:=get_slots(class_id)
	if old[slot]==skill_id:return true
	var updated:=old.duplicate()
	# One skill can only occupy one slot; selecting it elsewhere exchanges
	# those two slots, instead of silently discarding the former selection.
	if not skill_id.is_empty():
		var existing:=updated.find(skill_id)
		if existing>=0:updated[existing]=updated[slot]
	updated[slot]=skill_id
	assignments[class_id]=updated
	if not save_assignments():
		assignments[class_id]=old
		return false
	loadout_changed.emit(class_id)
	return true

func clear_slot(class_id:int,slot:int)->bool:
	return assign(class_id,slot,"")

func reset_class(class_id:int)->bool:
	if not _valid_class(class_id):return false
	var old:=get_slots(class_id)
	assignments[class_id]=_default_slots(class_id)
	if not save_assignments():
		assignments[class_id]=old
		return false
	loadout_changed.emit(class_id)
	return true

func load_assignments()->void:
	assignments.clear()
	for class_id in CLASS_IDS:assignments[class_id]=_default_slots(class_id)
	if storage_path.is_empty():return
	var cfg:=ConfigFile.new()
	if cfg.load(storage_path)!=OK:return
	for class_id in CLASS_IDS:
		var section:="class_%d"%class_id
		var slots:=_default_slots(class_id)
		for i in range(SLOT_KEYS.size()):
			var key:="slot_%d"%i
			if not cfg.has_section_key(section,key):continue
			var saved:=String(cfg.get_value(section,key,""))
			if saved.is_empty() or int(get_skill(saved).get("class_id",-1))==class_id:slots[i]=saved
		# Normatively keep the first occurrence if a corrupted config repeats
		# a skill. Explicit empty slots survive; no global preferences change.
		var seen:Dictionary={}
		for i in range(slots.size()):
			if slots[i].is_empty():continue
			if seen.has(slots[i]):slots[i]=""
			else:seen[slots[i]]=true
		assignments[class_id]=slots

func save_assignments()->bool:
	if storage_path.is_empty():return true
	var cfg:=ConfigFile.new()
	cfg.set_value("version","schema",1)
	for class_id in CLASS_IDS:
		var slots:=get_slots(class_id)
		for i in range(SLOT_KEYS.size()):cfg.set_value("class_%d"%class_id,"slot_%d"%i,slots[i])
	return cfg.save(storage_path)==OK

func is_casting()->bool:
	return cast_remaining>0.000001

func is_lunar_casting()->bool:
	return is_casting() and String(last_cast.get("id",""))==LUNAR_ID

func cast_phase()->float:
	return clampf(1.0-cast_remaining/maxf(0.001,float(last_cast.get("cast_time",0.001))),0.0,1.0)

func get_slot_status(class_id:int,slot:int,soul:float=100.0)->Dictionary:
	var id:=get_assignment(class_id,slot)
	var spec:=get_skill(id)
	if spec.is_empty():return {"id":"","label":"Sin habilidad","remaining":0.0,"active_remaining":0.0,"ready":false,"cost":0.0,"key":SLOT_LABELS[slot] if _valid_slot(slot) else ""}
	var remain:=get_cooldown(id)
	spec.remaining=remain
	spec.active_remaining=float(active_effects.get(id,0.0))
	spec.key=SLOT_LABELS[slot]
	spec.archived=not is_skill_available(id)
	spec.ready=not spec.archived and remain<=0.0 and soul>=float(spec.cost) and not is_casting()
	return spec

func get_cooldown(skill_id:String)->float:
	return maxf(0.0,float(cooldowns.get(skill_id,0.0)))

func activate(class_id:int,slot:int,available_soul:float,allowed:bool=true)->Dictionary:
	var id:=get_assignment(class_id,slot)
	var spec:=get_skill(id)
	if spec.is_empty():return _denied("empty","No hay habilidad asignada a esa ranura.")
	if not is_skill_available(id):return _denied("archived","Movimiento archivado. Puedes restaurarlo en L.",spec)
	if not allowed or is_casting():return _denied("busy","Espera a terminar la acción actual.",spec)
	var remaining:=get_cooldown(id)
	if remaining>0.0:return _denied("cooldown","%s · recarga %.1f s"%[spec.label,remaining],spec,remaining)
	if not is_finite(available_soul) or available_soul<float(spec.cost):return _denied("soul","%s · Alma insuficiente (%d)."%[spec.label,int(spec.cost)],spec)
	cooldowns[id]=float(spec.cooldown)
	cast_remaining=float(spec.cast_time)
	if float(spec.duration)>0.0:active_effects[id]=float(spec.duration)
	var result:Dictionary=spec.duplicate(true)
	result.ok=true;result.message=String(spec.label)
	result.soul_delta=-float(spec.cost);result.health_delta=0.0;result.guard_delta=0;result.meter_delta=0.0
	var amount:=float(spec.amount)
	match String(spec.effect):
		"heal":result.health_delta=amount
		"guard":result.guard_delta=int(amount)
		"soul":result.soul_delta+=amount
		"meter":result.meter_delta=amount
	_pending_meter=0.0
	if id==LUNAR_ID:
		_pending_meter=float(result.meter_delta)
		result.meter_delta=0.0
	result.speed_multiplier=get_speed_multiplier(class_id)
	last_cast=result.duplicate(true)
	cast_started.emit(class_id,slot,id)
	return result

func _denied(reason:String,message:String,spec:Dictionary={},remaining:float=0.0)->Dictionary:
	return {"ok":false,"reason":reason,"message":message,"id":String(spec.get("id","")),"label":String(spec.get("label","")),"remaining":remaining,"soul_delta":0.0,"health_delta":0.0,"guard_delta":0,"meter_delta":0.0,"speed_multiplier":1.0}

## Advance all clocks even on a different active class. Periodic boons only
## emit their resource additions while their class is actively being played.
## This method does not access arena state; the caller clamps deltas to HUD max.
func advance(delta:float,class_id:int)->Dictionary:
	var result:Dictionary={"soul_delta":0.0,"health_delta":0.0,"meter_delta":0.0,"speed_multiplier":get_speed_multiplier(class_id)}
	if not is_finite(delta) or delta<=0.0:return result
	cast_remaining=maxf(0.0,cast_remaining-delta)
	if _pending_meter>0.0 and cast_phase()>=LUNAR_CLIMAX-0.000001:
		if int(last_cast.get("class_id",-1))==class_id:result.meter_delta=_pending_meter
		_pending_meter=0.0
	for id in cooldowns.keys():
		var remaining:=maxf(0.0,float(cooldowns[id])-delta)
		if remaining<=0.000001:cooldowns.erase(id)
		else:cooldowns[id]=remaining
	for id in active_effects.keys():
		var time_left:=float(active_effects[id])
		var slice:=minf(delta,time_left)
		var spec:=get_skill(String(id))
		if int(spec.get("class_id",-1))==class_id:
			match String(spec.effect):
				"soul_flow":result.soul_delta+=float(spec.amount)*slice
				"heal_flow":result.health_delta+=float(spec.amount)*slice
		var remaining:=maxf(0.0,time_left-delta)
		if remaining<=0.000001:active_effects.erase(id)
		else:active_effects[id]=remaining
	result.speed_multiplier=get_speed_multiplier(class_id)
	return result

func get_speed_multiplier(class_id:int)->float:
	var speed:=1.0
	for id in active_effects:
		var spec:=get_skill(String(id))
		if int(spec.get("class_id",-1))==class_id and String(spec.get("effect",""))=="speed" and float(active_effects[id])>0.0:
			speed=maxf(speed,float(spec.amount))
	return speed

## Install a private, one-shot alias on the exact live rig. Existing banks
## and catalogue clips are untouched; only a new private library is retained.
func resolve_animation(player:AnimationPlayer,skill_id:String)->String:
	var spec:=get_skill(skill_id)
	if not is_instance_valid(player) or spec.is_empty() or not is_skill_available(skill_id):return ""
	var alias_id:=VISUAL_LIBRARY+"/"+skill_id
	if player.has_animation(alias_id):return alias_id
	var source_id:=String(spec.animation)
	var library_name:=source_id.get_slice("/",0)
	var had_source:=player.has_animation_library(library_name)
	if not had_source:
		match library_name:
			"fantasy_combat":FANTASY.install(player)
			"class_style_fantasy":STYLE.install(player)
			"class_impact":IMPACTS.install(player)
			"meshy_skill":MESHY_SKILL.install(player)
	if not player.has_animation(source_id):return ""
	var source:=player.get_animation(source_id)
	var alias:Animation=source.duplicate(true) if source_id.begins_with("meshy_skill/") else ALIASES._retime(source,float(spec.cast_time),Animation.LOOP_NONE)
	alias.resource_name=skill_id
	alias.set_meta("class_skill_source",source_id)
	alias.set_meta("presentation_only",true)
	if not had_source:player.remove_animation_library(library_name)
	var private_library:AnimationLibrary
	if player.has_animation_library(VISUAL_LIBRARY):private_library=player.get_animation_library(VISUAL_LIBRARY)
	else:
		private_library=AnimationLibrary.new()
		if player.add_animation_library(VISUAL_LIBRARY,private_library)!=OK:return ""
	if private_library.add_animation(skill_id,alias)!=OK:return ""
	return alias_id
