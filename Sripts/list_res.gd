extends Control

const GOLD := Color("#ffda87")
const INK := Color("#073832")
const CREAM := Color("#fff7e5")
const MINT := Color("#a8dfce")
const MEDALS := [GOLD, Color("#dae6ef"), Color("#ffb38b")]
const AVATARS := ["vache", "guitare", "watermelon", "flocon", "saxophone", "car", "trex", "kiwi"]
const PAGE_SIZE := 7
var players := []
var ranks := []
var page := 0
var final := false
var content := Control.new()
var next_button: Button

func _ready():
	var field = "global_score" if final else "local_score"
	players = Global.list_player.values()
	players.sort_custom(func(a,b): return a[field] > b[field])
	for i in players.size():
		ranks.append(ranks.back() if i > 0 and players[i][field] == players[i-1][field] else i+1)
	add_child(content)
	SignalInt.update_size.connect(update_size)
	update_size()
	if not final:
		next_button = get_parent().get_node_or_null("Btn_next")
		if next_button:
			next_button.hide()
		show_table()

func update_size():
	var ratio = minf(Global.window_size.x / 1152.0, Global.window_size.y / 648.0)
	scale = Vector2.ONE * ratio
	position = (Global.window_size - Global.BASE_RESOLUTION * ratio) / 2

func style(color: Color, radius := 14):
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box

func box(rect: Rect2, color: Color, radius := 14):
	var node := Panel.new()
	node.add_theme_stylebox_override("panel", style(color, radius))
	node.position = rect.position
	node.size = rect.size
	content.add_child(node)
	return node

func label(value: String, rect: Rect2, px: int, color := CREAM, align := HORIZONTAL_ALIGNMENT_LEFT):
	var node := Label.new()
	node.text = value
	node.horizontal_alignment = align
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_color_override("font_color", color)
	node.add_theme_font_size_override("font_size", px)
	node.add_theme_font_override("font", preload("res://Style/fonts/droid-sans/DroidSans-Bold.ttf"))
	node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	node.clip_text = true
	node.position = rect.position
	node.size = rect.size
	content.add_child(node)
	return node

func button(title: String, x: int, width: int, action: Callable, color := GOLD):
	var node := Button.new()
	node.text = title
	node.add_theme_stylebox_override("normal", style(color))
	node.add_theme_stylebox_override("hover", style(color.lightened(0.2)))
	node.add_theme_stylebox_override("pressed", style(color.darkened(0.15)))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		node.add_theme_color_override(state, INK)
	node.add_theme_font_size_override("font_size", 19)
	node.position = Vector2(x, 547)
	node.size = Vector2(width, 48)
	node.pressed.connect(action)
	content.add_child(node)

func avatar(player, x, y, diameter):
	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = load("res://Asset/%s.png" % AVATARS[clampi(int(player.get("icone", 0)), 0, 7)])
	icon.position = Vector2(x,y)
	icon.size = Vector2.ONE * diameter
	content.add_child(icon)

func points(value: int) -> String:
	var digits = str(absi(value))
	var index = digits.length() - 3
	while index > 0:
		digits = digits.insert(index, " ")
		index -= 3
	return ("−" if value < 0 else "") + digits

func frame(title, caption):
	for node in content.get_children():
		node.hide()
		node.queue_free()
	box(Rect2(60,30,1032,596), Color("#051c22b0"), 32)
	box(Rect2(60,22,1032,596), Color("#083932"), 32)
	box(Rect2(98,55,6,49), GOLD, 3)
	label(title, Rect2(124,46,550,62), 39)
	label(caption, Rect2(680,54,370,50), 21, MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	box(Rect2(98,529,956,2), Color("#316055"))

func show_table():
	var caption = "%d joueurs" % players.size() if players.size() != 1 else "1 joueur"
	if not final and Global.curent_manche >= 0 and Global.curent_manche < Global.list_manche.size():
		caption = Global.list_manche[Global.curent_manche].get_basename()
	frame("Classement final" if final else "Résultats de la manche", caption)
	label("RANG", Rect2(105,110,76,34), 16, MINT, HORIZONTAL_ALIGNMENT_CENTER)
	label("JOUEUR", Rect2(237,110,200,34), 16, MINT)
	if not final:
		label("BONUS", Rect2(490,110,175,34), 16, MINT)
		label("MANCHE", Rect2(688,110,142,34), 16, MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	label("TOTAL", Rect2(849,110,172,34), 16, MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	var start = page * PAGE_SIZE
	for i in range(start, mini(start + PAGE_SIZE, players.size())):
		var p = players[i]
		var rank = ranks[i]
		var y = 148 + (i-start)*54
		var accent = MEDALS[rank-1] if rank <= 3 else MINT
		box(Rect2(98,y,956,48), Color("#24594b") if rank == 1 else Color("#12473e"), 12)
		box(Rect2(116,y+6,54,36), accent if rank <= 3 else Color("#24594b"), 10)
		label(str(rank), Rect2(116,y+5,54,37), 22, INK if rank <= 3 else CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		avatar(p,186,y+5,38)
		label(p.name, Rect2(237,y,580 if final else 240,48), 23)
		if not final:
			label(p.get("bonus_note",""), Rect2(490,y,195,48), 18, GOLD)
			label(points(p.local_score), Rect2(688,y,142,48), 25, accent, HORIZONTAL_ALIGNMENT_RIGHT)
		label(points(p.global_score), Rect2(849,y,172,48), 26, GOLD if final else CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
	var pages = ceili(float(players.size()) / PAGE_SIZE)
	if pages > 1:
		if page > 0:
			button("Précédent",98,134,change_page.bind(-1), MINT)
		label("%d / %d" % [page+1,pages], Rect2(240,547,96,48),20,CREAM,HORIZONTAL_ALIGNMENT_CENTER)
		if page+1 < pages:
			button("Suivant",344,134,change_page.bind(1), MINT)
	else:
		label("Points cumulés" if final else "Bonus inclus dans les scores",Rect2(100,547,440,48),18,MINT)
	if next_button:
		button("Continuer",840,214,advance)

func advance():
	next_button.pressed.emit()

func change_page(delta):
	page += delta
	show_table()
