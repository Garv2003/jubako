extends Node2D
## Lamp in Each Room: put lamps in a dark house until every square is lit. A
## lamp shines along its row and column as far as a wall, no lamp may shine on
## another, and a number on a wall counts the lamps beside it. Tap for a lamp,
## twice for a dot where none goes. Dragging draws dots.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/lamp_each_room/logic.gd")

const OPEN := Logic.OPEN
const DOT := Logic.DOT
const LAMP := Logic.LAMP
const HINT := "TAP TO PUT A LAMP"
const RULES := [HINT, "A NUMBER COUNTS THE LAMPS BESIDE IT", "NO LAMP MAY SHINE ON ANOTHER", "TAP TWICE FOR A DOT: NO LAMP", "DRAG TO DRAW DOTS"]
const SPREAD := 0.035  # seconds light takes for one square

static var _list: PackedStringArray
static var _halo: Texture2D

var level := 1
var side := 5
var house := {}
var marks := PackedByteArray()
var won := false
var hinted := 0

var hud := Hud.new()

var _trail: Array = []  # marks before each move
var _bright := PackedFloat32Array()  # how well each square is lit, 0 when dark
var _glow := PackedFloat32Array()  # the same as drawn, on its way there
var _late := PackedFloat32Array()  # seconds until the light comes here
var _clash: Array = []  # pairs of lamps that shine on each other
var _wrong := {}  # the lamps in them
var _count := {}  # wall with a number -> lamps beside it
var _shown := {}  # the step a hint explains
var _fresh := {}  # square -> seconds since its lamp came
var _finger := -1
var _from := -1
var _brush := -1  # what a drag draws, -1 before it starts
var _last := -1
var _cursor := Vector2i.ZERO
var _show_cursor := false
var _board := Rect2()
var _moving := true
var _warned := false  # a warning is on the screen
var _walls := Node2D.new()
var _kit := Kit.new()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/lamp_each_room/houses.txt").replace("\r", "").split("\n", false)
	return _list


static func floor_of(number: int) -> String:
	var found := Kit.pick(number, list().size())
	var text := list()[found[0]].get_slice(" ", 1)
	var wide := int(sqrt(text.length()))
	var made := ""
	for at in text.length():
		var from := Kit.turned(Vector2i(at % wide, at / wide), wide, found[1])
		made += text[from.y * wide + from.x]
	return made


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_walls)
	_paint_halo()
	_walls.show_behind_parent = true
	_walls.draw.connect(_draw_walls)
	add_child(_walls)
	hud.setup(self, "lamp_each_room", "LAMP IN EACH ROOM", HINT)
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("lamp_each_room") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	house = Logic.read(floor_of(level))
	side = house.side
	marks.resize(side * side)
	marks.fill(OPEN)
	for list_of: PackedFloat32Array in [_bright, _glow, _late]:
		list_of.resize(side * side)
		list_of.fill(0.0)
	won = false
	hinted = 0
	_warned = false
	_trail.clear()
	_fresh.clear()
	_shown = {}
	_finger = -1
	_cursor = Vector2i(side / 2, side / 2)
	_kit.reset()
	hud.title.text = "HOUSE %d" % level
	hud.show_hint(RULES[level - 1] if level <= RULES.size() else "", 9999.0)
	_changed()
	_walls.queue_redraw()


func lamps() -> Array:
	return range(marks.size()).filter(func(at: int) -> bool: return marks[at] == LAMP)


func dark() -> int:
	return _bright.count(0.0) - house.walls.size()


func beside_wall(wall: int) -> int:
	return Logic.beside(wall, side).filter(func(at: int) -> bool: return marks[at] == LAMP).size()


func _far(a: int, b: int) -> int:
	return absi(a % side - b % side) + absi(a / side - b / side)


## Light is strongest beside its lamp.
func _changed() -> void:
	var before := _bright.duplicate()
	_bright.fill(0.0)
	_clash.clear()
	_wrong.clear()
	var placed := lamps()
	for lamp: int in placed:
		_bright[lamp] = 1.0
		for at: int in house.sees[lamp]:
			var far := _far(lamp, at)
			_bright[at] = maxf(_bright[at], 0.42 + 0.42 / far)
			if before[at] == 0.0:
				_late[at] = far * SPREAD
			if marks[at] == LAMP:
				_wrong[at] = true
				if at > lamp:
					_clash.append([lamp, at])
	for at in marks.size():
		if _bright[at] == 0.0:
			_late[at] = 0.0
	var left := dark()
	var numbers := true
	var count := {}
	for wall: int in house.walls:
		if house.walls[wall] >= 0:
			count[wall] = beside_wall(wall)
			numbers = numbers and count[wall] == house.walls[wall]
	if count != _count:
		_count = count
		_walls.queue_redraw()
	hud.message.text = "%d still dark" % left
	_moving = true
	if left > 0:
		return
	if not _clash.is_empty():
		hud.message.text = "Two lamps clash"
	elif not numbers:
		hud.message.text = "Check the numbers"
	elif not won:
		won = true
		_finger = -1
		_shown = {}
		hud.message.text = "All lit"
		hud.show_hint("", 0.0)
		_kit.celebrate(rating())
		for i in placed.size():
			_fresh[placed[i]] = -0.05 * i
			hud.burst(_centre(placed[i]), Ui.ACCENT, 5)


func rating() -> int:
	return 3 if hinted == 0 else 2 if hinted <= 2 else 1


func _finish() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "No hints used" if hinted == 0 else "%d hint%s. Three stars need none" % [hinted, "" if hinted == 1 else "s"])


func _keep() -> void:
	_trail.append(marks.duplicate())
	if not _shown.is_empty():
		_shown = {}
		hud.show_hint("", 0.0)


## One tap: nothing, lamp, dot, nothing.
func tap(at: int) -> void:
	if won or house.walls.has(at):
		return
	_keep()
	put(at, {OPEN: LAMP, LAMP: DOT, DOT: OPEN}[marks[at]])


func put(at: int, what: int) -> void:
	var before := dark()
	marks[at] = what
	if what == LAMP:
		_fresh[at] = 0.0
	_changed()
	if won:
		return
	if _warned:
		_warned = false
		hud.show_hint("", 0.0)
	if what == LAMP:
		if _wrong.has(at):
			hud.play("hit", 0.9)
			hud.show_hint("These lamps shine on each other", 3.0)
			_warned = true
		elif Logic.beside(at, side).any(func(wall: int) -> bool: return house.walls.get(wall, -1) >= 0 and beside_wall(wall) > house.walls[wall]):
			hud.play("hit", 1.1)
			hud.show_hint("One lamp too many beside this number", 3.0)
			_warned = true
		else:
			# The more rooms light up, the higher the note.
			hud.play("good", 1.5 - 0.7 * dark() / maxi(1, marks.size() - house.walls.size()) + minf(0.2, (before - dark()) * 0.02))
		hud.buzz(15)
	else:
		hud.play("tick", 1.2 if what == DOT else 0.8)
		hud.buzz()


func undo() -> void:
	if won or _trail.is_empty():
		return
	marks = _trail.pop_back()
	_shown = {}
	hud.play("tick", 0.8)
	hud.show_hint("", 0.0)
	_changed()


func clear() -> void:
	if won or marks.count(OPEN) == marks.size():
		return
	_keep()
	marks.fill(OPEN)
	hud.play("whoosh", 0.8)
	_changed()


## The first press shows the next certain step and why, the second does it.
func hint() -> void:
	if won:
		return
	if not _shown.is_empty():
		var step := _shown
		_keep()
		for at: int in step.cells:
			marks[at] = step.put
			if step.put == LAMP:
				_fresh[at] = 0.0
		hud.play("good" if step.put == LAMP else "tap", 1.1)
		_changed()
		return
	hinted += 1
	_shown = next_step()
	hud.play("tick", 1.3)
	hud.show_hint(_shown.text, 9999.0)
	_moving = true


## A mistake comes first; reasoning from it would go wrong.
func next_step() -> Dictionary:
	for at in marks.size():
		var right: bool = at in house.lamps
		if marks[at] == LAMP and not right:
			return {"put": OPEN, "cells": [at], "why": [], "text": "This lamp cannot stay here"}
		if marks[at] == DOT and right:
			return {"put": OPEN, "cells": [at], "why": [], "text": "This dot is not certain"}
	return Logic.next_step(house, marks)


func show_how() -> Array:
	for at: int in house.lamps:
		if marks[at] == OPEN:
			return [_centre(at)]
		if marks[at] == DOT:
			return [_centre(at), _centre(at)]
	return []


func advance(delta: float) -> void:
	for at: int in _fresh.keys():
		_fresh[at] += delta
		_moving = true
		if _fresh[at] > 0.3:
			_fresh.erase(at)
	for at in _glow.size():
		if _glow[at] == _bright[at]:
			continue
		_moving = true
		if _late[at] > 0.0:
			_late[at] -= delta
		else:
			_glow[at] = move_toward(_glow[at], _bright[at], delta * 6.0)
	_kit.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var space := _kit.place(hud.area()).grow(-6.0)
	var wide := minf(minf(space.size.x, space.size.y), side * 126.0)
	var rect := Rect2(space.get_center() - Vector2(wide, wide) / 2.0, Vector2(wide, wide))
	if rect != _board:
		_board = rect
		_walls.queue_redraw()
		_moving = true
	if _moving:
		_moving = false
		queue_redraw()


func _centre(at: int) -> Vector2:
	return _board.position + (Vector2(at % side, at / side) + Vector2(0.5, 0.5)) * _board.size.x / side


func _cell_at(point: Vector2) -> int:
	if not _board.has_point(point):
		return -1
	var at := Vector2i((point - _board.position) / _board.size * side).clampi(0, side - 1)
	return at.y * side + at.x


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_show_cursor = false
		_moving = true
		if event.pressed and _finger == -1 and not won:
			_from = _cell_at(event.position)
			if _from >= 0:
				_finger = event.index
				_brush = -1
				_last = _from
		elif not event.pressed and event.index == _finger:
			_finger = -1
			if _brush < 0:
				tap(_from)
	elif event is InputEventScreenDrag and event.index == _finger:
		_drag(_cell_at(event.position), event.position)
	elif _kit.key(event):
		pass
	elif event.is_action_pressed("ui_accept"):
		_show_cursor = true
		tap(_cursor.y * side + _cursor.x)
		_moving = true
	else:
		var way := Kit.way(event)
		if way != Vector2i.ZERO:
			_cursor = (_cursor + way + Vector2i(side, side)) % side
			_show_cursor = true
			_moving = true


## Marks squares without a lamp, or wipes marks when the drag starts on one. A finger that only
## trembles over an edge is still a tap.
func _drag(at: int, point: Vector2) -> void:
	if at < 0 or at == _last:
		return
	if _brush < 0:
		if point.distance_to(_centre(_from)) < _board.size.x / side * 0.7:
			return
		_keep()
		_brush = OPEN if marks[_from] == DOT else DOT
		_paint(_from)
	# A quick finger skips squares.
	var a := Vector2i(_last % side, _last / side)
	var b := Vector2i(at % side, at / side)
	var many := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in range(1, many + 1):
		var to := Vector2i((Vector2(a).lerp(Vector2(b), float(i) / many)).round())
		_paint(to.y * side + to.x)
	_last = at


func _paint(at: int) -> void:
	if marks[at] != LAMP and marks[at] != _brush and not house.walls.has(at):
		put(at, _brush)


# --- Drawing ---

static func _paint_halo() -> void:
	if _halo != null:
		return
	var round := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var off := minf(1.0, Vector2(x - 31.5, y - 31.5).length() / 31.5)
			round.set_pixel(x, y, Color(1, 1, 1, pow(1.0 - off, 1.6)))
	_halo = ImageTexture.create_from_image(round)


func _draw_walls() -> void:
	var cell := _board.size.x / side
	Shapes.bar(_walls, _board.grow(10.0), 20.0, Color(0.72, 0.72, 0.72))
	Shapes.bar(_walls, _board.grow(3.0), 14.0, Color.BLACK)
	for at in side * side:
		if house.walls.has(at):
			# A block of plaster with a lit upper edge, joined to its neighbours.
			var half := Vector2(cell, cell) * 0.5
			var rect := Rect2(_centre(at) - half, half * 2.0)
			_walls.draw_rect(rect, Color(0.5, 0.5, 0.5))
			_walls.draw_rect(Rect2(rect.position, Vector2(cell, cell * 0.86)), Color(0.72, 0.72, 0.72))
			_walls.draw_rect(Rect2(rect.position, Vector2(cell, cell * 0.05)), Color(0.9, 0.9, 0.9))
		else:
			Shapes.tile(_walls, _centre(at), cell - 4.0, 0.1, _cold(at))
	for wall: int in _count:
		_draw_number(wall, cell)


func _cold(at: int) -> Color:
	return Color(0.115, 0.115, 0.115) if (at % side + at / side) % 2 else Color(0.145, 0.145, 0.145)


func _draw() -> void:
	var cell := _board.size.x / side
	for at in side * side:
		if _glow[at] > 0.0:
			# Cold grey boards turn warm: the accent, brighter near a lamp.
			var warm := Ui.ACCENT * Color(0.72, 0.72, 0.72) * minf(_glow[at], 1.0)
			warm.a = 1.0
			Shapes.tile(self, _centre(at), cell - 4.0, 0.1, _cold(at).lerp(warm, minf(_glow[at] * 3.0, 1.0)))
	for pair: Array in _clash:
		_draw_clash(_centre(pair[0]), _centre(pair[1]), cell)
	if not _shown.is_empty():
		for at: int in _shown.why:
			draw_rect(_square(at, cell * 0.45), Color.BLACK, false, 12.0)
			draw_rect(_square(at, cell * 0.45), Color.WHITE, false, 6.0)
		for at: int in _shown.cells:
			draw_rect(_square(at, cell * 0.4), Color.BLACK, false, 14.0)
			draw_rect(_square(at, cell * 0.4), Ui.ACCENT, false, 7.0)
	for at in marks.size():
		if marks[at] == DOT:
			Shapes.disc(self, _centre(at), cell * 0.12, Color.BLACK)
			Shapes.disc(self, _centre(at), cell * 0.075, Color.WHITE)
	for at in marks.size():
		if marks[at] == LAMP:
			_draw_lamp(at, cell)
	if _show_cursor and not won:
		var frame := _square(_cursor.y * side + _cursor.x, cell * 0.5 - 4.0)
		draw_rect(frame, Color.BLACK, false, 12.0)
		draw_rect(frame, Color.WHITE, false, 6.0)


func _square(at: int, half: float) -> Rect2:
	return Rect2(_centre(at) - Vector2(half, half), Vector2(half, half) * 2.0)


## Black while lamps are missing, pale with a tick when it is right, and white on
## black when there are too many.
func _draw_number(wall: int, cell: float) -> void:
	var middle := _centre(wall) - Vector2(0, cell * 0.05)
	var points := int(cell * 0.52)
	var left: int = house.walls[wall] - _count[wall]
	if left < 0:
		Shapes.tile(_walls, middle, cell * 0.7, 0.24, Color.BLACK)
		Kit.write(_walls, middle, str(house.walls[wall]), points, Color.WHITE)
	elif left == 0:
		Kit.write(_walls, middle - Vector2(cell * 0.1, 0), str(house.walls[wall]), points, Color(0.42, 0.42, 0.42))
		var tick := middle + Vector2(cell * 0.24, cell * 0.06)
		_walls.draw_polyline(PackedVector2Array([tick + Vector2(-0.09, 0.0) * cell, tick + Vector2(-0.02, 0.08) * cell, tick + Vector2(0.12, -0.1) * cell]), Color(0.2, 0.2, 0.2), cell * 0.055)
	else:
		Kit.write(_walls, middle, str(house.walls[wall]), points, Color.BLACK)


## A jagged line between two lamps that shine on each other.
func _draw_clash(a: Vector2, b: Vector2, cell: float) -> void:
	var on := (b - a).normalized()
	var many := maxi(4, int(a.distance_to(b) / cell * 4.0))
	var zig := PackedVector2Array()
	for i in many + 1:
		var off := 0.0 if i == 0 or i == many else cell * 0.1 * (1.0 if i % 2 else -1.0)
		zig.append(a.lerp(b, float(i) / many) + on.orthogonal() * off)
	draw_polyline(zig, Color.BLACK, cell * 0.14)
	draw_polyline(zig, Color.WHITE, cell * 0.06)


## A hanging lamp: shade, bulb and its glow. In a clash it is out: white with a
## cross instead of light.
func _draw_lamp(at: int, cell: float) -> void:
	var middle := _centre(at)
	var age: float = clampf(_fresh.get(at, 1.0) / 0.3, 0.0, 1.0)
	var s := cell * 0.34 * (1.0 + 0.25 * sin(age * PI))
	var bad := _wrong.has(at)
	if bad:
		Shapes.tile(self, middle, cell * 0.86, 0.16, Color.BLACK)
	else:
		var r := cell * 0.62 * age
		draw_texture_rect(_halo, Rect2(middle + Vector2(0, s * 0.25) - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(Ui.ACCENT.lerp(Color.WHITE, 0.6), 0.9))
	var bulb := middle + Vector2(0, s * 0.32)
	Shapes.disc(self, bulb, s * 0.56, Color.BLACK)
	Shapes.disc(self, bulb, s * 0.42, Color(0.3, 0.3, 0.3) if bad else Color.WHITE)
	# The shade, with its cord.
	var top := middle + Vector2(0, -s * 0.72)
	var low := middle + Vector2(0, s * 0.26)
	draw_line(top, middle + Vector2(0, -s * 1.15), Color.BLACK, cell * 0.1)
	draw_line(top, middle + Vector2(0, -s * 1.15), Color.WHITE, cell * 0.035)
	Kit.four(self, top + Vector2(-s * 0.42, -s * 0.12), top + Vector2(s * 0.42, -s * 0.12), low + Vector2(s * 1.12, s * 0.13), low + Vector2(-s * 1.12, s * 0.13), Color.BLACK)
	Kit.four(self, top + Vector2(-s * 0.28, 0), top + Vector2(s * 0.28, 0), low + Vector2(s * 0.92, 0), low + Vector2(-s * 0.92, 0), Color.WHITE if bad else Ui.ACCENT)
	if bad:
		var mark := middle + Vector2(0, -s * 0.22)
		for lean: float in [-1.0, 1.0]:
			draw_line(mark + Vector2(-lean, -1) * s * 0.24, mark + Vector2(lean, 1) * s * 0.24, Color.BLACK, cell * 0.06)
	else:
		Kit.four(self, top + Vector2(-s * 0.16, 0), top + Vector2(s * 0.04, 0), low + Vector2(-s * 0.2, 0), low + Vector2(-s * 0.62, 0), Ui.ACCENT.lerp(Color.WHITE, 0.55))
