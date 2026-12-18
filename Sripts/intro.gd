extends Node2D

const GOLD = Color("#ffda94")
var elapsed := 0.0

func _draw():
	for side in [-1,1]:
		draw_line(Vector2(576 + side*96,349), Vector2(576 + side*169,349), GOLD, 2, true)
		for i in 3:
			var x = 576 + side * (265 + 108*i)
			var y = [57,104,73][i]
			draw_line(Vector2(x,0),Vector2(x,y),Color("#e6cb8c88"),1,true)
			star(Vector2(x,y),[13,21,14][i])
	star(Vector2(576,59),28)
	for side in [-1, 1]:
		for i in 9:
			var phase = elapsed * (1.5 + i * 0.11) + i * 4.2 + side
			var pos = Vector2(576 + side * (141 + i * 7), 551 + 35 * sin(i * 2.4) + 7 * cos(phase))
			var intensity = pow(0.5 + 0.5 * sin(phase), 3)
			star(pos, 1.5 + intensity * 10, Color(1.0, 0.91, 0.68, 0.3 + intensity * 0.7))

func star(center: Vector2, radius: float, tint := GOLD):
	var points := PackedVector2Array()
	for i in 16:
		var length = radius if i % 4 == 0 else (radius * 0.55 if i % 2 == 0 else radius * 0.2)
		points.append(center + Vector2.RIGHT.rotated(i * PI / 8) * length)
	draw_colored_polygon(points, tint)

func _process(delta):
	if not visible:
		return
	elapsed += delta
	var hue = Color.from_hsv(fmod(elapsed * 0.085 + 0.4, 1.0), 0.55, 1.0)
	var pulse = sin(elapsed * 2.4)
	$Signature.scale = Vector2.ONE * (1.0 + 0.035 * pulse)
	$Halo.modulate = Color(hue, 0.44 + 0.13 * pulse)
	queue_redraw()
