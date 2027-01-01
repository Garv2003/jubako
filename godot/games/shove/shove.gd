extends Node2D
## Shove: push every box onto a mark. You can push but never pull. A box stuck in
## a corner turns grey, and undo takes back one push at a time.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Figures := preload("res://shared/figures.gd")
const GridInput := preload("res://shared/grid_input.gd")
const Save := preload("res://shared/save.gd")

const HINT := "SWIPE TO PUSH THE BOX ONTO THE MARK"
const HINT_TAP := "TAP A FREE SPOT TO WALK THERE"
const BAR := 96.0
const SPEED := 13.0  # tiles a second
const WALL := Color(0.24, 0.24, 0.24)
const WAYS := {"U": Vector2i.UP, "D": Vector2i.DOWN, "L": Vector2i.LEFT, "R": Vector2i.RIGHT}

var level := 1
var par := 0
## Fewest pushes as [box place, way]. The bot uses it.
var answer: Array = []
var size := Vector2i.ONE
var walls := {}
var marks: Array[Vector2i] = []
var boxes: Array[Vector2i] = []
var at := Vector2i.ZERO
var won := false

var hud := Hud.new()

var _levels: Array = JSON.parse_string(FileAccess.get_file_as_string("res://games/shove/levels.json"))
## Undo list, one entry per push: [box, player before, way].
var _trail: Array = []
var _shown := Vector2.ZERO
var _path: Array[Vector2i] = []  # tiles the player still has to be drawn walking
var _boxes_shown: Array[Vector2] = []
var _facing := Vector2i.DOWN
var _bump := 0.0
var _ending := -1.0
var _landed := -1  # the box that just came to rest
var _land := 0.0
var _push := 0.0  # above 0 while leaning into a box
var _walked := 0.0
var _held := 0.0  # seconds undo has been held
var _moving := true
var _seen_board := Rect2()
var _input := GridInput.new()
var _box := StyleBoxFlat.new()
var _undo := _make_button("Undo", undo)
var _reset := _make_button("Start over", restart)


func _ready() -> void:
	hud.setup(self, "shove", "SHOVE", HINT)
	hud.next.connect(func() -> void: deal(level + 1))
	_input.arrows_swipe = true
	_input.swiped.connect(move)
	_input.tapped.connect(tap)
	add_child(_input)
	deal(Save.best("shove") + 1)
	refresh()


func restart() -> void:
	deal(level)


## The shipped rooms in order. After the last one the harder half comes back
## turned round, three ways in turn.
func deal(number: int) -> void:
	level = number
	var index := level - 1
	var turn := 0
	if index >= _levels.size():
		var half := _levels.size() / 2
		turn = (index - _levels.size()) / half % 3 + 1
		index = half + (index - _levels.size()) % half
	var rows: PackedStringArray = _levels[index][0].split("/")
	size = Vector2i(rows[0].length(), rows.size())
	walls.clear()
	marks.clear()
	boxes.clear()
	for y in size.y:
		for x in size.x:
			var tile := _turned(Vector2i(x, y), turn)
			var letter := rows[y][x]
			if letter == "#":
				walls[tile] = true
			if letter in "o*+":
				marks.append(tile)
			if letter in "$*":
				boxes.append(tile)
			if letter in "@+":
				at = tile
	answer.clear()
	var text: String = _levels[index][1]
	for i in range(0, text.length(), 3):
		var way: Vector2i = WAYS[text[i + 2]]
		if turn & 1:
			way.x = -way.x
		if turn & 2:
			way.y = -way.y
		answer.append([_turned(Vector2i(int(text[i]), int(text[i + 1])), turn), way])
	par = answer.size()
	won = false
	_ending = -1.0
	_bump = 0.0
	_trail.clear()
	_facing = Vector2i.DOWN
	_settle()
	_input.cells = size
	hud.title.text = "LEVEL %d     GOAL: %d PUSH%s" % [level, par, "" if par == 1 else "ES"]
	hud.show_hint(HINT if level <= 2 else HINT_TAP if level <= 4 else "", 9999.0)
	_count()


func _turned(tile: Vector2i, turn: int) -> Vector2i:
	return Vector2i(size.x - 1 - tile.x if turn & 1 else tile.x, size.y - 1 - tile.y if turn & 2 else tile.y)


## Puts the picture where the pieces really are.
func _settle() -> void:
	_path.clear()
	_shown = at
	_boxes_shown.clear()
	for box in boxes:
		_boxes_shown.append(Vector2(box))
	_moving = true


func pushes() -> int:
	return _trail.size()


## One step, pushing a box that has a free tile behind it.
func move(way: Vector2i) -> void:
	if won:
		return
	_facing = way
	_moving = true
	var to := at + way
	var box := boxes.find(to)
	if walls.has(to) or (box >= 0 and (walls.has(to + way) or to + way in boxes)):
		_bump = 0.12
		hud.play("hit", 1.8)
		return
	if box >= 0:
		_trail.append([box, at, way])
		boxes[box] = to + way
		hud.play("good" if to + way in marks else "tap", 1.0 + 0.1 * _done())
		hud.buzz()
	else:
		hud.play("tick", 0.8)
	at = to
	_path.append(at)
	if box >= 0:
		_count()
		if _done() == marks.size():
			won = true
			_ending = 0.9
		elif stuck(box):
			hud.show_hint("THAT BOX IS STUCK, SO TAP UNDO", 6.0)


## A tap walks to a free tile, or pushes the box right beside you.
func tap(tile: Vector2i) -> void:
	if won or walls.has(tile) or tile == at:
		return
	if tile in boxes:
		if (tile - at).length_squared() == 1:
			move(tile - at)
		else:
			hud.play("hit", 1.8)
		return
	var route := route_to(tile)
	if route.is_empty():
		hud.play("hit", 1.8)
		return
	_facing = route[-1] - (route[-2] if route.size() > 1 else at)
	at = tile
	_path.append_array(route)
	_moving = true
	hud.play("tick")


## Shortest walk to a tile without pushing, or nothing.
func route_to(goal: Vector2i) -> Array[Vector2i]:
	var came := {goal: goal}
	var queue: Array[Vector2i] = [goal]
	var i := 0
	while i < queue.size() and not came.has(at):
		for way in WAYS.values():
			var next: Vector2i = queue[i] + way
			if not came.has(next) and not walls.has(next) and next not in boxes and Rect2i(Vector2i.ZERO, size).has_point(next):
				came[next] = queue[i]
				queue.append(next)
		i += 1
	var route: Array[Vector2i] = []
	if came.has(at):
		var tile := at
		while tile != goal:
			tile = came[tile]
			route.append(tile)
	return route


## True for a box off its mark that can never move to one.
func stuck(box: int) -> bool:
	var tile := boxes[box]
	var across := walls.has(tile + Vector2i.LEFT) or walls.has(tile + Vector2i.RIGHT)
	var along := walls.has(tile + Vector2i.UP) or walls.has(tile + Vector2i.DOWN)
	if tile in marks:
		return false
	if across and along:
		return true
	# Four walls and boxes in a square never move again.
	for x in 2:
		for y in 2:
			var full := true
			for i in 4:
				var near := tile + Vector2i(i % 2 - x, i / 2 - y)
				full = full and (walls.has(near) or near in boxes)
			if full:
				return true
	return false


## Goes back to just before the last push.
func undo() -> void:
	if won or _trail.is_empty():
		return
	var last: Array = _trail.pop_back()
	boxes[last[0]] -= last[2]
	at = last[1]
	_facing = last[2]
	_settle()
	hud.play("tick", 0.7)
	hud.show_hint("", 0.0)
	_count()


func _done() -> int:
	var total := 0
	for box in boxes:
		total += int(box in marks)
	return total


func _count() -> void:
	hud.message.text = "%d push%s" % [pushes(), "" if pushes() == 1 else "es"]


func advance(delta: float) -> void:
	if not _path.is_empty():
		_moving = true
		var step := delta * SPEED * maxf(1.0, _path.size() * 0.7)
		_shown = _shown.move_toward(_path[0], step)
		if _shown == Vector2(_path[0]):
			_path.remove_at(0)
	for box in boxes.size():
		var gap := Vector2(boxes[box]) - _boxes_shown[box]
		# A box waits until the player reaches it.
		if gap != Vector2.ZERO and _path.size() <= 1:
			_boxes_shown[box] = _boxes_shown[box].move_toward(boxes[box], delta * SPEED * maxf(1.0, gap.length()))
			_push = 0.12
			if _boxes_shown[box] == Vector2(boxes[box]):
				_landed = box
				_land = 0.14
			_moving = true
	if not _path.is_empty():
		_walked += delta
	for left: StringName in [&"_land", &"_push"]:
		if get(left) > 0.0:
			set(left, maxf(0.0, get(left) - delta))
			_moving = true
	if _bump > 0.0:
		_bump = maxf(0.0, _bump - delta)
		_moving = true
	if _ending > 0.0:
		var before := _ending
		_ending -= delta
		_moving = true
		if before > 0.75 and _ending <= 0.75:
			hud.play("great")
			hud.buzz(30)
			for mark in marks:
				hud.burst(_centre(mark), Ui.ACCENT, 12)
		if _ending <= 0.0:
			var headline := "PERFECT" if pushes() <= par else "GREAT" if pushes() <= par * 1.3 + 1 else "SOLVED"
			hud.cleared(level, headline, "%d PUSH%s     GOAL %d" % [pushes(), "" if pushes() == 1 else "ES", par])


func _process(delta: float) -> void:
	# Holding undo runs the whole thing backwards.
	_held = _held + delta if _undo.button_pressed else 0.0
	if _held > 0.45:
		_held -= 0.09
		undo()
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var room := hud.area()
	var half := (minf(room.size.x, 700.0) - 16.0) / 2.0
	_undo.position = Vector2(room.get_center().x - half - 8.0, room.end.y - BAR)
	_reset.position = Vector2(room.get_center().x + 8.0, room.end.y - BAR)
	_undo.size = Vector2(half, BAR)
	_reset.size = _undo.size
	room.size.y -= BAR + 16.0
	# Half of the outer wall is enough to read as a wall.
	var seen := Vector2(size) - Vector2.ONE
	var cell := minf(minf(room.size.x / seen.x, room.size.y / seen.y), 140.0)
	var board := Rect2(room.get_center() - Vector2(size) * cell / 2.0, Vector2(size) * cell)
	if board != _seen_board or _moving:
		_seen_board = board
		_input.rect = board
		_moving = false
		queue_redraw()


func _centre(tile: Vector2) -> Vector2:
	return _input.rect.position + (tile + Vector2(0.5, 0.5)) * _input.rect.size.x / size.x


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	if answer.is_empty():
		return []
	# Swipes that walk round to the far side of the first box, then the push.
	var push: Vector2i = answer[0][1]
	var behind: Vector2i = answer[0][0] - push
	var steps: Array = []
	var from := at
	for to: Vector2i in [Vector2i(behind.x, at.y), behind]:
		if to != from and not walls.has(to) and not to in boxes:
			steps.append(PackedVector2Array([_centre(Vector2(from)), _centre(Vector2(to))]))
			from = to
	steps.append(PackedVector2Array([_centre(Vector2(behind)), _centre(Vector2(behind + push))]))
	return steps


func _draw() -> void:
	var cell := _input.rect.size.x / size.x
	var inside := _input.rect.grow(-cell / 2.0)
	for tile in walls:
		if _by_floor(tile):
			var rect := Rect2(_centre(tile) - Vector2(cell, cell) / 2.0, Vector2(cell, cell)).intersection(inside)
			draw_rect(rect.grow(0.5), WALL)
	for y in size.y:
		for x in size.x:
			if not walls.has(Vector2i(x, y)):
				draw_circle(_centre(Vector2(x, y)), 3.0, Ui.DIM)
	_box.draw_center = false
	_box.border_color = Ui.ACCENT
	_box.set_border_width_all(int(cell * 0.07))
	for mark in marks:
		_square(_centre(mark), cell * 0.5, 0.2)
	_box.draw_center = true
	_box.set_border_width_all(0)

	for box in boxes.size():
		var middle := _centre(_boxes_shown[box])
		var home := boxes[box] in marks and _boxes_shown[box].distance_to(boxes[box]) < 0.3
		var side := cell * 0.86
		if won and _ending > 0.0 and _ending < 0.75:
			side *= 1.0 + 0.1 * sin((0.75 - _ending) / 0.75 * PI)
		_box.bg_color = Color(0.5, 0.5, 0.5) if stuck(box) else Color.WHITE
		if box == _landed and _land > 0.0:
			# It gives a little as it stops, and keeps its size.
			var give := 0.13 * sin(PI * _land / 0.14)
			var wide := Vector2(1.0 - give, 1.0 + give) if _facing.x != 0 else Vector2(1.0 + give, 1.0 - give)
			_box.set_corner_radius_all(int(side * 0.13))
			draw_style_box(_box, Rect2(middle - wide * side / 2.0 + Vector2(_facing) * side * give / 2.0, wide * side))
		else:
			_square(middle, side, 0.13)
		_box.bg_color = Color.BLACK
		_square(middle, cell * (0.62 if home else 0.5), 0.2)
		_box.bg_color = Ui.ACCENT if home else Color(0.5, 0.5, 0.5) if stuck(box) else Color.WHITE
		_square(middle, cell * (0.48 if home else 0.38), 0.2)

	var nudge := Vector2(_facing) * 0.12 * sin(PI * _bump / 0.12)
	var me := _centre(_shown + nudge)
	Figures.worker(self, me, cell * 0.98, Vector2(_facing), Ui.ACCENT, maxf(sin(PI * _bump / 0.12), _push / 0.12) if _bump > 0.0 or _push > 0.0 else 0.35 * absf(sin(_walked * 22.0)) if not _path.is_empty() else 0.0)


func _by_floor(tile: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			var near := tile + Vector2i(x, y)
			if Rect2i(Vector2i.ZERO, size).has_point(near) and not walls.has(near):
				return true
	return false


func _square(middle: Vector2, side: float, round: float) -> void:
	_box.set_corner_radius_all(int(side * round))
	draw_style_box(_box, Rect2(middle - Vector2(side, side) / 2.0, Vector2(side, side)))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_Z, KEY_BACKSPACE]:
			undo()
		elif event.keycode == KEY_R:
			restart()


func _make_button(text: String, action: Callable) -> Button:
	var node := Ui.button(text, Ui.Kind.OUTLINE)
	node.focus_mode = Control.FOCUS_NONE
	node.custom_minimum_size = Vector2.ZERO
	node.pressed.connect(action)
	add_child(node)
	return node
