extends Node2D
## Turn the Room: give the whole room a quarter turn, and everything loose
## falls. The key has to fall out through the door. Cats always land on their
## feet.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/turn_the_room/logic.gd")

const HINT := "Turn the room. Drop the key through the door"
const PRESS := 124.0  # height of the two turning buttons
const SPIN := 0.34
const FALL := 0.13  # seconds for the first square of a fall
const SWIPE := 60.0

static var _list: PackedStringArray

var level := 1
var room := {}
var things := PackedInt32Array()  # squares, keys first, -1 for a key that is out
var turns := 0  # quarter turns to the right, 0 to 3
var moves := 0
var par := 1
var won := false
var hinted := 0

var hud := Hud.new()

var _trail: Array = []  # [things, turns, moves]
var _angle := 0.0  # as seen, in quarter turns
var _aim := 0.0
var _before := PackedInt32Array()  # where the falling things came from
var _time := 9.0  # since the turn began
var _landed := true
var _lands := 0.0  # when the last thing hits the floor
var _shown := ""  # "L", "R" or "U" for go back
var _finger := -1
var _from := Vector2.ZERO
var _press := 0  # -1 and 1 while a turning button is down
var _side := 0.0  # of the room on the screen
var _middle := Vector2.ZERO
var _pads: Array[Rect2] = [Rect2(), Rect2()]
var _seen := Rect2()
var _moving := true
var _walls := Node2D.new()
var _kit := Kit.new()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/turn_the_room/rooms.txt").replace("\r", "").split("\n", false)
	return _list


## [room, shortest way] of a level. Past the list the rooms come back as in a
## mirror, which swaps left and right; the other turns would change where down
## is, so those only come back in another order.
static func chamber(number: int) -> Array:
	var count := list().size()
	var half := count / 2
	var index := number - 1
	var mirror := false
	if number > count:
		var past := number - count - 1
		var lap := past / half
		mirror = lap % 2 == 0
		index = count - half + (past % half * [1, 3, 7, 9][lap / 2 % 4] + lap / 2) % half
	var bits := list()[index].split(" ")
	if not mirror:
		return [bits[0], bits[1]]
	var rows := []
	for row in bits[0].split("/"):
		rows.append(row.reverse())
	return ["/".join(rows), bits[1].replace("L", "x").replace("R", "L").replace("x", "R")]


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_walls)
	_walls.show_behind_parent = true
	_walls.draw.connect(_draw_walls)
	add_child(_walls)
	hud.setup(self, "turn_the_room", "TURN THE ROOM", HINT)
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("turn_the_room") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var made := chamber(level)
	room = Logic.read(made[0])
	things = room.things
	par = made[1].length()
	turns = 0
	moves = 0
	won = false
	hinted = 0
	_trail.clear()
	_angle = 0.0
	_aim = 0.0
	_still()
	_shown = ""
	_finger = -1
	_press = 0
	_kit.reset()
	hud.title.text = "ROOM %d" % level
	_walls.queue_redraw()
	_tell()


## Nothing turns or falls any more.
func _still() -> void:
	_before = things
	_time = 9.0
	_landed = true
	_angle = _aim
	_moving = true


func _tell() -> void:
	hud.message.text = "%d turn%s" % [moves, "" if moves == 1 else "s"]
	hud.show_hint(HINT if level <= 2 else "Three stars: %d turns" % par, 9999.0)


## A quarter turn: 1 to the right, -1 to the left.
func turn(way: int) -> void:
	if won:
		return
	_trail.append([things, turns, moves])
	_still()
	_shown = ""
	turns = posmod(turns + way, 4)
	_aim += way
	things = Logic.fall(room, things, turns)
	moves += 1
	_time = 0.0
	_landed = false
	_lands = SPIN + 0.08
	for i in things.size():
		_lands = maxf(_lands, SPIN + FALL * sqrt(_drop(i)))
	won = Logic.out(room, things)
	hud.play("whoosh", 1.0 if way > 0 else 0.9)
	hud.buzz()
	_tell()


## Squares a thing falls. A key goes as far as the door.
func _drop(i: int) -> float:
	if _before[i] < 0:
		return 0.0
	var to := things[i] if things[i] >= 0 else int(room.door)
	return absf(to % room.side - _before[i] % room.side) + absf(to / room.side - _before[i] / room.side)


func undo() -> void:
	if won or _trail.is_empty():
		return
	var kept: Array = _trail.pop_back()
	var back := posmod(kept[1] - turns + 1, 4) - 1
	things = kept[0]
	turns = kept[1]
	moves = kept[2]
	_aim += back
	_still()
	_shown = ""
	hud.play("tick", 0.7)
	_tell()


func clear() -> void:
	if won or _trail.is_empty():
		return
	things = room.things
	turns = 0
	moves = 0
	_trail.clear()
	_aim = 0.0
	_still()
	_shown = ""
	hud.play("whoosh", 0.7)
	_tell()


## The first press lights the right button, the second presses it.
func hint() -> void:
	if won:
		return
	if _shown == "U":
		undo()
		return
	if _shown != "":
		turn(1 if _shown == "R" else -1)
		return
	hinted += 1
	var found := Logic.solve(room, things, turns)
	_shown = found.way[0] if found.found else "U"
	hud.play("tick", 1.3)
	hud.show_hint("No way out from here. Go back a turn" if _shown == "U" else "Turn it to the %s" % ("right" if _shown == "R" else "left"), 9999.0)
	_moving = true


func rating() -> int:
	return 3 if hinted == 0 and moves <= par else 2 if hinted <= 2 and moves <= par + 2 + par / 2 else 1


func _finish() -> void:
	var detail := "Out in %d turn%s" % [moves, "" if moves == 1 else "s"]
	if _kit.stars < 3:
		detail += ". Three stars: %d, no hints" % par
	hud.cleared(level, Kit.verdict(_kit.stars), detail)


func advance(delta: float) -> void:
	if not _landed:
		_time += delta
		_moving = true
		_angle = _aim + (_angle_from() - _aim) * (1.0 - smoothstep(0.0, SPIN, _time))
		if _time >= _lands:
			_landed = true
			_angle = _aim
			var far := 0.0
			for i in things.size():
				far = maxf(far, _drop(i))
			if far > 0.0 and not won:
				hud.play("tap", 1.0 - far * 0.05)
				if far > 2.0:
					hud.shake(far * 1.2)
			if won:
				hud.show_hint("", 0.0)
				hud.message.text = "Out it goes"
				hud.burst(_middle + _spot(room.door).rotated(_angle * PI / 2.0) * _side / room.side, Ui.ACCENT, 16)
				_kit.celebrate(rating())
	_kit.advance(delta)


func _angle_from() -> float:
	return _aim - (1.0 if posmod(_trail[-1][1] + 1, 4) == turns else -1.0) if not _trail.is_empty() else _aim


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var area := hud.area()
	if area != _seen:
		_seen = area
		_moving = true
		_walls.queue_redraw()
	if not _moving:
		return
	_moving = false
	var space := _kit.place(area)
	var wide := minf(space.size.x, 700.0)
	for i in 2:
		_pads[i] = Rect2(space.get_center().x - wide / 2.0 + i * (wide + 14.0) / 2.0, space.end.y - PRESS, (wide - 14.0) / 2.0, PRESS)
	space = space.grow_side(SIDE_BOTTOM, -PRESS - 18.0)
	var side := minf(space.size.x, space.size.y) - 34.0
	if side != _side:
		_side = side
		_walls.queue_redraw()
	_middle = space.get_center()
	_walls.position = _middle
	_walls.rotation = _angle * PI / 2.0
	_walls.scale = Vector2.ONE * _shrink()
	queue_redraw()


## A room on its corner is wider: it steps back a little while it turns.
func _shrink() -> float:
	return 1.0 / (absf(cos(_angle * PI / 2.0)) + absf(sin(_angle * PI / 2.0)))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1:
			_finger = event.index
			_from = event.position
			_press = -1 if _pads[0].has_point(_from) else 1 if _pads[1].has_point(_from) else 0
			_moving = true
		elif not event.pressed and event.index == _finger:
			_finger = -1
			var by: float = event.position.x - _from.x
			if _press != 0:
				turn(_press)
			elif absf(by) > SWIPE and absf(by) > absf(event.position.y - _from.y):
				turn(1 if by > 0.0 else -1)
			_press = 0
			_moving = true
	elif _kit.key(event):
		pass
	elif event.is_action_pressed("ui_left"):
		turn(-1)
	elif event.is_action_pressed("ui_right"):
		turn(1)


# --- Drawing ---

## The middle of a square, in squares from the middle of the room.
func _spot(cell: int) -> Vector2:
	var side: int = room.side
	return Vector2(cell % side, cell / side) + Vector2(0.5, 0.5) - Vector2(side, side) / 2.0


## Wallpaper, the frame, bricks, a picture and the door. Drawn once a level,
## then only turned.
func _draw_walls() -> void:
	var side: int = room.side
	var unit := _side / side
	var half := _side / 2.0
	Shapes.bar(_walls, Rect2(-half - 15, -half - 15, _side + 30, _side + 30), 18.0, Color.WHITE)
	_walls.draw_rect(Rect2(-half, -half, _side, _side), Color(0.12, 0.12, 0.12))
	for i in side * 2:
		_walls.draw_rect(Rect2(-half + (i + 0.35) * unit / 2.0, -half, unit * 0.12, _side), Color(0.18, 0.18, 0.18))
	var bare := []
	for cell in side * side:
		var at := _spot(cell) * unit
		if room.walls[cell]:
			_walls.draw_rect(Rect2(at - Vector2(unit, unit) * 0.505, Vector2(unit, unit) * 1.01), Color.WHITE)
			var ink := Color(0.62, 0.62, 0.62)
			for y: float in [-0.17, 0.17]:
				_walls.draw_rect(Rect2(at.x - unit / 2.0, at.y + y * unit - 2.0, unit, 4.0), ink)
			for spot: Vector2 in [Vector2(0.1, -0.5), Vector2(-0.2, -0.17), Vector2(0.24, 0.17)]:
				_walls.draw_rect(Rect2(at.x + spot.x * unit - 2.0, at.y + spot.y * unit, 4.0, unit * 0.33), ink)
		elif cell != room.door and not cell in room.things:
			bare.append(cell)
	if bare.size() > 1:
		_draw_window(_spot(bare[level * 7 % bare.size()]) * unit, unit)
		_draw_picture(_spot(bare[(level * 7 + bare.size() / 2) % bare.size()]) * unit, unit)
	_draw_door(_spot(room.door) * unit, unit)


func _draw_window(at: Vector2, unit: float) -> void:
	var box := Rect2(at - Vector2(0.32, 0.34) * unit, Vector2(0.64, 0.68) * unit)
	_walls.draw_rect(box, Color(0.42, 0.42, 0.42))
	_walls.draw_rect(box.grow(-unit * 0.05), Color(0.03, 0.03, 0.03))
	Shapes.disc(_walls, at + Vector2(0.12, -0.14) * unit, unit * 0.09, Color(0.6, 0.6, 0.6))
	Shapes.disc(_walls, at + Vector2(0.08, -0.17) * unit, unit * 0.08, Color(0.03, 0.03, 0.03))
	_walls.draw_rect(Rect2(at.x - 2.5, box.position.y, 5, box.size.y), Color(0.42, 0.42, 0.42))
	_walls.draw_rect(Rect2(box.position.x, at.y - 2.5, box.size.x, 5), Color(0.42, 0.42, 0.42))


## A portrait of somebody serious.
func _draw_picture(at: Vector2, unit: float) -> void:
	var box := Rect2(at - Vector2(0.27, 0.32) * unit, Vector2(0.54, 0.64) * unit)
	_walls.draw_rect(box, Color(0.36, 0.36, 0.36), false, unit * 0.06)
	Shapes.disc(_walls, at + Vector2(0, -0.04) * unit, unit * 0.16, Color(0.36, 0.36, 0.36))
	Shapes.bar(_walls, Rect2(at + Vector2(-0.2, 0.13) * unit, Vector2(0.4, 0.17) * unit), unit * 0.08, Color(0.36, 0.36, 0.36))
	for x: float in [-0.06, 0.06]:
		Shapes.disc(_walls, at + Vector2(x, -0.06) * unit, unit * 0.022, Color(0.08, 0.08, 0.08))


func _draw_door(at: Vector2, unit: float) -> void:
	Shapes.bar(_walls, Rect2(at - Vector2(0.42, 0.47) * unit, Vector2(0.84, 0.94) * unit), unit * 0.3, Color.BLACK)
	Shapes.bar(_walls, Rect2(at - Vector2(0.38, 0.43) * unit, Vector2(0.76, 0.86) * unit), unit * 0.28, Ui.ACCENT)
	Shapes.bar(_walls, Rect2(at - Vector2(0.29, 0.34) * unit, Vector2(0.58, 0.68) * unit), unit * 0.22, Color.BLACK)
	# A keyhole says what belongs here.
	Shapes.disc(_walls, at + Vector2(0, -0.07) * unit, unit * 0.1, Ui.ACCENT)
	Kit.three(_walls, at + Vector2(0, -0.1) * unit, at + Vector2(0.11, 0.19) * unit, at + Vector2(-0.11, 0.19) * unit, Ui.ACCENT)


func _draw() -> void:
	var unit: float = _side / room.side
	var angle := _angle * PI / 2.0
	var scale_by := _shrink()
	for i in things.size():
		if _before[i] < 0:
			continue
		var to := things[i] if things[i] >= 0 else int(room.door)
		var far := _drop(i)
		var gone := 0.0 if far == 0.0 else clampf(pow(maxf(0.0, _time - SPIN) / (FALL * sqrt(far)), 2.0), 0.0, 1.0)
		if things[i] < 0 and gone >= 1.0:
			continue
		var at: Vector2 = _middle + (_spot(_before[i]).lerp(_spot(to), gone) * unit * scale_by).rotated(angle)
		var size: float = unit * scale_by
		match room.kinds[i]:
			"K":
				_draw_key(at, size, angle)
			"C":
				_draw_crate(at, size, angle)
			"A":
				_draw_cat(at, size, _time < _lands and not _landed)
	if things.has(room.door) or _before.has(room.door):
		# Something stands before the door: its rim is seen all the same.
		draw_set_transform(_middle + (_spot(room.door) * unit * scale_by).rotated(angle), angle, Vector2.ONE * unit * scale_by)
		draw_rect(Rect2(-0.44, -0.44, 0.88, 0.88), Color.BLACK, false, 0.15)
		draw_rect(Rect2(-0.44, -0.44, 0.88, 0.88), Ui.ACCENT, false, 0.08)
		draw_set_transform(Vector2.ZERO)
	for i in 2:
		var lit := _shown == "LR"[i]
		var box := _pads[i]
		if won:
			continue
		Shapes.bar(self, box, 30.0, Ui.ACCENT if lit else Color.WHITE)
		if not lit:
			Shapes.bar(self, box.grow(-5.0), 26.0, Ui.DIM if _press == i * 2 - 1 else Color.BLACK)
		_draw_arrow(box.get_center(), i * 2 - 1, Color.BLACK if lit else Color.WHITE)


## A little room with an arrow bent round it.
func _draw_arrow(at: Vector2, way: float, ink: Color) -> void:
	draw_arc(at + Vector2(0, 12), 40.0, -PI / 2.0 - way * 1.25, -PI / 2.0 + way * 0.75, 20, ink, 10.0, true)
	var tip := at + Vector2(0, 12) + Vector2.from_angle(-PI / 2.0 + way * 1.25) * 41.0
	var back := at + Vector2(0, 12) + Vector2.from_angle(-PI / 2.0 + way * 0.72) * 40.0
	var out := (back - at - Vector2(0, 12)).normalized() * 22.0
	Kit.three(self, back + out, tip, back - out, ink)
	draw_set_transform(at + Vector2(0, 14), way * 0.35)
	draw_rect(Rect2(-15, -15, 30, 30), ink, false, 6.0)
	draw_set_transform(Vector2.ZERO)


func _draw_key(at: Vector2, unit: float, angle: float) -> void:
	draw_set_transform(at, angle, Vector2(unit, unit))
	for layer in 2:
		var ink := Color.BLACK if layer == 0 else Ui.ACCENT
		var more := 0.05 if layer == 0 else 0.0
		Shapes.ring(self, Vector2(0, -0.17), 0.24 + more, 0.5 if layer == 0 else 0.45, ink)
		draw_rect(Rect2(-0.055 - more, 0.0, 0.11 + more * 2.0, 0.41 + more), ink)
		draw_rect(Rect2(0.0, 0.27 - more, 0.2 + more, 0.12 + more * 2.0), ink)
		draw_rect(Rect2(0.0, 0.11 - more, 0.15 + more, 0.09 + more * 2.0), ink)
	draw_set_transform(Vector2.ZERO)


func _draw_crate(at: Vector2, unit: float, angle: float) -> void:
	draw_set_transform(at, angle, Vector2(unit, unit))
	draw_rect(Rect2(-0.48, -0.48, 0.96, 0.96), Color.BLACK)
	draw_rect(Rect2(-0.45, -0.45, 0.9, 0.9), Color(0.74, 0.74, 0.74))
	draw_rect(Rect2(-0.32, -0.32, 0.64, 0.64), Color(0.3, 0.3, 0.3))
	draw_line(Vector2(-0.34, 0.34), Vector2(0.34, -0.34), Color(0.74, 0.74, 0.74), 0.13)
	for x: float in [-0.385, 0.385]:
		for y: float in [-0.385, 0.385]:
			Shapes.disc(self, Vector2(x, y), 0.035, Color.BLACK)
	draw_set_transform(Vector2.ZERO)


## Always the right way up. In the air its eyes are wide and its legs out.
func _draw_cat(at: Vector2, unit: float, flying: bool) -> void:
	draw_set_transform(at, 0.0, Vector2(unit, unit))
	Shapes.disc(self, Vector2(0, 0.0), 0.47, Color.BLACK)
	if flying:
		for x: float in [-1.0, 1.0]:
			draw_line(Vector2(x * 0.15, 0.2), Vector2(x * 0.36, 0.42), Color.WHITE, 0.12)
			draw_line(Vector2(x * 0.15, 0.1), Vector2(x * 0.43, 0.06), Color.WHITE, 0.12)
	else:
		draw_line(Vector2(0.2, 0.41), Vector2(0.42, 0.3), Color.WHITE, 0.1)
	Shapes.bar(self, Rect2(-0.25, 0.0, 0.5, 0.47), 0.2, Color.WHITE)
	Shapes.disc(self, Vector2(0, -0.12), 0.31, Color.BLACK)
	for x: float in [-1.0, 1.0]:
		Kit.three(self, Vector2(x * 0.27, -0.46), Vector2(x * 0.03, -0.34), Vector2(x * 0.27, -0.14), Color.WHITE)
	Shapes.disc(self, Vector2(0, -0.12), 0.27, Color.WHITE)
	for x: float in [-0.11, 0.11]:
		Shapes.disc(self, Vector2(x, -0.15), 0.075 if flying else 0.045, Color.BLACK)
	Kit.three(self, Vector2(-0.04, -0.06), Vector2(0.04, -0.06), Vector2(0, 0.0), Color.BLACK)
	draw_set_transform(Vector2.ZERO)
