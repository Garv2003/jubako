extends Node2D
## Screw Loose: take out screws until every plate has fallen. Each box takes
## three screws of its sign; what fits no box waits in the short spare row.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Signs := preload("res://shared/signs.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/screw_loose/logic.gd")
const Plates := preload("res://games/screw_loose/plates.gd")

const NONE := -1
const BACK := -2  # a hint to undo
const LONGEST := {"box": 0.42, "spare": 0.42, "close": 0.32, "come": 0.26, "hop": 0.24}
const TURN := 0.12  # seconds a screw turns before it flies
const WORDS := ["Tap the screws. A box takes three alike", "No box for it? It waits in the spare row", "Plates hide the screws below them", "One screw left: the plate swings down", "Small signs show which boxes come next"]

var level := 1
var board := {}
var state := {}
var won := false
var hinted := 0

var hud := Hud.new()

var _trail: Array = []
var _story: Array = []  # what is still to be shown
var _clock := 0.0
var _shown := {}  # the state as shown so far
var _swings := {}  # plate -> [angle it started off by, seconds]
var _falls: Array = []  # [plate, its last screw, seconds]
var _bump := {}  # box -> seconds since a screw came in
var _no := 0.0  # a plate that is in the way shakes
var _no_plate := NONE
var _hint := NONE
var _mind := {}  # a search that goes on
var _ending := 0.0
var _cursor := 0
var _show_cursor := false
var _time := 0.0

var _seen_room := Rect2()
var _rect := Rect2()
var _unit := 6.6
var _r := 26.0
var _boxes: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _box_size := Vector2(220, 96)
var _spares := PackedVector2Array()
var _next_at := Vector2.ZERO
var _moving := true
var _meshes := {}  # plate -> [last screw, plate, shadow]
var _screws: Array = []
var _hole: ArrayMesh
var _box: ArrayMesh
var _floor: ArrayMesh
var _ground := Node2D.new()
var _kit := Kit.new()


func _ready() -> void:
	Shapes.prepare(self)
	_ground.show_behind_parent = true
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	hud.setup(self, "screw_loose", "SCREW LOOSE", WORDS[0])
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("screw_loose") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	board = Logic.make(level)
	state = Logic.start(board)
	won = false
	hinted = 0
	_trail = []
	_kit.reset()
	_still()
	hud.title.text = "BOARD %d" % level
	hud.show_hint(WORDS[level - 1] if level <= WORDS.size() else "", 9999.0)
	_cursor = Logic.open_screws(board, 0)[0]
	_seen_room = Rect2()  # the spare row may have another length
	_count()
	refresh()


## Shows the board as it is, with nothing in the air.
func _still() -> void:
	_story = []
	_clock = 0.0
	_shown = Logic.copy(state)
	_swings = {}
	_falls = []
	_bump = {}
	_no = 0.0
	_no_plate = NONE
	_hint = NONE
	_mind = {}
	_moving = true


func _count() -> void:
	var left := 0
	for p: int in board.own.size():
		left += int(not Logic.holding(board, state.out, p).is_empty())
	hud.message.text = "All down!" if left == 0 else "1 plate left" if left == 1 else "%d plates left" % left


# --- Rules ----------------------------------------------------------------------

## Takes screw `i` out. False when it cannot be reached or has no place to go.
func take(i: int) -> bool:
	if won or i < 0 or state.out >> i & 1:
		return false
	if Logic.hidden(board, state.out) >> i & 1:
		_no_plate = _cover(i)
		_no = 0.3
		hud.play("hit", 0.9)
		hud.show_hint("A plate is in the way", 4.0)
		_moving = true
		return false
	var before := Logic.copy(state)
	var story := Logic.take(board, state, i)
	if story.is_empty():
		hud.play("bad", 1.2)
		hud.buzz(40)
		hud.show_hint("The spare row is full. Undo a few", 9999.0)
		return false
	_trail.append(before)
	_story.append_array(story)
	_hint = NONE
	_mind = {}
	_moving = true
	_count()
	if level > WORDS.size():
		hud.show_hint("", 0.0)
	if state.out == (1 << board.of.size()) - 1:
		won = true
		_ending = 0.5
		hud.show_hint("", 0.0)
	elif not Array(Logic.open_screws(board, state.out)).any(func(other: int) -> bool: return Logic.fits(board, state, other)):
		hud.show_hint("No screw has a place now. Undo a few", 9999.0)
	return true


## The front plate over a hidden screw.
func _cover(i: int) -> int:
	for p in range(board.own.size() - 1, -1, -1):
		var left := Logic.holding(board, state.out, p)
		if not left.is_empty() and board.hide[p][board.own[p].find(left[0]) + 1 if left.size() == 1 else 0] >> i & 1:
			return p
	return NONE


func undo() -> void:
	if won:
		return
	if _trail.is_empty():
		hud.play("tick", 0.7)
		return
	state = _trail.pop_back()
	_still()
	hud.play("whoosh", 1.2)
	hud.show_hint("", 0.0)
	_count()


func clear() -> void:
	if won or _trail.is_empty():
		return
	_trail.append(Logic.copy(state))
	state = Logic.start(board)
	_still()
	hud.play("whoosh", 0.8)
	hud.show_hint("", 0.0)
	_count()


## The first press shows what to do, the second does it.
func hint() -> void:
	if won or not _mind.is_empty():
		return
	if _hint == BACK:
		undo()
		return
	if _hint != NONE:
		take(_hint)
		return
	hinted += 1
	hud.play("tick", 1.3)
	_mind = Logic.thought(board, state)
	_ponder()


func _ponder() -> void:
	Logic.ponder(board, _mind)
	if not _mind.done and _mind.seen.size() < 6000:
		return
	_hint = BACK if _mind.path.is_empty() else _mind.path[0]
	_mind = {}
	_moving = true
	hud.show_hint("This will not work out. Hint again to undo" if _hint == BACK else "Take this one. Hint again to do it", 9999.0)


func rating() -> int:
	return 3 if hinted == 0 else 2 if hinted <= 2 else 1


func _finish() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "%d screws, and no hints" % board.of.size() if _kit.stars == 3 else "Three stars: no hints")


# --- What is shown --------------------------------------------------------------

func advance(delta: float) -> void:
	_time += delta
	if not _mind.is_empty():
		_ponder()
	if _hint >= 0 or _show_cursor:
		_moving = true
	if _no > 0.0:
		_no -= delta
		_moving = true
	for which: int in _bump.keys():
		_bump[which] += delta
		_moving = true
		if _bump[which] > 0.25:
			_bump.erase(which)
	for p: int in _swings.keys():
		_swings[p][1] += delta
		_moving = true
		if _swings[p][1] > 2.2:
			_swings.erase(p)
	for fall: Array in _falls.duplicate():
		fall[2] += delta
		_moving = true
		if fall[2] > 0.9:
			_falls.erase(fall)
	if not _story.is_empty():
		_moving = true
		var event: Array = _story[0]
		if _clock == 0.0:
			_begin(event)
		_clock += delta * (1.0 + 0.3 * (_story.size() - 1))  # quick taps are not kept waiting
		if _clock >= LONGEST[event[0]]:
			_story.pop_front()
			_clock = 0.0
			_land(event)
	elif won and _ending > 0.0:
		_ending -= delta
		if _ending <= 0.0:
			_kit.celebrate(rating())
	_kit.advance(delta)


func _begin(event: Array) -> void:
	match event[0]:
		"box", "spare":
			_shown.out |= 1 << event[1]
			_loosen(event[1])
			hud.play("tap", 1.3)
			hud.buzz(12)
		"close":
			hud.play("good", 1.1)
			hud.buzz(25)
			hud.burst(_boxes[event[1]], Ui.ACCENT, 12)
		"come":
			_shown.open[event[1]] = [event[2], 0]
		"hop":
			_shown.spare[event[1]] = NONE
			hud.play("tick", 1.3)


func _land(event: Array) -> void:
	match event[0]:
		"box", "hop":
			_shown.open[event[2]][1] += 1
			_bump[event[2]] = 0.0
			hud.play("tick", 1.0 + event[3] * 0.2)
		"spare":
			_shown.spare[event[2]] = board.signs[event[1]]
			hud.play("tick", 0.7)
		"close":
			_shown.open[event[1]] = [NONE, 0]


## The plate of a screw that came out falls, or swings round the last one.
func _loosen(i: int) -> void:
	var p: int = board.of[i]
	var left := Logic.holding(board, _shown.out, p)
	if left.is_empty():
		_swings.erase(p)
		_falls.append([p, i, 0.0])
		hud.play("whoosh", 0.8)
	elif left.size() == 1:
		var turn := Logic.pose(board, p, NONE).get_rotation() - Logic.pose(board, p, left[0]).get_rotation()
		_swings[p] = [wrapf(turn, -PI, PI), 0.0]


## How far plate `p` is off from where it will hang.
func _off(p: int) -> float:
	if not _swings.has(p):
		return 0.0
	var t: float = _swings[p][1]
	return _swings[p][0] * exp(-2.4 * t) * cos(t * 7.0)


func resumed() -> void:
	var was := _moving
	_place(_kit.place(hud.area()))
	_moving = was  # it is drawn again anyway


# --- Input ----------------------------------------------------------------------

## The screw a finger means: one that can be reached, or else a hidden one.
func _screw_at(point: Vector2) -> int:
	var can := Logic.open_screws(board, state.out)
	var best := NONE
	var least := maxf(_r * 1.8, 48.0)
	for i: int in board.of.size():
		if state.out >> i & 1:
			continue
		var far := _spot(i).distance_to(point) + (0.0 if can.has(i) else _r * 0.9)
		if far < least:
			least = far
			best = i
	return best


func _unhandled_input(event: InputEvent) -> void:
	if _kit.key(event) or won:
		return
	if event is InputEventScreenTouch:
		if not event.pressed:
			return
		_show_cursor = false
		_moving = true
		var i := _screw_at(event.position)
		if i != NONE:
			take(i)
		elif _rect.has_point(event.position):
			hud.play("tick", 0.7)
			hud.show_hint("Tap a screw to take it out", 4.0)
	elif event.is_action_pressed("ui_accept"):
		_show_cursor = true
		take(_cursor)
		if state.out >> _cursor & 1:
			_go(Vector2.ZERO)
	else:
		var way := Kit.way(event)
		if way != Vector2i.ZERO:
			_show_cursor = true
			_moving = true
			hud.play("tick", 1.0)
			_go(Vector2(way))


## The cursor goes to the nearest screw on that side, or to the nearest at all.
func _go(way: Vector2) -> void:
	var best := _cursor
	var least := INF
	for i in Logic.open_screws(board, state.out):
		var gap: Vector2 = board.spots[i] - board.spots[_cursor]
		var along := gap.dot(way)
		if i == _cursor or way != Vector2.ZERO and along < 1.0:
			continue
		var cost := gap.length() if way == Vector2.ZERO else along + 2.0 * absf(gap.dot(way.orthogonal()))
		if cost < least:
			least = cost
			best = i
	_cursor = best


# --- Places ---------------------------------------------------------------------

func refresh() -> void:
	var room := hud.area()
	if room != _seen_room:
		_seen_room = room
		_place(_kit.place(room))
	if _moving:
		_moving = false
		queue_redraw()


func _place(room: Rect2) -> void:
	var wide := minf(room.size.x, 760.0)
	var side := minf(wide, room.size.y - 212.0)
	_unit = side / Logic.SIDE
	_r = Logic.HEAD * _unit
	var top := room.position.y + maxf(0.0, (room.size.y - side - 212.0) * 0.5)
	var middle := room.get_center().x
	_rect = Rect2(middle - side / 2.0, top + 210.0, side, side)
	wide = maxf(side, minf(wide, 664.0))
	_box_size = Vector2(wide * 0.345, 96.0)
	for which in 2:
		_boxes[which] = Vector2(middle - wide / 2.0 + _box_size.x * (0.5 + which) + which * 12.0, top + 50.0)
	_next_at = Vector2(middle + wide / 2.0 - wide * 0.14, top + 50.0)
	_spares.clear()
	var gap := 2.0 * _r + 18.0
	for i: int in board.room:
		_spares.append(Vector2(middle + (i - (board.room - 1) / 2.0) * gap, top + 154.0))
	_meshes = {}
	_screws = range(Signs.COUNT).map(func(sign: int) -> ArrayMesh: return Plates.screw(sign, _r))
	_hole = Plates.hole(_r)
	_box = Plates.box(_box_size, _r)
	_floor = Plates.ground(board, _rect, _unit, _spares, _r)
	_ground.queue_redraw()
	_moving = true


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func _spot(i: int) -> Vector2:
	return _rect.position + board.spots[i] * _unit


func _socket(which: int, place: int) -> Vector2:
	return _boxes[which] + Vector2(Plates.place_in_box(place, _box_size), 0)


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	var can := Array(Logic.open_screws(board, state.out))
	var right := can.filter(func(i: int) -> bool: return board.signs[i] == state.open[0][0])
	return right.slice(0, 3).map(func(i: int) -> Vector2: return _spot(i))


# --- Drawing --------------------------------------------------------------------

func _draw_ground() -> void:
	if _floor != null:
		_ground.draw_mesh(_floor, null)


func _plate(p: int, last: int) -> Array:
	if not _meshes.has(p) or _meshes[p][0] != last:
		_meshes[p] = [last] + Plates.plate(board, p, last, _unit)
	return _meshes[p]


func _draw() -> void:
	if _screws.is_empty():
		return
	for p: int in board.plates.size():
		var left := Logic.holding(board, _shown.out, p)
		if not left.is_empty():
			_draw_plate(p, left)
	for fall: Array in _falls:
		_draw_fall(fall)
	_draw_boxes()
	for place: int in board.room:
		if _shown.spare[place] != NONE:
			draw_mesh(_screws[_shown.spare[place]], null, Transform2D(0.0, _spares[place]))
	if _hint >= 0:
		_ring(_spot(_hint), _r * (1.28 + 0.07 * sin(_time * 6.0)))
	if _show_cursor and not won:
		_ring(_spot(_cursor), _r * 1.3)
	if not _story.is_empty():
		_draw_flight(_story[0])


func _ring(at: Vector2, r: float) -> void:
	draw_arc(at, r, 0.0, TAU, 40, Color.BLACK, 12.0, true)
	draw_arc(at, r, 0.0, TAU, 40, Ui.ACCENT, 6.0, true)


func _draw_plate(p: int, left: PackedInt32Array) -> void:
	var last := left[0] if left.size() == 1 else NONE
	var made := _plate(p, last)
	var place := Transform2D(0.0, _rect.position)
	if last != NONE:
		var pivot: Vector2 = board.spots[last] * _unit
		place = Transform2D(0.0, _rect.position + pivot) * Transform2D(_off(p), Vector2.ZERO) * Transform2D(0.0, -pivot)
	if p == _no_plate and _no > 0.0:
		place.origin.x += sin(_no * 60.0) * 5.0
	draw_mesh(made[2], null, place.translated(Vector2(0.9, 1.7) * _unit))
	draw_mesh(made[1], null, place)
	_draw_holes(p, place, last)
	for i in left:
		draw_mesh(_screws[board.signs[i]], null, Transform2D(0.0, _spot(i)))


## Where screws were, the plate has a hole that swings with it.
func _draw_holes(p: int, place: Transform2D, last: int, all := false) -> void:
	var now := Logic.pose(board, p, last) * Logic.pose(board, p, NONE).affine_inverse()
	for i: int in board.own[p]:
		if all or _shown.out >> i & 1:
			draw_mesh(_hole, null, Transform2D(0.0, place * ((now * board.spots[i]) * _unit)))


func _draw_fall(fall: Array) -> void:
	var made := _plate(fall[0], fall[1])
	var t: float = fall[2]
	var pivot: Vector2 = board.spots[fall[1]] * _unit
	var turn := t * t * (1.6 if int(fall[0]) % 2 else -1.6)
	var place := Transform2D(0.0, _rect.position + pivot + Vector2(0, 2300.0 * t * t)) * Transform2D(turn, Vector2.ZERO) * Transform2D(0.0, -pivot)
	draw_mesh(made[2], null, place.translated(Vector2(1.5, 3.0) * _unit))
	draw_mesh(made[1], null, place)
	_draw_holes(fall[0], place, fall[1], true)


func _draw_boxes() -> void:
	var event: Array = _story[0] if not _story.is_empty() else [""]
	for which in 2:
		var size := 1.0
		if event[0] == "close" and event[1] == which:
			var t: float = _clock / LONGEST.close
			size = 1.0 + 0.12 * sin(minf(t * 2.0, 1.0) * PI) if t < 0.5 else 1.0 - ease((t - 0.5) * 2.0, 2.0)
		elif event[0] == "come" and event[1] == which:
			size = ease(_clock / LONGEST.come, 0.4)
		if _bump.has(which):
			size += 0.05 * sin(_bump[which] / 0.25 * PI)
		var sign: int = _shown.open[which][0]
		if sign == NONE or size < 0.03:
			continue
		var place := Transform2D(0.0, Vector2(size, size), 0.0, _boxes[which])
		draw_mesh(_box, null, place)
		for i in 3:
			var at: Vector2 = place * Vector2(Plates.place_in_box(i, _box_size), 0)
			if i < _shown.open[which][1]:
				draw_mesh(_screws[sign], null, Transform2D(0.0, Vector2(size, size), 0.0, at))
			else:
				Signs.draw(self, sign, at, _r * 0.56 * size, Ui.ACCENT)
		if event[0] == "close" and event[1] == which:
			draw_rect(Rect2(_boxes[which] - _box_size * size / 2.0, _box_size * size).grow(5.0), Ui.ACCENT, false, 7.0)
	# The two boxes that come next.
	var from: int = state.next
	var left: int = board.boxes.size() - from
	Kit.write(self, _next_at - Vector2(0, 32), "Next" if left > 0 else "Last ones", 28, Color(0.85, 0.85, 0.85))
	for i in mini(left, 2):
		var at := _next_at + Vector2((i - (mini(left, 2) - 1) / 2.0) * 78.0, 18.0)
		var size := 62.0 if i == 0 else 50.0
		var sign: int = board.boxes[from + i]
		Shapes.tile(self, at, size + 6.0, 0.24, Color(0.5, 0.5, 0.5))
		Shapes.tile(self, at, size, 0.22, Signs.PAPER[sign])
		Signs.draw(self, sign, at, size * 0.32, Signs.INK[sign])


## A screw turns, comes out towards us and flies to its place.
func _draw_flight(event: Array) -> void:
	var from: Vector2
	var to: Vector2
	var sign: int
	var wait := TURN
	match event[0]:
		"box":
			from = _spot(event[1])
			to = _socket(event[2], event[3])
			sign = board.signs[event[1]]
		"spare":
			from = _spot(event[1])
			to = _spares[event[2]]
			sign = board.signs[event[1]]
		"hop":
			from = _spares[event[1]]
			to = _socket(event[2], event[3])
			sign = _shown.open[event[2]][0]
			wait = 0.0
		_:
			return
	var t := clampf((_clock - wait) / (LONGEST[event[0]] - wait), 0.0, 1.0)
	var out := clampf(_clock / TURN, 0.0, 1.0) if wait > 0.0 else 1.0
	var size := 1.0 + 0.22 * out * (1.0 - t * t)
	var at := from.lerp(to, smoothstep(0.0, 1.0, t)) - Vector2(0, sin(t * PI) * 40.0)
	draw_mesh(_screws[sign], null, Transform2D(-out * (1.0 - t) * PI * 1.5, Vector2(size, size), 0.0, at))
