extends Node2D
var illustrated := false

@onready var ans_a :Node2D= $AnswerA
@onready var ans_b :Node2D= $AnswerB
@onready var ans_c :Node2D= $AnswerC
@onready var ans_d :Node2D= $AnswerD

@onready var ans_a_l :Label= $AnswerA/Answer
@onready var ans_b_l :Label= $AnswerB/Answer
@onready var ans_c_l :Label= $AnswerC/Answer
@onready var ans_d_l :Label= $AnswerD/Answer

func _ready() -> void:
	for label in [ans_a_l, ans_b_l, ans_c_l, ans_d_l]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SignalInt.update_size.connect(update_pos)
	update_pos()

func set_style(ans,type):
	var style
	if type == 0:
		style = load("res://Style/question_box_false.tres")
	elif  type ==1:
		style = load("res://Style/question_box_true.tres")
	else:
		style = load("res://Style/question_box.tres")
	if ans == 0:
		ans_a_l.add_theme_stylebox_override("normal", style)
	elif ans == 1:
		ans_b_l.add_theme_stylebox_override("normal", style)
	elif ans == 2:
		ans_c_l.add_theme_stylebox_override("normal", style)
	elif ans == 3:
		ans_d_l.add_theme_stylebox_override("normal", style) 
	
func set_text(ans,text):
	var score=Global.window_size / Global.BASE_RESOLUTION
	if ans==0:
		ans_a_l.text="A : "+text
		ans_a_l.add_theme_font_size_override("font_size", Global.BASE_FONT_SIZE*score.x)
	elif ans==1:
		ans_b_l.text="B : "+text
		ans_b_l.add_theme_font_size_override("font_size", Global.BASE_FONT_SIZE*score.x)
	elif ans==2:
		ans_c_l.text="C : "+text
		ans_c_l.add_theme_font_size_override("font_size", Global.BASE_FONT_SIZE*score.x)
	elif ans==3:
		ans_d_l.text="D : "+text
		ans_d_l.add_theme_font_size_override("font_size", Global.BASE_FONT_SIZE*score.x)
func update_pos():
	var w_size = Global.window_size
	if illustrated:
		var panels = [ans_a, ans_b, ans_c, ans_d]
		for i in panels.size():
			var label = panels[i].get_node("Answer")
			label.add_theme_font_size_override("font_size", roundi(22 * w_size.x / 1152))
			label.size = w_size * Vector2(0.41, 0.17)
			panels[i].position = w_size * Vector2(0.04 + 0.43 * (i % 2), 0.60 + 0.19 * floori(i / 2.0))
		return
	var a_size = ans_a_l.size
	var b_size = ans_b_l.size
	var c_size = ans_c_l.size
	var d_size = ans_d_l.size
	var y_up=(w_size.y/20)*8
	var y_down=(w_size.y/20)*15
	var x_left = (w_size.x/4)
	var x_right= (w_size.x/4)*3
	var scale=w_size / Global.BASE_RESOLUTION
	
	
	ans_a.position=Vector2(x_left-a_size.x/2,y_up)
	ans_b.position=Vector2(x_right-b_size.x/2,y_up)
	ans_c.position=Vector2(x_left-c_size.x/2,y_down)
	ans_d.position=Vector2(x_right-d_size.x/2,y_down)
	
func set_visiblity(ans,visi):
	ans_a.visible=visi
	if ans >= 2:
		ans_b.visible=visi
	if ans >= 3:
		ans_c.visible=visi
	if ans >= 4:
		ans_d.visible=visi
		
