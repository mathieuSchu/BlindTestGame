extends Node
func _ready():
	Global.window_size = Vector2(1152,648)
	Global.current_state = Global.State.MANCHE
	for id in ["a","b","c"]:
		Global.list_player[id] = {"name":id,"local_score":0,"global_score":0}
	var bridge = preload("res://Sripts/WebSocketClient.gd").new()
	add_child(bridge)
	bridge.sessions = Global.list_player.duplicate()
	var scene = load("res://Scene/manche_QCM.tscn")
	Global.nb_question = 3
	var m
	for theme in DirAccess.get_files_at("res://Question"):
		if not theme.begins_with("Échelle secrète") or not theme.ends_with(".json"):
			continue
		Global.begin_round()
		m = scene.instantiate()
		m.set_script(preload("res://Sripts/indices.gd"))
		add_child(m)
		m.load_questions("res://Question/" + theme)
		assert(m.questions.questions.size() == 10)
		m.update_state()
		m.get_node("Btn_next").pressed.emit()
		assert(bridge.prompt.mode == "write")
		for id in Global.list_player:
			bridge.message_recive({"type":"playerAnswer","questionId":bridge.question_id,"id":id,"answer":"Test " + id})
		for i in 3:
			assert(bridge.prompt.mode == "slider")
			var target = m.current.item.target
			var previous = Global.list_player[m.author].local_score
			var missed = false
			for id in Global.list_player:
				var value = target
				var before = Global.list_player[id].local_score
				if id != m.author and not missed:
					value += (i + 1) if target <= 5 else -(i + 1)
					missed = true
				bridge.message_recive({"type":"playerAnswer","questionId":bridge.question_id,"id":id,"answer":value})
				if id != m.author:
					assert(Global.list_player[id].local_score - before == (1000 if value == target else [800, 600, 400][i]))
			assert(Global.list_player[m.author].local_score == previous + [750, 600, 500][i])
			m.get_node("Btn_next").pressed.emit()
		assert(m.step == m.Step.END)
		print("PROBE indices OK : ", theme)
		m.queue_free()
		await get_tree().process_frame
	Global.list_player.d = {"name":"d","global_score":0}
	bridge.sessions = Global.list_player.duplicate()
	for limit in [10, 2, 15, 1]:
		Global.nb_question = limit
		Global.begin_round()
		m = scene.instantiate()
		m.set_script(preload("res://Sripts/indices.gd"))
		add_child(m)
		m.load_questions("res://Question/Échelle secrète.json")
		m.update_state()
		m.get_node("Btn_next").pressed.emit()
		var counts = {"a":0,"b":0,"c":0,"d":0}
		var subjects = {}
		while m.step == m.Step.WRITE:
			var prompt = bridge.prompt
			for id in counts:
				if not prompt.private.has(id):
					bridge.message_recive({"type":"playerAnswer","questionId":prompt.questionId,"id":id,"answer":"Hors tour"})
					continue
				var item = prompt.private[id]
				counts[id] += 1
				assert(item.number == counts[id] and item.number <= item.total)
				assert(not subjects.has(item.subject))
				subjects[item.subject] = item.target
				if limit != 1:
					bridge.message_recive({"type":"playerAnswer","questionId":prompt.questionId,"id":id,"answer":item.subject})
			if limit == 1:
				m._on_timer_timeout()
		var distribution = counts.values()
		distribution.sort()
		assert(distribution == ([2,2,3,3] if limit >= 10 else ([0,0,1,1] if limit == 2 else [0,0,0,1])))
		while m.step == m.Step.GUESS:
			var detail = bridge.prompt.detail
			assert(detail.clue == detail.subject and not detail.has("target"))
			for id in counts:
				bridge.message_recive({"type":"playerAnswer","questionId":bridge.question_id,"id":id,"answer":subjects[detail.clue]})
			assert(m.step == m.Step.REVEAL)
			m.get_node("Btn_next").pressed.emit()
		assert(m.step == m.Step.END and m.played_clues == (0 if limit == 1 else mini(10, limit)))
		for p in Global.list_player.values():
			assert(p.local_score == (0 if limit == 1 else 10000))
		m.queue_free()
		await get_tree().process_frame
	print("PROBE distribution OK")
	Global.nb_question = 15
	var audio_count = 0
	var n = 0
	for file in DirAccess.get_files_at("res://Question"):
		if not file.begins_with("Quiz -"):
			continue
		Global.begin_round()
		m = scene.instantiate()
		add_child(m)
		m.load_questions("res://Question/"+file)
		var modes = {"qcm":0, "vf":0, "slider":0}
		for q in m.questions.questions:
			modes[q.get("mode", "qcm")] += 1
			if q.get("mode", "qcm") == "qcm":
				assert(q.answer.size() == 4)
				for option in q.answer:
					assert(not option.strip_edges().is_empty() and q.answer.count(option) == 1)
		assert(modes.slider == 3 and modes.qcm + modes.vf == 12 and modes.vf >= 2)
		var illustrated = 0
		m.update_state()
		for i in 15:
			m.update_state()
			if not m.questions.questions[m.list_q[i]].question.audio.is_empty():
				assert(m.question.sound.playing)
				audio_count += 1
			if bridge.prompt.mode == "slider":
				var q = m.questions.questions[m.list_q[i]]
				assert(bridge.prompt.min == q.min and bridge.prompt.numChoices == q.max - q.min + 1)
				assert(bridge.prompt.numChoices >= 2 and bridge.prompt.numChoices <= 11)
				for invalid in [q.min - 1, q.max + 1, q.min + 0.5]:
					bridge.message_recive({"type":"playerAnswer","questionId":bridge.question_id,"id":"a","answer":invalid})
					assert(not bridge.answered.has("a"))
			if not m.questions.questions[m.list_q[i]].question.image.is_empty():
				illustrated += 1
				var picture = m.question.image
				assert(picture.visible and picture.texture != null)
				var top = m.answers.position.y + m.answers.label.position.y if bridge.prompt.mode == "slider" else m.answers.ans_a.position.y
				assert(picture.position.y + picture.size.y <= top)
			for id in Global.list_player:
				bridge.message_recive({"type":"playerAnswer","questionId":bridge.question_id,"id":id,"answer":m.good_answer})
			assert(m.current_state == m.State.ANSWER)
			m.update_state()
			m.update_state()
			n += 1
			await get_tree().process_frame
		assert(illustrated == 5)
		m.queue_free()
		await get_tree().process_frame
	assert(n == 300)
	assert(audio_count >= 10)
	print("PROBE 300 OK")
	get_tree().quit()
