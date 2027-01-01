extends "res://shared/old_board.gd"
## Out of Air: lay stones, and take a group by filling the last free point beside
## it. Groups with one breath left are marked for both sides.

const Scenes := preload("res://shared/stage/scenes.gd")
const Rules := preload("res://games/out_of_air/rules.gd")

var _thin := {}  # aimed at now: whether a stone there would have one breath


func _init() -> void:
	rules = Rules.new()
	field = Vector2(7, 7)
	man = 0.4
	for i in 55:
		spots.append(Vector2(i % 8 + 0.5, i / 8 + 0.5) if i % 8 < 7 else Vector2(-99, -99))


func _ready() -> void:
	open_old("out_of_air", "Out of Air", "Close in a rival stone to win",
		"Stones that touch along the lines are one group, and breathe through the free points beside it. "
		+ "Fill the last one and the group is yours.\n"
		+ "A first step into Go, from East Asia.")
	Scenes.set_up(self)


func dealt() -> void:
	hud.show_hint("Take one stone to win" if pos[7] == 1 else "Take three stones to win", 9999.0)


func turned() -> void:
	super.turned()
	_thin.clear()
	if _legal.has(HAND):
		for to in _legal[HAND]:
			var next: PackedInt64Array = rules.play(pos, HAND * 64 + to)
			if next[1] < 0:
				var own: int = next[2 + pos[0]]
				if _single(Rules.around(Rules.group(1 << to, own)) & _free(next)):
					_thin[to] = true


static func _single(bits: int) -> bool:
	return bits != 0 and bits & (bits - 1) == 0


static func _free(at: PackedInt64Array) -> int:
	return Rules.ALL & ~(at[2] | at[3])


## Points that are the last breath of a group of this side.
func _last_breaths(side: int) -> int:
	var found := 0
	var list := Rules.groups(pos[2 + side], _free(pos))
	for i in range(1, list.size(), 2):
		if _single(list[i]):
			found |= list[i]
	return found


func dangers() -> PackedInt32Array:
	var found := PackedInt32Array()
	var last_ones := _last_breaths(turn())
	for at in 55:
		if (last_ones >> at) & 1:
			found.append(at)
	return found


func advise(before: PackedInt64Array, _move: int, side: int) -> void:
	if over:
		hud.show_hint("", 0.1)
		return
	var them := 1 - turn()
	if not is_human(turn()):
		if _last_breaths(turn()) != 0:
			hud.show_hint("One breath left: you threaten to take", 9999.0)
		else:
			hud.show_hint("", 0.1)
	elif _last_breaths(them) & Rules.open(pos):
		hud.show_hint("They have one breath left. Take them!", 9999.0)
	elif not _risk.is_empty():
		hud.show_hint("You have one breath left! Lay a stone there", 9999.0)
	elif past.size() < 8:
		hud.show_hint("Fill the free points beside their stones", 9999.0)
	else:
		hud.show_hint("", 0.1)
	if before[4 + side] != pos[4 + side]:
		say("%d of %d taken" % [pos[4 + side], pos[7]], 2.0)


func victims(move: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	for one in taken(pos, move, pos[0]):
		found.append(one[0])
	return found


func taken(before: PackedInt64Array, move: int, side: int) -> Array:
	var found := []
	var own: int = before[2 + side] | 1 << (move & 63)
	var foe: int = before[3 - side]
	var beside := Rules.around(1 << (move & 63)) & foe
	while beside != 0:
		var one := Rules.group(beside & -beside, foe)
		beside &= ~one
		if Rules.around(one) & Rules.ALL & ~(own | foe) == 0:
			for at in 55:
				if (one >> at) & 1:
					found.append([at, 1 - side, 0])
	return found


func offer() -> String:
	return "" if begun or not duo else "First take wins" if rules.together == 1 else "Three takes win"


func pushed() -> void:
	rules.together = 4 - rules.together
	deal()


func refusal(at: int) -> String:
	if owner_at(at) >= 0:
		return "Pick a free point"
	return "Not straight back" if at == pos[6] else "No air there"


func score_line() -> String:
	if rules.why(pos) == Rules.FULL:
		return "%s had no point left to play" % side_name(1 - rules.result(pos))
	var many: int = pos[4 + rules.result(pos)]
	return "One stone taken" if many == 1 else "%d stones taken" % many


func plate_score(side: int) -> int:
	return pos[4 + side]


func plate_unit() -> String:
	return "taken"


func owner_at(at: int) -> int:
	return 0 if (pos[2] >> at) & 1 else 1 if (pos[3] >> at) & 1 else -1


func draw_ground() -> void:
	for i in 7:
		draw_line(middle(i), middle(48 + i), Color(0.4, 0.4, 0.4), 4.0, true)
		draw_line(middle(i * 8), middle(i * 8 + 6), Color(0.4, 0.4, 0.4), 4.0, true)
	# Stones of one group hold hands.
	for side in 2:
		var own: int = pos[2 + side]
		for i in 55:
			if not (own >> i) & 1 or i == _runner:
				continue
			for step in [1, 8]:
				if (own >> (i + step)) & 1 and i + step != _runner:
					draw_line(middle(i), middle(i + step), Ui.ACCENT if side == 0 else Color.WHITE, unit() * 0.3)
	# A closed point after one for one.
	if pos[6] >= 0 and not over:
		var size := unit() * 0.2
		draw_rect(Rect2(middle(pos[6]) - Vector2.ONE * size, Vector2.ONE * size * 2.0), GREY, false, 5.0)


func draw_over() -> void:
	if _age < 0.0 and _thin.has(spot) and spot not in _risk:
		draw_warning(middle(spot) + Vector2(1, -1) * man * unit() * 0.75, man * unit() * 0.45)


## Stones taken, out of those needed.
func draw_strip(rect: Rect2) -> void:
	if offer() != "":
		return
	var size := rect.size.y * 0.24
	for side in 2:
		for i in pos[7]:
			var x := size * (1.4 + i * 2.6)
			var at := Vector2(rect.position.x + x if side == 0 else rect.end.x - x, rect.get_center().y)
			if i < pos[4 + side]:
				draw_man(1 - side, 0, at, size)
			else:
				Shapes.ring(self, at, size, 0.1, Ui.DIM)
	write("%d to take" % pos[7], rect.get_center(), 26, GREY)
