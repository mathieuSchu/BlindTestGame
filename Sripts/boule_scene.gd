extends Node2D

const QR = preload("res://addons/qr_code/qr_code.gd")
const FONT = preload("res://Style/fonts/droid-sans/DroidSans-Bold.ttf")
const ICONS = ["vache","guitare","watermelon","flocon","saxophone","car","trex","kiwi"]
const ARENA = Rect2(462,154,630,344)
const GOLD = Color("#ffda94")
const CREAM = Color("#fff8e9")
const MINT = Color("#a8dfce")
const INK = Color("#073936")
var balls := {}
var radius := 53.0
var addresses := []
var network := 0
var url := ""
var code := TextureRect.new()
var address := Label.new()
var switcher := Button.new()
var sound := AudioStreamPlayer.new()
var cooldown := 0.0
var start: Button

func panel(color, corners):
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(corners)
	return style

func setup_button(button, title, rect, color, px):
	button.text = title
	button.position = rect.position
	button.size = rect.size
	button.add_theme_font_size_override("font_size",px)
	button.add_theme_stylebox_override("normal",panel(color,20))
	button.add_theme_stylebox_override("hover",panel(color.lightened(0.15),20))
	button.add_theme_stylebox_override("pressed",panel(color.darkened(0.1),20))
	for state in ["font_color","font_pressed_color","font_hover_color","font_focus_color"]:
		button.add_theme_color_override(state,INK)

func open_lobby(button: Button):
	start = button
	start.reparent(self,false)
	setup_button(start,"Lancer la partie",Rect2(462,524,630,66),GOLD,25)
	start.show()
	add_child(code)
	code.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	code.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	code.position = Vector2(100,173)
	code.size = Vector2(288,288)
	add_child(address)
	address.position = Vector2(50,472)
	address.size = Vector2(388,44)
	address.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	address.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	address.add_theme_font_size_override("font_size",21)
	add_child(switcher)
	setup_button(switcher,"Changer de réseau",Rect2(111,531,266,45),MINT,18)
	switcher.pressed.connect(refresh_network.bind(true))
	add_child(sound)
	sound.stream = make_bup()
	sound.volume_db = -14
	refresh_network()
	show()
	update_count()

func refresh_network(cycle := false):
	var previous = addresses[network] if not addresses.is_empty() else ""
	var preferred := []
	var other := []
	for iface in IP.get_local_interfaces():
		var description = (iface.name + " " + iface.friendly).to_lower()
		var virtual = false
		for token in ["virtual","vethernet","docker","vmware","wsl","vpn","vbox","hyper-v","tailscale"]:
			if token in description:
				virtual = true
		for ip in iface.addresses:
			if not ip.is_valid_ip_address() or ":" in ip or ip.begins_with("127.") or ip.begins_with("169.254.") or ip == "0.0.0.0":
				continue
			var private_ip = ip.begins_with("192.168.") or ip.begins_with("10.") or (ip.begins_with("172.") and int(ip.get_slice(".",1)) in range(16,32))
			if private_ip and not virtual:
				if "wi-fi" in description or "wlan" in description or "wifi" in description:
					preferred.push_front(ip)
				else:
					preferred.append(ip)
			else:
				other.append(ip)
	addresses = preferred + other
	network = 0
	if cycle and addresses.has(previous):
		network = (addresses.find(previous)+1) % addresses.size()
	switcher.text = "Changer de réseau" if addresses.size() > 1 else "Actualiser le réseau"
	set_address(addresses[network] if not addresses.is_empty() else "")

func set_address(ip: String):
	code.visible = not ip.is_empty()
	url = "http://%s:3000/" % ip if code.visible else ""
	address.text = url if code.visible else "Aucun réseau local détecté"
	if code.visible:
		var qr = QR.new()
		qr.error_correction = QR.ErrorCorrection.MEDIUM
		qr.put_byte(url.to_ascii_buffer())
		code.texture = ImageTexture.create_from_image(qr.generate_image(10,Color.WHITE,Color.BLACK,4))
	queue_redraw()

func update_count():
	start.disabled = balls.is_empty()
	start.text = "En attente de joueurs…" if balls.is_empty() else "Lancer la partie"
	radius = minf(54.0, sqrt(ARENA.get_area() * 0.12 / maxf(1,balls.size())))
	queue_redraw()

func add_boule(id, nickname, icon):
	var tex = load("res://Asset/%s.png" % ICONS[clampi(int(icon),0,7)])
	var spawn = ARENA.get_center()
	var best := -1.0
	for trial in 30:
		var candidate = ARENA.position + Vector2.ONE*radius + Vector2(randf(),randf())*(ARENA.size-Vector2.ONE*radius*2)
		var gap = INF
		for b in balls.values():
			gap = minf(gap, candidate.distance_squared_to(b.pos))
		if gap > best:
			best = gap
			spawn = candidate
	balls[id] = {"pos":spawn,"vel":Vector2.RIGHT.rotated(randf()*TAU)*125,"nickname":nickname,"tex":tex,"flash":0.0}
	update_count()

func delete_boule(id):
	balls.erase(id)
	update_count()

func make_bup():
	var wav := AudioStreamWAV.new()
	wav.mix_rate = 22050
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := PackedByteArray()
	samples.resize(2 * 2646)
	for i in 2646:
		var t = float(i) / wav.mix_rate
		var envelope = minf(1,t*300) * pow(1-t/0.12,3)
		samples.encode_s16(i*2, int(30000 * envelope * sin(TAU*(520*t-1700*t*t))))
	wav.data = samples
	return wav

func hit(ball):
	ball.flash = 1.0
	if cooldown <= 0 and sound.is_inside_tree():
		sound.pitch_scale = randf_range(0.88,1.14)
		sound.play()
		cooldown = 0.14

func _physics_process(delta):
	if not visible or balls.is_empty():
		return
	cooldown -= delta
	var list = balls.values()
	var bounds = ARENA.grow(-radius)
	for i in list.size():
		var b = list[i]
		b.flash = maxf(0,b.flash-delta*4)
		b.pos += b.vel*delta
		for j in i:
			var a = list[j]
			var diff = b.pos-a.pos
			var distance = diff.length()
			if distance >= radius*2:
				continue
			var normal = diff/distance if distance > 0 else Vector2.RIGHT
			var overlap = normal*(radius-distance*0.5)
			b.pos += overlap
			a.pos -= overlap
			var speed = (b.vel-a.vel).dot(normal)
			if speed < 0:
				b.vel -= speed*normal
				a.vel += speed*normal
				a.flash = 1.0
				hit(b)
	for b in list:
		for axis in 2:
			var edge = clampf(b.pos[axis],bounds.position[axis],bounds.end[axis])
			if (b.pos[axis]-edge)*b.vel[axis] > 0:
				b.vel[axis] *= -1
				hit(b)
			b.pos[axis] = edge
		if b.vel.length() < 70:
			b.vel = Vector2.RIGHT.rotated(randf()*TAU)*90
		b.vel = b.vel.limit_length(175)
	queue_redraw()

func caption(text, x, y, width, px, color):
	draw_string(FONT,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_CENTER,width,px,color)

func _draw():
	draw_style_box(panel(Color("#073430"),30),Rect2(52,42,384,555))
	caption("Rejoins la partie",52,94,384,32,CREAM)
	caption("Sur le même Wi-Fi, scanne le QR code",52,134,384,17,MINT)
	if url.is_empty():
		caption("Connecte le PC au Wi-Fi",52,310,384,22,GOLD)
	draw_style_box(panel(Color("#052e2ddd"),28),ARENA.grow(6))
	caption("Salon des joueurs",462,91,630,37,CREAM)
	var n = balls.size()
	caption("%d joueur inscrit" % n if n == 1 else "%d joueurs inscrits" % n,462,129,630,21,GOLD)
	if n == 0:
		caption("Ton avatar apparaîtra ici !",462,332,630,25,MINT)
	for b in balls.values():
		draw_set_transform(b.pos,0,Vector2.ONE*radius/54.0)
		draw_circle(Vector2.ZERO,54,MINT.lerp(GOLD,b.flash),true,-1,true)
		draw_circle(Vector2.ZERO,50,CREAM,true,-1,true)
		var dims = b.tex.get_size()
		dims *= 68.0/maxf(dims.x,dims.y)
		draw_texture_rect(b.tex, Rect2(Vector2(0,-10)-dims/2,dims),false)
		draw_style_box(panel(INK,13), Rect2(-52,13,104,29))
		var px = 18
		while px > 10 and FONT.get_string_size(b.nickname,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > 96:
			px -= 1
		caption(b.nickname,-48,33,96,px,CREAM)
	draw_set_transform(Vector2.ZERO)
