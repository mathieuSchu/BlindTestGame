extends Node

func _ready():
	Global.window_size = Global.BASE_RESOLUTION
	Global.list_manche = ["Quiz - Suisse romande.json"]
	var names = ["Camille","Julien","Léa","Nicolas","Sophie","Maxime","Zoé","Anaïs","Dimitri"]
	for i in names.size():
		Global.list_player[i] = {"name":names[i],"icone":i%8,"global_score":34200-i*1410,
			"local_score": [10750,9200,9200,8100,6000,4530,3200,500,-2000][i],
			"bonus_note":{0:"Tout juste : +2 000",4:"50/50 : 60 %",8:"Tout juste : −2 000"}.get(i,"")}
	var next = Button.new()
	next.name = "Btn_next"
	add_child(next)
	var board = preload("res://Scene/list_res.tscn").instantiate()
	add_child(board)
	assert(board.ranks == [1,2,2,4,5,6,7,8,9])
	assert(board.points(-2000) == "−2 000" and not next.visible)
	await capture("round")
	board.change_page(1)
	assert(board.page == 1 and board.players[8].name == "Dimitri")
	board.free()
	for count in [9,3,2,1]:
		while Global.list_player.size() > count:
			Global.list_player.erase(Global.list_player.size()-1)
		if count == 3:
			Global.list_player[1].global_score = Global.list_player[0].global_score
		var result = preload("res://Scene/resulte.tscn").instantiate()
		add_child(result)
		assert(result.podium.size() == {9:3,3:2,2:1,1:1}[count])
		for i in result.podium.size():
			result.reveal()
		if count == 9:
			await capture("podium")
		result.show_table()
		assert(result.players.front().global_score == 34200)
		assert(Global.list_player[0].local_score == 10750)
		Global.window_size = Vector2(1920,1080)
		SignalInt.update_size.emit()
		assert(is_equal_approx(result.scale.x, 1920.0/1152))
		result.free()
		Global.window_size = Global.BASE_RESOLUTION
	print("PROBE scores OK")
	get_tree().quit()

func capture(view):
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://score_"+view+".png")
