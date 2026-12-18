extends Node

const Question = preload("res://Sripts/question_type.gd")

func _ready():
	Global.window_size = Vector2(1152, 648)
	Global.nb_question = 10
	Global.list_player = {"a": {"name":"Alice", "local_score":0, "global_score":0}}
	for duration in [0.0, 8.0, 20.0, 20.6, 180.0]:
		var starts = {}
		for i in 100:
			var start = Question.random_start(duration)
			assert(start >= 0 and start <= maxf(0, duration - 20))
			starts[start] = true
		assert(starts.size() > 1 if duration > 20 else starts.size() == 1)
	var tracks = 0
	var shortest = INF
	for file in DirAccess.get_files_at("res://Question/audio"):
		if file.get_extension() not in ["mp3", "ogg"]:
			continue
		var sample = preload("res://Scene/question_type.tscn").instantiate()
		add_child(sample)
		sample.set_audio("res://Question/audio/" + file, true)
		var duration = sample.sound.stream.get_length()
		assert(duration > 0)
		assert(duration - sample.audio_start >= minf(duration, 20.0))
		shortest = minf(shortest, duration)
		if tracks == 0:
			sample.set_audio("res://Question/audio/" + file)
			assert(sample.audio_start == 0.0)
		tracks += 1
		sample.sound.stop()
		sample.queue_free()
		await get_tree().process_frame
	print("AUDIO ", tracks, " pistes, minimum ", shortest)
	Global.begin_round()
	var round_scene = preload("res://Scene/manche_BT.tscn").instantiate()
	add_child(round_scene)
	round_scene.load_questions("res://Question/Blind test - Mix.json")
	round_scene.update_state()
	var played = {}
	for i in 10:
		var id = round_scene.list_q[0]
		assert(not played.has(id))
		played[id] = true
		var card = round_scene.question
		assert(card.sound.playing)
		var offset = card.audio_start
		card.sound.stop()
		card.sound.finished.emit()
		assert(card.audio_start == offset)
		round_scene.update_state()
		assert(round_scene.id_answers.size() == 4)
		assert(round_scene.id_answers[round_scene.good_answer] == id)
		SignalInt.signal_answer_q.emit("a", round_scene.good_answer)
		round_scene.update_state()
		round_scene.update_state()
		await get_tree().process_frame
	assert(round_scene.current_state == round_scene.State.RES)
	round_scene.queue_free()
	await get_tree().create_timer(0.2).timeout
	print("BLIND TEST OK")
	get_tree().quit()
