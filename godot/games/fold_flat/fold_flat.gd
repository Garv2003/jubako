extends Node2D
## Fold It Flat: fold a sheet of paper until it fills the outline. Drag a bit of
## paper to where it should land. When the shape is right it opens its eyes.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/fold_flat/logic.gd")

const HINT := "Drag the paper to fold it"
const TURNING := 0.36  # seconds a flap takes to turn over
const BACK := Color(0.52, 0.52, 0.52)

static var _list: PackedStringArray

var level := 1
var goal := PackedByteArray()
var way: Array = []  # sheets of one shortest way, the flat one first
var sheet := PackedByteArray()
var folds := 0
var par := 1
var won := false
var hinted := 0

var hud := Hud.new()

## What lies on each triangle of the table, lowest first: triangle of the sheet
## * 2 + 1 when it lies on its face.
var _layers: Array = []
var _trail: Array = []  # [sheet, layers]
var _open := PackedInt32Array()  # folds that can be made now
var _held := -1  # the fold under the finger
var _grip := Vector2.ZERO
var _finger := -1
var _key := -1  # place in _open while keys are used
var _shown := -1  # the fold a hint shows, -2 for unfold
var _flap := -1  # the fold that is turning over
var _flap_from: Array = []
var _paper: Array = []  # pictures, see _picture
var _stays: Array = []
var _goes: Array = []
var _lies: Array = []
var _time := 0.0
var _alive := -1.0  # seconds since it opened its eyes
var _rim: Array[PackedVector2Array] = []
var _face := Vector2.ZERO
var _face_size := 0.5
var _feet: Array[Vector2] = []
var _board := Rect2()
var _moving := true
var _table := Node2D.new()
var _kit := Kit.new()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/fold_flat/shapes.txt").replace("\r", "").split("\n", false)
	return _list


## The sheets of a shortest way for a level, from flat to the wanted shape.
static func shape(number: int) -> Array:
	var found := Kit.pick(number, list().size())
	var bits := list()[found[0]].split(" ")
	var sheets := [Logic.start()]
	for which in bits[1].split(","):
		sheets.append(Logic.fold(sheets[-1], int(which)))
	# The same shape is not always asked for the same way round.
	var how: int = (found[1] + number * 3) % 8 if number > 5 else 0
	return sheets.map(func(one: PackedByteArray) -> PackedByteArray: return Logic.turned(one, how))


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_table)
	_table.show_behind_parent = true
	_table.draw.connect(_draw_table)
	add_child(_table)
	hud.setup(self, "fold_flat", "FOLD IT FLAT", HINT)
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Unfold", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("fold_flat") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	way = shape(level)
	goal = way[-1]
	par = way.size() - 1
	sheet = Logic.start()
	_layers = []
	for i in Logic.COUNT:
		_layers.append([i * 2] if sheet[i] else [])
	_trail.clear()
	folds = 0
	won = false
	hinted = 0
	_held = -1
	_finger = -1
	_key = -1
	_flap = -1
	_alive = -1.0
	_rim = Logic.rim(goal)
	_place_face()
	_kit.reset()
	hud.title.text = "SHAPE %d" % level
	_changed()
	_table.queue_redraw()


func _changed() -> void:
	_open = Logic.folds(sheet)
	_paper = _picture(_layers)
	if _flap >= 0:
		_picture_flap()
	_shown = -1
	_moving = true
	hud.message.text = "%d fold%s" % [folds, "" if folds == 1 else "s"]
	hud.show_hint(HINT if level <= 2 and folds == 0 else "Three stars: %d fold%s" % [par, "" if par == 1 else "s"], 9999.0)


## The widest spot of the shape is the face, and the feet stand under it.
func _place_face() -> void:
	var edges := []
	for loop in _rim:
		for i in loop.size():
			edges.append([loop[i - 1], loop[i]])
	_face_size = 0.0
	for y in range(1, Logic.WIDE * 4):
		for x in range(1, Logic.WIDE * 4):
			var at := Vector2(x, y) / 4.0
			if not _covers(at):
				continue
			var room := 9.0
			for pair: Array in edges:
				room = minf(room, Geometry2D.get_closest_point_to_segment(at, pair[0], pair[1]).distance_to(at))
			# Between equal places the upper one is a better head.
			if room - y * 0.004 > _face_size:
				_face_size = room - y * 0.004
				_face = at
	_face_size = clampf(_face_size, 0.3, 0.75)
	var low := 0.0
	for loop in _rim:
		for point in loop:
			low = maxf(low, point.y)
	var left := 9.0
	var right := 0.0
	for loop in _rim:
		for point in loop:
			if point.y > low - 0.01:
				left = minf(left, point.x)
				right = maxf(right, point.x)
	_feet = [Vector2(lerpf(left, right, 0.25), low), Vector2(lerpf(left, right, 0.75), low)]
	if right - left < 0.3:
		_feet = [Vector2(left - 0.12, low - 0.12), Vector2(left + 0.12, low - 0.12)]


func _covers(at: Vector2) -> bool:
	for loop in _rim:
		if Geometry2D.is_point_in_polygon(at, loop):
			return true
	return false


# --- Moves ---

func fold(which: int) -> void:
	if won or not which in _open:
		return
	_trail.append([sheet, _layers])
	_flap_from = _layers
	_layers = turn_over(_layers, which)
	sheet = Logic.fold(sheet, which)
	folds += 1
	_flap = which
	_time = 0.0
	_held = -1
	_key = -1
	won = sheet == goal
	hud.play("whoosh", 1.0 + folds * 0.05)
	hud.buzz()
	_changed()


## All layers on one side go over to the other, the top one first.
static func turn_over(layers: Array, which: int) -> Array:
	var crease: Dictionary = Logic.creases()[which >> 1]
	var after := []
	after.resize(Logic.COUNT)
	for i in Logic.COUNT:
		after[i] = [] if crease.side[i] == which & 1 else layers[i].duplicate()
	for i in Logic.COUNT:
		if crease.side[i] == which & 1 and not layers[i].is_empty():
			var pile: Array = layers[i].duplicate()
			pile.reverse()
			for layer: int in pile:
				after[crease.to[i]].append(layer ^ 1)
	return after


func undo() -> void:
	if won or _trail.is_empty():
		return
	var kept: Array = _trail.pop_back()
	sheet = kept[0]
	_layers = kept[1]
	folds -= 1
	_flap = -1
	_held = -1
	_key = -1
	hud.play("tick", 0.7)
	_changed()


func clear() -> void:
	if won or _trail.is_empty():
		return
	sheet = _trail[0][0]
	_layers = _trail[0][1]
	_trail.clear()
	folds = 0
	_flap = -1
	_held = -1
	_key = -1
	hud.play("whoosh", 0.7)
	_changed()


## The first press shows the next fold, the second makes it.
func hint() -> void:
	if won:
		return
	_held = -1
	_key = -1
	if _shown >= 0:
		fold(_shown)
		return
	if _shown == -2:
		undo()
		return
	hinted += 1
	_shown = -2
	var on := way.find(sheet)
	if on >= 0:
		for which in _open:
			if Logic.fold(sheet, which) == way[on + 1]:
				_shown = which
				break
	else:
		var found := Logic.search(sheet, goal, 2)
		if found >= 0:
			_shown = found
	hud.play("tick", 1.3)
	hud.show_hint("Fold it over this line" if _shown >= 0 else "Unfold once and try another way", 9999.0)
	_moving = true


func rating() -> int:
	return 3 if hinted == 0 and folds <= par else 2 if hinted <= 1 and folds <= par + 2 else 1


func _finish() -> void:
	var detail := "%d fold%s" % [folds, "" if folds == 1 else "s"]
	if _kit.stars < 3:
		detail += ". Three stars: %d, no hints" % par
	hud.cleared(level, Kit.verdict(_kit.stars), detail)


func advance(delta: float) -> void:
	if _flap >= 0:
		_time += delta
		_moving = true
		if _time >= TURNING:
			_flap = -1
			hud.play("tap", 0.9)
			if won:
				_alive = 0.0
				_paper = _picture(_layers)
				hud.message.text = "Hello!"
				hud.show_hint("", 0.0)
				hud.burst(_board.position + _face * _board.size.x / Logic.WIDE, Ui.ACCENT, 18)
				_kit.celebrate(rating())
	if _alive >= 0.0 and _alive < 1.6:
		_alive += delta
		_moving = true
	_kit.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var space := _kit.place(hud.area())
	var side := minf(space.size.x, space.size.y)
	var rect := Rect2(space.get_center() - Vector2(side, side) / 2.0, Vector2(side, side))
	if rect != _board:
		_board = rect
		_moving = true
		_table.queue_redraw()
	if _moving:
		_moving = false
		queue_redraw()


## From the screen to squares of the table.
func to_table(point: Vector2) -> Vector2:
	return (point - _board.position) / _board.size.x * Logic.WIDE


func to_screen(at: Vector2) -> Vector2:
	return _board.position + at * _board.size.x / Logic.WIDE


## The triangle at a point of the table, or -1.
static func triangle_at(at: Vector2) -> int:
	var cell := Vector2i(at.floor())
	if cell.x < 0 or cell.y < 0 or cell.x >= Logic.WIDE or cell.y >= Logic.WIDE:
		return -1
	var off := at - Vector2(cell) - Vector2(0.5, 0.5)
	var q := (2 if off.y > 0.0 else 0) if absf(off.y) > absf(off.x) else (1 if off.x > 0.0 else 3)
	return (cell.y * Logic.WIDE + cell.x) * 4 + q


## Where a point lands when it is folded over a crease.
static func over(at: Vector2, which: int) -> Vector2:
	var crease: Dictionary = Logic.creases()[which >> 1]
	var out: Vector2 = crease.way.normalized().orthogonal()
	return at - out * (at - crease.at).dot(out) * 2.0


## The fold that brings the held bit of paper nearest to `to`, or -1.
func aim(from: Vector2, to: Vector2) -> int:
	if from.distance_to(to) < 0.4:
		return -1
	var best := -1
	var near := from.distance_to(to) * 0.75
	for which in _open:
		var crease: Dictionary = Logic.creases()[which >> 1]
		if int(crease.way.cross(from - crease.at) > 0.0) != which & 1:
			continue
		var off := over(from, which).distance_to(to)
		if off < near:
			near = off
			best = which
	return best


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1 and not won:
			_key = -1
			_moving = true
			var at := to_table(event.position)
			# A finger just beside the paper means its rim.
			for near: float in [0.0, 0.25, 0.5]:
				for turn in 8:
					var spot := at + Vector2.from_angle(turn * TAU / 8.0) * near
					var i := triangle_at(spot)
					if _finger == -1 and i >= 0 and sheet[i]:
						_finger = event.index
						_grip = spot
			if _finger != -1:
				hud.play("tap", 1.2)
		elif not event.pressed and event.index == _finger:
			_finger = -1
			_moving = true
			if _held >= 0:
				fold(_held)
			_held = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		var found := aim(_grip, to_table(event.position))
		if found != _held:
			_held = found
			_moving = true
			if found >= 0:
				hud.play("tick", 1.3)
	elif _kit.key(event):
		pass
	elif won or _finger != -1:
		pass
	elif event.is_action_pressed("ui_accept"):
		if _key >= 0:
			fold(_open[_key])
		else:
			_choose(Vector2i.ZERO)
	else:
		var by := Kit.way(event)
		if by != Vector2i.ZERO:
			_choose(by)


## Keys walk through the folds: left and right to the next, up and down to the
## next kind of crease.
func _choose(by: Vector2i) -> void:
	_moving = true
	hud.play("tick", 1.2)
	if _key < 0:
		_key = _open.size() / 2 if by == Vector2i.ZERO else 0
	elif by.x != 0:
		_key = posmod(_key + by.x, _open.size())
	else:
		var slope: Vector2 = Logic.creases()[_open[_key] >> 1].way
		for i in _open.size():
			_key = posmod(_key + by.y, _open.size())
			if Logic.creases()[_open[_key] >> 1].way != slope:
				break
	_held = _open[_key]


# --- Drawing ---

func _draw_table() -> void:
	var unit := _board.size.x / Logic.WIDE
	Shapes.bar(_table, _board, 26.0, Color(0.1, 0.1, 0.1))
	for i in Logic.COUNT:
		if goal[i]:
			var at := Logic.points(i)
			Kit.three(_table, to_screen(at[0]), to_screen(at[1]), to_screen(at[2]), Color(0.3, 0.3, 0.3))
	for y in range(1, Logic.WIDE):
		for x in range(1, Logic.WIDE):
			Shapes.disc(_table, _board.position + Vector2(x, y) * unit, 3.0, Color(0.34, 0.34, 0.34))


func _draw() -> void:
	var unit := _board.size.x / Logic.WIDE
	var hop := 0.0
	if _alive >= 0.0:
		hop = absf(sin(minf(_alive, 1.2) / 0.4 * PI)) * 0.22 * maxf(0.0, 1.0 - _alive / 1.3)
	draw_set_transform(_board.position - Vector2(0, hop * unit), 0.0, Vector2(unit, unit))
	if _alive >= 0.0:
		for i in 2:
			var foot: Vector2 = _feet[i]
			draw_line(foot, foot + Vector2(0, 0.32 + hop * 0.5), Color.WHITE, 0.09)
			draw_line(foot + Vector2(-0.02, 0.3 + hop * 0.5), foot + Vector2(0.17 if i else -0.17, 0.3 + hop * 0.5), Color.WHITE, 0.09)
	if _flap >= 0:
		# The flap squeezes to a line and opens again on the far side.
		var squeeze := cos(clampf(_time / TURNING, 0.0, 1.0) * PI)
		_put(_stays)
		var crease: Dictionary = Logic.creases()[_flap >> 1]
		var out: Vector2 = crease.way.normalized().orthogonal()
		var to_line := Transform2D(Vector2.RIGHT + out * out.x * (absf(squeeze) - 1.0), Vector2.DOWN + out * out.y * (absf(squeeze) - 1.0), Vector2.ZERO)
		to_line.origin = crease.at - to_line.basis_xform(crease.at)
		draw_set_transform_matrix(Transform2D(Vector2(unit, 0), Vector2(0, unit), _board.position) * to_line)
		_put(_goes if squeeze > 0.0 else _lies)
		draw_set_transform(_board.position, 0.0, Vector2(unit, unit))
	else:
		_put(_paper)
	if _alive < 0.0:
		for loop in _rim:
			var line := loop.duplicate()
			line.append(loop[0])
			line.append(loop[1])
			draw_polyline(line, Color.BLACK, 0.17)
			draw_polyline(line, Color.WHITE, 0.07)
	else:
		draw_set_transform(Vector2.ZERO)
		Kit.face(self, to_screen(_face) - Vector2(0, hop * unit), _face_size * unit, 1.0, Color.BLACK)
	var ghost := _shown if _shown >= 0 else _held
	if ghost >= 0:
		_draw_plan(ghost)


func _put(picture: Array) -> void:
	if not picture[0].is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), picture[0], picture[1], picture[2])
	if not picture[3].is_empty():
		draw_multiline(picture[3], Color.BLACK, 0.045)


## Three pictures for a flap that turns over: what stays, what goes, and how
## that lies on the far side.
func _picture_flap() -> void:
	var side: PackedByteArray = Logic.creases()[_flap >> 1].side
	var stays := []
	var goes := []
	var lies := []
	for i in Logic.COUNT:
		var moves: bool = side[i] == _flap & 1
		stays.append([] if moves else _flap_from[i])
		goes.append(_flap_from[i] if moves else [])
		lies.append([] if moves else _layers[i].slice(_flap_from[i].size()))
	_stays = _picture(stays)
	_goes = _picture(goes)
	_lies = _picture(lies)


## The top layers as [indices, points, colours, lines], worked out once.
func _picture(layers: Array) -> Array:
	var indices := PackedInt32Array()
	var points := PackedVector2Array()
	var inks := PackedColorArray()
	var lines := PackedVector2Array()
	var dots := PackedVector2Array()
	for i in Logic.COUNT:
		if layers[i].is_empty():
			continue
		var top: int = layers[i][-1]
		var at := Logic.points(i)
		var ink := Ui.ACCENT if _alive >= 0.0 else BACK if top & 1 else Color.WHITE
		points.append_array(at)
		inks.append_array([ink, ink, ink])
		if not top & 1 and _alive < 0.0:
			dots.append((at[0] + at[1] + at[2]) / 3.0)
		for k in 3:
			var other := Logic.beside(i, k)
			var bare: bool = other < 0 or layers[other].is_empty()
			if bare or (other > i and not _joined(top, layers[other][-1])):
				lines.append(at[k])
				lines.append(at[(k + 1) % 3])
	# The good side is printed: four dots in every square.
	var grey := Color(0.74, 0.74, 0.74)
	for at in dots:
		for turn: Vector2 in [Vector2(0.06, 0), Vector2(0, 0.06)]:
			points.append_array([at - turn, at + turn, at + turn.orthogonal()] if turn.x > 0.0 else [at - turn.orthogonal(), at + turn.orthogonal(), at + turn])
			inks.append_array([grey, grey, grey])
	for i in points.size():
		indices.append(i)
	return [indices, points, inks, lines]


## Whether two bits of paper that lie side by side were side by side before.
static func _joined(a: int, b: int) -> bool:
	if (a ^ b) & 1:
		return false
	for k in 3:
		if Logic.beside(a >> 1, k) == b >> 1:
			return true
	return false


## The crease, what will be turned over and where it will lie.
func _draw_plan(which: int) -> void:
	var crease: Dictionary = Logic.creases()[which >> 1]
	var middle := Vector2.ZERO
	var count := 0
	for i in Logic.COUNT:
		if sheet[i] and crease.side[i] == which & 1:
			var to := Logic.points(crease.to[i])
			Kit.three(self, to[0], to[1], to[2], Color(Ui.ACCENT, 0.6))
			middle += Logic.points(i)[2]
			count += 1
	var way_on: Vector2 = crease.way
	var end: Vector2 = crease.at
	while end + way_on == (end + way_on).clamp(Vector2.ZERO, Vector2(Logic.WIDE, Logic.WIDE)):
		end += way_on
	draw_line(crease.at, end, Color.BLACK, 0.13)
	draw_dashed_line(crease.at, end, Ui.ACCENT, 0.07, 0.16)
	middle /= count
	var to := over(middle, which)
	var on := (to - middle).normalized()
	draw_line(middle, to - on * 0.15, Color.BLACK, 0.18)
	Kit.three(self, to + on * 0.18, to + (on.orthogonal() - on) * 0.26, to - (on.orthogonal() + on) * 0.26, Color.BLACK)
	draw_line(middle, to - on * 0.15, Ui.ACCENT, 0.09)
	Kit.three(self, to + on * 0.1, to + (on.orthogonal() - on) * 0.18, to - (on.orthogonal() + on) * 0.18, Ui.ACCENT)
