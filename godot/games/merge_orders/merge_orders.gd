extends Node2D
## Merge Orders: join two alike for the next thing of their chain, and give the
## guests at the counter what they ask for. No clock, and nobody gets angry.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Kit := preload("res://shared/level_kit.gd")
const Save := preload("res://shared/save.gd")
const Counter := preload("res://games/merge_orders/counter.gd")
const Things := preload("res://games/merge_orders/things.png")
const Guests := preload("res://games/merge_orders/guests.png")

const ID := "merge_orders"
const HINT := "Drag a thing onto one like it"
const NONE := -1
const CELL := 144.0  # of things.png
const FACE := 208.0  # of guests.png
const SMOKE := "seeds and flowers,flour and cakes,drinks,lights"
const DRAG := 14.0
const FLY := 0.20
const POP := 0.30
const PAY := 1.1
const LEAVE := 0.75
const COME := 0.45
const SHAKE := 0.35
const GLOW := 6.0
const RACE := 8  # orders in a race against other phones
const CRATE := 100  # what the cursor is on, besides places and guests
const SEAT := 50

var rng := RandomNumberGenerator.new()
var state := {}
var over := false
var hud := Hud.new()

var _kit := Kit.new()
var _ground := Node2D.new()  # drawn again only when the screen changes
var _people := Node2D.new()
var _trail: Array = []
var _pick := NONE
var _finger := -1
var _held := NONE  # what the finger came down on
var _drag := false
var _from := Vector2.ZERO
var _at := Vector2.INF
var _cursor := 14
var _show_cursor := false
var _chain := 0  # the one shown beside the crate
var _step := 0  # and which of it
var _made := PackedInt32Array()  # the furthest step seen of each chain
var _flies: Array = []  # [kind, from, to, seconds, place it lands on or NONE]
var _pops := {}  # place -> seconds since two were joined there
var _paid: Array = []  # [where, points, seconds]
var _leave := PackedFloat32Array()  # seconds since a guest got all, or -1
var _come := PackedFloat32Array()  # seconds since a guest came
var _glow: Array = []  # what a hint points at
var _glow_for := 0.0
var _no := 0.0
var _no_at := NONE
var _press := 0.0  # the crate jumps
var _ending := 0.0
var _time := 0.0
var _seen := Rect2()
var _room := Rect2()
var _board := Rect2()
var _bar := Rect2()  # where the guests are
var _low := Rect2()  # the crate and the chain
var _moving := true
var _people_moving := true


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_ground)
	_ground.show_behind_parent = true
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	Shapes.prepare(_people)
	_people.show_behind_parent = true
	_people.draw.connect(_draw_people)
	add_child(_people)
	hud.setup(self, ID, "MERGE ORDERS", HINT)
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H]])
	add_child(_kit)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	_store()
	state = Counter.fresh(rng)
	over = false
	_ending = 0.0
	_chain = 0
	_step = 0
	_made = PackedInt32Array([0, 0, 0, 0])
	_trail.clear()
	_leave = PackedFloat32Array([-1, -1, -1])
	_come = PackedFloat32Array([COME, COME, COME])
	_snap()
	hud.message.text = "0"
	hud.show_hint(HINT, 999.0)


func _snap() -> void:
	_flies.clear()
	_pops.clear()
	_paid.clear()
	_glow.clear()
	_glow_for = 0.0
	_no = 0.0
	_let_go()


func _let_go() -> void:
	_pick = NONE
	_held = NONE
	_finger = -1
	_drag = false
	_moving = true
	_people_moving = true


# --- Rules ----------------------------------------------------------------------

func _busy() -> bool:
	return over or _ending > 0.0


func _keep() -> void:
	_trail.append([state.cells.duplicate(), rng.state, state.guests.duplicate(true), state.score])
	if _trail.size() > 60:
		_trail.pop_front()
	_glow.clear()
	_moving = true
	_people_moving = true


## The crate gives a new thing.
func give() -> bool:
	if _busy():
		return false
	_press = 0.18
	var to := Counter.place(state.cells)
	if to == Counter.FREE:
		_refuse(NONE, "The counter is full. Join two alike")
		var two := Counter.pair(state)
		_point(two)
		return false
	_keep()
	var kind := Counter.draw(state, rng)
	state.cells[to] = kind
	_flies.append([kind, _crate_at(), _middle(to), 0.0, to])
	_see(kind)
	hud.play("tap", 1.1)
	hud.buzz(8)
	return true


## Takes a thing to another place: onto one like it they join, else they change places.
func move(from: int, to: int, seen_from := Vector2.INF) -> bool:
	if _busy() or from == to or from < 0 or to < 0 or state.cells[from] == Counter.FREE:
		return false
	_keep()
	var kind: int = state.cells[from]
	var other: int = state.cells[to]
	if seen_from == Vector2.INF:
		seen_from = _middle(from)
	_land(from)
	_land(to)
	if other != kind:
		state.cells[to] = kind
		state.cells[from] = other
		_flies.append([kind, seen_from, _middle(to), 0.0, to])
		if other != Counter.FREE:
			_flies.append([other, _middle(to), _middle(from), 0.0, from])
		hud.play("tick", 1.0)
		return true
	state.cells[from] = Counter.FREE
	if kind % Counter.STEPS == Counter.STEPS - 1:
		state.cells[to] = Counter.FREE
		_pay(Counter.PAIR_OF_LAST, _middle(to))
		hud.show_hint("Two of the last one are sold: +%d" % Counter.PAIR_OF_LAST, 4.0)
		hud.play("great", 1.2)
		hud.burst(_middle(to), Ui.ACCENT, 30)
		return true
	state.cells[to] = kind + 1
	_pops[to] = 0.0
	_see(kind + 1)
	hud.play("good", 0.85 + 0.09 * ((kind + 1) % Counter.STEPS))
	hud.buzz(16)
	hud.burst(_middle(to), Ui.ACCENT, 8 + 3 * (kind % Counter.STEPS))
	if state.served == 0:
		hud.show_hint("Tap the crate for more" if not _any_ready() else "Tap the guest to serve", 999.0)
	return true


func _any_ready() -> bool:
	for seat in Counter.SEATS:
		if _leave[seat] < 0.0 and Counter.ready(state, seat):
			return true
	return false


## Ends the flight to a place at once.
func _land(place: int) -> void:
	for i in range(_flies.size() - 1, -1, -1):
		if _flies[i][4] == place:
			_flies.remove_at(i)
	_pops.erase(place)


## Shows the chain of a thing beside the crate.
func _see(kind: int) -> void:
	_chain = kind / Counter.STEPS
	_step = kind % Counter.STEPS
	_made[_chain] = maxi(_made[_chain], _step)
	_people_moving = true


func _pay(points: int, at: Vector2) -> void:
	state.score += points
	_paid.append([at, points, 0.0])
	hud.score(state.score)


## The best is kept when the game is left or paused, as writing it takes too long in
## the middle of play.
func _store() -> void:
	if not Hud.Room.racing and not state.is_empty() and state.score > Save.best(ID):
		Save.submit(ID, state.score)


## Gives a guest what there is for them, or only what lies at one place.
func serve(seat: int, only := NONE, seen_from := Vector2.INF) -> bool:
	if _busy() or _leave[seat] >= 0.0:
		return false
	var one: Dictionary = state.guests[seat]
	var given := false
	for i in one.wants.size():
		if one.got[i]:
			continue
		var place: int = only if only != NONE else state.cells.find(one.wants[i])
		if place < 0 or state.cells[place] != one.wants[i]:
			continue
		if not given:
			_keep()
			one = state.guests[seat]
		given = true
		one.got[i] = true
		_land(place)
		_flies.append([one.wants[i], _middle(place) if seen_from == Vector2.INF else seen_from, _want_at(seat, i), 0.0, NONE])
		state.cells[place] = Counter.FREE
	if not given:
		var missing: int = one.wants[one.got.find(false)]
		_see(missing)
		_made[_chain] = maxi(_made[_chain], _step - 1)
		_refuse(SEAT + seat, "Join things until you have this one")
		return false
	_moving = true
	if one.got.has(false):
		hud.play("good", 1.0)
		hud.show_hint("One more thing for this guest", 4.0)
		return true
	var points := 0
	for kind: int in one.wants:
		points += Counter.worth(kind)
	if one.wants.size() > 1:
		points += points / 2
	state.served += 1
	_trail.clear()  # a guest who was served does not come back
	_leave[seat] = 0.0
	_pay(points, _seat(seat).get_center())
	hud.play("great", 1.0)
	hud.buzz(30)
	hud.burst(_seat(seat).get_center(), Ui.ACCENT, 22)
	var news: int = Counter.open_chains(state.served)
	if news > Counter.open_chains(state.served - 1):
		_chain = news - 1
		_step = 0
		hud.show_hint("New in the crate: %s" % SMOKE.split(",")[news - 1], 8.0)
	elif state.served == 12 or state.served == 22:
		hud.show_hint("The crate gives better things now", 8.0)
	elif state.served % 10 == 0:
		hud.show_hint("%d guests served!" % state.served, 5.0)
	elif state.served == 1:
		hud.show_hint("Each guest wants something else", 6.0)
	else:
		hud.show_hint("", 0.0)
	if Hud.Room.racing and state.served >= RACE:
		_ending = LEAVE + 0.3
	return true


func undo() -> void:
	if _busy():
		return
	if _trail.is_empty():
		_let_go()
		hud.play("tick", 0.7)
		return
	var last: Array = _trail.pop_back()
	state.cells = last[0]
	rng.state = last[1]
	state.guests = last[2]
	state.score = last[3]
	_snap()
	hud.message.text = str(state.score)
	hud.play("tick", 0.8)


## What to do next: ["serve", seat], ["join", from, to] or ["give"].
func best() -> Array:
	for seat in Counter.SEATS:
		if _leave[seat] < 0.0 and Counter.ready(state, seat):
			return ["serve", seat]
	var two := Counter.pair(state)
	if not two.is_empty():
		return ["join", two[0], two[1]]
	return ["give"]


func hint() -> void:
	if _busy():
		return
	_let_go()
	var next := best()
	match next[0]:
		"serve":
			_point([SEAT + next[1]])
			hud.show_hint("This guest can be served", 5.0)
		"join":
			_point([next[1], next[2]])
			hud.show_hint("These two can be joined", 5.0)
		"give":
			_point([CRATE])
			hud.show_hint("Take something out of the crate", 5.0)
	hud.play("good", 0.9)


func _point(what: Array) -> void:
	_glow = what.duplicate()
	_glow_for = GLOW
	_moving = true


func _refuse(what: int, why: String) -> void:
	_no = SHAKE
	_no_at = what
	hud.play("hit", 0.8)
	hud.buzz(20)
	hud.show_hint(why, 4.0)
	_moving = true


## `what` is a place on the counter, SEAT and a seat, or CRATE.
func tap(what: int) -> void:
	if _busy() or what == NONE:
		return
	_moving = true
	if what == CRATE:
		_pick = NONE
		give()
	elif what >= SEAT:
		var seat := what - SEAT
		var only := _pick
		_pick = NONE
		if only != NONE and not _wants(seat, state.cells[only]):
			only = NONE
		serve(seat, only)
	elif _pick == what:
		_pick = NONE
		hud.play("tick", 0.9)
	elif _pick != NONE and (state.cells[what] == Counter.FREE or state.cells[what] == state.cells[_pick]):
		var from := _pick
		_pick = NONE
		move(from, what)
	elif state.cells[what] != Counter.FREE:
		_pick = what
		_see(state.cells[what])
		hud.play("tick", 1.2)
	else:
		_pick = NONE
		hud.play("tick", 0.7)


func _wants(seat: int, kind: int) -> bool:
	var one: Dictionary = state.guests[seat]
	for i in one.wants.size():
		if one.wants[i] == kind and not one.got[i]:
			return true
	return false


func advance(delta: float) -> void:
	_time += delta
	if _press > 0.0 or _no > 0.0:
		_people_moving = true
	_press = maxf(0.0, _press - delta)
	_no = maxf(0.0, _no - delta)
	if _glow_for > 0.0:
		_glow_for -= delta
		if _glow_for <= 0.0:
			_glow.clear()
	for list: Array in [_flies, _paid]:
		for i in range(list.size() - 1, -1, -1):
			var age := 3 if list == _flies else 2
			list[i][age] += delta
			if list[i][age] >= (FLY if list == _flies else PAY):
				list.remove_at(i)
	for place: int in _pops.keys():
		_pops[place] += delta
		if _pops[place] >= POP:
			_pops.erase(place)
	for seat in Counter.SEATS:
		if _come[seat] < COME:
			_come[seat] += delta
			_people_moving = true
		if _leave[seat] >= 0.0:
			_leave[seat] += delta
			_people_moving = true
			if _leave[seat] >= LEAVE and _ending <= 0.0 and not over:
				state.last = [state.guests[seat].who]
				state.guests[seat] = Counter.guest(state, rng)
				_leave[seat] = -1.0
				_come[seat] = 0.0
				# An older picture of the guests would bring the last one back.
				_trail.clear()
	if _press > 0.0 or _no > 0.0:
		_people_moving = true
	if _press > 0.0 or _no > 0.0 or _glow_for > 0.0 or not _flies.is_empty() or not _paid.is_empty() or not _pops.is_empty():
		_moving = true
	if _ending > 0.0:
		_ending -= delta
		if _ending <= 0.0:
			over = true
			hud.finish(state.score)


# --- Input ----------------------------------------------------------------------

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_EXIT_TREE, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		_store()
	if what == NOTIFICATION_PAUSED and _finger >= 0:  # no finger stays on the glass
		_let_go()


func resumed() -> void:
	if _finger >= 0:
		_let_go()
	_seen = Rect2()
	_moving = true
	_people_moving = true


func _what_at(at: Vector2) -> int:
	if _board.has_point(at):
		var cell := Vector2i(((at - _board.position) / _side()).floor()).clamp(Vector2i.ZERO, Vector2i(Counter.WIDE - 1, Counter.HIGH - 1))
		return cell.y * Counter.WIDE + cell.x
	for seat in Counter.SEATS:
		if _seat(seat).grow(4.0).has_point(at):
			return SEAT + seat
	if Rect2(_low.position, Vector2(_low.size.y * 1.35, _low.size.y)).grow(8.0).has_point(at):
		return CRATE
	return NONE


func _hand() -> Vector2:
	return _at - Vector2(0, 44.0 * clampf(_at.distance_to(_from) / 60.0, 0.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if _kit.key(event):
		return
	if event is InputEventScreenTouch:
		_show_cursor = false
		_moving = true
		if event.pressed:
			if _finger >= 0 or _busy():
				return
			_held = _what_at(event.position)
			if _held == NONE:
				_pick = NONE
				return
			_from = event.position
			_at = event.position
			if _held == CRATE:  # at once, for fast fingers
				_held = NONE
				tap(CRATE)
				return
			if _held >= SEAT:  # a guest answers at once too
				tap(_held)
				_held = NONE
				return
			_finger = event.index
		elif event.index == _finger:
			_at = event.position
			if _drag:
				_drop()
			else:
				_finger = -1
				tap(_held)
		return
	if event is InputEventScreenDrag:
		if event.index != _finger or _busy():
			return
		_at = event.position
		_moving = true
		if not _drag and _at.distance_to(_from) > DRAG and _held < SEAT and _held >= 0 and state.cells[_held] != Counter.FREE:
			_drag = true
			_pick = _held
			_land(_held)
			_glow.clear()
			_see(state.cells[_held])
			hud.play("tick", 1.2)
		return
	if _finger >= 0 or _busy():
		return
	if event.is_action_pressed("ui_accept"):
		_show_cursor = true
		tap(_cursor)
		_moving = true
		return
	var way := Kit.way(event)
	if way != Vector2i.ZERO:
		_show_cursor = true
		_moving = true
		_cursor = _step_cursor(_cursor, way)
		hud.play("tick", 1.0)


## Guests are above the counter, the crate is below it.
func _step_cursor(from: int, way: Vector2i) -> int:
	if from == CRATE:
		return (Counter.HIGH - 1) * Counter.WIDE if way.y < 0 else CRATE
	if from >= SEAT:
		var seat := from - SEAT
		if way.y > 0:
			return seat * 2
		return SEAT + clampi(seat + way.x, 0, Counter.SEATS - 1)
	var cell := Vector2i(from % Counter.WIDE, from / Counter.WIDE) + way
	if cell.y < 0:
		return SEAT + cell.x / 2
	if cell.y >= Counter.HIGH:
		return CRATE
	return cell.y * Counter.WIDE + clampi(cell.x, 0, Counter.WIDE - 1)


func _over() -> int:
	var what := _what_at(_at - Vector2(0, 24))
	return what if what != NONE else _what_at(_at)


func _drop() -> void:
	var from := _pick
	var seen := _hand()
	var what := _over()
	_let_go()
	if what >= SEAT and what != CRATE and _leave[what - SEAT] < 0.0:
		if _wants(what - SEAT, state.cells[from]):
			serve(what - SEAT, from, seen)
			return
		_refuse(what, "This guest asks for something else")
	elif what >= 0 and what < SEAT and move(from, what, seen):
		return
	else:
		hud.play("tick", 0.8)
	_flies.append([state.cells[from], seen, _middle(from), 0.0, from])


# --- Drawing --------------------------------------------------------------------

func refresh() -> void:
	var room := hud.area()
	if room != _seen:
		_seen = room
		_room = _kit.place(room)
		var wide := minf(_room.size.x, 820.0)
		var side := floorf(minf((wide - 8.0) / Counter.WIDE, (_room.size.y - 30.0) / (Counter.HIGH + 3.0)))
		var rest := _room.size.y - 30.0 - side * Counter.HIGH
		var high := minf(rest * 0.62, 250.0)
		var low := minf(rest - high, 150.0)
		var gap := minf((rest - high - low) / 2.0, 30.0)
		var top := _room.position.y + (rest - high - low - gap * 2.0) / 2.0
		var middle := _room.get_center().x
		_bar = Rect2(middle - wide / 2.0, top, wide, high)
		_board = Rect2(middle - side * Counter.WIDE / 2.0, _bar.end.y + 16.0 + gap, side * Counter.WIDE, side * Counter.HIGH)
		_low = Rect2(middle - wide / 2.0, _board.end.y + 14.0 + gap, wide, low)
		_ground.queue_redraw()
		_moving = true
		_people_moving = true
	if _people_moving:
		_people_moving = false
		_people.queue_redraw()
	if _moving:
		_moving = false
		queue_redraw()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func _side() -> float:
	return _board.size.x / Counter.WIDE


func _middle(place: int) -> Vector2:
	return _board.position + (Vector2(place % Counter.WIDE, place / Counter.WIDE) + Vector2(0.5, 0.5)) * _side()


func _seat(seat: int) -> Rect2:
	var wide := (_bar.size.x - 16.0) / Counter.SEATS
	return Rect2(_bar.position.x + seat * (wide + 8.0), _bar.position.y, wide, _bar.size.y)


func _face_side() -> float:
	return minf(_bar.size.y * 0.98, _seat(0).size.x * 0.80)


func _want_side() -> float:
	return minf((_bar.size.y - 20.0) / 2.0, _seat(0).size.x - _face_side() * 0.78)


func _bubble(seat: int) -> Rect2:
	var side := _want_side()
	var many: int = state.guests[seat].wants.size()
	var box := _seat(seat)
	return Rect2(box.end.x - side - 4.0, box.position.y + 4.0 + (box.size.y - 20.0 - side * many) * 0.3, side, side * many + 6.0)


func _want_at(seat: int, i: int) -> Vector2:
	var box := _bubble(seat)
	return Vector2(box.get_center().x, box.position.y + 3.0 + _want_side() * (i + 0.5))


func _crate_at() -> Vector2:
	return _low.position + Vector2(_low.size.y * 0.62, _low.size.y * 0.5)


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	var next := best()
	match next[0]:
		"serve":
			return [_seat(next[1]).get_center()]
		"join":
			return [PackedVector2Array([_middle(next[1]), _middle(next[2])])]
	return [_crate_at()]


func _grey(tone: float, alpha := 1.0) -> Color:
	return Color(tone, tone, tone, alpha)


func _fade(canvas: CanvasItem, rect: Rect2, high: Color, low: Color) -> void:
	canvas.draw_primitive(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]), PackedColorArray([high, high, low, low]), PackedVector2Array())


## What never moves: the bar the guests stand behind, the tiled counter, the shelf below.
func _draw_ground() -> void:
	var clear := Color(0, 0, 0, 0)
	# The wall behind the guests, with a pool of light on it for each.
	var wall := Rect2(_bar.position.x, _bar.position.y - 6.0, _bar.size.x, _bar.size.y + 4.0)
	_fade(_ground, wall, _grey(0.05), _grey(0.17))
	for seat in Counter.SEATS:
		var box := _seat(seat)
		var middle := Vector2(box.get_center().x, wall.position.y + wall.size.y * 0.58)
		var points := PackedVector2Array([middle])
		var inks := PackedColorArray([_grey(0.75, 0.42)])
		var order := PackedInt32Array()
		for k in 24:
			points.append(middle + Vector2.from_angle(TAU * k / 24.0) * Vector2(box.size.x * 0.5, wall.size.y * 0.42))
			inks.append(_grey(0.75, 0.0))
			order.append_array([0, k + 1, (k + 1) % 24 + 1])
		RenderingServer.canvas_item_add_triangle_array(_ground.get_canvas_item(), order, points, inks)
	for x in range(1, 12):  # boards
		var at := wall.position.x + wall.size.x * x / 12.0
		_ground.draw_line(Vector2(at, wall.position.y), Vector2(at, wall.end.y), Color(0, 0, 0, 0.5), 2.0)
	_ground.draw_rect(Rect2(wall.position, Vector2(wall.size.x, 3)), _grey(0.35))
	var ledge := Rect2(_bar.position.x - 6.0, _bar.end.y - 4.0, _bar.size.x + 12.0, 14.0)
	_fade(_ground, Rect2(ledge.position + Vector2(0, 14), Vector2(ledge.size.x, 12)), Color(0, 0, 0, 0.6), clear)
	Shapes.bar(_ground, ledge, 6.0, _grey(0.34))
	_ground.draw_rect(Rect2(ledge.position + Vector2(5, 0), Vector2(ledge.size.x - 10.0, 4)), _grey(0.78))
	var out := _board.grow(9.0)
	Shapes.bar(_ground, Rect2(out.position + Vector2(5, 9), out.size), 16.0, Color(0, 0, 0, 0.55))
	Shapes.bar(_ground, out, 15.0, _grey(0.52))
	Shapes.bar(_ground, out.grow(-3.0), 13.0, _grey(0.05))
	var side := _side()
	for place in Counter.WIDE * Counter.HIGH:
		var at := _middle(place)
		var odd := (place % Counter.WIDE + place / Counter.WIDE) % 2 == 1
		var tone := 0.245 if odd else 0.205
		Shapes.tile(_ground, at, side - 5.0, 0.12, _grey(tone + 0.12))
		Shapes.tile(_ground, at + Vector2(1, 1.5), side - 8.0, 0.12, _grey(tone - 0.05))
		Shapes.tile(_ground, at, side - 9.0, 0.12, _grey(tone))
	# The chain lies on a strip beside the crate.
	var strip := _strip()
	Shapes.bar(_ground, strip.grow(2.0), 14.0, _grey(0.36))
	Shapes.bar(_ground, strip, 13.0, _grey(0.09))


func _strip() -> Rect2:
	var left := _low.position.x + _low.size.y * 1.38
	var high := minf(_low.size.y - 8.0, 104.0)
	return Rect2(left, _low.get_center().y - high / 2.0, _low.end.x - left - 2.0, high)


func _thing(canvas: CanvasItem, kind: int, middle: Vector2, side: float, tone := 1.0, alpha := 1.0) -> void:
	var at := Rect2(middle - Vector2.ONE * side / 2.0, Vector2.ONE * side)
	var from := Rect2(kind % Counter.STEPS * CELL, kind / Counter.STEPS * CELL, CELL, CELL)
	canvas.draw_texture_rect_region(Things, at, from, _grey(tone, alpha))
	if tone > 0.0:
		from.position.y += CELL * 5.0
		canvas.draw_texture_rect_region(Things, at, from, Color(Ui.ACCENT.r * tone, Ui.ACCENT.g * tone, Ui.ACCENT.b * tone, alpha))


func _draw() -> void:
	if not _board.has_area() or state.is_empty():
		return
	var side := _side()
	var shown := side * 1.0
	var wanted := {}
	for seat in Counter.SEATS:
		var one: Dictionary = state.guests[seat]
		for i in one.wants.size():
			if not one.got[i]:
				wanted[one.wants[i]] = true
	var target := _over() if _drag else NONE
	if target >= 0 and target < SEAT and target != _pick:
		var same: bool = state.cells[target] == state.cells[_pick]
		Shapes.tile(self, _middle(target), side - 5.0, 0.12, Ui.ACCENT if same else _grey(0.42))
		Shapes.tile(self, _middle(target), side - 15.0, 0.12, _grey(0.2))
	var flying := {}
	for fly: Array in _flies:
		flying[fly[4]] = true
	for what: int in _glow:
		if what < SEAT:
			_mark(what, 6.0 + 2.0 * sin(_time * 7.0))
	if _show_cursor and _cursor < SEAT:
		_mark(_cursor, 7.0)
	if _pick != NONE:  # those like the one in the hand
		for place in state.cells.size():
			if place != _pick and place != target and state.cells[place] == state.cells[_pick]:
				_frame(place, 4.0, _grey(0.95))
		if not _drag:
			_frame(_pick, 6.0, Ui.ACCENT)
	for place in state.cells.size():
		var kind: int = state.cells[place]
		if kind == Counter.FREE or flying.has(place) or _drag and place == _pick:
			continue
		var big := 1.0
		if _pops.has(place):
			var t: float = _pops[place] / POP
			big = 1.0 + 0.34 * sin(t * PI) * (1.0 - t * 0.4)
		elif place == _pick or place == target:
			big = 1.08
		_thing(self, kind, _middle(place), shown * big)
	for place in state.cells.size():
		if wanted.has(state.cells[place]) and not flying.has(place) and not (_drag and place == _pick):
			_tick(self, _middle(place) + Vector2(side * 0.34, -side * 0.34), 13.0)
	for what: int in _glow:
		if what >= SEAT:
			_mark(what, 5.0 + 2.0 * sin(_time * 7.0))
	if _show_cursor and _cursor >= SEAT:
		_mark(_cursor, 6.0)
	for fly: Array in _flies:
		var t: float = clampf(fly[3] / FLY, 0.0, 1.0)
		t = 1.0 - (1.0 - t) * (1.0 - t)
		var end: float = shown if fly[4] != NONE else _want_side()
		_thing(self, fly[0], fly[1].lerp(fly[2], t) - Vector2(0, sin(t * PI) * 24.0), lerpf(shown, end, t))
	if _drag:
		Shapes.shadow(self, _at + Vector2(0, side * 0.3), side * 0.42, 0.5)
		_thing(self, state.cells[_pick], _hand(), shown * 1.18)
	for paid: Array in _paid:
		var t: float = paid[2] / PAY
		var ink := Color(1, 1, 1, 1.0 - smoothstep(0.7, 1.0, t))
		var at: Vector2 = paid[0] - Vector2(0, 50.0 * (1.0 - pow(1.0 - t, 3.0)))
		Kit.write(self, at + Vector2(2, 3), "+%d" % paid[1], 54, Color(0, 0, 0, ink.a))
		Kit.write(self, at, "+%d" % paid[1], 54, ink)


## The guests, the crate and the chain: drawn again only when they change, as the
## counter moves much more often.
func _draw_people() -> void:
	if _board.has_area() and not state.is_empty():
		for seat in Counter.SEATS:
			_draw_guest(seat)
		_draw_low()


func _tick(canvas: CanvasItem, at: Vector2, r: float) -> void:
	Shapes.disc(canvas, at, r + 3.0, Color.BLACK)
	Shapes.disc(canvas, at, r, Ui.ACCENT)
	canvas.draw_set_transform(at + Vector2(-0.08, 0.42) * r, -0.88)
	Shapes.bar(canvas, Rect2(-r * 0.14, -r * 0.14, r * 1.10, r * 0.28), r * 0.13, Color.BLACK)
	canvas.draw_set_transform(at + Vector2(-0.08, 0.42) * r, 0.80)
	Shapes.bar(canvas, Rect2(-r * 0.50, -r * 0.14, r * 0.64, r * 0.28), r * 0.13, Color.BLACK)
	canvas.draw_set_transform(Vector2.ZERO)


func _draw_guest(seat: int) -> void:
	var one: Dictionary = state.guests[seat]
	var box := _seat(seat)
	var side := _face_side()
	var glad := _leave[seat] >= 0.0
	var ready: bool = glad or Counter.ready(state, seat)
	var come := clampf(_come[seat] / COME, 0.0, 1.0)
	come = 1.0 - pow(1.0 - come, 3.0)
	var gone := smoothstep(0.55, 1.0, _leave[seat] / LEAVE) if glad else 0.0
	var show := come * (1.0 - gone)
	if show <= 0.01:
		return
	var at := Vector2(box.position.x + side * 0.39, _bar.end.y - 2.0)
	var jump := absf(sin(_leave[seat] * 12.0)) * 10.0 * (1.0 - gone) if glad else 0.0
	if _no > 0.0 and _no_at == SEAT + seat:
		at.x += sin(_no * 50.0) * 5.0 * _no / SHAKE
	# A guest comes up from behind the bar, so the picture is cut at the bar.
	var seen := clampf(show, 0.0, 1.0)
	var from := Rect2(one.who * FACE, FACE if ready else 0.0, FACE, FACE * seen)
	var rect := Rect2(at.x - side / 2.0, at.y - side * seen - jump, side, side * seen + jump)
	if jump > 0.0:
		rect.size.y = side * seen + jump
	_people.draw_texture_rect_region(Guests, rect, from)
	from.position.y += FACE * 2.0
	_people.draw_texture_rect_region(Guests, rect, from, Ui.ACCENT)
	# What they ask for.
	var bubble := _bubble(seat)
	var ink := Ui.ACCENT if ready else _grey(0.80)
	ink.a = show
	var tip := Vector2(bubble.position.x - 9.0, minf(bubble.end.y - 24.0, bubble.position.y + bubble.size.y * 0.6))
	_people.draw_primitive(PackedVector2Array([tip, Vector2(bubble.position.x + 3.0, tip.y - 11.0), Vector2(bubble.position.x + 3.0, tip.y + 11.0)]), PackedColorArray([ink, ink, ink]), PackedVector2Array())
	Shapes.bar(_people, bubble.grow(3.0), 16.0, ink)
	Shapes.bar(_people, bubble, 14.0, _grey(0.13, show))
	for i in one.wants.size():
		var middle := _want_at(seat, i)
		var given: bool = one.got[i]
		_thing(_people, one.wants[i], middle, _want_side() * 0.98, 0.4 if given else 1.0, show)
		if show > 0.9 and (given or state.cells.has(one.wants[i])):
			_tick(_people, middle + Vector2(_want_side() * 0.36, _want_side() * 0.32), 13.0)


func _draw_low() -> void:
	var crate := _crate_at()
	var big := _low.size.y * (1.22 - 0.5 * sin(_press / 0.18 * PI) * 0.18)
	var at := Rect2(crate - Vector2(big, big * 1.04) / 2.0, Vector2(big, big))
	_people.draw_texture_rect_region(Things, at, Rect2(0, CELL * 4.0, CELL, CELL))
	_people.draw_texture_rect_region(Things, at, Rect2(0, CELL * 9.0, CELL, CELL), Ui.ACCENT)
	# The chain: what is joined to get what. Steps not made yet are in the dark.
	var strip := _strip()
	var gap := strip.size.x / Counter.STEPS
	var side := minf(gap * 1.06, strip.size.y * 0.92)
	for i in Counter.STEPS:
		var middle := Vector2(strip.position.x + gap * (i + 0.5), strip.get_center().y - 3.0)
		if i == _step:
			Shapes.bar(_people, Rect2(strip.position.x + gap * i + 2.0, strip.end.y - 10.0, gap - 4.0, 6.0), 3.0, Ui.ACCENT)
		_thing(_people, _chain * Counter.STEPS + i, middle, side, 1.0 if i <= _made[_chain] or i == _step else 0.30)


func _mark(what: int, thick: float) -> void:
	if what >= 0 and what < SEAT:
		_frame(what, thick, Ui.ACCENT)
	elif what == CRATE:
		var size := Vector2(_low.size.y * 1.26, _low.size.y * 1.04)
		_outline(Rect2(_crate_at() - size / 2.0, size), thick, Ui.ACCENT)
	elif what >= SEAT:
		_outline(_seat(what - SEAT).grow(1.0), thick, Ui.ACCENT)


## Lies under the thing that stands there.
func _frame(place: int, thick: float, color: Color) -> void:
	var side := _side() - 5.0
	Shapes.tile(self, _middle(place), side, 0.12, color)
	Shapes.tile(self, _middle(place), side - thick * 2.0, 0.12, _grey(0.19))


func _outline(rect: Rect2, thick: float, color: Color) -> void:
	var line := PackedVector2Array()
	var r := 12.0
	for corner: Array in [[rect.position + Vector2(r, r), PI], [Vector2(rect.end.x - r, rect.position.y + r), PI * 1.5], [rect.end - Vector2(r, r), 0.0], [Vector2(rect.position.x + r, rect.end.y - r), PI * 0.5]]:
		for k in 5:
			line.append(corner[0] + Vector2.from_angle(corner[1] + PI * 0.5 * k / 4.0) * r)
	line.append(line[0])
	draw_polyline(line, Color.BLACK, thick + 5.0, true)
	draw_polyline(line, color, thick, true)
