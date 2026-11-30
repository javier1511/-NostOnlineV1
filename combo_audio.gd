extends Node
## Small, original fantasy-chime bank; purely cosmetic audio for confirmed events.
## No imported recordings. Three voices cap simultaneous playback and peak level.
const MAX_VOICES := 3
const CONTACT_VOLUME_DB := -13.0
const J := [
	preload("res://assets/audio/eclipse/j1.wav"),
	preload("res://assets/audio/eclipse/j2.wav"),
	preload("res://assets/audio/eclipse/j3.wav"),
]
const K := [
	preload("res://assets/audio/eclipse/k1.wav"),
	preload("res://assets/audio/eclipse/k2.wav"),
	preload("res://assets/audio/eclipse/k3.wav"),
]
const FINISHERS := {
	"JJJ": preload("res://assets/audio/eclipse/fin_jjj.wav"),
	"JJK": preload("res://assets/audio/eclipse/fin_jjk.wav"),
	"JKJ": preload("res://assets/audio/eclipse/fin_jkj.wav"),
	"JKK": preload("res://assets/audio/eclipse/fin_jkk.wav"),
	"KJJ": preload("res://assets/audio/eclipse/fin_kjj.wav"),
	"KJK": preload("res://assets/audio/eclipse/fin_kjk.wav"),
	"KKJ": preload("res://assets/audio/eclipse/fin_kkj.wav"),
	"KKK": preload("res://assets/audio/eclipse/fin_kkk.wav"),
}
var voices: Array[AudioStreamPlayer] = []
var cursor := 0
var contact_events := 0
var last_contact: Dictionary = {}
var enabled := true

func _ready() -> void:
	for i in range(MAX_VOICES):
		var player := AudioStreamPlayer.new()
		player.name = "AstralChime%d" % (i+1)
		player.volume_db = CONTACT_VOLUME_DB
		player.max_polyphony = 1
		add_child(player)
		voices.append(player)

func _exit_tree() -> void:
	for voice in voices:
		if is_instance_valid(voice):
			voice.stop()
			voice.stream = null
	voices.clear()

func play_contact(stage: int, heavy: bool, pattern: String) -> void:
	if not enabled or stage < 1 or stage > 3 or voices.is_empty():
		return
	var key := "%s%d" % ["k" if heavy else "j",stage]
	var clip: AudioStreamWAV = K[stage-1] if heavy else J[stage-1]
	if stage == 3 and FINISHERS.has(pattern) and pattern.ends_with("K" if heavy else "J"):
		clip = FINISHERS[pattern]
		key = "fin_"+pattern.to_lower()
	var index := cursor
	for voice_offset in range(voices.size()):
		var attempt := (cursor+voice_offset)%voices.size()
		if not voices[attempt].playing:
			index=attempt
			break
	cursor=(index+1)%voices.size()
	var voice := voices[index]
	# Headless game QA verifies the event ledger without creating mixer
	# playbacks on a null audio device; desktop/Web still play the clip.
	if DisplayServer.get_name() != "headless":
		voice.stop()
		voice.stream=clip
		voice.play()
	contact_events+=1
	last_contact = {"stage":stage,"heavy":heavy,"pattern":pattern,"key":key}
