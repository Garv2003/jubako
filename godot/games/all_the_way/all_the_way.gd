extends Node2D
## All the Way: one path from 1 to the last number, through the numbers in
## order, over every stone of the yard.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/all_the_way/logic.gd")

const RULES := {1: "DRAG FROM 1 OVER EVERY STONE", 2: "PASS THE NUMBERS IN ORDER", 3: "TAP YOUR PATH TO CUT IT THERE", 8: "WALLS STAND IN THE WAY NOW"}

static var _list: PackedStringArray

var level := 1
var side := 4
var numbers := PackedInt32Array()
var walls: Array = []  # pairs of cells
var answer: Array = []
var path: Array = []  # cells walked so far; the 1 is always there
var last := 0  # the last number
var won := false
var hinted := 0

var hud := Hud.new()

var _near: Array[PackedInt32Array] = []
var _trail: Array = []  # the path before each stroke
var _before: Array = []  # the path when this stroke began
var _held := false
var _finger := -1
var _shown := 0  # the path is shown up to this place of the answer
var _bumped := -1  # the cell that said no, once for each
var _shake := {}  # cell -> seconds since it said no
var _pop := {}  # cell -> seconds since its number was reached
var _glow := -1.0  # seconds since the end
var _board := Rect2()
var _moving := true
var _stones := Node2D.new()
var _kit := Kit.new()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/all_the_way/boards.txt").replace("\r", "").split("\n", false)
	return _list


## The board of a level, as Logic.read() gives it.
static func yard(number: int) -> Dictionary:
	var found := Kit.pick(number, list().size())
	var board := Logic.read(list()[found[0]])
	var wide: int = board.side
	var place := func(cell: int) -> int:
		var at := Kit.turned(Vector2i(cell % wide, cell / wide), wide, found[1])
		return at.y * wide + at.x
	var turned := PackedInt32Array()
	turned.resize(wide * wide)
	for cell in wide * wide:
		turned[place.call(cell)] = board.numbers[cell]
	board.numbers = turned
	board.path = board.path.map(place)
	board.walls = board.walls.map(func(wall: Vector2i) -> Vector2i: return Logic.pair(place.call(wall.x), place.call(wall.y)))
	return board


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_stones)
	_stones.show_behind_parent = true
	_stones.draw.connect(_draw_stones)
	add_child(_stones)
	hud.setup(self, "all_the_way", "ALL THE WAY", RULES[1])
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("all_the_way") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var board := yard(level)
	side = board.side
	numbers = board.numbers
	walls = board.walls
	answer = board.path
	_near = Logic.links(side, walls)
	last = 0
	for each in numbers:
		last = maxi(last, each)
	path = [answer[0]]
	won = false
	hinted = 0
	_trail.clear()
	_held = false
	_finger = -1
	_shown = 0
	_bumped = -1
	_shake.clear()
	_pop.clear()
	_glow = -1.0
	_kit.reset()
	hud.title.text = "BOARD %d" % level
	hud.show_hint(RULES.get(level, ""), 9999.0)
	_stones.queue_redraw()
	_changed()


## The number the path has to reach next.
func wanted() -> int:
	var most := 0
	for cell: int in path:
		most = maxi(most, numbers[cell])
	return most + 1


func _changed() -> void:
	hud.message.text = "%d of %d stones" % [path.size(), side * side]
	_moving = true
	if won or path.size() < side * side:
		return
	won = true
	_held = false
	_finger = -1
	_glow = 0.0
	hud.message.text = "All the way!"
	hud.show_hint("", 0.0)
	_kit.celebrate(rating())


func rating() -> int:
	return 3 if hinted == 0 else 2 if hinted <= 2 else 1


func _finish() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "Every stone, and no hints" if _kit.stars == 3 else "Three stars: no hints")


func _unshow() -> void:
	if _shown > 0:
		_shown = 0
		hud.show_hint("", 0.0)
	_moving = true


## Starts a stroke: on the path, which is cut there, or on a stone that lies
## straight ahead of its end.
func grab(cell: int) -> void:
	if won or _held or cell < 0:
		return
	var at := path.find(cell)
	if at < 0 and not _ahead(cell):
		hud.play("tick", 0.7)
		hud.show_hint("Go on from the end of your path", 4.0)
		_pop[path[-1]] = 0.0
		_moving = true
		return
	_before = path.duplicate()
	_held = true
	_bumped = -1
	if at < 0:
		reach(cell)
		return
	if at < path.size() - 1:
		path.resize(at + 1)
		_unshow()
	hud.play("tap", 0.9)
	_changed()


## Whether a straight and open way leads from the end of the path to `cell`.
func _ahead(cell: int) -> bool:
	var at: int = path[-1]
	if at % side != cell % side and at / side != cell / side:
		return false
	var by := (1 if cell > at else -1) * (1 if at / side == cell / side else side)
	var next := wanted()
	while at != cell:
		if not _free(at, at + by, next):
			return false
		at += by
		next += int(numbers[at] > 0)
	return true


## Whether the path may go from a cell to the one beside it.
func _free(from: int, to: int, next: int) -> bool:
	if not to in _near[from] or to in path:
		return false
	if numbers[to] == 0:
		return true
	return numbers[to] == next and (next < last or path.size() == side * side - 1)


## The finger is over `cell`. Quick fingers skip stones, so walk there.
func reach(cell: int) -> void:
	if not _held or cell < 0 or won or cell == path[-1]:
		return
	var at := path.find(cell)
	if at >= 0:
		# Back along the path, but sliding over an older part of it cuts nothing.
		var far := absi(cell % side - path[-1] % side) + absi(cell / side - path[-1] / side)
		if path.size() - 1 - at == far:
			path.resize(at + 1)
			_bumped = -1
			_unshow()
			hud.play("tick", 0.8 + path.size() * 0.02)
			_changed()
		else:
			_refuse(cell)
		return
	for go in side * 2:
		var head: int = path[-1]
		if head == cell or won:
			return
		var by := Vector2i(cell % side - head % side, cell / side - head / side)
		var ways := [Vector2i(signi(by.x), 0), Vector2i(0, signi(by.y))]
		if absi(by.y) > absi(by.x):
			ways.reverse()
		if not ways.any(func(way: Vector2i) -> bool: return way != Vector2i.ZERO and _grow(head + way.x + way.y * side)):
			_refuse(head + ways[0].x + ways[0].y * side)
			return


func _grow(cell: int) -> bool:
	var next := wanted()
	if not _free(path[-1], cell, next):
		return false
	path.append(cell)
	_bumped = -1
	_unshow()
	if numbers[cell] > 0:
		_pop[cell] = 0.0
		if path.size() < side * side:
			hud.play("good", 0.85 + next * 0.06)
		hud.buzz(15)
	else:
		hud.play("tick", 0.8 + path.size() * 0.02)
	_changed()
	return true


## Says why the path cannot go there.
func _refuse(cell: int) -> void:
	if cell == _bumped:
		return
	_bumped = cell
	_moving = true
	hud.play("hit", 0.8)
	if cell in path or not cell in _near[path[-1]]:
		return
	_shake[cell] = 0.0
	if numbers[cell] == last and wanted() == last:
		hud.show_hint("Every stone first, then the %d" % last, 4.0)
	elif numbers[cell] > 0:
		hud.show_hint("The %d comes first" % wanted(), 4.0)


func release() -> void:
	if not _held:
		return
	_held = false
	if path != _before:
		_trail.append(_before)
	_moving = true


## One step with the keys.
func walk(way: Vector2i) -> void:
	if won or _finger != -1:
		return
	var head: int = path[-1]
	var to := Vector2i(head % side, head / side) + way
	if to != to.clampi(0, side - 1):
		hud.play("hit", 0.8)
		return
	_before = path.duplicate()
	_held = true
	_bumped = -1
	reach(to.y * side + to.x)
	release()


func undo() -> void:
	if won or _held or _trail.is_empty():
		return
	path = _trail.pop_back()
	_unshow()
	hud.play("tick", 0.7)
	_changed()


func clear() -> void:
	if won or _held or path.size() == 1:
		return
	_trail.append(path)
	path = [answer[0]]
	_unshow()
	hud.play("whoosh", 0.8)
	_changed()


## How much of the path is right.
func _right() -> int:
	var at := 0
	while at < path.size() and path[at] == answer[at]:
		at += 1
	return at


## The first press shows the way to the next number, the second walks it.
func hint() -> void:
	if won or _held:
		return
	if _shown > 0:
		_trail.append(path)
		path = answer.slice(0, _shown + 1)
		_unshow()
		_pop[path[-1]] = 0.0
		hud.play("good", 0.85 + numbers[path[-1]] * 0.06)
		_changed()
		return
	hinted += 1
	_shown = _right()
	while numbers[answer[_shown]] == 0:
		_shown += 1
	hud.play("tick", 1.3)
	hud.show_hint("Follow the dots. Hint again to walk" if _right() == path.size() else "Go back a bit, then follow the dots", 9999.0)
	_moving = true


## Along the answer to the second number.
func show_how() -> Array:
	var line := PackedVector2Array()
	for i in range(maxi(0, _right() - 1), answer.size()):
		line.append(_centre(answer[i]))
		if line.size() > 1 and numbers[answer[i]] > 0:
			break
	return [line]


func advance(delta: float) -> void:
	for times: Dictionary in [_pop, _shake]:
		for cell: int in times.keys():
			times[cell] += delta
			_moving = true
			if times[cell] > 0.35:
				times.erase(cell)
	if _glow >= 0.0 and _glow < 2.4:
		_glow += delta
		_moving = true
	_kit.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var space := _kit.place(hud.area()).grow(-6.0)
	var wide := minf(minf(space.size.x, space.size.y), side * 142.0)
	var rect := Rect2(space.get_center() - Vector2(wide, wide) / 2.0, Vector2(wide, wide))
	if rect != _board:
		_board = rect
		_moving = true
		_stones.queue_redraw()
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
		if event.pressed and _finger == -1:
			grab(_cell_at(event.position))
			if _held:
				_finger = event.index
		elif not event.pressed and event.index == _finger:
			_finger = -1
			release()
	elif event is InputEventScreenDrag and event.index == _finger:
		reach(_cell_at(event.position, true))
	elif _finger == -1 and not _kit.key(event):
		var way := Kit.way(event)
		if way != Vector2i.ZERO:
			walk(way)
		elif event.is_action_pressed("ui_accept"):
			undo()


# --- Drawing ---

func _draw_stones() -> void:
	var wide := _board.size.x / side
	Shapes.bar(_stones, _board.grow(12.0), 26.0, Color(0.5, 0.5, 0.5))
	Shapes.bar(_stones, _board.grow(7.0), 22.0, Color(0.03, 0.03, 0.03))
	for cell in side * side:
		var tone := 0.19 + (cell * 37 % 11) * 0.005
		Shapes.tile(_stones, _centre(cell) + Vector2(0, 2), wide - 5.0, 0.16, Color(0.09, 0.09, 0.09))
		Shapes.tile(_stones, _centre(cell), wide - 7.0, 0.16, Color(tone, tone, tone))


func _draw() -> void:
	var wide := _board.size.x / side
	# Stones that were walked on.
	var trodden := Ui.ACCENT.darkened(0.68)
	for cell: int in path:
		Shapes.tile(self, _centre(cell), wide - 7.0, 0.16, trodden)
	for wall: Vector2i in walls:
		_draw_wall(wall, wide)
	_draw_path(wide * 0.44 + 10.0, Color.BLACK)
	_draw_path(wide * 0.44, Ui.ACCENT)
	if _shown > 0:
		for i in range(maxi(0, _right() - 1), _shown + 1):
			if i >= _right() and numbers[answer[i]] == 0:
				_dot(_centre(answer[i]), wide * 0.12)
			if i < _shown:
				_dot((_centre(answer[i]) + _centre(answer[i + 1])) / 2.0, wide * 0.08)
	if won:
		# A light runs along the path.
		for i in path.size():
			var late := _glow * 1.3 - i * 1.4 / path.size()
			if late > 0.0 and numbers[path[i]] == 0:
				Shapes.disc(self, _centre(path[i]), wide * (0.1 + 0.09 * sin(clampf(late / 0.35, 0.0, 1.0) * PI)), Color.BLACK)
	var next := wanted()
	for cell in numbers.size():
		if numbers[cell] > 0:
			_draw_number(cell, wide, next)
	var head: int = path[-1]
	if numbers[head] == 0:
		var big := wide * (0.33 + 0.08 * _jump(head))
		Shapes.disc(self, _centre(head), big + wide * 0.04, Color.BLACK)
		Shapes.disc(self, _centre(head), big, Ui.ACCENT)
		Kit.face(self, _centre(head), big, 0.6, Color.BLACK)


## From 0 to 1 and back, for a cell that hops.
func _jump(cell: int) -> float:
	return sin(clampf(_pop.get(cell, 0.0) / 0.35, 0.0, 1.0) * PI)


func _dot(at: Vector2, r: float) -> void:
	Shapes.disc(self, at, r + 4.0, Color.BLACK)
	Shapes.disc(self, at, r, Color.WHITE)


func _draw_number(cell: int, wide: float, next: int) -> void:
	var at := _centre(cell)
	if _shake.has(cell):
		at.x += sin(_shake[cell] * 50.0) * wide * 0.07 * (1.0 - _shake[cell] / 0.35)
	var size := 1.0 + _jump(cell) * 0.22
	var reached: bool = numbers[cell] < next
	var end: bool = cell == path[-1] and not won
	Shapes.disc(self, at, wide * (0.44 if end else 0.37) * size, Color.BLACK)
	if end:
		Shapes.ring(self, at, wide * 0.41 * size, 0.15, Ui.ACCENT)
	if not reached:
		Shapes.disc(self, at, wide * 0.33 * size, Color.WHITE)
	Kit.write(self, at, str(numbers[cell]), int(clampf(wide * 0.38, 30.0, 54.0) * size), Color.WHITE if reached else Color.BLACK)


## Straight pieces, and a disc where the path turns or ends.
func _draw_path(thick: float, ink: Color) -> void:
	var from := _centre(path[0])
	Shapes.disc(self, from, thick / 2.0, ink)
	for i in range(1, path.size()):
		if i < path.size() - 1 and path[i + 1] - path[i] == path[i] - path[i - 1]:
			continue
		var to := _centre(path[i])
		var along := (to - from).abs()
		draw_rect(Rect2(from, Vector2.ZERO).expand(to).grow_individual(
			0.0 if along.x > along.y else thick / 2.0, thick / 2.0 if along.x > along.y else 0.0,
			0.0 if along.x > along.y else thick / 2.0, thick / 2.0 if along.x > along.y else 0.0), ink)
		Shapes.disc(self, to, thick / 2.0, ink)
		from = to


func _draw_wall(wall: Vector2i, wide: float) -> void:
	var middle := (_centre(wall.x) + _centre(wall.y)) / 2.0
	var half := Vector2(5.0, wide / 2.0 + 1.0) if wall.y == wall.x + 1 else Vector2(wide / 2.0 + 1.0, 5.0)
	var rect := Rect2(middle - half, half * 2.0)
	Shapes.bar(self, rect.grow(4.0), 9.0, Color.BLACK)
	Shapes.bar(self, rect, 5.0, Color.WHITE)
