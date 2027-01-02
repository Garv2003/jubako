extends "res://shared/old_board.gd"
## Corner the Hare: three hounds step up the board, the hare goes anywhere.
## Trap it, or slip past. The two sides swap parts after every match.

const Scenes := preload("res://shared/stage/scenes.gd")
const Rules := preload("res://games/corner_hare/rules.gd")
const HOUND := 0
const HARE := 1

var _traps := {}  # moves that let the hare past, or walk it into the trap


func _init() -> void:
	rules = Rules.new()
	field = Vector2(3.7, 4.9)
	man = 0.33
	strip_tall = 0.64
	for i in Rules.COUNT:
		spots.append(Vector2(0.65 + Rules.LANE[i] * 1.2, 4.45 - Rules.ROW[i]))


func _ready() -> void:
	open_old("corner_hare", "Corner the Hare", "Trap the hare, or slip past",
		"Three hounds trap the hare, or it slips past them. Hounds never go back. "
		+ "Ten waits or sideways steps in a row and the hare wins.\n"
		+ "An old board game from Europe. Waiting is our own rule.")
	Scenes.set_up(self)


func _hounds() -> int:
	return pos[2]


func dealt() -> void:
	if duo:
		hud.show_hint("Player %d has the hounds" % (_hounds() + 1), 9999.0)
	elif _hounds() == 0:
		hud.show_hint("You are the hounds: trap the hare", 9999.0)
	else:
		hud.show_hint("You are the hare: slip past them", 9999.0)


func turned() -> void:
	super.turned()
	_traps.clear()
	for from in _legal:
		# Waiting has its own button.
		var other := Array(_legal[from])
		other.erase(from)
		_legal[from] = PackedInt32Array(other)
	for from in _legal.keys():
		if _legal[from].is_empty():
			_legal.erase(from)
	if strength == TOP and not duo:
		return
	for from in _legal:
		for to in _legal[from]:
			var next: PackedInt64Array = rules.play(pos, from * 64 + to)
			if next[1] >= 0:
				continue
			if turn() == _hounds():
				if rules.gets_past(next, 1):
					_traps[from * 64 + to] = true
			else:
				for answer in rules.moves(next):
					if rules.play(next, answer)[1] == _hounds():
						_traps[from * 64 + to] = true


func advise(_before: PackedInt64Array, move: int, side: int) -> void:
	var left: int = Rules.STALL - pos[5]
	if over:
		hud.show_hint("", 0.1)
	elif left <= 5:
		hud.show_hint("Hounds must step up within %d turns" % left, 9999.0)
	elif not _traps.is_empty():
		hud.show_hint("The sign marks a bad step", 9999.0)
	elif past.size() < 8:
		hud.show_hint("Hounds step up or sideways, never back" if turn() == _hounds() else "The hare steps along any line", 9999.0)
	else:
		hud.show_hint("", 0.1)
	if side == _hounds() and move >> 6 == move & 63:
		say("The hounds wait")


func offer() -> String:
	if not begun:
		return "Swap sides"
	if can_act() and turn() == _hounds() and pos[6] > 0:
		return "Wait (%d left)" % (Rules.STALL - pos[5])
	return ""


func pushed() -> void:
	if not begun:
		swap_sides()
	else:
		commit(Rules.wait(pos))


func refusal(at: int) -> String:
	if owner_at(at) == turn():
		return "That one is stuck"
	if owner_at(at) >= 0:
		return "Not yours"
	return "Hounds never go back" if _held >= 0 and turn() == _hounds() and Rules.ROW[at] < Rules.ROW[_held] else ""


func score_line() -> String:
	match rules.why(pos):
		"caught":
			return "The hare has nowhere to go"
		"past":
			return "The hare got past the hounds"
	return "The hounds did not step up for ten turns"


func owner_at(at: int) -> int:
	if at == pos[3]:
		return 1 - pos[2]
	return pos[2] if (pos[4] >> at) & 1 else -1


func kind_at(at: int) -> int:
	return HARE if at == pos[3] else HOUND


func draw_piece(side: int, at: Vector2, radius: float) -> void:
	draw_man(side, HOUND if side == _hounds() else HARE, at, radius * 1.25)


## A head on a disc for side 0 and in a ring for side 1.
func draw_man(side: int, kind: int, at: Vector2, radius: float) -> void:
	var ink := Color.BLACK
	var back := Ui.ACCENT
	if side == 0:
		Shapes.disc(self, at, radius, Ui.ACCENT)
	else:
		Shapes.disc(self, at, radius, Color.BLACK)
		Shapes.ring(self, at, radius, 0.15, Color.WHITE)
		ink = Color.WHITE
		back = Color.BLACK
	var r := radius
	if kind == HARE:
		for x in [-1.0, 1.0]:
			_leaf(at + Vector2(x * 0.2, -0.36) * r, Vector2(x * 0.16, -1.0).normalized() * r * 0.4, r * 0.13, ink)
		Shapes.disc(self, at + Vector2(0, 0.24) * r, r * 0.35, ink)
		for x in [-1.0, 1.0]:
			Shapes.disc(self, at + Vector2(x * 0.14, 0.18) * r, r * 0.06, back)
		Shapes.disc(self, at + Vector2(0, 0.38) * r, r * 0.06, back)
	else:
		for x in [-1.0, 1.0]:
			_leaf(at + Vector2(x * 0.44, 0.0) * r, Vector2(x * 0.22, 1.0).normalized() * r * 0.4, r * 0.15, ink)
		Shapes.disc(self, at + Vector2(0, -0.12) * r, r * 0.38, ink)
		Shapes.disc(self, at + Vector2(0, 0.28) * r, r * 0.26, ink)
		for x in [-1.0, 1.0]:
			Shapes.disc(self, at + Vector2(x * 0.15, -0.16) * r, r * 0.065, back)
		Shapes.disc(self, at + Vector2(0, 0.28) * r, r * 0.11, back)


## A long ear around its middle.
func _leaf(at: Vector2, long: Vector2, wide: float, ink: Color) -> void:
	var points := PackedVector2Array()
	var side := long.orthogonal().normalized() * wide
	for i in 14:
		var turn_by := TAU * i / 14.0
		points.append(at + long * cos(turn_by) + side * sin(turn_by))
	draw_colored_polygon(points, ink)


func draw_ground() -> void:
	for from in Rules.COUNT:
		for to: int in Rules.LINKS[from]:
			if to > from:
				draw_line(middle(from), middle(to), Color(0.42, 0.42, 0.42), 5.0, true)
	for i in Rules.COUNT:
		Shapes.disc(self, middle(i), unit() * 0.1, Color(0.62, 0.62, 0.62))


func draw_over() -> void:
	if _age >= 0.0 or _held < 0:
		return
	for to in _legal.get(_held, PackedInt32Array()):
		if _traps.has(_held * 64 + to):
			draw_warning(middle(to) + Vector2(1, -1) * man * unit() * 0.62, man * unit() * 0.45)
