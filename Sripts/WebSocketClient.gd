extends Node

const PORT = 8081
var tcp_server = TCPServer.new()
var socket := WebSocketPeer.new()
var connected := false
var phase := "lobby"
var prompt := {"type": "wait"}
var question_id := 0
var answered := {}
var sessions := {}

func _ready() -> void:
	SignalInt.selection.connect(_emit_selection)
	SignalInt.state.connect(_emit_global_stat)
	SignalInt.send_question.connect(_emit_question)
	SignalInt.custom_question.connect(_open_prompt)
	SignalInt.wait.connect(_emit_wait)

func start_server():
	if tcp_server.listen(PORT) != OK:
		push_error("Port WebSocket indisponible")
		set_process(false)

func _process(_delta):
	socket.poll()
	while tcp_server.is_connection_available():
		var conn = tcp_server.take_connection()
		if socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
			conn.disconnect_from_host()
			continue
		socket = WebSocketPeer.new()
		socket.heartbeat_interval = 5.0
		connected = false
		socket.accept_stream(conn)
	if socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	if not connected:
		connected = true
		if Global.current_state == Global.State.CONNECTION_SERVE:
			SignalInt.signal_conn.emit()
		send_massage({"type": "sync", "phase": phase, "prompt": prompt,
			"answered": answered, "sessions": sessions})
	while socket.get_available_packet_count():
		var data = JSON.parse_string(socket.get_packet().get_string_from_utf8())
		if data is Dictionary:
			message_recive(data)

func _exit_tree() -> void:
	socket.close()
	tcp_server.stop()

func _on_pressed() -> void:
	_emit_global_stat("locked")

func send_massage(data: Dictionary) -> void:
	if socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify(data))

func message_recive(data: Dictionary) -> void:
	var id = data.get("id", "")
	match data.get("type"):
		"join":
			if phase != "lobby" or sessions.has(id):
				return
			sessions[id] = {"name": data.player.name, "icone": data.player.icone,
				"ip": data.ip, "digest": data.digest}
			SignalInt.signal_join.emit(id, data.player)
		"identity":
			if sessions.has(id):
				sessions[id].ip = data.ip
				sessions[id].digest = data.digest
		"leave":
			if phase == "lobby" and sessions.erase(id):
				SignalInt.signal_leave.emit(id)
		"playerAnswer":
			if not sessions.has(id) or answered.has(id) or prompt.type == "wait":
				return
			if data.get("questionId") != question_id or prompt.get("exclude") == id:
				return
			if prompt.get("mode") == "write":
				if not data.answer is String or data.answer.strip_edges().is_empty() or data.answer.length() > 80:
					return
				if Global.current_state == Global.State.MANCHE and prompt.private.has(id):
					answered[id] = true
					SignalInt.signal_answer_q.emit(id, data.answer.strip_edges())
				return
			var lower = prompt.get("min", 0)
			if typeof(data.answer) not in [TYPE_FLOAT, TYPE_INT] or data.answer != int(data.answer) or data.answer < lower or data.answer >= lower + prompt.numChoices:
				return
			var detail = prompt.get("private", {}).get(id, {})
			if detail.has("allowed") and not detail.allowed.has(int(data.answer)):
				return
			if prompt.type == "selection" and prompt.id == id and Global.current_state == Global.State.SELECTE:
				answered[id] = true
				SignalInt.signal_answer_s.emit(int(data.answer))
			elif prompt.type == "question" and Global.current_state == Global.State.MANCHE:
				answered[id] = true
				SignalInt.signal_answer_q.emit(id, int(data.answer))

func _emit_selection(id, nb_answer) -> void:
	_open_prompt({"type": "selection", "id": id, "numChoices": nb_answer})

func _emit_question(nb_ans) -> void:
	_open_prompt({"type": "question", "numChoices": nb_ans})

func _open_prompt(data: Dictionary) -> void:
	question_id += 1
	answered.clear()
	prompt = data
	prompt.questionId = question_id
	send_massage(prompt)

func _emit_global_stat(state) -> void:
	phase = state
	prompt = {"type": "wait"}
	send_massage({"type": "setState", "state": state})

func _emit_wait() -> void:
	prompt = {"type": "wait"}
	send_massage(prompt)
