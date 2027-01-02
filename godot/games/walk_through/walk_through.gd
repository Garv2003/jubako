extends Node2D
## Walk It Through: give a small robot all its orders first, then press Go and
## watch. Every lamp it walks on lights up. A long plain list works; three stars
## want a short plan that repeats itself.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/walk_through/logic.gd")

const HINTS := ["Step, step, then Go", "Turn it to the other lamp", "It can jump over one square", "Tap x1: do the line more often", "Light all lamps with one short line"]
const ORDERS := "SLRJ"
const PACE := 0.36  # seconds for an order
const HASTE := 0.2  # and in a long run
const ROW := 84.0
const KEYS := 104.0
const TAP := 16.0  # a finger may move this far and still tap

static var _list: PackedStringArray

var level := 1
var place := {}
var answer: Array = []
var par := 1
var lines: Array = []  # [orders, times]
var line := 0  # where new orders go
var running := false
var won := false
var hinted := 0
var at := 0
var way := 0
var lit: Array = []
var wrong := Vector2i(-1, -1)  # the order that could not be done
var now := Vector2i(-1, -1)  # the order being done: line, index

var hud := Hud.new()

var _trail: Array = []
var _shown := {}
var _round := 0  # which time of the line
var _done := 0  # orders since Go
var _age := 0.0
var _was := [0, 0]  # square and way before this order
var _hop := false
var _path := PackedInt32Array()
var _finger := -1
var _from := Vector2.ZERO
var _hand := Vector2.ZERO
var _held := {}  # {order, line, index}, or {key} for a button
var _dragging := false
var _rows: Array[Rect2] = []
var _keys: Array[Rect2] = []
var _go := Rect2()
var _slot := 84.0
var _unit := 80.0
var _corner := Vector2.ZERO
var _seen := Rect2()
var _moving := true
var _floor := Node2D.new()
var _kit := Kit.new()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/walk_through/floors.txt").replace("\r", "").split("\n", false)
	return _list


## [floor, lines in the plan, shortest plan, length of the plain list]
static func storey(number: int) -> Array:
	var found := Kit.pick(number, list().size())
	var bits := list()[found[0]].split(" ")
	var made := Logic.turned(bits[0], bits[2], found[1])
	return [made[0], int(bits[1]), made[1], int(bits[3])]


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_floor)
	_floor.show_behind_parent = true
	_floor.draw.connect(_draw_floor)
	add_child(_floor)
	hud.setup(self, "walk_through", "WALK IT THROUGH", HINTS[0])
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Clear", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("walk_through") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var made := storey(level)
	place = Logic.read(made[0])
	answer = Logic.plan(made[2])
	par = Logic.cost(answer)
	lines = []
	for i: int in made[1]:
		lines.append(["", 1])
	line = 0
	won = false
	hinted = 0
	_trail.clear()
	_shown = {}
	_finger = -1
	_held = {}
	_dragging = false
	_home()
	_seen = Rect2()
	_kit.reset()
	hud.title.text = "FLOOR %d" % level
	_tell()


## The robot back at its start, all lamps dark.
func _home() -> void:
	running = false
	at = place.at
	way = place.way
	_was = [at, way]
	lit = []
	wrong = Vector2i(-1, -1)
	now = Vector2i(-1, -1)
	_done = 0
	_age = 9.0
	_path = PackedInt32Array([at])
	_moving = true


func _tell() -> void:
	var count := Logic.cost(lines)
	hud.message.text = "%d order%s" % [count, "" if count == 1 else "s"]
	hud.show_hint(HINTS[level - 1] if level <= HINTS.size() else "Three stars: %d orders" % par, 9999.0)


func has_times() -> bool:
	return level > 3


func has_jump() -> bool:
	return level > 2


# --- The plan ---

func _keep() -> void:
	_trail.append([lines.duplicate(true), line])
	_shown = {}
	_home()


## Puts an order into a line, at its end if no place is given.
func add(order: String, to := -1, index := -1) -> bool:
	if won or order == "J" and not has_jump():
		return false
	if to < 0:
		to = line
		# A full line flows over into the next one with room.
		while to < lines.size() and lines[to][0].length() >= Logic.LONG:
			to += 1
		if to >= lines.size():
			hud.play("bad", 1.2)
			hud.show_hint("All lines are full. Repeat one?" if has_times() else "The line is full", 4.0)
			return false
	elif lines[to][0].length() >= Logic.LONG:
		hud.play("bad", 1.2)
		return false
	_keep()
	line = to
	var orders: String = lines[to][0]
	lines[to][0] = orders.insert(orders.length() if index < 0 else mini(index, orders.length()), order)
	hud.play("tap", 1.0 + ORDERS.find(order) * 0.08)
	hud.buzz(6)
	_tell()
	return true


func remove(from: int, index: int) -> void:
	if won or index >= lines[from][0].length():
		return
	_keep()
	line = from
	lines[from][0] = lines[from][0].erase(index)
	hud.play("tick", 0.8)
	_tell()


func move(from: int, index: int, to: int, place_at: int) -> void:
	if won or from != to and lines[to][0].length() >= Logic.LONG:
		hud.play("bad", 1.2)
		return
	_keep()
	var order: String = lines[from][0][index]
	lines[from][0] = lines[from][0].erase(index)
	lines[to][0] = lines[to][0].insert(mini(place_at, lines[to][0].length()), order)
	line = to
	hud.play("tap")
	_tell()


func again(which: int, times := 0) -> void:
	if won or not has_times():
		return
	_keep()
	line = which
	lines[which][1] = times if times > 0 else lines[which][1] % Logic.TIMES + 1
	hud.play("tick", 0.9 + lines[which][1] * 0.1)
	_tell()


func undo() -> void:
	if won or _trail.is_empty():
		return
	var kept: Array = _trail.pop_back()
	lines = kept[0]
	line = kept[1]
	_shown = {}
	_home()
	hud.play("tick", 0.7)
	_tell()


func clear() -> void:
	if won or Logic.cost(lines) == 0:
		return
	_keep()
	for each: Array in lines:
		each[0] = ""
		each[1] = 1
	line = 0
	hud.play("whoosh", 0.7)
	_tell()


## Go, or stop when it is on its way.
func go() -> void:
	if won:
		return
	if running:
		_home()
		_tell()
		hud.play("tick", 0.7)
		return
	if Logic.cost(lines) == 0:
		hud.play("bad", 1.2)
		hud.show_hint("Tap some orders first", 4.0)
		return
	_shown = {}
	_home()
	running = true
	_round = 0
	now = Vector2i(0, -1)
	_age = PACE
	hud.play("good", 0.8)
	hud.show_hint("", 0.0)


## Finds the next order of the plan and does it.
func _next() -> void:
	now.y += 1
	while now.y >= lines[now.x][0].length():
		_round += 1
		now.y = 0
		if _round >= lines[now.x][1] or lines[now.x][0] == "":
			_round = 0
			now.x += 1
			if now.x >= lines.size():
				_stop()
				return
	var order: String = lines[now.x][0][now.y]
	var to := Logic.act(place, at, way, order)
	_was = [at, way]
	_age = 0.0
	_hop = order == "J"
	_done += 1
	if to[0] < 0:
		wrong = now
		running = false
		hud.play("hit", 0.8)
		hud.shake(6)
		hud.buzz(30)
		hud.show_hint("It cannot do the marked order", 9999.0)
		return
	at = to[0]
	way = to[1]
	if at != _was[0]:
		_path.append(at)
	hud.play("whoosh" if _hop else "tap" if order == "S" else "tick", 1.3 if _hop else 0.9)
	if at in place.lamps and not at in lit:
		lit.append(at)
		hud.play("good", 0.9 + lit.size() * 0.1)
		if lit.size() == place.lamps.size():
			won = true
			running = false


func _stop() -> void:
	running = false
	now = Vector2i(-1, -1)
	var left: int = place.lamps.size() - lit.size()
	hud.play("bad", 0.9)
	hud.show_hint("%d lamp%s still dark" % [left, " is" if left == 1 else "s are"], 9999.0)
	_moving = true


## The first press shows the next change to the plan, the second makes it.
func hint() -> void:
	if won:
		return
	if running:
		_home()
	if not _shown.is_empty():
		var step := _shown
		match step.what:
			"go":
				go()
			"add":
				add(step.order, step.line, step.index)
			"out":
				remove(step.line, step.index)
			"times":
				again(step.line, step.times)
		return
	hinted += 1
	_shown = advice()
	hud.play("tick", 1.3)
	hud.show_hint(_shown.text, 9999.0)
	_moving = true


func advice() -> Dictionary:
	if Logic.play(place, lines) == "won":
		return {"what": "go", "text": "This plan works. Press Go"}
	for i in lines.size():
		var wanted: Array = answer[i] if i < answer.size() else ["", lines[i][1]]
		var mine: String = lines[i][0]
		for k in maxi(mine.length(), wanted[0].length()):
			if k >= wanted[0].length() or k < mine.length() and mine[k] != wanted[0][k]:
				return {"what": "out", "line": i, "index": k, "text": "The marked order is not needed"}
			if k >= mine.length():
				var order: String = wanted[0][k]
				return {"what": "add", "line": i, "index": k, "order": order, "text": {"S": "Next: a step", "J": "Next: a jump", "L": "Next: turn left", "R": "Next: turn right"}[order]}
		if lines[i][1] != wanted[1]:
			return {"what": "times", "line": i, "times": wanted[1], "text": "Do this line %d times" % wanted[1]}
	return {"what": "go", "text": "Press Go"}


func rating() -> int:
	var more := Logic.cost(lines) - par
	return 3 if hinted == 0 and more <= 0 else 2 if hinted <= 2 and more <= 2 else 1


func _finish() -> void:
	var count := Logic.cost(lines)
	var detail := "Planned with %d order%s" % [count, "" if count == 1 else "s"]
	if _kit.stars < 3:
		detail += ". Three stars: %d, no hints" % par
	hud.cleared(level, Kit.verdict(_kit.stars), detail)


func pace() -> float:
	return PACE if _done < 12 else HASTE


func advance(delta: float) -> void:
	if _age < 1.0:
		var before := _age
		_age += delta
		_moving = true
		if won and before < pace() and _age >= pace():
			hud.message.text = "All lamps lit"
			hud.show_hint("", 0.0)
			hud.burst(_corner + _middle(at) * _unit, Ui.ACCENT, 16)
			_kit.celebrate(rating())
	if running and _age >= pace():
		_next()
		_moving = true
	_kit.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var area := hud.area()
	if area != _seen:
		_seen = area
		_moving = true
		_floor.queue_redraw()
		var space := _kit.place(area)
		var wide := minf(space.size.x, 700.0)
		var left := space.get_center().x - wide / 2.0
		_keys.clear()
		var each := (wide - 200.0 - 48.0) / 4.0
		for i in 4:
			_keys.append(Rect2(left + i * (each + 12.0), space.end.y - KEYS, each, KEYS))
		_go = Rect2(left + wide - 200.0, space.end.y - KEYS, 200.0, KEYS)
		space = space.grow_side(SIDE_BOTTOM, -KEYS - 14.0)
		_rows.clear()
		_slot = (wide - 116.0) / Logic.LONG
		for i in lines.size():
			_rows.append(Rect2(left, space.end.y - (lines.size() - i) * (ROW + 6.0), wide, ROW))
		space = space.grow_side(SIDE_BOTTOM, -lines.size() * (ROW + 6.0) - 18.0)
		_unit = floorf(minf(minf(space.size.x / place.wide, (space.size.y - 14.0) / place.high), 118.0))
		_corner = (space.get_center() - Vector2(place.wide, place.high) * _unit / 2.0 - Vector2(0, 6)).round()
	if _moving:
		_moving = false
		queue_redraw()


# --- Input ---

## [line, index] of the slot under a point; index 6 is the times button.
func slot_at(point: Vector2) -> Vector2i:
	for i in _rows.size():
		if _rows[i].grow(4.0).has_point(point):
			return Vector2i(i, clampi(int((point.x - _rows[i].position.x) / _slot), 0, Logic.LONG))
	return Vector2i(-1, -1)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1:
			_finger = event.index
			_press(event.position)
		elif not event.pressed and event.index == _finger:
			_finger = -1
			_release(event.position)
		_moving = true
	elif event is InputEventScreenDrag and event.index == _finger:
		_hand = event.position
		if _held.has("order") and _hand.distance_to(_from) > TAP and not _dragging:
			_dragging = true
			hud.play("tick")
		_moving = _moving or _dragging
	elif _kit.key(event):
		pass
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode >= KEY_1 and event.keycode < KEY_1 + lines.size():
		line = event.keycode - KEY_1
		_moving = true
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T:
		again(line)
	elif event.is_action_pressed("ui_accept"):
		go()
	else:
		var pressed := Kit.way(event)
		if pressed != Vector2i.ZERO:
			add({Vector2i.UP: "S", Vector2i.LEFT: "L", Vector2i.RIGHT: "R", Vector2i.DOWN: "J"}[pressed])


func _press(point: Vector2) -> void:
	_from = point
	_hand = point
	_held = {}
	_dragging = false
	if won:
		return
	if _go.has_point(point):
		_held = {"key": 9}
		return
	for i in 4:
		if _keys[i].grow(5.0).has_point(point) and (i < 3 or has_jump()):
			_held = {"key": i, "order": ORDERS[i], "line": -1, "index": -1}
			return
	var slot := slot_at(point)
	if slot.x >= 0 and slot.y < lines[slot.x][0].length():
		_held = {"order": lines[slot.x][0][slot.y], "line": slot.x, "index": slot.y}


func _release(point: Vector2) -> void:
	var held := _held
	var dragged := _dragging
	_held = {}
	_dragging = false
	if won:
		return
	var slot := slot_at(point)
	if held.has("order"):
		if not dragged:
			if held.line < 0:
				add(held.order)
			else:
				remove(held.line, held.index)
		elif slot.x < 0:
			if held.line >= 0:
				remove(held.line, held.index)
		elif held.line < 0:
			add(held.order, slot.x, mini(slot.y, Logic.LONG - 1))
		else:
			move(held.line, held.index, slot.x, mini(slot.y, Logic.LONG - 1))
	elif held.has("key"):
		if _go.has_point(point):
			go()
	elif slot.x >= 0:
		if slot.y == Logic.LONG and has_times():
			again(slot.x)
		else:
			line = slot.x
			hud.play("tick")


# --- Drawing ---

func _middle(square: int) -> Vector2:
	return Vector2(square % int(place.wide), square / int(place.wide)) + Vector2(0.5, 0.5)


## Slabs that hang in the dark, and crates. Drawn once for a floor.
func _draw_floor() -> void:
	for layer in 2:
		for i: int in place.tiles.length():
			var tile: String = place.tiles[i]
			if tile == "_":
				continue
			var spot := _corner + _middle(i) * _unit
			if layer == 0:
				Shapes.tile(_floor, spot + Vector2(0, 13), _unit - 6.0, 0.14, Color(0.13, 0.13, 0.13))
				continue
			Shapes.tile(_floor, spot, _unit - 6.0, 0.14, Color(0.27, 0.27, 0.27))
			if tile == "#":
				var side := _unit * 0.72
				Shapes.tile(_floor, spot + Vector2(0, 2), side + 6.0, 0.1, Color.BLACK)
				Shapes.tile(_floor, spot + Vector2(0, 2), side, 0.1, Color(0.5, 0.5, 0.5))
				Shapes.tile(_floor, spot + Vector2(0, -6), side, 0.1, Color(0.82, 0.82, 0.82))
				for turn: float in [-1.0, 1.0]:
					_floor.draw_line(spot + Vector2(-0.24 * turn, -0.24) * _unit + Vector2(0, -6), spot + Vector2(0.24 * turn, 0.24) * _unit + Vector2(0, -6), Color(0.45, 0.45, 0.45), 7.0)


func _draw() -> void:
	for lamp: int in place.lamps:
		_draw_lamp(_corner + _middle(lamp) * _unit, lamp in lit and (lamp != at or _age > pace() * 0.7))
	for i in range(1, _path.size()):
		var a := _corner + _middle(_path[i - 1]) * _unit
		var b := _corner + _middle(_path[i]) * _unit
		if i < _path.size() - 1 or _age >= pace():
			for part: float in [0.3, 0.5, 0.7]:
				Shapes.disc(self, a.lerp(b, part), 4.0, Color(0.7, 0.7, 0.7))
	Shapes.ring(self, _corner + _middle(place.at) * _unit, _unit * 0.36, 0.1, Color(0.55, 0.55, 0.55))
	_draw_robot()
	if won and _kit.stars > 0:
		return
	for i in _rows.size():
		_draw_line_of(i)
	for i in 4:
		if i < 3 or has_jump():
			var lit_up: bool = _shown.get("order", "") == ORDERS[i]
			_draw_key(_keys[i], lit_up, _held.get("key", -1) == i and not _dragging)
			_draw_order(_keys[i].get_center(), ORDERS[i], 34.0, Color.BLACK if lit_up else Color.WHITE)
	Shapes.bar(self, _go, 26.0, Color.WHITE if running or _held.get("key", -1) == 9 else Ui.ACCENT)
	if _shown.get("what", "") == "go":
		Shapes.bar(self, _go.grow(-7.0), 21.0, Color.BLACK)
		Shapes.bar(self, _go.grow(-14.0), 16.0, Ui.ACCENT)
	var middle := _go.get_center()
	if running:
		draw_rect(Rect2(middle - Vector2(20, 20), Vector2(40, 40)), Color.BLACK)
	else:
		Kit.write(self, middle + Vector2(-24, 0), "Go", 46, Color.BLACK)
		Kit.three(self, middle + Vector2(20, -22), middle + Vector2(60, 0), middle + Vector2(20, 22), Color.BLACK)
	if _dragging:
		_draw_tile(Rect2(_hand - Vector2(40, 66), Vector2(80, 80)), _held.order, Ui.ACCENT)


func _draw_lamp(spot: Vector2, on: bool) -> void:
	var u := _unit
	if on:
		for i in 8:
			var out := Vector2.from_angle(TAU * i / 8.0)
			draw_line(spot + out * u * 0.3, spot + out * u * 0.42, Ui.ACCENT, u * 0.07)
		Shapes.disc(self, spot, u * 0.25, Ui.ACCENT)
	else:
		Shapes.disc(self, spot, u * 0.29, Color.BLACK)
		Shapes.ring(self, spot, u * 0.27, 0.25, Color.WHITE)
		draw_line(spot + Vector2(-0.08, 0.05) * u, spot + Vector2(0, -0.09) * u, Color.WHITE, u * 0.05)
		draw_line(spot + Vector2(0.08, 0.05) * u, spot + Vector2(0, -0.09) * u, Color.WHITE, u * 0.05)


## Seen from above: treads at its sides, both eyes to the front.
func _draw_robot() -> void:
	var part := smoothstep(0.0, 1.0, clampf(_age / (pace() * 0.8), 0.0, 1.0))
	var from := _middle(_was[0])
	var spot := from.lerp(_middle(at), part)
	var turn: float = wrapf(way - _was[1], -2.0, 2.0)
	var angle: float = (_was[1] + turn * part) * PI / 2.0
	var size := _unit
	if _hop and at != _was[0]:
		size *= 1.0 + sin(part * PI) * 0.35
		spot.y -= sin(part * PI) * 0.25
	if wrong.x >= 0:
		# Leans into the wall, shakes its head and stays.
		var push := sin(clampf(_age / 0.3, 0.0, 1.0) * PI) * 0.22 + 0.06
		spot += Vector2(Logic.WAYS[way]) * push
	draw_set_transform(_corner + spot * _unit, angle, Vector2(size, size))
	draw_rect(Rect2(-0.36, -0.38, 0.72, 0.76), Color.BLACK)
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(-0.32, side * 0.27 - 0.07, 0.64, 0.14), Color.WHITE)
		for i in 4:
			draw_rect(Rect2(-0.26 + i * 0.15, side * 0.27 - 0.07, 0.03, 0.14), Color.BLACK)
	Shapes.tile(self, Vector2.ZERO, 0.52, 0.3, Color.BLACK)
	Shapes.tile(self, Vector2.ZERO, 0.46, 0.3, Ui.ACCENT)
	for side: float in [-0.11, 0.11]:
		Shapes.disc(self, Vector2(0.12, side), 0.085, Color.BLACK)
		Shapes.disc(self, Vector2(0.145, side), 0.035, Color.WHITE)
	draw_line(Vector2(-0.1, 0), Vector2(-0.2, 0), Color.BLACK, 0.05)
	Shapes.disc(self, Vector2(-0.1, 0), 0.05, Color.BLACK)
	draw_set_transform(Vector2.ZERO)
	if wrong.x >= 0 and _age > 0.25:
		var sign_at := _corner + (_middle(at) + Vector2(Logic.WAYS[way]) * 0.62) * _unit
		_draw_cross(sign_at, _unit * 0.2)


func _draw_cross(spot: Vector2, r: float) -> void:
	for layer in 2:
		for turn: float in [-1.0, 1.0]:
			var out := Vector2(turn, 1.0) * (r + (3.0 if layer == 0 else 0.0))
			draw_line(spot - out, spot + out, Color.BLACK if layer == 0 else Color.WHITE, 18.0 if layer == 0 else 9.0)


func _draw_key(box: Rect2, on: bool, down: bool) -> void:
	Shapes.bar(self, box, 22.0, Ui.ACCENT if on else Color.WHITE)
	if not on:
		Shapes.bar(self, box.grow(-4.0), 18.0, Ui.DIM if down else Color.BLACK)


func _draw_line_of(i: int) -> void:
	var row := _rows[i]
	var orders: String = lines[i][0]
	var here := i == line and not running and wrong.x < 0
	# Rails hold a line together.
	Shapes.bar(self, Rect2(row.position, Vector2(_slot * Logic.LONG, ROW)), 18.0, Color(0.13, 0.13, 0.13))
	for k in Logic.LONG:
		var box := Rect2(row.position + Vector2(k * _slot + 4.0, 5.0), Vector2(_slot - 8.0, ROW - 10.0))
		if k < orders.length():
			var gone: bool = _dragging and _held.line == i and _held.index == k
			var on: bool = now == Vector2i(i, k) and running or _shown.get("what", "") == "out" and _shown.line == i and _shown.index == k
			if gone:
				Shapes.disc(self, box.get_center(), 6.0, Color(0.4, 0.4, 0.4))
			else:
				_draw_tile(box, orders[k], Ui.ACCENT if on else Color.WHITE)
			if wrong == Vector2i(i, k):
				_draw_cross(box.position + Vector2(box.size.x - 14, 14), 10.0)
				draw_rect(box, Ui.ACCENT, false, 6.0)
		elif k == orders.length() and (here or _shown.get("what", "") == "add" and _shown.line == i):
			Shapes.bar(self, box, 14.0, Ui.ACCENT)
			Shapes.bar(self, box.grow(-4.0), 11.0, Color.BLACK)
		else:
			Shapes.disc(self, box.get_center(), 6.0, Color(0.4, 0.4, 0.4))
	if not has_times():
		return
	var knob := Rect2(row.position.x + _slot * Logic.LONG + 10.0, row.position.y, row.size.x - _slot * Logic.LONG - 10.0, ROW)
	var asked: bool = _shown.get("what", "") == "times" and _shown.line == i
	var many: int = lines[i][1]
	Shapes.bar(self, knob, 30.0, Ui.ACCENT if asked else Color.WHITE if orders != "" else Ui.DIM)
	if not asked:
		Shapes.bar(self, knob.grow(-4.0), 26.0, Color.BLACK)
	var text := "x%d" % many
	if running and now.x == i and many > 1:
		text = "%d/%d" % [_round + 1, many]
	Kit.write(self, knob.get_center(), text, 38 if text.length() < 3 else 32, Color.BLACK if asked else Color.WHITE if orders != "" else Color(0.6, 0.6, 0.6))


func _draw_tile(box: Rect2, order: String, ink: Color) -> void:
	Shapes.bar(self, box.grow(3.0), 17.0, Color.BLACK)
	Shapes.bar(self, box, 14.0, ink)
	_draw_order(box.get_center(), order, 27.0, Color.BLACK)


## Pictures of the orders, 2r across: an arrow up, bent arrows, a leap.
func _draw_order(spot: Vector2, order: String, r: float, ink: Color) -> void:
	match order:
		"S":
			draw_line(spot + Vector2(0, r * 0.9), spot + Vector2(0, -r * 0.2), ink, r * 0.32)
			Kit.three(self, spot + Vector2(0, -r), spot + Vector2(r * 0.68, -r * 0.05), spot + Vector2(-r * 0.68, -r * 0.05), ink)
		"J":
			draw_arc(spot + Vector2(-r * 0.1, r * 0.35), r * 0.72, PI, TAU - 0.25, 14, ink, r * 0.26)
			Kit.three(self, spot + Vector2(r * 0.6, r * 0.85), spot + Vector2(r * 0.13, r * 0.1), spot + Vector2(r * 1.05, r * 0.1), ink)
			draw_rect(Rect2(spot + Vector2(-r * 0.36, r * 0.42), Vector2(r * 0.5, r * 0.5)), ink)
		_:
			var side := -1.0 if order == "L" else 1.0
			draw_line(spot + Vector2(-side * r * 0.45, r * 0.9), spot + Vector2(-side * r * 0.45, -r * 0.35), ink, r * 0.3)
			draw_line(spot + Vector2(-side * r * 0.6, -r * 0.35), spot + Vector2(side * r * 0.25, -r * 0.35), ink, r * 0.3)
			Kit.three(self, spot + Vector2(side * r * 0.98, -r * 0.35), spot + Vector2(side * r * 0.2, -r * 0.95), spot + Vector2(side * r * 0.2, r * 0.25), ink)
