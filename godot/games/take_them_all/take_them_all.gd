extends Node2D
## Take Them All: a few pieces on a small board. Every move has to take a
## piece, until one is left. A piece points where it can go, and a touch shows
## all its moves, so nobody has to know them. Boards are made backwards from the
## last piece.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/take_them_all/logic.gd")
const Search := preload("res://games/take_them_all/search.gd")

const HINTS := ["Tap a piece, then the one it takes", "Every move takes one. Leave only one", "A piece goes where it points"]
const TELL := {
	"K": ["King", "one step, any way"],
	"Q": ["Queen", "any way, as far as it likes"],
	"R": ["Rook", "straight, as far as it likes"],
	"B": ["Bishop", "slanting, as far as it likes"],
	"N": ["Knight", "two straight and one aside, over others"],
}
const MOVE := 0.24
const STEPS := 60  # positions looked at in one frame
const TAP := 20.0

static var _list: PackedStringArray

var level := 1
var side := 4
var board := ""
var start := ""
var path: Array[Vector2i] = []
var picked := -1
var won := false
var hinted := 0

var hud := Hud.new()

var _trail: Array[String] = []
var _known := {}  # board -> next move on a way to win
var _search: Search
var _shown := Vector2i(-1, -1)
var _stuck := false
var _move := Vector2i(-1, -1)
var _taken := ""
var _age := 9.0
var _finger := -1
var _from := Vector2.ZERO
var _hand := Vector2.ZERO
var _fresh := false  # the touched piece was not picked before
var _dragging := false
var _cursor := -1
var _keys := false
var _unit := 100.0
var _corner := Vector2.ZERO
var _legend := Vector2.ZERO
var _seen := Rect2()
var _moving := true
var _kit := Kit.new()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/take_them_all/boards.txt").replace("\r", "").split("\n", false)
	return _list


## [board, side, way to win] of a level.
static func table(number: int) -> Array:
	var found := Kit.pick(number, list().size())
	var bits := list()[found[0]].split(" ")
	var wide := bits[0].find("/")
	var old := bits[0].replace("/", "")
	var new := ""
	var to := PackedInt32Array()
	to.resize(old.length())
	for i in old.length():
		# turned() says which old square comes here.
		var at := Kit.turned(Vector2i(i % wide, i / wide), wide, found[1])
		new += old[at.y * wide + at.x]
		to[at.y * wide + at.x] = i
	var way: Array[Vector2i] = []
	for i in range(0, bits[1].length(), 2):
		way.append(Vector2i(to[_digit(bits[1][i])], to[_digit(bits[1][i + 1])]))
	return [new, wide, way]


static func _digit(letter: String) -> int:
	return "0123456789abcdefghijklmnopqrstuvwxyz".find(letter)


func _ready() -> void:
	Shapes.prepare(self)
	hud.setup(self, "take_them_all", "TAKE THEM ALL", HINTS[0])
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("take_them_all") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var made := table(level)
	board = made[0]
	start = board
	side = made[1]
	path = made[2]
	won = false
	hinted = 0
	_known.clear()
	var now := board
	for move in path:
		_known[now] = move
		now = Logic.take(now, move.x, move.y)
	_trail.clear()
	_age = 9.0
	_finger = -1
	_dragging = false
	_cursor = path[0].x
	_seen = Rect2()
	_kit.reset()
	hud.title.text = "BOARD %d" % level
	_changed()


func _changed() -> void:
	picked = -1
	_shown = Vector2i(-1, -1)
	_search = null
	_moving = true
	var left := Logic.count(board)
	hud.message.text = "%d left" % left
	_stuck = left > 1 and Logic.moves(board, side).is_empty()
	if _stuck:
		hud.show_hint("Nothing left to take. Take a move back", 9999.0)
	else:
		_tell()


func _tell() -> void:
	var crown := board != board.to_upper()
	hud.show_hint(HINTS[level - 1] if level <= HINTS.size() else "The crowned piece has to be the last" if crown else "Leave only one", 9999.0)


# --- Moves ---

func pick(square: int) -> void:
	if won or not Logic.is_piece(board[square]):
		return
	picked = square
	_shown = Vector2i(-1, -1)
	hud.play("tick", 1.1)
	_moving = true


func take(from: int, to: int) -> bool:
	if won or not to in Logic.reach(board, side, from)[0]:
		return false
	if board[to] != board[to].to_upper():
		hud.play("bad", 1.2)
		hud.show_hint("The crowned piece has to stay", 4.0)
		return false
	_trail.append(board)
	_taken = board[to]
	_move = Vector2i(from, to)
	_age = 0.0
	board = Logic.take(board, from, to)
	_cursor = to
	_changed()
	hud.play("good" if Logic.count(board) > 1 else "great", 0.8 + _trail.size() * 0.07)
	hud.buzz()
	if Logic.count(board) == 1:
		won = true
		hud.show_hint("", 0.0)
		hud.message.text = "One is left"
	elif _stuck:
		hud.play("bad", 0.9)
	return true


func undo() -> void:
	if won or _trail.is_empty():
		return
	board = _trail.pop_back()
	_age = 9.0
	hud.play("tick", 0.7)
	_changed()


func clear() -> void:
	if won or _trail.is_empty():
		return
	board = start
	_trail.clear()
	_age = 9.0
	hud.play("whoosh", 0.7)
	_changed()


## The first press shows the next move, the second makes it.
func hint() -> void:
	if won or _search != null:
		return
	if _shown.x >= 0:
		if _shown.y < 0:
			undo()
		else:
			take(_shown.x, _shown.y)
		return
	hinted += 1
	picked = -1
	if _known.has(board):
		_show_move(_known[board])
	else:
		_search = Search.new(board, side)
		hud.show_hint("Thinking", 9999.0)
	_moving = true


func _show_move(move: Vector2i) -> void:
	_shown = move
	hud.play("tick", 1.3)
	hud.show_hint("%s takes %s" % [TELL[board[move.x].to_upper()][0], TELL[board[move.y].to_upper()][0].to_lower()], 9999.0)
	_moving = true


func _searched() -> void:
	var done := _search
	_search = null
	if done.found:
		var now := board
		for move in done.way:
			_known[now] = move
			now = Logic.take(now, move.x, move.y)
		_show_move(_known[board])
	else:
		# Pressed again, the hint takes the last move back.
		_shown = Vector2i(0, -1)
		hud.play("tick", 0.8)
		hud.show_hint("No way from here. Take a move back", 9999.0)
		_moving = true


func rating() -> int:
	return 3 if hinted == 0 else 2 if hinted <= 2 else 1


func _finish() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "One piece is left" if _kit.stars == 3 else "Three stars: no hints")


func advance(delta: float) -> void:
	if _search != null and _search.run(STEPS):
		_searched()
	if _age < 1.0:
		var before := _age
		_age += delta
		_moving = true
		if before < MOVE and _age >= MOVE:
			hud.burst(_middle(_move.y), Color.WHITE, 8)
			if won:
				hud.burst(_middle(_move.y), Ui.ACCENT, 18)
				_kit.celebrate(rating())
	_kit.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var area := hud.area()
	if area != _seen:
		_seen = area
		_moving = true
		var space := _kit.place(area)
		_unit = floorf(minf(minf(space.size.x, space.size.y - 120.0) / side, 160.0))
		var high := _unit * side + 120.0
		_corner = Vector2(space.get_center().x - _unit * side / 2.0, space.get_center().y - high / 2.0).round()
		_legend = Vector2(space.get_center().x, _corner.y + _unit * side + 66.0)
	if _moving:
		_moving = false
		queue_redraw()


func square_at(point: Vector2) -> int:
	var at := Vector2i(((point - _corner) / _unit).floor())
	return at.y * side + at.x if Rect2i(0, 0, side, side).has_point(at) else -1


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_keys = false
		_moving = true
		if event.pressed and _finger == -1:
			_finger = event.index
			_from = event.position
			_hand = _from
			_dragging = false
			_fresh = false
			var square := square_at(_from)
			if won or square < 0:
				return
			# A piece that can be taken is taken when the finger lifts.
			if Logic.is_piece(board[square]) and not (picked >= 0 and square in Logic.reach(board, side, picked)[0]):
				_fresh = square != picked
				pick(square)
		elif not event.pressed and event.index == _finger:
			_finger = -1
			var square := square_at(event.position)
			var dragged := _dragging
			_dragging = false
			if won or picked < 0:
				return
			if square == picked and not dragged:
				if not _fresh:
					picked = -1
			elif square >= 0 and square != picked and Logic.is_piece(board[square]):
				if not take(picked, square):
					if not dragged:
						pick(square)
			elif not dragged:
				if square >= 0:
					hud.play("bad", 1.2)
					hud.show_hint("Every move has to take a piece", 4.0)
				picked = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		_hand = event.position
		if picked >= 0 and not _dragging and square_at(_from) == picked and _hand.distance_to(_from) > TAP:
			_dragging = true
		_moving = _moving or _dragging
	elif _kit.key(event):
		pass
	elif event.is_action_pressed("ui_accept"):
		_keys = true
		if picked >= 0 and _cursor != picked and take(picked, _cursor):
			return
		if Logic.is_piece(board[_cursor]) and _cursor != picked:
			pick(_cursor)
		else:
			picked = -1
			_moving = true
	else:
		var way := Kit.way(event)
		if way != Vector2i.ZERO:
			_keys = true
			var at := (Vector2i(_cursor % side, _cursor / side) + way + Vector2i(side, side)) % side
			_cursor = at.y * side + at.x
			hud.play("tick", 1.2)
			_moving = true


# --- Drawing ---

func _middle(square: int) -> Vector2:
	return _corner + (Vector2(square % side, square / side) + Vector2(0.5, 0.5)) * _unit


func _draw() -> void:
	var here := _shown.x if _shown.y >= 0 else picked
	var reach := Logic.reach(board, side, here) if here >= 0 else [[], []]
	for i in board.length():
		if board[i] == "#":
			continue
		var odd := (i % side + i / side) % 2 == 1
		Shapes.tile(self, _middle(i), _unit - 4.0, 0.1, Color(0.13, 0.13, 0.13) if odd else Color(0.22, 0.22, 0.22))
		if i == here:
			Shapes.tile(self, _middle(i), _unit - 4.0, 0.1, Ui.ACCENT)
			Shapes.tile(self, _middle(i), _unit - 20.0, 0.08, Color.BLACK)
		elif i in reach[1]:
			Shapes.disc(self, _middle(i), _unit * 0.09, Color(0.62, 0.62, 0.62))
	for i in board.length():
		if not Logic.is_piece(board[i]) or i == picked and _dragging or _age < MOVE and i == _move.y:
			continue
		_draw_piece(_middle(i), board[i], _unit)
		if i in reach[0] and (_shown.y < 0 or i == _shown.y):
			_draw_target(_middle(i), board[i] == board[i].to_upper())
	if _age < MOVE:
		_draw_piece(_middle(_move.y), _taken, _unit * (1.0 - _age / MOVE * 0.4))
		_draw_piece(_middle(_move.x).lerp(_middle(_move.y), smoothstep(0.0, 1.0, _age / MOVE)), board[_move.y], _unit * 1.08)
	if _keys and not won:
		draw_rect(Rect2(_middle(_cursor) - Vector2(_unit, _unit) / 2.0, Vector2(_unit, _unit)).grow(-3), Color.WHITE, false, 5.0)
	if _dragging:
		_draw_piece(_hand - Vector2(0, _unit * 0.3), board[picked], _unit * 1.12)
	if won:
		return
	if here >= 0:
		var tell: Array = TELL[board[here].to_upper()]
		Kit.write(self, _legend - Vector2(0, 20), tell[0], 36, Color.WHITE)
		Kit.write(self, _legend + Vector2(0, 22), "Goes " + tell[1], 28, Color(0.8, 0.8, 0.8))
	else:
		_draw_tally()


## A small piece for each still on the board: the crowned one is the last.
func _draw_tally() -> void:
	var count := Logic.count(board)
	for i in count:
		var at := _legend + Vector2((i - (count - 1) / 2.0) * 44.0, 0)
		Shapes.disc(self, at, 13.0, Ui.ACCENT if i == count - 1 else Color.WHITE)
		if i < count - 1:
			draw_line(at + Vector2(-17, 17), at + Vector2(17, -17), Color.BLACK, 12.0)
			draw_line(at + Vector2(-17, 17), at + Vector2(17, -17), Color(0.6, 0.6, 0.6), 5.0)


## Four corners round what can be taken.
func _draw_target(at: Vector2, good: bool) -> void:
	var half := _unit * 0.44
	var ink := Ui.ACCENT if good else Ui.DIM
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			var corner := at + Vector2(x, y) * half
			var a := corner - Vector2(x * half * 0.5, 0)
			var b := corner - Vector2(0, y * half * 0.5)
			draw_polyline(PackedVector2Array([a, corner, b]), Color.BLACK, 18.0)
			draw_polyline(PackedVector2Array([a, corner, b]), ink, 9.0)


## A white body with arrows where it can go: long ones for any distance, dots
## for a single step.
func _draw_piece(at: Vector2, letter: String, size: float) -> void:
	var kind := letter.to_upper()
	draw_set_transform(at, 0.0, Vector2(size, size))
	var ink := Color.WHITE
	match kind:
		"R", "B", "Q":
			for way in Logic.ways(kind):
				var out := Vector2(way).normalized()
				var off := out.orthogonal()
				var far := 0.44 if way.x == 0 or way.y == 0 else 0.52
				Kit.three(self, out * far, out * (far - 0.13) + off * 0.09, out * (far - 0.13) - off * 0.09, ink)
		"K":
			for way in Logic.ways(kind):
				Shapes.disc(self, Vector2(way) * 0.36, 0.045, ink)
		"N":
			for way in Logic.HOPS:
				Shapes.tile(self, Vector2(way) * 0.2, 0.075, 0.0, ink)
	for layer in 2:
		_draw_body(kind, 0.03 if layer == 0 else 0.0, Color.BLACK if layer == 0 else ink)
	for x: float in [-0.065, 0.065]:
		if kind != "N":
			Shapes.disc(self, Vector2(x, 0.04), 0.03, Color.BLACK)
	if letter != kind:
		_draw_crown()
	draw_set_transform(Vector2.ZERO)


func _draw_body(kind: String, more: float, ink: Color) -> void:
	# The foot is the same for all.
	Shapes.bar(self, Rect2(-0.2 - more, 0.17 - more, 0.4 + more * 2, 0.1 + more * 2), 0.04, ink)
	match kind:
		"R":
			draw_rect(Rect2(-0.15 - more, -0.13 - more, 0.3 + more * 2, 0.34), ink)
			for i in 3:
				draw_rect(Rect2(-0.18 + i * 0.135 - more, -0.24 - more, 0.09 + more * 2, 0.13 + more * 2), ink)
		"B":
			Shapes.disc(self, Vector2(0, 0.03), 0.17 + more, ink)
			Kit.three(self, Vector2(0, -0.28 - more * 1.4), Vector2(0.145 + more, -0.03), Vector2(-0.145 - more, -0.03), ink)
			if more == 0.0:
				draw_line(Vector2(0.02, -0.1), Vector2(0.1, -0.2), Color.BLACK, 0.035)
		"Q":
			Kit.four(self, Vector2(-0.2 - more, -0.1), Vector2(0.2 + more, -0.1), Vector2(0.13 + more, 0.2), Vector2(-0.13 - more, 0.2), ink)
			for i in 3:
				var x := (i - 1) * 0.17
				Kit.three(self, Vector2(x * 1.1, -0.24 - more), Vector2(x + 0.075 + more, -0.08), Vector2(x - 0.075 - more, -0.08), ink)
				Shapes.disc(self, Vector2(x * 1.1, -0.23), 0.035 + more, ink)
		"K":
			Shapes.bar(self, Rect2(-0.16 - more, -0.12 - more, 0.32 + more * 2, 0.34), 0.08, ink)
			draw_rect(Rect2(-0.03 - more, -0.27 - more, 0.06 + more * 2, 0.17), ink)
			draw_rect(Rect2(-0.085 - more, -0.225 - more, 0.17 + more * 2, 0.055 + more * 2), ink)
		"N":
			# A horse's head, looking left.
			var line := PackedVector2Array([Vector2(-0.14, 0.2), Vector2(-0.04, 0.02), Vector2(-0.17, 0.07), Vector2(-0.21, -0.02), Vector2(-0.07, -0.17), Vector2(-0.03, -0.26), Vector2(0.03, -0.18), Vector2(0.15, -0.07), Vector2(0.17, 0.2)])
			draw_colored_polygon(line, ink)
			if more > 0.0:
				line.append(line[0])
				draw_polyline(line, ink, more * 2.0)
			else:
				Shapes.disc(self, Vector2(-0.055, -0.07), 0.025, Color.BLACK)


## A bright crown on the chest.
func _draw_crown() -> void:
	for layer in 2:
		var more := 0.022 if layer == 0 else 0.0
		var ink := Color.BLACK if layer == 0 else Ui.ACCENT
		var at := Vector2(0.17, 0.12)
		draw_rect(Rect2(at + Vector2(-0.12 - more, 0.02 - more), Vector2(0.24 + more * 2, 0.09 + more * 2)), ink)
		for i in 3:
			var x := (i - 1) * 0.085
			Kit.three(self, at + Vector2(x * 1.15, -0.09 - more * 2), at + Vector2(x + 0.055 + more, 0.04), at + Vector2(x - 0.055 - more, 0.04), ink)
