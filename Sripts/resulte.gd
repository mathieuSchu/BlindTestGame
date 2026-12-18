extends "res://Sripts/list_res.gd"

var podium := []
var revealed := 0

func _ready():
	final = true
	super._ready()
	for i in players.size():
		if ranks[i] > 3:
			break
		if i == 0 or ranks[i] != ranks[i-1]:
			podium.append({"rank":ranks[i], "members":[]})
		podium.back().members.append(players[i])
	show_podium()

func show_table():
	super.show_table()
	if not podium.is_empty():
		button("Revoir le podium",840,214,show_podium)

func show_podium():
	frame("Le podium", "FIN DE PARTIE")
	var count = podium.size()
	var order = [1,0,2] if count == 3 else ([1,0] if count == 2 else [0])
	for index in count:
		var group = podium[order[index]]
		var rank = group.rank
		var members = group.members
		var x = 576 - count * 158 + index * 316
		var top = 275 + (rank-1)*48
		var color = MEDALS[rank-1]
		box(Rect2(x+8,top,300,510-top), color, 22)
		label(["1re place","2e place","3e place"][rank-1],Rect2(x+8,top+8,300,42),22,INK,HORIZONTAL_ALIGNMENT_CENTER)
		if order[index] >= count - revealed:
			avatar(members[0],x+114,top-144,88)
			var names = PackedStringArray()
			for player in members:
				names.append(player.name)
			var title = " & ".join(names)
			var name_label = label(title,Rect2(x+8,top-54,300,48),27,CREAM,HORIZONTAL_ALIGNMENT_CENTER)
			name_label.tooltip_text = title
			label(points(members[0].global_score),Rect2(x+8,top+44,300,60),43,INK,HORIZONTAL_ALIGNMENT_CENTER)
			label("points" if members.size()==1 else "points  •  %d ex æquo" % members.size(),Rect2(x+8,top+99,300,30),18,INK,HORIZONTAL_ALIGNMENT_CENTER)
		else:
			label("?",Rect2(x+8,top-104,300,100),68,color,HORIZONTAL_ALIGNMENT_CENTER)
	if revealed < count:
		var rank = podium[count-revealed-1].rank
		button("Révéler la " + ("1re" if rank == 1 else str(rank)+"e") + " place",772,282,reveal)
		button("Classement complet",98,245,show_table,MINT)
	else:
		label("Bravo à tous !",Rect2(100,547,460,48),23,GOLD)
		button("Classement complet",772,282,show_table)

func reveal():
	revealed += 1
	show_podium()
