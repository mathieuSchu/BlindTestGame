extends "res://Sripts/manche_QCM.gd"

enum Step { INTRO, WRITE, GUESS, REVEAL, RESULTS, END }
var step := Step.INTRO
var assignments := {}
var pool := []
var clues := {}
var queue := []
var author
var exact := 0
const AUTHOR_POINTS := [1000, 500, 200]
var author_total := 0
var close_guesses := 0
var panel := Label.new()

func load_questions(path_manche):
	super.load_questions(path_manche)
	pool = range(questions.questions.size())
	pool.shuffle()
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
			for id in Global.list_player:
				var index = (assignments.size() + count_q + 1) % pool.size()
				var item = questions.questions[pool[index]].duplicate()
				item.target = randi_range(0, 10)
				assignments[id] = item
			panel.text = "À vos téléphones !   •   %d / %d\n\nÉcrivez votre exemple sans révéler votre valeur." % [count_q + 2, MAX_QUESTION]
			open_turn({"mode":"write", "private":assignments, "numChoices":0})
		Step.REVEAL:
			next_clue()
		Step.RESULTS:
			if count_q + 1 < MAX_QUESTION and not Global.ENDGAME and not Global.ENDMANCHE:
				step = Step.WRITE
				update_state()
			else:
				panel.hide()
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
		assignments.clear()
		clues.clear()
		count_q += 1
		step = Step.RESULTS
		update_state()
		return
	step = Step.GUESS
	author = queue.pop_front()
	exact = 0
	author_total = 0
	close_guesses = 0
	var item = assignments[author]
	var detail = {"subject":item.subject, "low":item.low, "high":item.high,
		"clue":clues[author], "author":Global.list_player[author].name}
	panel.text = "%s\n0 : %s   —   10 : %s\n\n%s propose :\n« %s »" % [
		item.subject, item.low, item.high, detail.author, detail.clue]
	open_turn({"mode":"slider", "exclude":author, "detail":detail, "numChoices":11})

func award(id, points):
	Global.list_player[id].local_score += points
	Global.list_player[id].global_score += points

func _recived_answer(id, answer):
	if time.is_stopped():
		return
	if step == Step.WRITE:
		clues[id] = answer
	elif step == Step.GUESS and id != author:
		var distance = absi(answer - assignments[author].target)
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
	if nb_answer_recived == nb_player - int(step == Step.GUESS):
		_on_timer_timeout()

func _on_timer_timeout():
	time.stop()
	$ProgressBar.hide()
	SignalInt.wait.emit()
	if step == Step.WRITE:
		queue = clues.keys()
		queue.shuffle()
		if not queue.is_empty():
			next_clue()
			return
		panel.text = "Aucun indice reçu."
	elif step == Step.GUESS:
		var bonus = roundi(float(author_total) / (nb_player - 1))
		award(author, bonus)
		panel.text += "\n\nValeur : %d / 10   •   Exactes : %d   •   Proches : %d   •   Auteur : +%d" % [
			assignments[author].target, exact, close_guesses, bonus]
	step = Step.REVEAL
	$Btn_next.show()
