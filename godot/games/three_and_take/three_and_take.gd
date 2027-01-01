extends "res://shared/old_board.gd"
## Three and Take: lay nine pieces, then slide them. Every new row of three
## lifts a rival piece off the board.

const Scenes := preload("res://shared/stage/scenes.gd")
const Rules := preload("res://games/three_and_take/rules.gd")

var _closed := []  # full rows, as [side, first point, last point]


func _init() -> void:
	rules = Rules.new()
	field = Vector2(7, 7)
	man = 0.36
	for ring in 3:
		var far := 3 - ring
		for at in [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0)]:
			spots.append(Vector2(3.5, 3.5) + at * far)


func _ready() -> void:
	open_old("three_and_take", "Three and Take", "Make a row of three to take one",
		"Lay nine pieces, then slide them along the lines. Each new row of three takes a rival piece. "
		+ "Leave your rival with two pieces, or stuck.\n"
		+ "Known as Nine Men's Morris, played since ancient times.")
	Scenes.set_up(self)


func turned() -> void:
	super.turned()
	_closed.clear()
	for line: Array in Rules.LINES:
		for side in 2:
			var bits: int = 1 << line[0] | 1 << line[1] | 1 << line[2]
			if pos[2 + side] & bits == bits:
				_closed.append([side, line[0], line[2]])


func played(before: PackedInt64Array, move: int, side: int) -> void:
	super.played(before, move, side)
	if pos[6] == 1 and not over:
		say("Three in a row!" if is_human(side) else "The computer made a row", 2.0)


func advise(_before: PackedInt64Array, _move: int, _side: int) -> void:
	var side := turn()
	var left: int = Rules.LIMIT - pos[7]
	if over:
		hud.show_hint("", 0.1)
	elif not is_human(side):
		hud.show_hint(hud.hint.text if not hud.hint.text.begins_with("Tap a piece to take") else "", 9999.0)
	elif pos[6] == 1:
		hud.show_hint("Tap a piece to take it", 9999.0)
	elif left <= 12:
		hud.show_hint("Draw in %d moves unless one is taken" % left, 9999.0)
	elif not _risk.is_empty():
		hud.show_hint("The sign: they can make a row there", 9999.0)
	elif pos[4 + side] > 0:
		hud.show_hint("Lay a piece. %d left in hand" % pos[4 + side], 9999.0)
	elif Rules.flies(pos, side):
		hud.show_hint("Only three left: now you may jump anywhere", 9999.0)
	elif past.size() < 34:
		hud.show_hint("All are laid. Now slide along the lines", 9999.0)
	else:
		hud.show_hint("", 0.1)


func landed() -> void:
	if pos[6] == 1 and not over:
		hud.play("good", 1.0 if turn() == 0 else 0.8)


## Points where the rival could make a row next.
func dangers() -> PackedInt32Array:
	var found := PackedInt32Array()
	if pos[6] == 1 or not duo and strength == TOP:
		return found
	var flipped := pos.duplicate()
	flipped[0] = 1 - pos[0]
	for move in rules.moves(flipped):
		var from: int = move >> 6
		var own: int = pos[2 + flipped[0]]
		if from != HAND:
			own &= ~(1 << from)
		if Rules.rows(own, move & 63) and move & 63 not in found:
			found.append(move & 63)
	return found


func victims(move: int) -> PackedInt32Array:
	return PackedInt32Array([move & 63]) if move >> 6 == TAKE else PackedInt32Array()


func taken(_before: PackedInt64Array, move: int, side: int) -> Array:
	return [[move & 63, 1 - side, 0]] if move >> 6 == TAKE else []


func refusal(at: int) -> String:
	if pos[6] == 1:
		return "Not out of a row" if owner_at(at) == 1 - turn() else "Take a rival piece"
	if owner_at(at) == turn() and pos[4 + turn()] == 0:
		return "That one is stuck"
	if owner_at(at) >= 0:
		return "Pick a free point" if pos[4 + turn()] > 0 else "Not yours"
	return "One step along a line" if _held >= 0 else ""


func score_line() -> String:
	match rules.why(pos):
		Rules.FEW:
			return "%s had only two pieces left" % side_name(1 - rules.result(pos))
		Rules.STUCK:
			return "%s had no move left" % side_name(1 - rules.result(pos))
		Rules.AGAIN:
			return "The same position came up three times"
	return "No piece was taken for %d moves" % Rules.LIMIT


func plate_score(side: int) -> int:
	return Rules.count(pos[2 + side]) + pos[4 + side]


func plate_unit() -> String:
	return "pieces"


func owner_at(at: int) -> int:
	return 0 if (pos[2] >> at) & 1 else 1 if (pos[3] >> at) & 1 else -1


func draw_ground() -> void:
	for line: Array in Rules.LINES:
		draw_line(middle(line[0]), middle(line[2]), Color(0.45, 0.45, 0.45), 5.0, true)
	for i in spots.size():
		Shapes.disc(self, middle(i), unit() * 0.09, GREY)
	if _age < 0.0:
		for row in _closed:
			draw_line(middle(row[1]), middle(row[2]), Ui.ACCENT if row[0] == 0 else Color.WHITE, 14.0, true)


## The pieces still in hand, or what was taken once all are laid.
func draw_strip(rect: Rect2) -> void:
	var size := rect.size.y * 0.16
	for side in 2:
		for i in pos[4 + side]:
			var x := size * (1.3 + i * 2.25)
			draw_man(side, 0, Vector2(rect.position.x + x if side == 0 else rect.end.x - x, rect.get_center().y), size)
	if pos[4] + pos[5] > 0:
		write("in hand", rect.get_center(), 26, GREY)
