extends Node

var bridge = preload("res://Sripts/WebSocketClient.gd").new()

func reply(id, value):
	bridge.message_recive({"type":"playerAnswer", "id":id, "answer":value, "questionId":bridge.question_id})

func pick():
	Global.begin_round()
	var picker = preload("res://Sripts/bonus.gd").new()
	add_child(picker)
	picker.start("Musique")
	return picker

func _ready():
	Global.window_size = Global.BASE_RESOLUTION
	Global.current_state = Global.State.MANCHE
	for id in ["a", "b", "c"]:
		Global.list_player[id] = {"global_score":0}
	var players = Global.list_player
	add_child(bridge)
	bridge.sessions = players.duplicate()
	pick()
	reply("a", 1)
	reply("a", 2)
	reply("b", 2)
	reply("c", 0)
	assert(bridge.prompt.type == "wait" and players.a.used == [1] and players.c.used.is_empty())
	for correct in 4:
		var q = Global.choice_prompt(4, correct, "qcm")
		assert(q.private.keys() == ["b"])
		var pair = q.private.b.allowed
		assert(pair.size() == 2 and pair.has(correct) and pair[0] < pair[1])
		SignalInt.custom_question.emit(q)
		for i in 4:
			if not pair.has(i):
				reply("b", i)
		assert(not bridge.answered.has("b"))
		reply("b", correct)
		assert(bridge.answered.has("b"))
	for p in players.values():
		p.local_score = 12000
		p.correct = 4
	Global.finish_round(4)
	assert(players.a.global_score == 12000 and players.b.global_score == 6000 and players.c.global_score == 10000)
	var picker = pick()
	reply("a", 1)
	assert(not bridge.answered.has("a"))
	reply("a", 2)
	reply("b", 1)
	picker.timer.timeout.emit()
	assert(players.c.used.is_empty() and Global.bonus_options(players.a) == [0])
	Global.finish_round(1)
	assert(players.b.local_score == -2000 and players.b.global_score == 4000)
	for n in [1, 15, 33]:
		Global.begin_round()
		players.a.local_score = n * 1000
		Global.finish_round(n, true)
		assert(players.a.local_score == 10000)
		Global.begin_round()
		players.a.local_score = n * 3000
		Global.finish_round(n)
		assert(players.a.local_score == 10000)
	players.c.used = [1,2]
	assert(pick().is_queued_for_deletion() and bridge.prompt.type == "wait")
	print("PROBE bonus OK")
	get_tree().quit()
