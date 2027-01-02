extends Node2D
## Join the Pairs: every flower wants to be joined to its twin by a vine. Vines
## never cross, and no bed of the garden may stay bare.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/join_pairs/logic.gd")
const Flowers := preload("res://games/join_pairs/flowers.gd")

const HINT := "DRAW A VINE FROM FLOWER TO TWIN"

static var _list: PackedStringArray

var level := 1
var side := 4
var ends: Array = []  # two squares for each pair
var answer: Array = []  # squares of each vine
var vines: Array = []  # squares drawn so far
var won := false
var hinted := 0
var strokes := 0  # vines drawn, some of them more than once

var hud := Hud.new()

var _trail: Array = []  # [vines, strokes] before each stroke
var _sign := PackedInt32Array()  # pair of the flower on each square, or -1
var _kind := PackedInt32Array()  # which flower each pair has
var _before: Array = []  # vines when the stroke began
var _held := -1  # the vine under the finger
var _finger := -1
var _shown := -1  # the vine a hint shows
var _pop := {}  # pair -> seconds since it was joined
var _cursor := 0
var _show_cursor := false
var _board := Rect2()
var _moving := true
var _soil := Node2D.new()
var _kit := Kit.new()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/join_pairs/gardens.txt").replace("\r", "").split("\n", false)
	return _list


## The vines of a level, from end to end.
static func garden(number: int) -> Array:
	var found := Kit.pick(number, list().size())
	var text := list()[found[0]]
	var wide := int(sqrt(text.length()))
	return Logic.vines(text).map(func(line: Array) -> Array:
		return line.map(func(cell: int) -> int:
			var at := Kit.turned(Vector2i(cell % wide, cell / wide), wide, found[1])
			return at.y * wide + at.x))


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_soil)
	_soil.show_behind_parent = true
	_soil.draw.connect(_draw_soil)
	add_child(_soil)
	hud.setup(self, "join_pairs", "JOIN THE PAIRS", HINT)
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("join_pairs") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	answer = garden(level)
	side = 0
	for line: Array in answer:
		side += line.size()
	side = int(sqrt(side))
	ends = answer.map(func(line: Array) -> Array: return [line[0], line[-1]])
	_sign.resize(side * side)
	_sign.fill(-1)
	_kind.resize(ends.size())
	for k in ends.size():
		_sign[ends[k][0]] = k
		_sign[ends[k][1]] = k
		_kind[k] = (k * 3 + level) % Flowers.COUNT if ends.size() < Flowers.COUNT else k
	# Different steps can land on one flower: the next free one then.
	for k in ends.size():
		while _kind.slice(0, k).has(_kind[k]):
			_kind[k] = (_kind[k] + 1) % Flowers.COUNT
	vines = ends.map(func(_pair: Array) -> Array: return [])
	won = false
	hinted = 0
	strokes = 0
	_trail.clear()
	_pop.clear()
	_held = -1
	_finger = -1
	_shown = -1
	_cursor = ends[0][0]
	_kit.reset()
	hud.title.text = "GARDEN %d" % level
	hud.show_hint(HINT if level <= 2 else "EVERY BED NEEDS A VINE" if level <= 4 else "", 9999.0)
	_soil.queue_redraw()
	_changed()


func joined(k: int) -> bool:
	return vines[k].size() > 1 and _sign[vines[k][-1]] == k


func bare() -> int:
	var count := side * side
	for k in vines.size():
		# A flower without a vine still waits, so its bed counts as bare.
		count -= vines[k].size()
	return count


func vine_at(cell: int) -> int:
	for k in vines.size():
		if cell in vines[k]:
			return k
	return -1


func _changed() -> void:
	var whole := 0
	for k in vines.size():
		if joined(k):
			whole += 1
			if not _pop.has(k):
				_pop[k] = 0.0
				if whole < vines.size() or bare() > 0:
					hud.play("good", 0.9 + whole * 0.06)
				hud.buzz(15)
		else:
			_pop.erase(k)
	var left := bare()
	hud.message.text = "%d of %d joined" % [whole, vines.size()]
	if whole == vines.size() and left > 0:
		hud.message.text = "%d bare bed%s" % [left, "" if left == 1 else "s"]
		hud.show_hint("Go round: every bed needs a vine", 9999.0)
	elif whole == vines.size() and not won:
		won = true
		_held = -1
		_finger = -1
		hud.show_hint("", 0.0)
		_kit.celebrate(rating())
		for k in vines.size():
			_pop[k] = -0.06 * k
			hud.burst(_centre(ends[k][0]), Ui.ACCENT, 5)
	_moving = true


func rating() -> int:
	return 3 if hinted == 0 and strokes <= ends.size() else 2 if hinted <= 1 else 1


func _finish() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "Every vine in one go, no hints" if _kit.stars == 3 else "Three stars: no hints, each vine drawn once")


func _keep() -> void:
	_trail.append([vines.duplicate(true), strokes])
	_shown = -1


## Starts a stroke: at a flower a new vine, on a vine the rest of it.
func grab(cell: int) -> void:
	if won or _held >= 0 or cell < 0:
		return
	var k := _sign[cell]
	if k < 0:
		k = vine_at(cell)
	if k < 0:
		return
	_keep()
	_held = k
	if _sign[cell] == k:
		vines[k] = [cell]
	else:
		vines[k] = vines[k].slice(0, vines[k].find(cell) + 1)
	_before = vines.duplicate(true)
	_cursor = cell
	hud.play("tap", 0.9 + k * 0.04)
	_changed()


## The finger is over `cell`. Quick fingers skip squares, so walk there.
func reach(cell: int) -> void:
	if _held < 0 or cell < 0:
		return
	for go in side * 2:
		var line: Array = vines[_held]
		var head: int = line[-1]
		if cell == head or won:
			return
		if cell in line:
			_grow(cell)
			return
		var by := Vector2i(cell % side - head % side, cell / side - head / side)
		var ways := [Vector2i(signi(by.x), 0), Vector2i(0, signi(by.y))]
		if absi(by.y) > absi(by.x):
			ways.reverse()
		if not ways.any(func(way: Vector2i) -> bool: return way != Vector2i.ZERO and _grow(head + way.x + way.y * side)):
			return


## One square on, or back along itself. False where a vine cannot go.
func _grow(cell: int) -> bool:
	var line: Array = vines[_held]
	if cell in line:
		line.resize(line.find(cell) + 1)
	elif joined(_held) or (_sign[cell] >= 0 and _sign[cell] != _held):
		return false
	else:
		line.append(cell)
	# Other vines give way, and grow back when this one does.
	for k in vines.size():
		if k != _held:
			var kept: Array = _before[k]
			var cut := kept.size()
			for i in kept.size():
				if kept[i] in line:
					cut = i
					break
			vines[k] = kept.slice(0, cut)
	_cursor = cell
	hud.play("tick", 0.8 + line.size() * 0.04)
	_changed()
	return true


func release() -> void:
	if _held < 0:
		return
	if vines[_held].size() == 1:
		vines[_held] = []
	_held = -1
	# A tap that changed nothing, or only wiped a vine, is no stroke.
	if vines == _trail[-1][0]:
		_trail.pop_back()
	elif not won and _longer():
		strokes += 1
	_changed()


func _longer() -> bool:
	for k in vines.size():
		var old: Array = _trail[-1][0][k]
		if vines[k].size() > old.size() or (vines[k].size() > 1 and vines[k][0] != old[0]):
			return true
	return false


func undo() -> void:
	_let_go()
	if won or _held >= 0 or _trail.is_empty():
		return
	var kept: Array = _trail.pop_back()
	vines = kept[0]
	strokes = kept[1]
	_shown = -1
	hud.play("tick", 0.7)
	_changed()


func clear() -> void:
	_let_go()
	if won or _held >= 0 or bare() == side * side:
		return
	_keep()
	vines = ends.map(func(_pair: Array) -> Array: return [])
	strokes = 0
	hud.play("whoosh", 0.8)
	_changed()


## Buttons put down what the keys hold.
func _let_go() -> void:
	if _finger == -1:
		release()


## The first press shows where a vine goes, the second grows it.
func hint() -> void:
	_let_go()
	if won or _held >= 0:
		return
	if _shown < 0:
		var best := 999
		for k in vines.size():
			var back: Array = vines[k].duplicate()
			back.reverse()
			if vines[k] != answer[k] and back != answer[k] and answer[k].size() < best:
				best = answer[k].size()
				_shown = k
		hinted += 1
		hud.play("tick", 1.3)
		hud.show_hint("This vine goes here. Hint again to grow it", 9999.0)
		_moving = true
		return
	var k := _shown
	_keep()
	vines[k] = answer[k].duplicate()
	for other in vines.size():
		if other != k:
			for i in vines[other].size():
				if vines[other][i] in vines[k]:
					vines[other] = vines[other].slice(0, i) if i > 1 else []
					break
	hud.show_hint("", 0.0)
	_changed()


func advance(delta: float) -> void:
	for k: int in _pop:
		if _pop[k] < 0.4:
			_pop[k] += delta
			_moving = true
	_kit.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var space := _kit.place(hud.area()).grow(-4.0)
	var wide := minf(minf(space.size.x, space.size.y), side * 142.0)
	var rect := Rect2(space.get_center() - Vector2(wide, wide) / 2.0, Vector2(wide, wide))
	if rect != _board:
		_board = rect
		_moving = true
		_soil.queue_redraw()
	if _moving:
		_moving = false
		queue_redraw()


func _centre(cell: int) -> Vector2:
	return _board.position + (Vector2(cell % side, cell / side) + Vector2(0.5, 0.5)) * _board.size.x / side


## `loose` keeps a finger that slides off the board on its edge.
func _cell_at(point: Vector2, loose := false) -> int:
	if not loose and not _board.grow(12.0).has_point(point):
		return -1
	var at := Vector2i(((point - _board.position) / _board.size * side).floor()).clampi(0, side - 1)
	return at.y * side + at.x


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_show_cursor = false
		_moving = true
		if event.pressed and _finger == -1:
			release()  # a vine held with the keys
			grab(_cell_at(event.position))
			if _held >= 0:
				_finger = event.index
		elif not event.pressed and event.index == _finger:
			_finger = -1
			release()
	elif event is InputEventScreenDrag and event.index == _finger:
		reach(_cell_at(event.position, true))
	elif _kit.key(event):
		pass
	elif event.is_action_pressed("ui_accept") and _finger == -1:
		_show_cursor = true
		_moving = true
		if _held >= 0:
			release()
		else:
			grab(_cursor)
	elif _finger == -1:
		var way := Kit.way(event)
		if way != Vector2i.ZERO and not won:
			var to := (Vector2i(_cursor % side, _cursor / side) + way).clampi(0, side - 1)
			_show_cursor = true
			_moving = true
			if _held < 0:
				_cursor = to.y * side + to.x
			else:
				reach(to.y * side + to.x)
				if won or joined(_held):
					release()


# --- Drawing ---

func _draw_soil() -> void:
	var wide := _board.size.x / side
	Shapes.bar(_soil, _board.grow(9.0), 26.0, Color(0.45, 0.45, 0.45))
	Shapes.bar(_soil, _board.grow(4.0), 22.0, Color.BLACK)
	for cell in side * side:
		Shapes.tile(_soil, _centre(cell), wide - 6.0, 0.2, Color(0.13, 0.13, 0.13) if (cell % side + cell / side) % 2 else Color(0.17, 0.17, 0.17))
		# Crumbs of earth, never twice the same.
		for i in 3:
			var at := Vector2((cell * 37 + i * 53) % 71 / 71.0 - 0.5, (cell * 59 + i * 31) % 67 / 67.0 - 0.5) * wide * 0.7
			Shapes.disc(_soil, _centre(cell) + at, 2.5, Color(0.32, 0.32, 0.32))


func _draw() -> void:
	var wide := _board.size.x / side
	for k in vines.size():
		_draw_vine(vines[k], k, wide, Ui.ACCENT if k == _held or won else Color.WHITE if joined(k) else Color(0.7, 0.7, 0.7))
	if _shown >= 0:
		var line: Array = answer[_shown]
		for i in line.size():
			Shapes.disc(self, _centre(line[i]), wide * 0.13, Color.BLACK)
			Shapes.disc(self, _centre(line[i]), wide * 0.09, Ui.ACCENT)
			if i > 0:
				var half := (_centre(line[i]) + _centre(line[i - 1])) / 2.0
				Shapes.disc(self, half, wide * 0.1, Color.BLACK)
				Shapes.disc(self, half, wide * 0.06, Ui.ACCENT)
	for k in ends.size():
		var open := joined(k)
		var size := 1.0
		if open:
			size = 1.0 + sin(clampf(_pop.get(k, 1.0) / 0.4, 0.0, 1.0) * PI) * 0.25
		for cell: int in ends[k]:
			Shapes.disc(self, _centre(cell), wide * 0.41 * size, Color.BLACK)
			if k == _shown or k == _held:
				Shapes.ring(self, _centre(cell), wide * 0.46, 0.1, Ui.ACCENT)
			Flowers.draw(self, _kind[k], _centre(cell), wide * 0.36 * size, open, Ui.ACCENT)
	if _show_cursor and not won:
		var frame := Rect2(_centre(_cursor) - Vector2(wide, wide) / 2.0, Vector2(wide, wide)).grow(-4.0)
		draw_rect(frame, Color.BLACK, false, 12.0)
		draw_rect(frame, Ui.ACCENT, false, 6.0)


## A stem with a leaf on every second bed, left and right in turn.
func _draw_vine(line: Array, k: int, wide: float, ink: Color) -> void:
	if line.size() < 2:
		return
	var thick := wide * 0.16
	for i in line.size():
		var at := _centre(line[i])
		if i > 0:
			var from := _centre(line[i - 1])
			var rect := Rect2(from, Vector2.ZERO).expand(at).grow(thick / 2.0)
			draw_rect(rect, ink)
		if i < line.size() - 1:
			var on := (_centre(line[i + 1]) - at) / wide
			var out := on.orthogonal() * (1.0 if (i + k) % 2 else -1.0)
			var foot := at + on * wide * 0.5
			var reach := (out * 0.3 + on * 0.2) * wide
			var fat := reach.orthogonal() * 0.3
			Kit.four(self, foot, foot + reach * 0.5 + fat, foot + reach, foot + reach * 0.5 - fat, ink)
	if _sign[line[-1]] < 0:
		# The growing tip curls.
		Shapes.disc(self, _centre(line[-1]), wide * 0.17, ink)
		Shapes.disc(self, _centre(line[-1]), wide * 0.07, Color.BLACK)
