extends "res://Sripts/manche_QCM.gd"

enum Step { INTRO, WRITE, GUESS, REVEAL, RESULTS, END }
var step := Step.INTRO
var assignments := {}
var writers := []
var dealt := 0
var current := {}
var queue := []
var author
var exact := 0
const AUTHOR_POINTS := [1000, 500, 200]
var author_total := 0
var close_guesses := 0
var played_clues := 0
var panel := Label.new()

func load_questions(path_manche):
	super.load_questions(path_manche)
	writers = Global.list_player.keys()
	writers.shuffle()
	panel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_theme_stylebox_override("normal", load("res://Style/question_box.tres"))
	add_child(panel)
	update_size()

func update_size():
	super.update_size()
	panel.size = Global.window_size * Vector2(0.8, 0.62)
	panel.position = Global.window_size * Vector2(0.1, 0.15)
	panel.add_theme_font_size_override("font_size", int(26 * Global.window_size.x / 1152))

func update_state():
	match step:
		Step.INTRO:
			panel.text = "Échelle secrète\n\nÉcris un exemple qui correspond à ta valeur secrète.\nLes autres devront la deviner !\n\nNe donne pas le nombre dans ton indice."
			$Btn_next.show()
			step = Step.WRITE
		Step.WRITE:
			if dealt >= MAX_QUESTION or Global.ENDGAME or Global.ENDMANCHE:
				queue.shuffle()
				next_clue()
				return
			assignments = {}
			var wave = floori(float(dealt) / nb_player) + 1
			for i in mini(nb_player, MAX_QUESTION - dealt):
				var id = writers[i]
				var item = questions.questions[list_q[dealt]].duplicate()
				item.target = randi_range(0, 10)
				item.number = wave
				item.total = ceili(float(MAX_QUESTION - i) / nb_player)
				assignments[id] = item
				dealt += 1
			panel.text = "Rédaction   •   %d / %d\n\nÉcrivez vos indices sur le téléphone.\nSi vous n’avez pas de consigne, attendez les devinettes." % [wave, ceili(float(MAX_QUESTION) / nb_player)]
			open_turn({"mode":"write", "private":assignments, "numChoices":0})
		Step.REVEAL:
			next_clue()
		Step.RESULTS:
			panel.hide()
			Global.finish_round(played_clues, true)
			load_res()
			$Btn_next.show()
			step = Step.END
		Step.END:
			on_enter_end()

func open_turn(data):
	$Btn_next.hide()
	$ProgressBar.show()
	nb_answer_recived = 0
	data.type = "question"
	SignalInt.custom_question.emit(data)
	time.start()

func next_clue():
	if queue.is_empty() or Global.ENDGAME or Global.ENDMANCHE:
		step = Step.RESULTS
		update_state()
		return
	step = Step.GUESS
	current = queue.pop_front()
	author = current.id
	played_clues += 1
	exact = 0
	author_total = 0
	close_guesses = 0
	var item = current.item
	var detail = {"subject":item.subject, "low":item.low, "high":item.high,
		"clue":current.clue, "author":Global.list_player[author].name}
	panel.text = "%d / %d   •   %s\n0 : %s   —   10 : %s\n\n%s propose :\n« %s »" % [
		played_clues, played_clues + queue.size(), item.subject, item.low, item.high, detail.author, detail.clue]
	open_turn({"mode":"slider", "exclude":author, "detail":detail, "numChoices":11})

func award(id, points):
	Global.list_player[id].local_score += points

func _recived_answer(id, answer):
	if time.is_stopped():
		return
	if step == Step.WRITE:
		if not assignments.has(id):
			return
		queue.append({"id":id, "item":assignments[id], "clue":answer})
	elif step == Step.GUESS and id != author:
		var distance = absi(answer - current.item.target)
		award(id, maxi(0, 1000 - 200 * distance))
		if distance < AUTHOR_POINTS.size():
			author_total += AUTHOR_POINTS[distance]
			if distance > 0:
				close_guesses += 1
		if distance == 0:
			exact += 1
	else:
		return
	nb_answer_recived += 1
	if nb_answer_recived == (assignments.size() if step == Step.WRITE else nb_player - 1):
		_on_timer_timeout()

func _on_timer_timeout():
	time.stop()
	$ProgressBar.hide()
	SignalInt.wait.emit()
	if step == Step.WRITE:
		assignments = {}
		update_state()
		return
	elif step == Step.GUESS:
		var bonus = roundi(float(author_total) / (nb_player - 1))
		award(author, bonus)
		panel.text += "\n\nValeur : %d / 10   •   Exactes : %d   •   Proches : %d   •   Auteur : +%d" % [
			current.item.target, exact, close_guesses, bonus]
	step = Step.REVEAL
	$Btn_next.show()
