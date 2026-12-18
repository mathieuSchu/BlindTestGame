extends Node
var window_size: Vector2 = Vector2(0,0)
var path_queations : String = "res://Question/"
enum State { WAIT,INTRO,CONFIG,CONNECTION_SERVE,CONNECTION_CLIENT,SELECTE,MANCHE,RESULT,END}
var current_state: Global.State
var timeout  : int = 30
var nb_manche  : int = 5
var nb_question : int = 10
var list_manche : Array
var list_player : Dictionary
var curent_manche : int
var ENDGAME : bool = false
var ENDMANCHE : bool = false
const BASE_FONT_SIZE = 24
const BASE_RESOLUTION = Vector2(1152, 648)
const ROUND_MAX := 10000
enum Bonus { NONE, PERFECT, HALF }

func begin_round() -> void:
	for p in list_player.values():
		p.local_score = 0
		p.correct = 0
		p.bonus = Bonus.NONE
		p.bonus_note = ""
		if not p.has("used"):
			p.used = []

func bonus_options(p: Dictionary) -> Array:
	var options = [Bonus.NONE]
	for bonus in [Bonus.PERFECT, Bonus.HALF]:
		if not p.used.has(bonus):
			options.append(bonus)
	return options

func choice_prompt(count: int, correct: int, mode: String) -> Dictionary:
	var personal := {}
	for id in list_player:
		if count > 2 and list_player[id].get("bonus") == Bonus.HALF:
			var other = (correct + randi_range(1, count - 1)) % count
			var pair = [correct, other]
			pair.sort()
			personal[id] = {"allowed":pair}
	return {"type":"question", "mode":mode, "numChoices":count, "private":personal}

func record_correct(id, timer: Timer) -> void:
	var p = list_player[id]
	p.local_score += correct_answer_points(timer)
	p.correct = p.get("correct", 0) + 1

func finish_round(count: int, scale_round := false) -> void:
	# Arrondir une seule fois, après le calcul de la manche complète.
	var maximum = count * (1000 if scale_round else 3000)
	for p in list_player.values():
		var points = float(p.local_score) * ROUND_MAX / maximum if maximum > 0 else 0.0
		if not scale_round and count > 0:
			match p.get("bonus", Bonus.NONE):
				Bonus.PERFECT:
					var success = p.correct == count
					points += 2000 if success else -2000
					p.bonus_note = "Tout juste : +2 000" if success else "Tout juste : −2 000"
				Bonus.HALF:
					points *= 0.6
					p.bonus_note = "50/50 : 60 %"
		p.local_score = roundi(points)
		p.global_score += p.local_score

func correct_answer_points(timer: Timer) -> int:
	return 1000 + int(2000.0 * timer.time_left / timer.wait_time)
