extends Node2D
## Down a Hole: a square full of people in coats with signs. Slide each hole under
## the people of its own sign; a full hole closes and clears the way for others.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Signs := preload("res://shared/signs.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/down_the_hole/logic.gd")
const Crowd := preload("res://games/down_the_hole/crowd.gd")

const NONE := -1
const GONE := Vector2i(-1, -1)
const PACE := 15.0  # slabs a hole slides in a second
const FALL := 0.38
const CLOSE := 0.45
const WORDS := ["Drag the hole under the people", "Each hole takes only its own sign", "A full hole closes and clears the way", "A long hole needs more room", "Everybody of one sign, then the next", "", "", "Park a hole where it is in nobody's way"]
const STOPS := ["", "Another hole is in the way", "Other people are in the way"]

var level := 1
var board := {}
var state := {}
var won := false
var hinted := 0

var hud := Hud.new()

var _trail: Array = []
var _pick := 0  # the hole that was touched last
var _finger := -1
var _held := Vector2.ZERO  # from the corner of the hole to the finger, in slabs
var _before := {}  # the state when the finger came down
var _bumped := NONE  # what stopped it, told once for each drag
var _ways: Array = []  # for each hole the steps still to be shown: [place, slabs whose people fall]
var _seen_at: Array = []  # where each hole is shown, in slabs, or null when it is closed
var _there := PackedInt32Array()  # the people as shown
var _falls: Array = []  # [slab, sign, hole, seconds]
var _closing := {}  # hole -> [place, seconds]
var _hint: Array = []  # [hole, place]
var _mind := {}
var _ending := 0.0
var _show_cursor := false

var _seen_room := Rect2()
var _cell := 90.0
var _rect := Rect2()
var _moving := true
var _made_for := 0.0  # the cell the people were made for
var _people: Array = []  # meshes by sign: arms down, arms up
var _holes := {}  # size -> [quiet, chosen]
var _lids := {}
var _square: ArrayMesh
var _ground := Node2D.new()
var _kit := Kit.new()


func _ready() -> void:
	Shapes.prepare(self)
	_ground.show_behind_parent = true
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	hud.setup(self, "down_the_hole", "DOWN A HOLE", WORDS[0])
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("down_the_hole") + 1)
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
	_pick = 0
	_finger = -1
	_kit.reset()
	_still()
	hud.title.text = "SQUARE %d" % level
	hud.show_hint(WORDS[level - 1] if level <= WORDS.size() else "", 9999.0)
	_seen_room = Rect2()  # another square has another size
	refresh()


## Shows everything as it is, with nothing on the move.
func _still() -> void:
	_there = state.crowd.duplicate()
	_ways = []
	_seen_at = []
	for at: Vector2i in state.at:
		_ways.append([])
		_seen_at.append(null if at == GONE else Vector2(at))
	_falls = []
	_closing = {}
	_hint = []
	_mind = {}
	_count()


func _count() -> void:
	var left: int = state.crowd.size() - state.crowd.count(NONE)
	hud.message.text = "All gone!" if left == 0 else "1 person left" if left == 1 else "%d people left" % left
	_moving = true


# --- Rules ----------------------------------------------------------------------

## Slides hole `h` towards a place, as near as it can get. True if it moved.
func slide(h: int, to: Vector2i) -> bool:
	if won or h < 0 or state.at[h] == GONE:
		return false
	var from := Logic.reach(board, state, h)
	var best: Vector2i = state.at[h]
	for place: Vector2i in from:
		if place.distance_squared_to(to) < best.distance_squared_to(to):
			best = place
	if best == state.at[h]:
		return false
	for place: Vector2i in Logic.path(from, best):
		var fell := Logic.slide(board, state, h, place)
		_ways[h].append([place, fell])
		if state.at[h] == GONE:
			break
	if not _hint.is_empty():
		hud.show_hint("", 0.0)
	_hint = []
	_mind = {}
	_count()
	if Logic.solved(state):
		won = true
		_ending = 0.35
		_finger = -1
		hud.show_hint("", 0.0)
	return true


## One move for undo, however many slides it had.
func _keep(before: Dictionary) -> void:
	if before.at != state.at:
		_trail.append(before)


func undo() -> void:
	if won:
		return
	_finger = -1
	if _trail.is_empty():
		hud.play("tick", 0.7)
		return
	state = _trail.pop_back()
	_still()
	hud.play("whoosh", 1.2)
	hud.show_hint("", 0.0)


func clear() -> void:
	if won or _trail.is_empty():
		return
	_finger = -1
	_trail.append(Logic.copy(state))
	state = Logic.start(board)
	_still()
	hud.play("whoosh", 0.8)
	hud.show_hint("", 0.0)


## The first press shows which hole goes where, the second slides it.
func hint() -> void:
	if won or not _mind.is_empty():
		return
	_finger = -1
	if not _hint.is_empty():
		var before := Logic.copy(state)
		_pick = _hint[0]
		slide(_hint[0], _hint[1])
		_keep(before)
		return
	hinted += 1
	hud.play("tick", 1.3)
	# A hole that can take somebody now does: first one that can get them all.
	var best := []
	var most := -INF
	for h: int in state.at.size():
		if state.at[h] == GONE:
			continue
		var from := Logic.reach(board, state, h)
		var finds := {}
		var far: Vector2i = state.at[h]
		for place: Vector2i in from:
			for at in _under(h, place):
				if state.crowd[at] == board.holes[h][0]:
					finds[at] = true
					far = place
		if not finds.is_empty():
			var worth: float = finds.size() + (100.0 if finds.size() == state.left[h] else 0.0)
			if worth > most:
				most = worth
				best = [h, far]
	if not best.is_empty():
		_show(best)
		return
	_mind = Logic.thought(board, state)


func _show(what: Array) -> void:
	_hint = what
	_moving = true
	hud.show_hint("Slide this hole here. Hint again to do it", 9999.0)


func _ponder() -> void:
	Logic.ponder(board, _mind)
	if _mind.done:
		var first: Array = _mind.first
		_mind = {}
		if not first.is_empty():
			_show(first)


## The slabs under hole `h` if it lay at `place`.
func _under(h: int, place: Vector2i) -> PackedInt32Array:
	var found := PackedInt32Array()
	var size: Vector2i = board.holes[h][2]
	for y in size.y:
		for x in size.x:
			found.append((place.y + y) * board.wide + place.x + x)
	return found


func rating() -> int:
	return 3 if hinted == 0 else 2 if hinted <= 2 else 1


func _finish() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "%d moves, and no hints" % (_trail.size() + 1) if _kit.stars == 3 else "Three stars: no hints")


# --- What is shown --------------------------------------------------------------

func advance(delta: float) -> void:
	if not _mind.is_empty():
		_ponder()
	for h in _ways.size():
		# A long way is shown quicker, so that the hole stays near the finger.
		var go: float = delta * PACE * (1.0 + _ways[h].size() * 0.25)
		while go > 0.0 and not _ways[h].is_empty():
			_moving = true
			var step: Array = _ways[h][0]
			var far: float = _seen_at[h].distance_to(Vector2(step[0]))
			_seen_at[h] = _seen_at[h].move_toward(Vector2(step[0]), go)
			go -= far
			if go < 0.0:
				break
			_ways[h].pop_front()
			for at: int in step[1]:
				_falls.append([at, _there[at], h, 0.0])
				_there[at] = NONE
			if not step[1].is_empty():
				hud.play("tap", 0.8 + 0.5 * (1.0 - float(state.left[h]) / maxf(board.crowd.count(board.holes[h][0]), 1.0)))
				hud.buzz(10)
			else:
				hud.play("tick", 0.9)
			if _ways[h].is_empty() and state.at[h] == GONE:
				_closing[h] = [step[0], -FALL * 0.7]
	for fall: Array in _falls.duplicate():
		fall[3] += delta
		_moving = true
		if fall[3] >= FALL:
			_falls.erase(fall)
	for h: int in _closing.keys():
		var was: float = _closing[h][1]
		_closing[h][1] += delta
		_moving = true
		if was < 0.15 and _closing[h][1] >= 0.15:
			_seen_at[h] = null
			hud.play("good", 1.1)
			hud.buzz(25)
			hud.burst(_centre(h, _closing[h][0]), Ui.ACCENT, 14)
		if _closing[h][1] >= CLOSE:
			_closing.erase(h)
	if won and _ending > 0.0 and _closing.is_empty() and _falls.is_empty() and _ways.all(func(way: Array) -> bool: return way.is_empty()):
		_ending -= delta
		if _ending <= 0.0:
			_kit.celebrate(rating())
	_kit.advance(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _finger != -1:  # no finger stays on the glass
		_lift()


func resumed() -> void:
	_finger = -1
	var was := _moving
	_place(_kit.place(hud.area()))
	_moving = was  # it is drawn again anyway


# --- Input ----------------------------------------------------------------------

func _hole_at(point: Vector2) -> int:
	var best := NONE
	var least := 0.45  # slabs beside a hole that still count
	for h: int in state.at.size():
		if state.at[h] == GONE:
			continue
		var spot := (point - _rect.position) / _cell
		var near := spot.clamp(Vector2(state.at[h]), Vector2(state.at[h] + board.holes[h][2]))
		if spot.distance_to(near) < least:
			least = spot.distance_to(near)
			best = h
	return best


func _lift() -> void:
	_finger = -1
	_keep(_before)
	_moving = true


func _unhandled_input(event: InputEvent) -> void:
	if _kit.key(event) or won:
		return
	if event is InputEventScreenTouch:
		_moving = true
		if event.pressed:
			_show_cursor = false
			if _finger != -1:
				return
			var h := _hole_at(event.position)
			if h != NONE:
				_finger = event.index
				_pick = h
				_held = (event.position - _rect.position) / _cell - Vector2(state.at[h])
				_before = Logic.copy(state)
				_bumped = NONE
				hud.play("tick", 1.2)
			elif _rect.has_point(event.position) and state.at[_pick] != GONE:
				# A tap sends the hole that was touched last.
				var before := Logic.copy(state)
				if slide(_pick, Vector2i(((event.position - _rect.position) / _cell).floor())):
					_keep(before)
				else:
					hud.play("hit", 0.9)
					hud.show_hint("Drag a hole", 4.0)
		elif event.index == _finger:
			_lift()
	elif event is InputEventScreenDrag:
		if event.index == _finger:
			_drag(event.position)
	elif _finger != -1:
		pass
	elif event.is_action_pressed("ui_accept"):
		_show_cursor = true
		_next_hole()
		hud.play("tick", 1.2)
	else:
		var way := Kit.way(event)
		if way != Vector2i.ZERO:
			_show_cursor = true
			if state.at[_pick] == GONE:
				_next_hole()
			var before := Logic.copy(state)
			var why := Logic.stopped(board, state, _pick, state.at[_pick] + way)
			if why == NONE:
				slide(_pick, state.at[_pick] + way)
				_keep(before)
				if not won and state.at[_pick] == GONE:
					_next_hole()
			else:
				_say_stopped(why)
			_moving = true


func _next_hole() -> void:
	for i in range(1, state.at.size() + 1):
		var h: int = (_pick + i) % state.at.size()
		if state.at[h] != GONE:
			_pick = h
			break
	_moving = true


func _drag(point: Vector2) -> void:
	var to := Vector2i(((point - _rect.position) / _cell - _held).round())
	if state.at[_pick] == to:
		return
	slide(_pick, to)
	if won or state.at[_pick] == GONE:
		if not won:
			_lift()
		return
	var step := (to - state.at[_pick] as Vector2i).sign()
	if step != Vector2i.ZERO:
		var ways := [Vector2i(step.x, 0), Vector2i(0, step.y)].filter(func(way: Vector2i) -> bool: return way != Vector2i.ZERO)
		var why := Logic.stopped(board, state, _pick, state.at[_pick] + ways[0])
		if why != NONE and why != _bumped:
			_bumped = why
			_say_stopped(why)


func _say_stopped(why: int) -> void:
	hud.play("hit", 0.9)
	if STOPS[why] != "":
		hud.show_hint(STOPS[why], 4.0)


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
	# A head may look over the upper kerb.
	var space := room.grow_individual(-16.0, -34.0, -16.0, -18.0)
	_cell = minf(minf(space.size.x / board.wide, space.size.y / board.tall), 124.0)
	var size := Vector2(board.wide, board.tall) * _cell
	_rect = Rect2(space.get_center() - size / 2.0, size)
	# The people of the last square serve again if they have the right size.
	if _made_for != _cell:
		_made_for = _cell
		_people = range(Signs.COUNT).map(func(_sign: int) -> Array: return [])
	for hole: Array in board.holes:
		if _people[hole[0]].is_empty():
			_people[hole[0]] = [Crowd.person(hole[0], _cell, false), Crowd.person(hole[0], _cell, true)]
	_holes = {}
	_lids = {}
	for hole: Array in board.holes:
		if not _holes.has(hole[2]):
			_holes[hole[2]] = [Crowd.hole(hole[2], _cell, Color(0.74, 0.74, 0.74)), Crowd.hole(hole[2], _cell, Ui.ACCENT)]
			_lids[hole[2]] = Crowd.lid(hole[2], _cell)
	_square = Crowd.square(board, _rect, _cell)
	_ground.queue_redraw()
	_moving = true


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


## The middle of hole `h` if its corner lies at `place`, on the screen.
func _centre(h: int, place: Vector2) -> Vector2:
	return _rect.position + (place + Vector2(board.holes[h][2]) / 2.0) * _cell


func _feet(at: int) -> Vector2:
	return _rect.position + Vector2(at % board.wide + 0.5, at / board.wide + 0.9) * _cell


## For the hand in shared/ghost.gd: a hole that can take all of its people.
func show_how() -> Array:
	for h: int in state.at.size():
		if state.at[h] == GONE:
			continue
		var from := Logic.reach(board, state, h)
		var end: Vector2i = state.at[h]
		for place: Vector2i in from:
			if Array(_under(h, place)).any(func(at: int) -> bool: return state.crowd[at] == board.holes[h][0]):
				end = place
		if end != state.at[h]:
			return [_way_of(h, end)]
	return []


## The middles of hole `h` on its way to a place.
func _way_of(h: int, to: Vector2i) -> PackedVector2Array:
	var line := PackedVector2Array([_centre(h, state.at[h])])
	for place: Vector2i in Logic.path(Logic.reach(board, state, h), to):
		line.append(_centre(h, place))
	return line


# --- Drawing --------------------------------------------------------------------

func _draw_ground() -> void:
	if _square != null:
		_ground.draw_mesh(_square, null)


func _draw() -> void:
	if _square == null:
		return
	if not _hint.is_empty():
		_draw_hint(_way_of(_hint[0], _hint[1]))
	for h in _seen_at.size():
		if _seen_at[h] != null:
			_draw_hole(h)
	for h: int in _closing:
		var t := clampf(_closing[h][1] / 0.15, 0.0, 1.0)
		var late := clampf((_closing[h][1] - 0.15) / (CLOSE - 0.15), 0.0, 1.0)
		if t > 0.0:
			var size := t * (1.0 if late <= 0.0 else 1.0 - ease(late, 3.0))
			if size > 0.02:
				draw_mesh(_lids[board.holes[h][2]], null, Transform2D(0.0, Vector2(size, size), 0.0, _centre(h, _closing[h][0])))
	for fall: Array in _falls:
		_draw_fall(fall)
	var glad: int = board.holes[_pick][0] if _finger != -1 else NONE
	for at in _there.size():
		if _there[at] != NONE:
			draw_mesh(_people[_there[at]][int(_there[at] == glad)], null, Transform2D(0.0, _feet(at)))
	if not _hint.is_empty():
		_draw_hint_end()


func _draw_hole(h: int) -> void:
	var at := _centre(h, _seen_at[h])
	var chosen: bool = h == _pick and (_finger != -1 or _show_cursor) or not _hint.is_empty() and _hint[0] == h
	var size: Vector2i = board.holes[h][2]
	var sign: int = board.holes[h][0]
	draw_mesh(_holes[size][int(chosen)], null, Transform2D(0.0, at))
	# Its sign, and how many it still wants.
	var left: int = _there.count(sign)
	var tall := size.y > size.x
	var off := Vector2(0, 0.24) * _cell if tall else Vector2((0.17 if size.x == 1 else 0.28) * _cell, 0)
	var r := _cell * (0.135 if size == Vector2i.ONE else 0.2)
	if left == 0:
		return
	Signs.draw(self, sign, at - off, r, Ui.ACCENT)
	Kit.write(self, at + off, str(left), int(maxf(r * 2.1, 28.0)), Color.WHITE)


## Somebody tips over the edge and gets smaller on the way down.
func _draw_fall(fall: Array) -> void:
	var t: float = fall[3] / FALL
	var from := _feet(fall[0])
	var to := from - Vector2(0, 0.15 * _cell)
	if _seen_at[fall[2]] != null:
		to = _centre(fall[2], _seen_at[fall[2]]).lerp(from, 0.4)
	var size := 1.0 - t * t * 0.95
	var dark := 1.0 - t * 0.8
	draw_mesh(_people[fall[1]][1], null, Transform2D(sin(t * 5.0) * 0.5 * (1.0 if int(fall[0]) % 2 else -1.0), Vector2(size, size), 0.0, from.lerp(to, t) - Vector2(0, sin(minf(t * 2.0, 1.0) * PI) * 0.16 * _cell)), Color(dark, dark, dark))


## The way the hole should take, under the people's feet.
func _draw_hint(way: PackedVector2Array) -> void:
	for part: Array in [[17.0, Color.BLACK], [9.0, Ui.ACCENT]]:
		draw_polyline(way, part[1], part[0])
		for at in way:
			draw_circle(at, part[0] / 2.0, part[1])


## The place it should go to, over the people.
func _draw_hint_end() -> void:
	var size := Vector2(board.holes[_hint[0]][2]) * _cell
	var place := Rect2(_centre(_hint[0], _hint[1]) - size / 2.0, size).grow(-3.0)
	var line := Crowd.Stamp.rounded(Crowd.Stamp.box(place), _cell * 0.25, 6)
	line.append(line[0])
	draw_polyline(line, Color.BLACK, 15.0)
	draw_polyline(line, Ui.ACCENT, 8.0)
