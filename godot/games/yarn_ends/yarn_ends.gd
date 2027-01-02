extends Node2D
## Yarn Ends: a knitted picture of threads that lie over each other. Pull one
## that nothing lies on: it comes undone stitch by stitch and winds onto the
## spool with its sign. A spool takes three. What fits no spool waits below.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Signs := preload("res://shared/signs.gd")
const Kit := preload("res://shared/level_kit.gd")
const Save := preload("res://shared/save.gd")
const Weave := preload("res://games/yarn_ends/weave.gd")
const Wool := preload("res://games/yarn_ends/wool.gd")

const ID := "yarn_ends"
const PULL := 0.8  # seconds a long thread takes
const PACE := 26.0  # stitches a second at least
const HOP := 0.34
const LEAVE := 0.5  # a full spool goes, then the next comes
const COME := 0.3
const TUG := 0.45
const NONE := -1

var level := 1
var made := {}
var state := {}  # the truth; what is seen runs after it
var won := false
var hints := 0

var hud := Hud.new()

var _trail: Array = []
var _acts: Array = []  # [thread, stitches undone, seat or NONE, spool or NONE, seconds]
var _hops: Array = []  # [thread, seat, spool, seconds]
var _seats := PackedInt32Array()  # the thread waiting in each place, as seen
var _ready_seats := {}  # threads that have arrived there
var _wound := PackedFloat32Array()  # wool on each spool, as seen
var _shown := PackedInt32Array()  # the spool in each place, as seen
var _ages := PackedFloat32Array()  # below 0 while it comes, above 0 while it goes
var _tug := 0.0
var _tugged := NONE
var _over := PackedInt32Array()  # the threads that lie on the tugged one
var _marked := NONE  # by a hint
var _marked_for := 0.0
var _finger := -1
var _held := NONE
var _cursor := NONE
var _show_cursor := false
var _ending := false
var _time := 0.0
var _turn := 0.0
var _places: Array[PackedVector2Array] = []  # stitches of each thread, in cells
var _edge := PackedVector2Array()  # the outline of the picture, in pairs
var _seen := Rect2()
var _board := Rect2()
var _unit := 50.0
var _spools := Rect2()
var _pegs := Rect2()
var _moving := true
var _kit := Kit.new()
var _ground := Node2D.new()
var _cloth := Node2D.new()  # threads at rest: drawn again only when one goes


func _ready() -> void:
	Wool.prepare()
	for canvas: Node2D in [_ground, _cloth]:
		Shapes.prepare(canvas)
		canvas.show_behind_parent = true
		add_child(canvas)
	Shapes.prepare(self)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_ground.draw.connect(_draw_ground)
	_cloth.draw.connect(_draw_cloth)
	hud.setup(self, ID, "YARN ENDS", "Tap a thread to pull it")
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", restart, KEY_R]])
	_kit.finished.connect(_done)
	add_child(_kit)
	deal(Save.best(ID) + 1)
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	made = Weave.make(level)
	state = Weave.begin(made)
	won = false
	hints = 0
	_ending = false
	_trail.clear()
	_kit.reset()
	_build()
	_snap()
	for i in _ages.size():
		_ages[i] = -COME - i * 0.15
	hud.message.text = "Picture %d" % level
	hud.show_hint(_words(), 999.0)


func _words() -> String:
	match level:
		1:
			return "Tap a thread to pull it"
		2:
			return "Pull what lies on top first"
		3:
			return "No spool for it yet? It waits on a peg"
		4:
			return "Full pegs block you. Undo is free"
	return ""


## What is drawn of the threads, made once for a level.
func _build() -> void:
	_places.clear()
	var sheets: Array[Dictionary] = []
	for i in made.paths.size():
		_places.append(Wool.stitches(made.paths[i], Weave.WIDE))
		sheets.append(Wool.sheet(_places[i], made.kinds[i]))
	_cloth.set_meta("sheets", sheets)  # not a variable, as it need not be kept
	_edge.clear()
	var rows: Array = Weave.PICTURES[Weave.picture(level)]
	var full := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < Weave.WIDE and y < Weave.HIGH and rows[y + 1][x] == "X"
	for y in Weave.HIGH:
		for x in Weave.WIDE:
			if full.call(x, y):
				for side: Array in [[0, -1, 0, 0, 1, 0], [0, 1, 0, 1, 1, 1], [-1, 0, 0, 0, 0, 1], [1, 0, 1, 0, 1, 1]]:
					if not full.call(x + side[0], y + side[1]):
						_edge.append_array([Vector2(x + side[2], y + side[3]), Vector2(x + side[4], y + side[5])])
	_ground.queue_redraw()


## Shows the truth at once, without anything on its way.
func _snap() -> void:
	_acts.clear()
	_hops.clear()
	_ready_seats.clear()
	_seats.resize(made.room)
	_seats.fill(NONE)
	for i in state.waiting.size():
		_seats[i] = state.waiting[i]
		_ready_seats[state.waiting[i]] = true
	_wound.resize(made.queue.size())
	for i in _wound.size():
		_wound[i] = state.got[i]
	_shown = state.slots.duplicate()
	_ages.resize(_shown.size())
	_ages.fill(0.0)
	_tug = 0.0
	_tugged = NONE
	_marked = NONE
	_held = NONE
	_finger = -1
	_redraw()


func _redraw() -> void:
	_moving = true
	_cloth.queue_redraw()


# --- Rules ----------------------------------------------------------------------

## Pulls a thread. False if it cannot come.
func pull(thread: int) -> bool:
	if won or thread < 0 or state.gone.has(thread):
		return false
	if not Weave.is_free(made, state.gone, thread):
		_refuse(thread, "Another thread lies over it")
		_over = PackedInt32Array()
		for other: int in made.over[thread]:
			if not state.gone.has(other):
				_over.append(other)
		return false
	if not Weave.can_pull(made, state, thread):
		_refuse(thread, "All pegs are full. Undo, or pull another")
		return false
	_trail.append(Weave.copy(state))
	var before: PackedInt32Array = state.waiting
	before = before.duplicate()
	Weave.pull(made, state, thread)
	_marked = NONE
	var spool: int = state.home[thread]
	if spool < 0:
		_acts.append([thread, 0.0, _seat_for(thread), NONE, 0.0])
		hud.play("tap", 0.8)
		if state.waiting.size() == made.room and _stuck():
			hud.show_hint("All pegs are full. Take a step back with Undo", 999.0)
		elif level == 3:
			hud.show_hint("It waits until its spool comes", 5.0)
	else:
		_acts.append([thread, 0.0, NONE, spool, 0.0])
		hud.play("tap", 1.0 + state.got[spool] * 0.12)
		if level > 1:
			hud.show_hint("", 0.0)
	for other: int in before:
		if not state.waiting.has(other):
			_hops.append([other, _seats.find(other), state.home[other], 0.0])
	hud.buzz(12)
	if state.gone.size() == made.paths.size():
		won = true
		hud.show_hint("", 0.0)
	_redraw()
	return true


func _stuck() -> bool:
	for i in made.paths.size():
		if Weave.can_pull(made, state, i):
			return false
	return true


func _refuse(thread: int, why: String) -> void:
	_tugged = thread
	_tug = TUG
	_over = PackedInt32Array()
	hud.play("hit", 0.8)
	hud.buzz(20)
	hud.show_hint(why, 4.0)
	_moving = true
	_cloth.queue_redraw()


func _seat_for(thread: int) -> int:
	var at := _seats.find(NONE)
	if at < 0:  # one that is about to move on
		for hop: Array in _hops:
			at = hop[1]
	at = maxi(at, 0)
	_seats[at] = thread
	return at


func undo() -> void:
	if won:
		return
	if _trail.is_empty():
		hud.play("tick", 0.7)
		return
	state = _trail.pop_back()
	hud.play("tick", 0.8)
	hud.show_hint("", 0.0)
	_snap()


## Pulls a thread that leads on. When nothing does, it goes back first.
func hint() -> void:
	if won:
		return
	hints += 1
	var way := Weave.way_out(made, state)
	if way.is_empty():
		var steps := 0
		while way.is_empty() and not _trail.is_empty():
			state = _trail.pop_back()
			steps += 1
			way = Weave.way_out(made, state)
		_snap()
		hud.play("tick", 0.8)
		hud.show_hint("That was a dead end. Went back %d" % steps, 5.0)
	else:
		pull(way[0])
		hud.show_hint("This one leads on", 3.0)
		return
	_marked = way[0] if not way.is_empty() else NONE
	_marked_for = 6.0


func advance(delta: float) -> void:
	_time += delta
	_kit.advance(delta)
	if _tug > 0.0:
		_moving = true
		_tug = maxf(0.0, _tug - delta)
		if _tug == 0.0:
			_tugged = NONE
			_cloth.queue_redraw()
	if _marked != NONE:
		_moving = true
		_marked_for -= delta
		if _marked_for <= 0.0:
			_marked = NONE
	if not _acts.is_empty() or not _hops.is_empty():
		_moving = true
		_turn += delta * 1.4
	_advance_threads(delta)
	_advance_spools(delta)
	if won and not _ending and _acts.is_empty() and _hops.is_empty() and _shown.count(NONE) == _shown.size():
		_ending = true
		_ground.queue_redraw()
		_kit.celebrate(maxi(1, 3 - hints))
		hud.burst(_board.get_center(), Ui.ACCENT, 30)


func _advance_threads(delta: float) -> void:
	for i in range(_acts.size() - 1, -1, -1):
		var act: Array = _acts[i]
		if act[3] != NONE and not _stands(act[3]):
			continue  # its spool is still on the way
		var count: int = _places[act[0]].size()
		var before: float = act[1]
		act[4] += delta
		# It starts slowly and then runs.
		var pace := maxf(PACE, count / PULL) * clampf(act[4] / 0.12, 0.25, 1.0)
		act[1] = minf(count, before + pace * delta)
		if act[3] != NONE:
			_wound[act[3]] += (act[1] - before) / count
		if int(act[1] / 3.0) > int(before / 3.0):
			hud.play("tick", 0.8 + 0.6 * act[1] / count)
		if act[1] >= count:
			if act[3] == NONE:
				_ready_seats[act[0]] = true
			else:
				_arrived(act[3])
			_acts.remove_at(i)
	for i in range(_hops.size() - 1, -1, -1):
		var hop: Array = _hops[i]
		if not _ready_seats.has(hop[0]) or hop[3] == 0.0 and not _stands(hop[2]):
			continue
		hop[3] += delta
		if hop[3] >= HOP:
			if _seats[hop[1]] == hop[0]:
				_seats[hop[1]] = NONE
			_wound[hop[2]] += 1.0
			_arrived(hop[2])
			_hops.remove_at(i)


func _arrived(spool: int) -> void:
	var at := _shown.find(spool)
	var full := roundi(_wound[spool]) >= Weave.PER
	if full and not _acts.any(func(act: Array) -> bool: return act[3] == spool and act[1] < _places[act[0]].size()):
		_wound[spool] = Weave.PER
		_ages[at] = 0.001
		hud.play("good", 1.0 + 0.1 * mini(spool, 8))
		hud.buzz(25)
		hud.burst(_spool_at(at), Ui.ACCENT, 14)
	elif _acts.size() < 2:
		_wound[spool] = roundf(_wound[spool])
		hud.play("tap", 1.3)


## The spool is in its place and can take wool.
func _stands(spool: int) -> bool:
	var at := _shown.find(spool)
	return at >= 0 and _ages[at] == 0.0


func _advance_spools(delta: float) -> void:
	for i in _shown.size():
		if _shown[i] == NONE or _ages[i] == 0.0:
			continue
		_moving = true
		if _ages[i] < 0.0:
			_ages[i] = minf(0.0, _ages[i] + delta)
			continue
		_ages[i] += delta
		if _ages[i] >= LEAVE:
			_shown[i] = _following(i, _shown[i])
			_ages[i] = -COME if _shown[i] != NONE else 0.0
			if _shown[i] != NONE:
				hud.play("whoosh", 1.2)


## The spool that came to this place after another one.
func _following(place: int, spool: int) -> int:
	var came: PackedInt32Array = state.came
	var found := false
	for i in range(0, came.size(), 2):
		if came[i] == place:
			if found:
				return came[i + 1]
			found = came[i + 1] == spool
	return NONE


func _done() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "The %s is all wound up%s" % [Weave.PICTURES[Weave.picture(level)][0].to_lower(), "" if hints == 0 else ". %d hint%s" % [hints, "" if hints == 1 else "s"]])


# --- Input ----------------------------------------------------------------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _finger >= 0:  # no finger stays on the glass
		_finger = -1
		_held = NONE
		_moving = true


func resumed() -> void:
	_finger = -1
	_held = NONE
	_build()
	_redraw()


## The thread under a finger: the top one there, or an end close by.
func _thread_at(at: Vector2) -> int:
	var cell := ((at - _board.position) / _unit)
	var x := int(floorf(cell.x))
	var y := int(floorf(cell.y))
	if x >= 0 and y >= 0 and x < Weave.WIDE and y < Weave.HIGH:
		for i in range(made.paths.size() - 1, -1, -1):
			if not state.gone.has(i) and made.paths[i].has(y * Weave.WIDE + x):
				return i
	var best := NONE
	var least := 1.1
	for i in made.paths.size():
		if not state.gone.has(i) and Weave.is_free(made, state.gone, i):
			for place in _places[i]:
				if place.distance_to(cell) < least:
					least = place.distance_to(cell)
					best = i
	return best


func _unhandled_input(event: InputEvent) -> void:
	if _kit.key(event):
		return
	if event is InputEventScreenTouch:
		_show_cursor = false
		if event.pressed:
			if _finger < 0 and not won:
				_held = _thread_at(event.position)
				if _held != NONE:
					_finger = event.index
				_moving = true
		elif event.index == _finger:
			# Tapped, or dragged away by its end: both pull.
			var thread := _held
			_finger = -1
			_held = NONE
			_moving = true
			pull(thread)
		return
	if won or _finger >= 0:
		return
	if event.is_action_pressed("ui_accept"):
		_find_cursor()
		if _show_cursor:
			pull(_cursor)
			_find_cursor()
		_show_cursor = true
		_moving = true
		return
	var way := Kit.way(event)
	if way != Vector2i.ZERO:
		_find_cursor()
		if _show_cursor:
			_go(Vector2(way))
		_show_cursor = true
		_moving = true
		hud.play("tick", 1.0)


## The cursor is always on a thread that can be seen whole.
func _find_cursor() -> void:
	if _cursor >= 0 and _cursor < made.paths.size() and Weave.is_free(made, state.gone, _cursor):
		return
	var from := _places[_cursor][0] if _cursor >= 0 and _cursor < _places.size() else Vector2(6, 5)
	_cursor = NONE
	var least := INF
	for i in made.paths.size():
		if Weave.is_free(made, state.gone, i) and _places[i][0].distance_to(from) < least:
			least = _places[i][0].distance_to(from)
			_cursor = i


func _go(way: Vector2) -> void:
	if _cursor == NONE:
		return
	var here := _places[_cursor][0]
	var least := INF
	var best := _cursor
	for i in made.paths.size():
		if i == _cursor or not Weave.is_free(made, state.gone, i):
			continue
		var gap := _places[i][0] - here
		var along := gap.dot(way)
		if along < 0.3:
			continue
		var cost := along + 2.0 * absf(gap.dot(way.orthogonal()))
		if cost < least:
			least = cost
			best = i
	_cursor = best


# --- Drawing --------------------------------------------------------------------

func refresh() -> void:
	var room := hud.area()
	if room != _seen:
		_seen = room
		room = _kit.place(room)
		var tall := clampf(room.size.y * 0.235, 170.0, 240.0)
		var low := clampf(room.size.y * 0.115, 92.0, 124.0)
		_unit = minf(room.size.x / (Weave.WIDE + 0.5), (room.size.y - tall - low - 20.0) / (Weave.HIGH + 0.5))
		var size := Vector2(Weave.WIDE, Weave.HIGH) * _unit
		var spare := room.size.y - tall - low - size.y - _unit * 0.5
		_spools = Rect2(room.position, Vector2(room.size.x, tall))
		_board = Rect2(Vector2(room.get_center().x - size.x / 2.0, _spools.end.y + spare * 0.45 + _unit * 0.25), size)
		_pegs = Rect2(room.position.x, room.end.y - low, room.size.x, low)
		_ground.queue_redraw()
		_redraw()
	if _moving:
		_moving = false
		queue_redraw()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func _tall() -> float:
	return _spools.size.y * 0.72


func _spool_at(place: int) -> Vector2:
	var wide := minf(_spools.size.x, 700.0)
	return Vector2(_spools.get_center().x + wide * (-0.30 + 0.34 * place), _spools.get_center().y - _spools.size.y * 0.07)


func _seat_at(seat: int) -> Vector2:
	var step := minf(118.0, _pegs.size.x / made.room)
	return _pegs.get_center() + Vector2((seat - (made.room - 1) / 2.0) * step, -4.0)


func _spot(at: Vector2) -> Vector2:
	return _board.position + at * _unit


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	var way := Weave.way_out(made, state)
	if way.is_empty():
		return []
	return [_spot(_places[way[0]][0])]


func _grey(tone: float) -> Color:
	return Color(tone, tone, tone)


func _draw_ground() -> void:
	# A piece of dark linen in a wooden frame.
	var frame := _board.grow(_unit * 0.25 + 12.0)
	Shapes.bar(_ground, Rect2(frame.position + Vector2(5, 9), frame.size), 22.0, Color(0, 0, 0, 0.55))
	Shapes.bar(_ground, frame, 22.0, _grey(0.20))
	Shapes.bar(_ground, Rect2(frame.position, frame.size - Vector2(3, 4)), 22.0, _grey(0.42))
	Shapes.bar(_ground, frame.grow(-3.0), 20.0, _grey(0.30))
	var linen := frame.grow(-11.0)
	Shapes.bar(_ground, linen, 14.0, _grey(0.055))
	var lines := PackedVector2Array()
	for i in range(1, int(linen.size.x / 7.0)):
		lines.append_array([linen.position + Vector2(i * 7.0, 3), Vector2(linen.position.x + i * 7.0, linen.end.y - 3)])
	for i in range(1, int(linen.size.y / 7.0)):
		lines.append_array([linen.position + Vector2(3, i * 7.0), Vector2(linen.end.x - 3, linen.position.y + i * 7.0)])
	_ground.draw_multiline(lines, _grey(0.105), 2.0)
	# The picture is marked on it with a running stitch.
	var color := Ui.ACCENT if _ending else _grey(0.46)
	for i in range(0, _edge.size(), 2):
		for k in 2:
			var a := _spot(_edge[i].lerp(_edge[i + 1], 0.10 + k * 0.5))
			var b := _spot(_edge[i].lerp(_edge[i + 1], 0.38 + k * 0.5))
			_ground.draw_line(a + Vector2(1, 2), b + Vector2(1, 2), Color(0, 0, 0, 0.7), 5.0)
			_ground.draw_line(a, b, color, 5.0)
	# The shelf with the pegs.
	var step := minf(118.0, _pegs.size.x / made.room)
	var board := Rect2(_pegs.get_center().x - step * made.room / 2.0, _pegs.end.y - 24.0, step * made.room, 20.0)
	Shapes.bar(_ground, Rect2(board.position + Vector2(3, 7), board.size), 8.0, Color(0, 0, 0, 0.5))
	Shapes.bar(_ground, board, 8.0, _grey(0.22))
	Shapes.bar(_ground, Rect2(board.position, Vector2(board.size.x, 12.0)), 6.0, _grey(0.48))
	for i in made.room:
		var at := _seat_at(i)
		Shapes.bar(_ground, Rect2(at.x - 7.0, at.y - _pegs.size.y * 0.30, 14.0, board.position.y - at.y + _pegs.size.y * 0.30 + 4.0), 7.0, _grey(0.16))
		Shapes.bar(_ground, Rect2(at.x - 6.0, at.y - _pegs.size.y * 0.30, 7.0, board.position.y - at.y + _pegs.size.y * 0.30 + 2.0), 4.0, _grey(0.44))


func _draw_cloth() -> void:
	if state.next < made.queue.size():  # words are slow to draw, and this seldom is
		Kit.write(_cloth, Vector2(_spools.get_center().x + minf(_spools.size.x, 700.0) * 0.5 - 52.0, _spools.position.y + 6.0), "Next", 28, _grey(0.9))
	for i in made.paths.size():
		if not state.gone.has(i) and i != _tugged:
			_draw_thread(_cloth, i, 0, Vector2.ZERO)
		elif i == _tugged and _tug > 0.0:
			# Shown trembling in its place among the others.
			_draw_thread(_cloth, i, 0, Vector2(sin(_tug * 60.0), 0) * 3.0 * _tug / TUG)


func _draw_thread(canvas: CanvasItem, i: int, undone: int, off: Vector2) -> void:
	var free: bool = state.gone.has(i) or Weave.is_free(made, state.gone, i)
	var place := Transform2D(0.0, Vector2(_unit, _unit), 0.0, _board.position + off)
	var sheet: Dictionary = _cloth.get_meta("sheets")[i]
	if undone == 0:
		Wool.row(canvas, sheet, 0, place.translated(Vector2(3.0, 6.0)), Color(0, 0, 0, 0.5))
	var color := Wool.ink(made.kinds[i])
	Wool.row(canvas, sheet, undone, place, color if free else Color(color.r * 0.5, color.g * 0.5, color.b * 0.5))
	if undone == 0:
		_button(canvas, _spot(_places[i][0]) + off, _unit * 0.44, made.kinds[i], free)


## A round button with the sign of the wool, sewn on at the loose end.
func _button(canvas: CanvasItem, at: Vector2, r: float, kind: int, free := true) -> void:
	Shapes.disc(canvas, at + Vector2(2, 4), r * 1.06, Color(0, 0, 0, 0.6))
	Shapes.disc(canvas, at, r, _grey(0.06) if free else _grey(0.03))
	Shapes.sphere(canvas, at, r * 0.90, _grey(1.0) if free else _grey(0.42))
	Shapes.disc(canvas, at, r * 0.74, _grey(0.95) if free else _grey(0.26))
	Signs.draw(canvas, kind, at, r * 0.52, Color.BLACK)


func _draw() -> void:
	if not _board.has_area() or made.is_empty():
		return
	if _tug > 0.0:
		_cloth.queue_redraw()
		_moving = true
	# Threads in the way, what the finger is on, and what a hint shows.
	for i in _over if _tug > 0.0 else PackedInt32Array():
		_outline(i, Color.WHITE)
	for i: int in [_marked, _held, _cursor if _show_cursor else NONE]:
		if i != NONE and i < _places.size() and not state.gone.has(i):
			_outline(i, Ui.ACCENT)
	for act: Array in _acts:
		_draw_thread(self, act[0], int(act[1]), Vector2.ZERO)
	_draw_next()
	for i in _shown.size():
		_draw_place(i)
	for i in _seats.size():
		var thread := _seats[i]
		if thread == NONE:
			continue
		var wound := 1.0 if _ready_seats.has(thread) else 0.0
		for act: Array in _acts:
			if act[0] == thread:
				wound = act[1] / _places[thread].size()
		if not _hops.any(func(hop: Array) -> bool: return hop[0] == thread and hop[3] > 0.0):
			_bobbin(_seat_at(i), made.kinds[thread], wound, 1.0)
	for act: Array in _acts:
		if act[1] > 0.0:
			_draw_loose(act)
	for hop: Array in _hops:
		if hop[3] > 0.0:
			var t: float = hop[3] / HOP
			t = t * t * (3.0 - 2.0 * t)
			var place := _shown.find(hop[2])
			var at := _seat_at(hop[1]).lerp(_spool_at(place), t) - Vector2(0, sin(t * PI) * 60.0)
			_bobbin(at, made.kinds[hop[0]], 1.0, 1.0 - t * 0.3)


func _outline(i: int, color: Color) -> void:
	var line := PackedVector2Array()
	for place in _places[i]:
		line.append(_spot(place))
	draw_polyline(line, Color.BLACK, _unit * 1.30, true)
	draw_polyline(line, color, _unit * 1.14, true)
	_draw_thread(self, i, 0, Vector2.ZERO)


func _bobbin(at: Vector2, kind: int, wound: float, size: float) -> void:
	var high := _pegs.size.y * 0.70 * size
	Wool.spool(self, at, high, kind, wound * 2.0, _turn if wound < 1.0 else 0.0)
	if wound > 0.3:
		_button(self, at + Vector2(0, high * 0.02), high * 0.25, kind)


func _draw_place(place: int) -> void:
	var at := _spool_at(place)
	var tall := _tall()
	# A round stand under every spool.
	draw_set_transform(at + Vector2(0, tall * 0.50), 0.0, Vector2(1.0, 0.22))
	Shapes.disc(self, Vector2(0, 26), tall * 0.60, Color(0, 0, 0, 0.5))
	Shapes.disc(self, Vector2(0, 14), tall * 0.58, _grey(0.16))
	Shapes.disc(self, Vector2.ZERO, tall * 0.58, _grey(0.34))
	Shapes.disc(self, Vector2.ZERO, tall * 0.50, _grey(0.26))
	draw_set_transform(Vector2.ZERO)
	var spool := _shown[place]
	if spool == NONE:
		return
	var size := 1.0
	if _ages[place] < 0.0:
		var t := clampf(1.0 + _ages[place] / COME, 0.0, 1.0)
		if t <= 0.0:
			return
		at.y -= (1.0 - t) * (1.0 - t) * 70.0
		size = 0.5 + 0.5 * t
	elif _ages[place] > 0.0:
		var t := _ages[place] / LEAVE
		size = 1.0 + sin(minf(t * 2.0, 1.0) * PI) * 0.08
		size *= 1.0 - smoothstep(0.55, 1.0, t) * 0.97
	var busy := _acts.any(func(act: Array) -> bool: return act[3] == spool)
	Wool.spool(self, at, tall * size, made.queue[spool], _wound[spool], _turn if busy else 0.0)
	_button(self, at + Vector2(0, tall * 0.02 * size), tall * 0.20 * size, made.queue[spool])
	if _ages[place] == 0.0:  # how many of the three it has
		for i in Weave.PER:
			var dot := at + Vector2(tall * 0.60, (i - 1) * -tall * 0.22)
			var has := i < floori(_wound[spool] + 0.01)
			Shapes.disc(self, dot, 13.0, Color.BLACK)
			Shapes.ring(self, dot, 11.0, 0.25, _grey(0.75))
			if has:
				Shapes.disc(self, dot, 11.0, Ui.ACCENT)


## The spools that come next, small, at the right.
func _draw_next() -> void:
	var from: int = state.next
	var right := _spools.get_center().x + minf(_spools.size.x, 700.0) * 0.5
	var left: int = made.queue.size() - from
	if left <= 0:
		return
	var tall := _spools.size.y * 0.33
	for i in mini(2, left):
		var at := Vector2(right - 52.0, _spools.position.y + _spools.size.y * (0.33 + 0.39 * i))
		Wool.spool(self, at, tall, made.queue[from + i], 0.0)
		_button(self, at, tall * 0.30, made.queue[from + i])


## The yarn between the picture and its spool.
func _draw_loose(act: Array) -> void:
	var places := _places[act[0]]
	var at: int = mini(int(act[1]), places.size() - 1)
	var from := _spot(places[at])
	var to := Vector2.ZERO
	var turn := 0.0
	if act[3] != NONE:
		var place := _shown.find(act[3])
		if place < 0:
			return
		var part := fposmod(_wound[act[3]] * 2.0, 2.0)
		part = part if part < 1.0 else 2.0 - part
		to = _spool_at(place) + Vector2(sin(_time * 24.0) * _tall() * 0.24, _tall() * (0.34 - 0.68 * part))
		turn = 1.0
	else:
		to = _seat_at(act[2]) + Vector2(sin(_time * 24.0) * 16.0, 0)
	var gap := to - from
	var side := gap.orthogonal().normalized()
	var line := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		var wave := sin(t * PI) * (sin(t * 9.0 - _time * 30.0) * 9.0 + 26.0 * sin(_time * 5.0))
		line.append(from + gap * t + side * wave)
	Wool.yarn(self, line, made.kinds[act[0]], _unit * 0.30, -_time * 6.0 * turn)
