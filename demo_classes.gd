extends RefCounted
## Stable class registry. The first three concepts are archival only, so
## asset palettes and existing saved IDs never shift when the roster changes.
const ACTIVE_IDS := [3,4,5,6,7]
const DEFAULT_ID := 3
const CLASSES := [
	{"name":"Coloso","soul":"Alma de la Montaña","role":"Voluntad de piedra","tint":Color("d2b18a")},
	{"name":"Quimera","soul":"Alma Cambiante","role":"Metamorfosis astral","tint":Color("8fcfb2")},
	{"name":"Vendaval","soul":"Alma del Viento","role":"Corrientes celestes","tint":Color("cbe4de")},
	{"name":"Monje del Eclipse","soul":"Alma del Eclipse","role":"Resonancia espiritual","tint":Color.WHITE},
	{"name":"Impulso","soul":"Alma de la Chispa","role":"Ritmo luminoso","tint":Color("f2a58b")},
	{"name":"Espectro","soul":"Alma del Umbral","role":"Ecos etéreos","tint":Color("c0a4ef")},
	{"name":"Arcanista","soul":"Alma de los Astros","role":"Conjuros elementales","tint":Color("a2d5ed")},
	{"name":"Centinela","soul":"Alma del Juramento","role":"Custodia ancestral","tint":Color("f0d997")},
]

static func is_active(id:int)->bool:
	return ACTIVE_IDS.has(id)

static func is_known(id:int)->bool:
	return id>=0 and id<CLASSES.size()
