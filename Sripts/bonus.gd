extends Node

signal completed
var pending := {}
var timer := Timer.new()
var panel := Label.new()
var title: String

func start(theme: String) -> void:
	title = theme
	add_child(panel)
	add_child(timer)
	var personal := {}
	for id in Global.list_player:
		var options = Global.bonus_options(Global.list_player[id])
		personal[id] = {"allowed":options, "theme":theme}
		if options.size() > 1:
			pending[id] = options
	if pending.is_empty():
		queue_free()
		completed.emit()
		return
	panel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_theme_stylebox_override("normal", preload("res://Style/question_box.tres"))
	timer.one_shot = true
	timer.timeout.connect(finish)
	timer.start(20)
	SignalInt.signal_answer_q.connect(answer)
	SignalInt.custom_question.emit({"type":"question","mode":"bonus","numChoices":3,"private":personal})

func _process(_delta):
	if timer.is_stopped():
		return
	panel.size = Global.window_size * Vector2(0.8, 0.62)
	panel.position = Global.window_size * Vector2(0.1, 0.15)
	panel.add_theme_font_size_override("font_size", maxi(14, int(26 * Global.window_size.x / 1152)))
	panel.text = "%s\n\nChoisissez un bonus ou passez sur votre téléphone.\nSans réponse, vous gardez vos bonus.\n\nEn attente : %d   •   %d s" % [title, pending.size(), ceili(timer.time_left)]

func answer(id, value):
	if not pending.has(id) or not pending[id].has(value):
		return
	var p = Global.list_player[id]
	p.bonus = value
	if value != Global.Bonus.NONE:
		p.used.append(value)
	pending.erase(id)
	if pending.is_empty():
		finish()

func finish():
	timer.stop()
	SignalInt.signal_answer_q.disconnect(answer)
	SignalInt.wait.emit()
	queue_free()
	completed.emit()
