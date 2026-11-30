extends SceneTree
const CHIMES := preload("res://combo_audio.gd")
func _initialize() -> void:
	call_deferred("check")
func check() -> void:
	var chimes := CHIMES.new()
	root.add_child(chimes)
	assert(chimes.voices.size()==3,"Chimes should have exactly three voices")
	for pattern in ["JJJ","JJK","JKJ","JKK","KJJ","KJK","KKJ","KKK"]:
		for stage in range(1,4):
			var heavy: bool = pattern.substr(stage-1,1) == "K"
			chimes.play_contact(stage,heavy,pattern.substr(0,stage))
			var key: String = ("fin_"+pattern.to_lower()) if stage==3 else "%s%d" % ["k" if heavy else "j",stage]
			assert(chimes.last_contact.get("key")==key,"Incorrect chime "+key)
	assert(chimes.contact_events==24)
	chimes.play_contact(0,false,"J")
	chimes.play_contact(4,true,"KKK")
	assert(chimes.contact_events==24)
	chimes.enabled=false
	chimes.play_contact(1,false,"J")
	assert(chimes.contact_events==24)
	assert(chimes.voices.size()==3)
	print("COMBO AUDIO QA: 24 confirmed events, eight melodic finishers, 3 voices, invalid/disabled ignored.")
	for voice in chimes.voices:
		voice.stop()
		voice.stream=null
	chimes.queue_free()
	await process_frame
	await create_timer(0.075).timeout
	quit()

