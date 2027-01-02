extends Node2D
## Tidy Shelf: drag things to free spots. Three alike on one shelf are sold and
## go, and what stands behind comes forward. Nothing is timed.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Kit := preload("res://shared/level_kit.gd")
const Save := preload("res://shared/save.gd")
const Shop := preload("res://games/tidy_shelf/shop.gd")
const Things := preload("res://games/tidy_shelf/things.png")

const ID := "tidy_shelf"
const NONE := -1
const ACROSS := 2  # shelves side by side
const ROW := 9  # pictures in a row of things.png
const CELL := Vector2(168, 176)
const STRIP := 54.0  # above the cupboard: moves, and how many three stars allow
const DRAG := 14.0
const SLIDE := 0.16
const SOLD := 0.55
const COME := 0.30
const SHAKE := 0.35

var level := 1
var shop := {}
var moves := 0
var won := false
var hints := 0

var hud := Hud.new()

var _trail: Array = []
var _plan: Array = []  # what hints do next, as long as nothing else is moved
var _pick := NONE  # the spot whose thing is in the hand
var _finger := -1
var _drag := false
var _held := NONE
var _from := Vector2.ZERO
var _at := Vector2.INF
var _cursor := 0
var _show_cursor := false
var _slides: Array = []  # [spot, from where on the screen, seconds]
var _sold: Array = []  # [shelf, kind, seconds]
var _came := {}  # shelf -> seconds since its row came forward
var _opened := {}  # shelf -> seconds since its shutter went up
var _no := 0.0
var _no_at := NONE
var _ending := 0.0
var _streak := 0
var _seen := Rect2()
var _case := Rect2()
var _shelf := Vector2(320, 150)  # the size of one
var _moving := true
var _kit := Kit.new()
var _ground := Node2D.new()
var _think := RandomNumberGenerator.new()


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_ground)
	_ground.show_behind_parent = true
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	hud.setup(self, ID, "TIDY SHELF", "Drag three alike onto one shelf")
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
	shop = Shop.make(level)
	_think.seed = level
	moves = 0
	hints = 0
	won = false
	_trail.clear()
	_plan = shop.answer.duplicate()
	_ending = 0.0
	_streak = 0
	_cursor = 0
	_kit.reset()
	_snap()
	_seen = Rect2()
	hud.message.text = "Shop %d" % level
	hud.show_hint(_words(), 999.0)


func _words() -> String:
	match level:
		1:
			return "Drag three alike onto one shelf"
		2:
			return "Few free spots: think first"
		4:
			return "More things stand behind"
		8:
			return "Each three you sell lifts the shutter"
	return ""


func _snap() -> void:
	_slides.clear()
	_sold.clear()
	_came.clear()
	_opened.clear()
	_no = 0.0
	_let_go()


func _let_go() -> void:
	_pick = NONE
	_held = NONE
	_finger = -1
	_drag = false
	_moving = true


# --- Rules ----------------------------------------------------------------------

## The stars that so many moves are worth.
func stars_for(count: int) -> int:
	var most := 3 if count <= goal() else 2 if count <= goal() + maxi(4, shop.par / 3) else 1
	return mini(most, 2) if hints > 0 else most


func goal() -> int:
	return shop.par + maxi(2, shop.par / 6)


## Takes the thing at one spot to another. `seen_from` is where it is now.
func move(from: int, to: int, seen_from := Vector2.INF) -> bool:
	if won or from < 0 or to < 0 or not Shop.can(shop, from, to):
		return false
	if from / Shop.WIDE == to / Shop.WIDE:
		return false  # the same shelf: nothing would change
	var before := Shop.copy(shop)
	before.par = shop.par
	before.answer = shop.answer
	_trail.append([before, _plan.duplicate()])
	if not _plan.is_empty() and _plan[0][0] == from and _plan[0][1] == to:
		_plan.pop_front()
	else:
		_plan = []
	if seen_from == Vector2.INF:
		seen_from = _spot(from)
	var done := Shop.move(shop, from, to)
	moves += 1
	_slides = _slides.filter(func(slide: Array) -> bool: return slide[0] != from and slide[0] != to)
	if done.set != NONE:
		_streak += 1
		_sold.append([done.on, done.set, 0.0])
		hud.play("good", 1.0 + 0.07 * mini(_streak, 9))
		hud.buzz(25)
		hud.burst(_spot(done.on * Shop.WIDE + 1), Ui.ACCENT, 16)
	else:
		_slides.append([to, seen_from, 0.0])
		hud.play("tap", 1.0)
		hud.buzz(10)
	for shelf: int in done.came:
		_came[shelf] = -0.25 if done.set != NONE and shelf == done.on else 0.0
	for shelf: int in done.opened:
		_opened[shelf] = 0.0
		hud.play("whoosh", 0.9)
	_ground.queue_redraw()
	_moving = true
	if Shop.left(shop) == 0:
		won = true
		_ending = SOLD + 0.1
		hud.show_hint("", 0.0)
	elif Shop.free_spots(shop) == 0:
		hud.play("bad", 1.1)
		hud.show_hint("No free spot is left. Undo is free", 999.0)
	elif level > 1 or moves == 2:
		hud.show_hint("", 0.0)
	return true


func undo() -> void:
	if won:
		return
	if _trail.is_empty():
		_let_go()
		hud.play("tick", 0.7)
		return
	var last: Array = _trail.pop_back()
	shop = last[0]
	_plan = last[1]
	moves -= 1
	_streak = 0
	_snap()
	_ground.queue_redraw()
	hud.play("tick", 0.8)
	hud.show_hint("", 0.0)


## The next move that leads on, or [] when none is found from here.
func _next_step(tries := 2) -> Array:
	if _plan.is_empty() and not won:
		_plan = Shop.solve(shop, _think, tries)
	return _plan[0] if not _plan.is_empty() else []


## Moves one thing for the player. From a dead end it goes back first.
func hint() -> void:
	if won:
		return
	_let_go()
	hints += 1
	var steps := 0
	var next := _next_step()
	while next.is_empty() and not _trail.is_empty():
		var last: Array = _trail.pop_back()
		shop = last[0]
		_plan = last[1]
		moves -= 1
		steps += 1
		next = _next_step(1)
	if steps > 0:
		_snap()
		_ground.queue_redraw()
		hud.play("tick", 0.8)
		hud.show_hint("That was a dead end. Went back %d" % steps, 5.0)
	elif not next.is_empty():
		move(next[0], next[1])
		if not won:
			hud.show_hint("This one goes there", 3.0)


func _refuse(spot: int, why: String) -> void:
	_no = SHAKE
	_no_at = spot
	hud.play("hit", 0.8)
	hud.buzz(20)
	hud.show_hint(why, 4.0)
	_moving = true


## A tap takes a thing in the hand, a second one puts it down.
func tap(spot: int) -> void:
	if won or spot < 0:
		return
	if shop.shut[spot / Shop.WIDE] > 0:
		_refuse(NONE, "%d more sets open this shutter" % shop.shut[spot / Shop.WIDE] if shop.shut[spot / Shop.WIDE] > 1 else "One more set opens this shutter")
		return
	if _pick == NONE or _pick == spot:
		if Shop.thing(shop, spot) == Shop.FREE:
			hud.play("tick", 0.7)
			hud.show_hint("Take a thing first", 3.0)
			return
		_pick = NONE if _pick == spot else spot
		hud.play("tick", 1.2 if _pick != NONE else 0.9)
		_moving = true
		return
	var to := _free_on(spot / Shop.WIDE, spot)
	if to == NONE or spot / Shop.WIDE == _pick / Shop.WIDE:
		if Shop.thing(shop, spot) != Shop.FREE:  # another one instead
			_pick = spot
			hud.play("tick", 1.2)
		else:
			_pick = NONE
			hud.play("tick", 0.9)
	elif move(_pick, to):
		_pick = NONE
	_moving = true


## The free spot of a shelf nearest to the one asked for.
func _free_on(shelf: int, near: int) -> int:
	if shop.shut[shelf] > 0:
		return NONE
	var best := NONE
	for i in Shop.WIDE:
		var spot := shelf * Shop.WIDE + i
		if Shop.thing(shop, spot) == Shop.FREE and (best == NONE or absi(spot - near) < absi(best - near)):
			best = spot
	return best


func advance(delta: float) -> void:
	_kit.advance(delta)
	for list: Array in [_slides, _sold]:
		for i in range(list.size() - 1, -1, -1):
			_moving = true
			list[i][2] += delta
			if list[i][2] >= (SLIDE if list == _slides else SOLD):
				list.remove_at(i)
	for ages: Dictionary in [_came, _opened]:
		for shelf: int in ages.keys():
			_moving = true
			ages[shelf] += delta
			if ages[shelf] >= (COME if ages == _came else 0.5):
				ages.erase(shelf)
	if _no > 0.0:
		_no = maxf(0.0, _no - delta)
		_moving = true
	if _ending > 0.0:
		_ending -= delta
		_moving = true
		if _ending <= 0.0:
			_kit.celebrate(stars_for(moves))


func _done() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "%d moves%s" % [moves, "" if _kit.stars == 3 else ". Three stars: %d moves%s" % [goal(), " and no hints" if hints > 0 else ""]])


# --- Input ----------------------------------------------------------------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _finger >= 0:  # no finger stays on the glass
		_let_go()


func resumed() -> void:
	if _finger >= 0:
		_let_go()
	_seen = Rect2()
	_moving = true


func _spot_at(at: Vector2) -> int:
	if not _case.grow(20.0).has_point(at):
		return NONE
	var place := (at - _case.position) / _shelf
	var x := clampi(int(place.x), 0, ACROSS - 1)
	var y := clampi(int(place.y), 0, _down() - 1)
	var inside := (place.x - x - 0.5) * _shelf.x / _gap() + 1.5
	return (y * ACROSS + x) * Shop.WIDE + clampi(int(inside), 0, Shop.WIDE - 1)


## Where a dragged thing would go.
func _target() -> int:
	var spot := _spot_at(_at - Vector2(0, 30))
	if spot == NONE:
		return NONE
	if spot / Shop.WIDE == _pick / Shop.WIDE:
		return NONE
	return _free_on(spot / Shop.WIDE, spot)


func _hand() -> Vector2:
	return _at + Vector2(0, _size().y * 0.35 - 46.0 * clampf(_at.distance_to(_from) / 60.0, 0.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if _kit.key(event):
		return
	if event is InputEventScreenTouch:
		_show_cursor = false
		_moving = true
		if event.pressed:
			if _finger >= 0 or won:
				return
			_held = _spot_at(event.position)
			if _held == NONE:
				if _pick != NONE:
					_pick = NONE
					hud.play("tick", 0.9)
				return
			_finger = event.index
			_from = event.position
			_at = event.position
		elif event.index == _finger:
			_at = event.position
			if _drag:
				_drop()
			else:
				_finger = -1
				tap(_held)
		return
	if event is InputEventScreenDrag:
		if event.index != _finger or won:
			return
		_at = event.position
		_moving = true
		if not _drag and _at.distance_to(_from) > DRAG and _held != NONE and shop.shut[_held / Shop.WIDE] == 0 and Shop.thing(shop, _held) != Shop.FREE:
			_drag = true
			_pick = _held
			hud.play("tick", 1.2)
		return
	if _finger >= 0 or won:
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
		var wide := ACROSS * Shop.WIDE
		var here := Vector2i(_cursor / Shop.WIDE % ACROSS * Shop.WIDE + _cursor % Shop.WIDE, _cursor / Shop.WIDE / ACROSS)
		here = (here + way).clamp(Vector2i.ZERO, Vector2i(wide - 1, _down() - 1))
		_cursor = (here.y * ACROSS + here.x / Shop.WIDE) * Shop.WIDE + here.x % Shop.WIDE
		hud.play("tick", 1.0)


func _drop() -> void:
	var from := _pick
	var to := _target()
	var seen := _hand()
	var over := _spot_at(_at - Vector2(0, 30))
	_let_go()
	if to != NONE and move(from, to, seen):
		return
	_slides.append([from, seen, 0.0])
	if over != NONE and over / Shop.WIDE != from / Shop.WIDE:
		_refuse(NONE, "That shelf is shut" if shop.shut[over / Shop.WIDE] > 0 else "That shelf is full")
	else:
		hud.play("tick", 0.8)


# --- Drawing --------------------------------------------------------------------

func refresh() -> void:
	var room := hud.area()
	if room != _seen:
		_seen = room
		room = _kit.place(room)
		var down := _down()
		_shelf = Vector2(minf(room.size.x - 24.0, 760.0) / ACROSS, minf((room.size.y - STRIP - 24.0) / down, 218.0))
		var size := Vector2(_shelf.x * ACROSS, _shelf.y * down)
		_case = Rect2(room.get_center().x - size.x / 2.0, room.position.y + STRIP + 12.0 + (room.size.y - STRIP - 24.0 - size.y) * 0.45, size.x, size.y)
		_ground.queue_redraw()
		_moving = true
	if _moving:
		_moving = false
		queue_redraw()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func _down() -> int:
	return ceili(float(shop.shelves.size()) / ACROSS)


func _gap() -> float:
	return (_shelf.x - 26.0) / Shop.WIDE


## How big a thing in front is drawn.
func _size() -> Vector2:
	var wide := minf(_gap() * 1.13, (_shelf.y - 30.0) * CELL.x / CELL.y * 1.06)
	return Vector2(wide, wide * CELL.y / CELL.x)


func _corner(shelf: int) -> Vector2:
	return _case.position + Vector2(shelf % ACROSS, shelf / ACROSS) * _shelf


## Where the foot of a thing stands.
func _spot(spot: int) -> Vector2:
	return _corner(spot / Shop.WIDE) + Vector2(_shelf.x / 2.0 + (spot % Shop.WIDE - 1) * _gap(), _shelf.y - 24.0)


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	var next := _next_step()
	if next.is_empty():
		return []
	var up := Vector2(0, _size().y * 0.45)
	return [PackedVector2Array([_spot(next[0]) - up, _spot(next[1]) - up])]


func _grey(tone: float) -> Color:
	return Color(tone, tone, tone)


## A box that is lighter above than below.
func _fade(rect: Rect2, high: float, low: float) -> void:
	var a := _grey(high)
	var b := _grey(low)
	_ground.draw_primitive(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]), PackedColorArray([a, a, b, b]), PackedVector2Array())


## The cupboard. It is drawn again only when a row or a shutter goes.
func _draw_ground() -> void:
	var out := _case.grow(13.0)
	Shapes.bar(_ground, Rect2(out.position + Vector2(8, 14), out.size), 16.0, Color(0, 0, 0, 0.55))
	Shapes.bar(_ground, out, 14.0, _grey(0.16))
	Shapes.bar(_ground, Rect2(out.position, out.size - Vector2(3, 4)), 14.0, _grey(0.50))
	Shapes.bar(_ground, out.grow(-3.0), 12.0, _grey(0.33))
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	for i in 26:  # the grain of the frame
		var x := out.position.x + 3.0 + dice.randf() * 9.0 if i % 2 else _case.end.x + dice.randf() * 9.0
		var y := lerpf(out.position.y + 16.0, out.end.y - 130.0, dice.randf())
		_ground.draw_line(Vector2(x, y), Vector2(x + dice.randf_range(-1, 1), y + dice.randf_range(30, 110)), _grey(0.26), 1.5)
	for shelf: int in shop.shelves.size():
		var at := _corner(shelf)
		var inside := Rect2(at + Vector2(6, 0), _shelf - Vector2(12, 0))
		# The back wall of boards, dark under the shelf above.
		_fade(Rect2(inside.position, Vector2(inside.size.x, 34)), 0.02, 0.085)
		_fade(Rect2(inside.position + Vector2(0, 34), Vector2(inside.size.x, _shelf.y - 80)), 0.085, 0.145)
		for i in range(1, 6):
			var x := inside.position.x + inside.size.x * i / 6.0
			_ground.draw_line(Vector2(x, at.y + 2), Vector2(x, at.y + _shelf.y - 46), _grey(0.035), 2.0)
		# The board: its top seen from above, its front edge, and a shadow.
		_fade(Rect2(inside.position.x, at.y + _shelf.y - 46, inside.size.x, 30), 0.17, 0.40)
		for i in 9:
			var y := at.y + _shelf.y - 44 + dice.randf() * 26.0
			var x := inside.position.x + dice.randf() * inside.size.x * 0.7
			_ground.draw_line(Vector2(x, y), Vector2(x + inside.size.x * 0.28, y + dice.randf_range(-1, 1)), Color(0, 0, 0, 0.16), 1.5)
		_fade(Rect2(at.x, at.y + _shelf.y - 16, _shelf.x, 4), 0.80, 0.62)
		_fade(Rect2(at.x, at.y + _shelf.y - 12, _shelf.x, 12), 0.46, 0.30)
		# Sides, lit from the left.
		_ground.draw_rect(Rect2(at.x, at.y, 6, _shelf.y - 16), _grey(0.22))
		_ground.draw_rect(Rect2(at.x + _shelf.x - 6, at.y, 6, _shelf.y - 16), _grey(0.42))
		_ground.draw_rect(Rect2(at.x + _shelf.x - 2, at.y, 2, _shelf.y - 16), _grey(0.58))
		# A notch in the edge for every row that waits.
		var rows: int = shop.shelves[shelf].size() - 1
		for i in rows:
			var x := at.x + _shelf.x / 2.0 + (i - (rows - 1) / 2.0) * 22.0
			Shapes.disc(_ground, Vector2(x, at.y + _shelf.y - 7), 7.5, _grey(0.06))
			Shapes.disc(_ground, Vector2(x, at.y + _shelf.y - 7), 5.0, _grey(0.95))


func _thing(kind: int, foot: Vector2, size: Vector2, tone := 1.0) -> void:
	var at := Rect2(foot - Vector2(size.x / 2.0, size.y * 0.950), size)
	var from := Rect2(Vector2(kind % ROW, kind / ROW) * CELL, CELL)
	draw_texture_rect_region(Things, at, from, _grey(tone))
	from.position.y += CELL.y * 2.0
	draw_texture_rect_region(Things, at, from, Color(Ui.ACCENT.r * tone, Ui.ACCENT.g * tone, Ui.ACCENT.b * tone))


func _draw() -> void:
	if not _case.has_area() or shop.is_empty():
		return
	_draw_strip()
	var size := _size()
	var sliding := {}
	for slide: Array in _slides:
		sliding[slide[0]] = true
	var target := _target() if _drag else NONE
	for shelf: int in shop.shelves.size():
		if shop.shut[shelf] > 0:
			_draw_shutter(shelf, 0.0)
			continue
		var rows: Array = shop.shelves[shelf]
		var come := clampf(_came[shelf] / COME, 0.0, 1.0) if _came.has(shelf) else 1.0
		come = come * come * (3.0 - 2.0 * come)
		if rows.size() > 1:
			for i in Shop.WIDE:
				if rows[1][i] != Shop.FREE:
					_thing(rows[1][i], _spot(shelf * Shop.WIDE + i) + Vector2(_gap() * 0.13, -17.0), size * 0.84, 0.27 * come)
		for i in Shop.WIDE:
			var spot := shelf * Shop.WIDE + i
			var kind: int = rows[0][i]
			if kind == Shop.FREE or sliding.has(spot) or _drag and spot == _pick:
				continue
			var foot := _spot(spot)
			if _no > 0.0 and spot == _no_at:
				foot.x += sin(_no * 60.0) * 6.0 * _no / SHAKE
			if spot == _pick:
				_mark(spot)
				foot.y -= 10.0
			var back := 1.0 - come
			_thing(kind, foot + Vector2(_gap() * 0.13, -17.0) * back, size * (1.0 - 0.16 * back), 1.0 - 0.73 * back)
		if _opened.has(shelf):
			_draw_shutter(shelf, _opened[shelf] / 0.5)
	if _pick != NONE:
		for shelf: int in shop.shelves.size():  # where it could go
			if shop.shut[shelf] == 0 and shelf != _pick / Shop.WIDE:
				for i in Shop.WIDE:
					var spot := shelf * Shop.WIDE + i
					if Shop.thing(shop, spot) == Shop.FREE and not _busy(shelf):
						_free_mark(spot, spot == target)
	if _show_cursor:
		_mark(_cursor, 6.0)
	for slide: Array in _slides:
		var t: float = 1.0 - pow(1.0 - slide[2] / SLIDE, 2.0)
		var kind := Shop.thing(shop, slide[0])
		if kind != Shop.FREE:
			_thing(kind, slide[1].lerp(_spot(slide[0]), t), size * lerpf(1.12, 1.0, t))
	for sold: Array in _sold:
		_draw_sold(sold, size)
	if _drag:
		if target != NONE:
			_thing(Shop.thing(shop, _pick), _spot(target), size, 0.45)
		_thing(Shop.thing(shop, _pick), _hand(), size * 1.16)


func _busy(shelf: int) -> bool:
	return _sold.any(func(sold: Array) -> bool: return sold[0] == shelf)


## Three that go: they jump, come together and shrink away.
func _draw_sold(sold: Array, size: Vector2) -> void:
	var t: float = sold[2] / SOLD
	for i in Shop.WIDE:
		var foot := _spot(sold[0] * Shop.WIDE + i)
		var middle := _spot(sold[0] * Shop.WIDE + 1)
		var near := smoothstep(0.35, 0.85, t)
		var big := (1.0 + 0.16 * sin(minf(t * 2.4, 1.0) * PI)) * (1.0 - smoothstep(0.6, 1.0, t))
		if big > 0.03:
			_thing(sold[1], foot.lerp(middle, near) - Vector2(0, sin(minf(t * 2.0, 1.0) * PI * 0.5) * 26.0 + size.y * 0.4 * (1.0 - big)), size * big)


## A frame round a spot.
func _mark(spot: int, thick := 5.0) -> void:
	var size := _size()
	var rect := Rect2(_spot(spot) - Vector2(_gap() * 0.48, size.y * 0.96), Vector2(_gap() * 0.96, size.y * 1.0 + 4.0))
	_round_frame(rect, thick, Ui.ACCENT)


func _round_frame(rect: Rect2, thick: float, color: Color) -> void:
	var line := PackedVector2Array()
	var r := 14.0
	for corner: Array in [[rect.position + Vector2(r, r), PI], [Vector2(rect.end.x - r, rect.position.y + r), PI * 1.5], [rect.end - Vector2(r, r), 0.0], [Vector2(rect.position.x + r, rect.end.y - r), PI * 0.5]]:
		for k in 5:
			line.append(corner[0] + Vector2.from_angle(corner[1] + PI * 0.5 * k / 4.0) * r)
	line.append(line[0])
	draw_polyline(line, Color.BLACK, thick + 5.0)
	draw_polyline(line, color, thick, true)


func _free_mark(spot: int, chosen: bool) -> void:
	draw_set_transform(_spot(spot) + Vector2(0, -3), 0.0, Vector2(1.0, 0.30))
	Shapes.ring(self, Vector2.ZERO, _gap() * 0.42, 0.2 if chosen else 0.1, Ui.ACCENT if chosen else _grey(0.85))
	draw_set_transform(Vector2.ZERO)


## Slats that hide a shelf until enough sets are sold. `up` is how far it is open.
func _draw_shutter(shelf: int, up: float) -> void:
	var at := _corner(shelf) + Vector2(6, 0)
	var size := _shelf - Vector2(12, 16)
	var high := size.y * (1.0 - smoothstep(0.0, 1.0, up))
	var slat := size.y / 9.0
	var y := high
	while y > 0.0:
		var top := maxf(0.0, y - slat)
		var a := _grey(0.52)
		var b := _grey(0.24)
		draw_primitive(PackedVector2Array([at + Vector2(0, top), at + Vector2(size.x, top), at + Vector2(size.x, y), at + Vector2(0, y)]), PackedColorArray([a, a, b, b]), PackedVector2Array())
		draw_line(at + Vector2(0, y), at + Vector2(size.x, y), _grey(0.05), 2.5)
		y -= slat
	if up > 0.0:
		return
	Shapes.bar(self, Rect2(at.x + size.x / 2.0 - 40.0, at.y + size.y - 15.0, 80.0, 9.0), 4.0, _grey(0.9))
	var middle := at + Vector2(size.x / 2.0, size.y * 0.46)
	Shapes.disc(self, middle + Vector2(3, 5), 42.0, Color(0, 0, 0, 0.5))
	Shapes.disc(self, middle, 41.0, _grey(0.05))
	Shapes.sphere(self, middle, 37.0, Color.WHITE)
	Shapes.disc(self, middle, 31.0, _grey(0.95))
	Kit.write(self, middle, str(shop.shut[shelf]), 44, Color.BLACK)


func _draw_strip() -> void:
	var font := ThemeDB.fallback_font
	var y := _case.position.y - 13.0 - 20.0
	draw_string(font, Vector2(_case.position.x - 8.0, y), "Moves %d" % moves, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)
	var right := _case.end.x + 8.0
	var now := stars_for(moves)
	var words := "up to %d" % (goal() if now == 3 or now == 2 and hints > 0 and moves <= goal() else goal() + maxi(4, shop.par / 3)) if now > 1 else ""
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	draw_string(font, Vector2(right - wide, y), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, _grey(0.85))
	for i in 3:
		Kit.star(self, Vector2(right - wide - 98.0 + i * 36.0, y - 11.0), 17.0, Color.WHITE if i < now else Ui.DIM)
