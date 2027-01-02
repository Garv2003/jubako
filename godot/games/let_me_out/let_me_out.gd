extends "res://shared/old_board.gd"
## Let Me Out: a king and four guards break out of a ring of eight hunters.
## They slide like rooks, the king only two squares. The two sides swap parts after every match.

const Scenes := preload("res://shared/stage/scenes.gd")
const Rules := preload("res://games/let_me_out/rules.gd")
const MAN := 0
const KING := 1
const FLOOR := Color(0.15, 0.15, 0.15)
const EXITS := [0, 6, 48, 54]


func _init() -> void:
	rules = Rules.new()
	field = Vector2(7, 7)
	man = 0.35
	for i in 55:
		var there := (Rules.ALL >> i) & 1 == 1
		spots.append(Vector2(i % 8 + 0.5, i / 8 + 0.5) if there else Vector2(-99, -99))


func _ready() -> void:
	open_old("let_me_out", "Let Me Out", "Free the king, or catch him",
		"The king steps one or two squares and wins on a corner. The hunters win by catching him. "
		+ "Close a piece in from two opposite sides to catch it, the king in the middle from all four.\n"
		+ "From Northern Europe. The exact rules are a modern rebuild, and the king's one or two steps are our own.")
	Scenes.set_up(self)


func _hunters() -> int:
	return pos[2]


func dealt() -> void:
	if duo:
		hud.show_hint("Player %d has the king" % (2 - _hunters()), 9999.0)
	elif _hunters() == 0:
		hud.show_hint("You are the hunters: catch the king", 9999.0)
	else:
		hud.show_hint("Get your king to any corner", 9999.0)


func advise(_before: PackedInt64Array, _move: int, _side: int) -> void:
	var left: int = Rules.LIMIT - pos[6]
	if over:
		hud.show_hint("", 0.1)
		return
	var open := not _ways().is_empty()
	if left <= 12:
		hud.show_hint("Draw in %d moves unless someone is caught" % left, 9999.0)
	elif open and is_human(turn()) and turn() != _hunters():
		hud.show_hint("The way to a corner is open!", 9999.0)
	elif open and is_human(turn()):
		hud.show_hint("Block the king's way to the corner!", 9999.0)
	elif not _risk.is_empty():
		hud.show_hint("The sign marks a piece in danger", 9999.0)
	elif past.size() < 8:
		hud.show_hint("Catch a piece between two of yours", 9999.0)
	else:
		hud.show_hint("", 0.1)


## Corners the king could slide to now.
func _ways() -> PackedInt32Array:
	var found := PackedInt32Array()
	var full := pos[3] | pos[4] | 1 << pos[5]
	for path in Rules._home[pos[5]]:
		if full & path == 0:
			for at in EXITS:
				if (path >> at) & 1:
					found.append(at)
	return found


func dangers() -> PackedInt32Array:
	var found := PackedInt32Array()
	if not duo and strength == TOP:
		return found
	var flipped := pos.duplicate()
	flipped[0] = 1 - pos[0]
	if turn() == _hunters():
		found = _ways()
	for move in rules.moves(flipped):
		for at in _lost(flipped, move):
			if at not in found:
				found.append(at)
	return found


## Squares of what a move takes.
func _lost(before: PackedInt64Array, move: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	var next := before.duplicate()
	var from := 1 << (move >> 6)
	var to := move & 63
	var hunting := before[0] == before[2]
	if hunting:
		next[3] = (before[3] & ~from) | 1 << to
	elif move >> 6 == before[5]:
		next[5] = to
	else:
		next[4] = (before[4] & ~from) | 1 << to
	var gone: int = rules.caught(next, to, hunting)
	for at in 55:
		if (gone >> at) & 1:
			found.append(at)
	return found


func victims(move: int) -> PackedInt32Array:
	return _lost(pos, move)


func taken(before: PackedInt64Array, move: int, side: int) -> Array:
	var found := []
	for at in _lost(before, move):
		found.append([at, 1 - side, KING if at == before[5] else MAN])
	return found


func landed() -> void:
	if over and pos[8] == Rules.CORNER:
		hud.play("great")
		hud.burst(middle(pos[5]), Ui.ACCENT if pos[1] == 0 else Color.WHITE, 24)


func offer() -> String:
	return "" if begun else "Swap sides"


func pushed() -> void:
	swap_sides()


func refusal(at: int) -> String:
	if owner_at(at) == turn():
		return "That one is stuck"
	if owner_at(at) >= 0:
		return "Not yours"
	if _held >= 0 and _held != pos[5] and (Rules.CORNERS | Rules.MIDDLE) >> at & 1:
		return "Only for the king"
	if _held == pos[5]:
		return "The king steps 1 or 2"
	return "Straight lines only" if _held >= 0 else ""


func score_line() -> String:
	match rules.why(pos):
		Rules.CORNER:
			return "The king is out"
		Rules.CAUGHT:
			return "The king is caught"
		Rules.AGAIN:
			return "The same position came up three times"
		Rules.QUIET:
			return "Nobody was caught for %d moves" % Rules.LIMIT
	return "%s had nothing left to move" % side_name(1 - rules.result(pos))


func owner_at(at: int) -> int:
	if (pos[3] >> at) & 1:
		return pos[2]
	return 1 - pos[2] if (pos[4] >> at) & 1 or at == pos[5] and not (over and pos[8] == Rules.CAUGHT) else -1


func kind_at(at: int) -> int:
	return KING if at == pos[5] else MAN


func draw_piece(side: int, at: Vector2, radius: float) -> void:
	_draw_one(side, side == _hunters(), side != _hunters(), at, radius * 1.15)


func draw_man(side: int, kind: int, at: Vector2, radius: float) -> void:
	_draw_one(side, side == _hunters(), kind == KING, at, radius)


## Hunters are square, the king's side round. Side 0 is solid and side 1 open.
func _draw_one(side: int, square: bool, king: bool, at: Vector2, radius: float) -> void:
	var ink := Color.BLACK
	if square:
		if side == 0:
			Shapes.tile(self, at, radius * 1.8, 0.2, Ui.ACCENT)
		else:
			Shapes.tile(self, at, radius * 1.8, 0.2, Color.WHITE)
			Shapes.tile(self, at, radius * 1.1, 0.16, Color.BLACK)
	elif side == 0:
		Shapes.disc(self, at, radius * (1.14 if king else 1.0), Ui.ACCENT)
	else:
		Shapes.disc(self, at, radius, Color.BLACK)
		Shapes.ring(self, at, radius * (1.14 if king else 1.0), 0.15 if king else 0.35, Color.WHITE)
		ink = Color.WHITE
	if king:
		var r := radius * 0.62
		draw_colored_polygon(PackedVector2Array([
			at + Vector2(-r, r * 0.6), at + Vector2(-r, -r * 0.6), at + Vector2(-r * 0.45, 0), at + Vector2(0, -r * 0.85),
			at + Vector2(r * 0.45, 0), at + Vector2(r, -r * 0.6), at + Vector2(r, r * 0.6),
		]), ink)


func draw_ground() -> void:
	var cell := unit()
	for i in 55:
		if (Rules.ALL >> i) & 1:
			draw_rect(Rect2(middle(i) - Vector2.ONE * cell / 2.0, Vector2.ONE * cell).grow(-1.5), FLOOR)
	# The corners are ways out: a frame with an arrow pointing off the board.
	for i in EXITS:
		var at := middle(i)
		draw_rect(Rect2(at - Vector2.ONE * cell / 2.0, Vector2.ONE * cell).grow(-5.0), GREY, false, 5.0)
		var way := Vector2(-1 if i % 8 == 0 else 1, -1 if i < 8 else 1)
		var tip := at + way * cell * 0.24
		draw_line(at - way * cell * 0.2, tip - way * 2.0, GREY, 7.0, true)
		draw_polyline(PackedVector2Array([tip - Vector2(way.x * cell * 0.28, 0), tip, tip - Vector2(0, way.y * cell * 0.28)]), GREY, 7.0, true)
	var home := middle(Rules.THRONE)
	for way in [Vector2(1, 1), Vector2(1, -1)]:
		draw_line(home - way * cell * 0.36, home + way * cell * 0.36, Ui.DIM, 6.0, true)
	draw_rect(Rect2(home - Vector2.ONE * cell / 2.0, Vector2.ONE * cell).grow(-5.0), Ui.DIM, false, 4.0)


## What has been caught so far.
func draw_strip(rect: Rect2) -> void:
	if offer() != "":
		return
	var hunters: int = 8 - Rules.count(pos[3])
	var guards: int = 4 - Rules.count(pos[4])
	var size := rect.size.y * 0.2
	var at := rect.position + Vector2(size * 1.6, rect.size.y / 2.0)
	for i in hunters:
		draw_man(_hunters(), MAN, at + Vector2(i * size * 2.5, 0), size)
	for i in guards:
		draw_man(1 - _hunters(), MAN, Vector2(rect.end.x - size * 1.6 - i * size * 2.5, at.y), size)
	if hunters + guards > 0:
		write("caught", rect.get_center() + Vector2(rect.size.x * 0.12, 0), 26, GREY)
