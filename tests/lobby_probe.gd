extends Node

func _ready():
	var main = preload("res://Scene/main.tscn").instantiate()
	add_child(main)
	main.get_node("intro").hide()
	main.b_next.hide()
	main.set_state(Global.State.CONNECTION_CLIENT)
	var lobby = main.boule_scene
	assert(main.b_start.disabled)
	lobby.set_address("")
	assert(not lobby.code.visible and lobby.url.is_empty())
	lobby.set_address("192.168.1.123")
	assert(lobby.code.visible and lobby.url == "http://192.168.1.123:3000/")
	var names = ["Camille","Mathieu","Léa","Julien","Alexandre","Mélanie","Nathan","Noémie"]
	for i in names.size():
		main._recived_join(str(i),{"name":names[i],"icone":i})
	assert(not main.b_start.disabled and lobby.balls.size() == 8)
	lobby.balls["0"].pos = lobby.ARENA.position + Vector2.ONE*lobby.radius
	lobby.balls["0"].vel = Vector2(-100,0)
	lobby._physics_process(0.016)
	assert(lobby.balls["0"].vel.x > 0 and lobby.cooldown > 0)
	if "--capture" in OS.get_cmdline_user_args():
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://lobby_check.png")
	for i in names.size():
		main._recived_leave(str(i))
	assert(main.b_start.disabled and lobby.balls.is_empty())
	Global.list_manche = ["Quiz - Chansons.json"]
	main._recived_join("new",{"name":"Zoé","icone":2})
	main.b_start.pressed.emit()
	assert(Global.current_state == Global.State.SELECTE)
	await get_tree().process_frame
	assert(not is_instance_valid(lobby))
	print("PROBE lobby OK")
	get_tree().quit()
