extends Node2D
## Spot Rules: lay all dominoes on the outlined ground, so that every area keeps
## the rule on its tag.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/spot_rules/logic.gd")

const RULES := {1: "DRAG DOMINOES UP, TAP ONE TO TURN IT", 2: "TAP AN EMPTY AREA TO READ ITS RULE", 3: "A NUMBER COUNTS ALL SPOTS OF ITS AREA"}
const TRAY := Vector2i(-1, 0)
const LIFT := 0.75  # how far above the finger a domino floats, in cells
const FAR := 16.0  # a finger that moves less than this only taps
const GLIDE := 0.16
const PIPS := [[], [4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8]]  # of nine places
const TRIES := 3000  # a hint may think this long, about 15 ms on a PC

var level := 1
var board := {}
var spots: Array = []  # where each domino lies, see logic.gd
var won := false
var hinted := 0

var hud := Hud.new()

var _trail: Array = []
var _plan: Array = []  # the answer the hints follow
var _areas: Array = []
var _states := PackedInt32Array()  # Logic.judge() of each area
var _shown := -1  # the domino a hint shows
var _held := -1  # the domino under the finger, or carried with the keys
var _lifted := false  # it has left its place
var _finger := -1
var _from := Vector2.ZERO
var _at := Vector2.ZERO  # the middle of the held domino
var _half := 0  # the half that was touched
var _by_keys := false
var _key := Vector2i.ZERO  # the cell of its first half then, as x and y
var _key_way := 0
var _cursor := Vector2i(0, -1)  # a cell, or x in the tray with y = -1
var _show_cursor := false
var _glide := {}  # domino -> [from here, this big, seconds]
var _hop := {}  # area -> seconds since its state changed
var _glow := -1.0
var _ground := Rect2()  # where the cells are
var _unit := 100.0
var _tray := Rect2()
var _slot := 110.0
var _moving := true
var _under := Node2D.new()
var _kit := Kit.new()


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_under)
	_under.show_behind_parent = true
	_under.draw.connect(_draw_ground)
	add_child(_under)
	hud.setup(self, "spot_rules", "SPOT RULES", RULES[1])
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("spot_rules") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	board = Logic.deal(level)
	spots = board.tiles.map(func(_tile: Vector2i) -> Vector2i: return TRAY)
	_plan = board.answer
	_areas = Logic.areas(board)
	_states.resize(_areas.size())
	_states.fill(0)
	won = false
	hinted = 0
	_trail.clear()
	_shown = -1
	_held = -1
	_lifted = false
	_finger = -1
	_cursor = Vector2i(0, -1)
	_glide.clear()
	_hop.clear()
	_glow = -1.0
	_ground = Rect2()
	_kit.reset()
	hud.title.text = "BOARD %d" % level
	hud.show_hint(RULES.get(level, ""), 9999.0)
	_changed()


## A rule in words.
func words(area: int) -> String:
	var rule: Vector2i = board.rules[area]
	var spot := "spot" if rule.y == 1 else "spots"
	match rule.x:
		Logic.SUM:
			return "This area: %d %s in all" % [rule.y, spot]
		Logic.ALIKE:
			return "This area: all halves alike"
		Logic.DIFFER:
			return "This area: no two halves alike"
		Logic.MORE:
			return "This area: more than %d %s" % [rule.y, spot]
		Logic.LESS:
			return "This area: fewer than %d spots" % rule.y
	return "This area: anything goes"


func _changed() -> void:
	_moving = true
	var values := Logic.values_of(board, spots)
	var kept := 0
	var all := 0
	var worse := -1
	var better := false
	for area in _areas.size():
		var state := Logic.judge(board.rules[area], _areas[area], values)
		if state != _states[area]:
			if board.rules[area].x != Logic.NONE:
				_hop[area] = 0.0
			if state < 0:
				worse = area
			better = better or state > 0 and board.rules[area].x != Logic.NONE
			_states[area] = state
		if board.rules[area].x != Logic.NONE:
			all += 1
			kept += int(state > 0)
	hud.message.text = "%d of %d rules kept" % [kept, all]
	if won:
		return
	if kept == all and not values_open(values):
		won = true
		_held = -1
		_finger = -1
		_glow = 0.0
		hud.message.text = "Every rule kept!"
		hud.show_hint("", 0.0)
		_kit.celebrate(rating())
	elif worse >= 0:
		hud.play("hit", 0.9)
		hud.show_hint(words(worse), 9999.0)
	elif better:
		hud.play("good", 0.85 + kept * 0.06)


func values_open(values: PackedInt32Array) -> bool:
	return range(values.size()).any(func(cell: int) -> bool: return board.region[cell] >= 0 and values[cell] < 0)


func rating() -> int:
	return 3 if hinted == 0 else 2 if hinted <= 2 else 1


func _finish() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "Every rule, and no hints" if _kit.stars == 3 else "Three stars: no hints")


func _unshow() -> void:
	if _shown >= 0:
		_shown = -1
		hud.show_hint("", 0.0)
	_moving = true


# --- Moves ---

func cells_of(spot: Vector2i) -> Array:
	return [] if spot.x < 0 else [spot.x, Logic.beside(spot.x, spot.y, board.cols, board.rows)]


## Whether both halves would lie on the ground.
func on_ground(spot: Vector2i) -> bool:
	var other := Logic.beside(spot.x, spot.y, board.cols, board.rows)
	return board.region[spot.x] >= 0 and other >= 0 and board.region[other] >= 0


func domino_at(cell: int) -> int:
	for i in spots.size():
		if cell in cells_of(spots[i]):
			return i
	return -1


## Lays a domino; whatever lies there goes back to the tray.
func put(i: int, spot: Vector2i) -> bool:
	if won or spot.x >= 0 and not on_ground(spot):
		return false
	if spots[i] == spot:
		_moving = true
		return true
	_trail.append(spots.duplicate())
	_unshow()
	var old := spots.duplicate()
	var cells := cells_of(spot)
	for other in spots.size():
		if other != i and cells_of(spots[other]).any(func(cell: int) -> bool: return cell in cells):
			spots[other] = Vector2i(-1, spots[other].y)
	spots[i] = spot
	_slide(old)
	hud.play("tap" if spot.x >= 0 else "whoosh", 0.8 + board.tiles[i].x * 0.03 if spot.x >= 0 else 1.2)
	hud.buzz()
	_changed()
	return true


## A quarter turn round the half that was touched; where that is not free the
## halves change places.
func turn(i: int, half := 0) -> void:
	if won:
		return
	var spot: Vector2i = spots[i]
	var next := Vector2i(-1, (spot.y + 1) % 4)
	if spot.x >= 0:
		var cells := cells_of(spot)
		next.x = cells[half]
		if half == 1:
			# The second half stays, so the first one goes to its other side.
			next.x = Logic.beside(cells[1], (next.y + 2) % 4, board.cols, board.rows)
		if next.x < 0 or not on_ground(next) or cells_of(next).any(func(cell: int) -> bool: return not domino_at(cell) in [-1, i]):
			next = Vector2i(cells[1], (spot.y + 2) % 4)
	_trail.append(spots.duplicate())
	_unshow()
	spots[i] = next
	hud.play("tick", 1.0 + next.y * 0.08)
	_changed()


func undo() -> void:
	_let_go()
	if won or _trail.is_empty():
		return
	var old := spots
	spots = _trail.pop_back()
	_slide(old)
	_unshow()
	hud.play("tick", 0.7)
	_changed()


func clear() -> void:
	_let_go()
	if won or not spots.any(func(spot: Vector2i) -> bool: return spot.x >= 0):
		return
	_trail.append(spots)
	var old := spots
	spots = spots.map(func(spot: Vector2i) -> Vector2i: return Vector2i(-1, spot.y))
	_slide(old)
	_unshow()
	hud.play("whoosh", 0.8)
	_changed()


func _let_go() -> void:
	_held = -1
	_lifted = false
	_finger = -1
	_by_keys = false
	_moving = true


## Whether a domino lies as the plan says. A double may lie either way round.
func _as_planned(i: int) -> bool:
	if spots[i] == _plan[i]:
		return true
	return board.tiles[i].x == board.tiles[i].y and spots[i].x >= 0 and cells_of(_plan[i])[1] == spots[i].x and cells_of(spots[i])[1] == _plan[i].x


## The first press shows where a domino goes, the second lays it. Hints go on
## from what lies there, if that can still come right.
func hint() -> void:
	_let_go()
	if won:
		return
	if _shown >= 0:
		put(_shown, _plan[_shown])
		return
	hinted += 1
	var there := range(spots.size()).filter(func(i: int) -> bool: return spots[i].x >= 0)
	if not there.all(_as_planned):
		var found := Logic.search(board, spots, TRIES)
		_plan = found.found[0] if found.found.size() else board.answer
	# Wrong ones first, then one beside what lies there already.
	var left := range(spots.size()).filter(func(i: int) -> bool: return not _as_planned(i))
	var wrong := left.filter(func(i: int) -> bool: return spots[i].x >= 0)
	_shown = wrong[0] if wrong.size() else left[0]
	hud.play("tick", 1.3)
	hud.show_hint("This one goes there. Hint again to lay it", 9999.0)
	_moving = true


## Turns a domino if needed and drags it to its place.
func show_how() -> Array:
	var best := -1
	for i in spots.size():
		if spots[i].x < 0 and (best < 0 or posmod(_plan[i].y - spots[i].y, 4) < posmod(_plan[best].y - spots[best].y, 4)):
			best = i
	if best < 0:
		return []
	var steps: Array = []
	for i in posmod(_plan[best].y - spots[best].y, 4):
		steps.append(_slot_at(best))
	steps.append(PackedVector2Array([_slot_at(best), _middle(_plan[best]) + Vector2(0, _unit * LIFT)]))
	return steps


func advance(delta: float) -> void:
	for i: int in _glide.keys():
		_glide[i][2] += delta
		_moving = true
		if _glide[i][2] >= GLIDE:
			_glide.erase(i)
	for area: int in _hop.keys():
		_hop[area] += delta
		_moving = true
		if _hop[area] >= 0.35:
			_hop.erase(area)
	if _glow >= 0.0 and _glow < 2.0:
		_glow += delta
		_moving = true
	_kit.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


# --- Places ---

func refresh() -> void:
	var space := _kit.place(hud.area())
	var count := spots.size()
	var per := count if count <= 5 else (count + 1) / 2
	var slot := minf(space.size.x / per, 136.0)
	var tall := slot * (1 if count <= 5 else 2)
	var tray := Rect2(space.get_center().x - slot * per / 2.0, space.end.y - tall - 8.0, slot * per, tall)
	var room := Rect2(space.position + Vector2(6, 16), Vector2(space.size.x - 12.0, tray.position.y - space.position.y - 44.0))
	var unit := minf(minf(room.size.x / board.cols, room.size.y / board.rows), 132.0)
	var size := Vector2(board.cols, board.rows) * unit
	var ground := Rect2(room.get_center() - size / 2.0, size)
	if ground != _ground or tray != _tray:
		_ground = ground
		_unit = unit
		_tray = tray
		_slot = slot
		_moving = true
		_under.queue_redraw()
	if _moving:
		_moving = false
		queue_redraw()


func _corner(cell: int) -> Vector2:
	return _ground.position + Vector2(cell % int(board.cols), cell / int(board.cols)) * _unit


func _centre(cell: int) -> Vector2:
	return _corner(cell) + Vector2(_unit, _unit) / 2.0


## The middle of a domino that lies on the ground.
func _middle(spot: Vector2i) -> Vector2:
	return _centre(spot.x) + Vector2(Logic.WAYS[spot.y]) * _unit / 2.0


func _slot_at(i: int) -> Vector2:
	var per := roundi(_tray.size.x / _slot)
	return _tray.position + (Vector2(i % per, i / per) + Vector2(0.5, 0.5)) * _slot


## Half the length of a domino in the tray.
func _small() -> float:
	return _slot * 0.44


func _home(i: int, spot: Vector2i) -> Vector2:
	return _slot_at(i) if spot.x < 0 else _middle(spot)


## Dominoes that changed places glide there.
func _slide(old: Array) -> void:
	for i in spots.size():
		if i == _held and _lifted:
			_glide[i] = [_at, _unit, 0.0]
		elif spots[i].x != old[i].x:
			_glide[i] = [_home(i, old[i]), _small() if old[i].x < 0 else _unit, 0.0]


func _cell_at(point: Vector2) -> int:
	if not _ground.has_point(point):
		return -1
	var at := Vector2i(((point - _ground.position) / _unit).floor()).clamp(Vector2i.ZERO, Vector2i(board.cols - 1, board.rows - 1))
	return at.y * int(board.cols) + at.x


## Where the held domino would land, or x = -1.
func landing() -> Vector2i:
	if _held < 0 or not _lifted:
		return TRAY
	if _by_keys:
		var spot := Vector2i(_key.y * int(board.cols) + _key.x, _key_way)
		return spot if on_ground(spot) else TRAY
	var way: int = spots[_held].y
	var best := TRAY
	var least := _unit * 0.75
	for cell: int in board.region.size():
		var spot := Vector2i(cell, way)
		if on_ground(spot) and _middle(spot).distance_to(_at) < least:
			least = _middle(spot).distance_to(_at)
			best = spot
	return best


# --- Input ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_show_cursor = false
		_moving = true
		if event.pressed and _finger == -1:
			_press(event.position, event.index)
		elif not event.pressed and event.index == _finger:
			_release()
	elif event is InputEventScreenDrag and event.index == _finger:
		if not _lifted and event.position.distance_to(_from) > FAR:
			_lifted = true
			hud.play("tick", 1.3)
		if _lifted:
			_at = event.position - Vector2(0, _unit * LIFT)
			_moving = true
	elif _finger == -1:
		_keys(event)


func _press(point: Vector2, finger: int) -> void:
	_let_go()
	if won:
		return
	var i := -1
	_half = 0
	var cell := _cell_at(point)
	if cell >= 0 and board.region[cell] >= 0:
		i = domino_at(cell)
		if i < 0:
			hud.play("tick", 0.9)
			hud.show_hint(words(board.region[cell]), 9999.0)
			_hop[board.region[cell]] = 0.0
			return
		_half = cells_of(spots[i]).find(cell)
	elif _tray.grow(6.0).has_point(point):
		for each in spots.size():
			if spots[each].x < 0 and Rect2(_slot_at(each), Vector2.ZERO).grow(_slot / 2.0).has_point(point):
				i = each
	if i < 0:
		return
	_held = i
	_finger = finger
	_from = point
	_at = _home(i, spots[i])
	hud.play("tap", 1.1)


func _release() -> void:
	var i := _held
	if i < 0:
		_let_go()
		return
	if not _lifted:
		_let_go()
		turn(i, _half)
		return
	var spot := landing()
	put(i, Vector2i(spot.x, spots[i].y))
	_let_go()


## Arrows go round the tray and the ground, Space takes and lays, T turns.
func _keys(event: InputEvent) -> void:
	if _kit.key(event) or won:
		return
	var way := Kit.way(event)
	var turns: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T
	if way == Vector2i.ZERO and not turns and not event.is_action_pressed("ui_accept"):
		return
	_moving = true
	_show_cursor = true
	if _held >= 0:
		if turns:
			_key_way = (_key_way + 1) % 4
			hud.play("tick", 1.1)
		elif way == Vector2i.ZERO:
			_drop()
		elif way == Vector2i.DOWN and _key.y == int(board.rows) - 1:
			var i := _held
			put(i, Vector2i(-1, _key_way))
			_let_go()
			_cursor = Vector2i(i, -1)
			return
		else:
			_key = (_key + way).clamp(Vector2i.ZERO, Vector2i(board.cols - 1, board.rows - 1))
			hud.play("tick", 0.9)
		_float()
		return
	var on := _cursor.x if _cursor.y < 0 else domino_at(_cursor.y * int(board.cols) + _cursor.x)
	if way != Vector2i.ZERO:
		_step(way)
	elif on < 0:
		var area: int = board.region[_cursor.y * int(board.cols) + _cursor.x]
		hud.play("tick", 0.9)
		hud.show_hint(words(area) if area >= 0 else "Arrows move, Space takes, T turns", 9999.0)
	elif _cursor.y < 0 and spots[on].x >= 0:
		hud.play("tick", 0.7)  # an empty place in the tray
	elif turns:
		turn(on, 0 if _cursor.y < 0 else cells_of(spots[on]).find(_cursor.y * int(board.cols) + _cursor.x))
	else:
		_held = on
		_by_keys = true
		_lifted = true
		_key_way = spots[on].y
		_key = Vector2i(board.cols / 2, board.rows / 2) if spots[on].x < 0 else Vector2i(spots[on].x % int(board.cols), spots[on].x / int(board.cols))
		hud.play("tap", 1.1)
		hud.show_hint("Arrows move, T turns, Space lays", 9999.0)
		_float()


func _float() -> void:
	if _held >= 0:
		_at = _middle(Vector2i(_key.y * int(board.cols) + _key.x, _key_way)) - Vector2(0, _unit * 0.1)


func _drop() -> void:
	var spot := landing()
	if spot.x < 0:
		hud.play("hit", 0.8)
		return
	hud.show_hint("", 0.0)
	put(_held, spot)
	_let_go()
	_cursor = _key
	for i in spots.size():
		if spots[i].x < 0:
			_cursor = Vector2i(i, -1)
			break


func _step(way: Vector2i) -> void:
	var per := roundi(_tray.size.x / _slot)
	var to := _cursor
	if _cursor.y >= 0:
		to += way
		if to.y >= int(board.rows):
			to = Vector2i(mini(to.x, per - 1), -1)
		to = to.clamp(Vector2i(0, -1 if to.y < 0 and way == Vector2i.DOWN else 0), Vector2i(maxi(board.cols, per) - 1 if to.y < 0 else int(board.cols) - 1, board.rows - 1))
	else:
		var at := _cursor.x + way.x + way.y * per
		if at < 0 and way.y < 0:
			to = Vector2i(mini(_cursor.x, board.cols - 1), board.rows - 1)
		elif at >= 0 and at < spots.size():
			to.x = at
	if to != _cursor:
		_cursor = to
		hud.play("tick", 1.0)


# --- Drawing ---

func _tones() -> Array:
	var found: Array = []
	for area in _areas.size():
		var used := {}
		for cell in _areas[area]:
			for way in 4:
				var other := Logic.beside(cell, way, board.cols, board.rows)
				if other >= 0 and board.region[other] >= 0 and board.region[other] < area:
					used[found[board.region[other]]] = true
		var tone := 0
		while used.has(tone):
			tone += 1
		found.append(tone)
	return found


func _draw_ground() -> void:
	if board.is_empty():
		return
	var tones := _tones()
	for layer in 3:
		for area in _areas.size():
			var tone: float = [0.2, 0.34, 0.12, 0.27, 0.42][mini(tones[area], 4)]
			var ink := Color(tone, tone, tone)
			for cell in _areas[area]:
				if layer == 0:
					Shapes.tile(_under, _centre(cell), _unit + 18.0, 0.14, Color(0.02, 0.02, 0.02))
				else:
					_draw_cell(cell, 3.0 if layer == 1 else 7.0, Color(0.78, 0.78, 0.78) if layer == 1 else ink)
	# Inner corners of an area need their bit of line too.
	for cell: int in board.region.size():
		if board.region[cell] < 0:
			continue
		for way in 4:
			var a := Logic.beside(cell, way, board.cols, board.rows)
			var b := Logic.beside(cell, (way + 1) % 4, board.cols, board.rows)
			if a < 0 or b < 0 or board.region[a] != board.region[cell] or board.region[b] != board.region[cell]:
				continue
			var c := Logic.beside(a, (way + 1) % 4, board.cols, board.rows)
			if board.region[c] != board.region[cell]:
				var out := Vector2(Logic.WAYS[way] + Logic.WAYS[(way + 1) % 4])
				var at := _centre(cell) + out * _unit / 2.0
				_under.draw_rect(Rect2(at, Vector2.ZERO).expand(at - out * 7.0), Color(0.78, 0.78, 0.78))
				_under.draw_rect(Rect2(at, Vector2.ZERO).expand(at - out * 3.0), Color(0.02, 0.02, 0.02))
	# The tray: a shallow dent for every domino.
	Shapes.bar(_under, _tray.grow(7.0), 24.0, Color(0.4, 0.4, 0.4))
	Shapes.bar(_under, _tray.grow(4.0), 21.0, Color(0.07, 0.07, 0.07))
	for i in spots.size():
		Shapes.tile(_under, _slot_at(i), _slot - 8.0, 0.16, Color(0.14, 0.14, 0.14))


## One cell, drawn in where the next one belongs to another area.
func _draw_cell(cell: int, gap: float, ink: Color) -> void:
	var rect := Rect2(_corner(cell), Vector2(_unit, _unit))
	for way in 4:
		var other := Logic.beside(cell, way, board.cols, board.rows)
		if other < 0 or board.region[other] != board.region[cell]:
			rect = rect.grow_side([SIDE_RIGHT, SIDE_BOTTOM, SIDE_LEFT, SIDE_TOP][way], -gap)
	_under.draw_rect(rect, ink)


func _draw() -> void:
	for i in spots.size():
		if i == _held and _lifted:
			continue
		var at := _home(i, spots[i])
		var unit := _small() if spots[i].x < 0 else _unit
		if _glide.has(i):
			continue
		_draw_domino(i, at, unit, spots[i].y)
	for i: int in _glide:
		if i == _held and _lifted:
			continue
		var done := smoothstep(0.0, 1.0, _glide[i][2] / GLIDE)
		_draw_domino(i, _glide[i][0].lerp(_home(i, spots[i]), done), lerpf(_glide[i][1], _small() if spots[i].x < 0 else _unit, done), spots[i].y)
	var target := landing()
	if target.x >= 0:
		_outline(_middle(target), _unit, target.y)
	if _shown >= 0:
		_outline(_middle(_plan[_shown]), _unit, _plan[_shown].y)
		for half in 2:
			_draw_half(_centre(cells_of(_plan[_shown])[half]), _unit * 0.8, board.tiles[_shown].y if half else board.tiles[_shown].x, Ui.ACCENT, true)
		_outline(_home(_shown, spots[_shown]), _small() if spots[_shown].x < 0 else _unit, spots[_shown].y)
	for area in _areas.size():
		_draw_tag(area)
	if _held >= 0 and _lifted:
		_draw_domino(_held, _at, _unit, _key_way if _by_keys else spots[_held].y, true)
	elif _show_cursor and not won:
		if _cursor.y < 0:
			_box(Rect2(_slot_at(_cursor.x), Vector2.ZERO).grow(_slot / 2.0 - 5.0))
		else:
			_box(Rect2(_corner(_cursor.y * int(board.cols) + _cursor.x), Vector2(_unit, _unit)).grow(-4.0))


func _box(rect: Rect2) -> void:
	draw_rect(rect, Color.BLACK, false, 13.0)
	draw_rect(rect, Ui.ACCENT, false, 6.0)


## The outline of a domino, `unit` being half its length.
func _shape(at: Vector2, unit: float, way: int) -> Rect2:
	return Rect2(at, Vector2.ZERO).grow_individual(
		unit if way % 2 == 0 else unit / 2.0, unit / 2.0 if way % 2 == 0 else unit,
		unit if way % 2 == 0 else unit / 2.0, unit / 2.0 if way % 2 == 0 else unit).grow(-unit * 0.085)


func _outline(at: Vector2, unit: float, way: int) -> void:
	_box(_shape(at, unit, way).grow(1.0 if unit == _unit else 6.0))


func _draw_domino(i: int, at: Vector2, unit: float, way: int, high := false) -> void:
	var rect := _shape(at, unit, way)
	var round := unit * 0.17
	if high:
		Shapes.bar(self, rect.grow(10.0), round + 10.0, Color.BLACK)
		Shapes.bar(self, rect.grow(6.0), round + 6.0, Ui.ACCENT)
	elif won and _glow > 0.1 + i * 0.07:
		Shapes.bar(self, rect.grow(5.0), round + 5.0, Ui.ACCENT)
	Shapes.bar(self, rect.grow(maxf(2.0, unit * 0.03)), round + 2.0, Color.BLACK)
	# A thick lower edge, like the buttons have.
	Shapes.bar(self, rect, round, Color(0.6, 0.6, 0.6))
	Shapes.bar(self, rect.grow_side(SIDE_BOTTOM, -unit * 0.055), round, Color(0.95, 0.95, 0.95))
	var on := Vector2(Logic.WAYS[way]) * unit / 2.0
	var along := on.orthogonal() * 0.56
	draw_line(at - along, at + along, Color(0.55, 0.55, 0.55), maxf(2.0, unit * 0.035))
	_draw_half(at - on, unit, board.tiles[i].x, Color.BLACK)
	_draw_half(at + on, unit, board.tiles[i].y, Color.BLACK)


func _draw_half(at: Vector2, unit: float, value: int, ink: Color, edge := false) -> void:
	for place: int in PIPS[value]:
		var pip := at + Vector2((place % 3 - 1) * 0.235, (place / 3 - 1) * 0.205) * unit
		if edge:
			Shapes.disc(self, pip, unit * 0.13, Color.BLACK)
		Shapes.disc(self, pip, unit * 0.084, ink)


## The tag hangs over the upper edge of an area, in the middle of its first cell,
## where no domino has a spot.
func _draw_tag(area: int) -> void:
	var rule: Vector2i = board.rules[area]
	if rule.x == Logic.NONE:
		return
	var state := _states[area]
	var tall := clampf(_unit * 0.28, 25.0, 37.0)
	var points := maxi(24, int(tall * 0.9))
	var text := ""
	match rule.x:
		Logic.SUM:
			text = str(rule.y)
		Logic.MORE:
			text = "> %d" % rule.y
		Logic.LESS:
			text = "< %d" % rule.y
	var wide := tall * 1.35
	if text != "":
		wide = maxf(wide, ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x + tall * 0.5)
	var at := _centre(_areas[area][0]) + Vector2(0, -_unit * 0.46)
	if _hop.has(area):
		var late: float = _hop[area] / 0.35
		if state < 0:
			at.x += sin(late * 20.0) * 7.0 * (1.0 - late)
		else:
			at.y -= sin(late * PI) * 9.0
	# Open: white on black. Kept: quiet. Broken: black on white, with teeth.
	var ink := Color.WHITE if state == 0 else Color(0.62, 0.62, 0.62) if state > 0 else Color.BLACK
	var rect := Rect2(at, Vector2.ZERO).grow_individual(wide / 2.0, tall / 2.0, wide / 2.0, tall / 2.0)
	if state < 0:
		for side: float in [-1.0, 1.0]:
			for up: float in [-0.25, 0.25]:
				var root := at + Vector2(side * (wide / 2.0 + 1.0), up * tall)
				Kit.three(self, root + Vector2(0, -tall * 0.3), root + Vector2(side * tall * 0.34, 0), root + Vector2(0, tall * 0.3), Color.BLACK)
				Kit.three(self, root + Vector2(0, -tall * 0.2), root + Vector2(side * tall * 0.24, 0), root + Vector2(0, tall * 0.2), Color.WHITE)
	Shapes.bar(self, rect.grow(5.0), tall * 0.34 + 5.0, Color.BLACK)
	Shapes.bar(self, rect.grow(2.0), tall * 0.34 + 2.0, ink if state >= 0 else Color.WHITE)
	if state >= 0:
		Shapes.bar(self, rect.grow(-0.5), tall * 0.34, Color.BLACK)
	if text != "":
		Kit.write(self, at, text, points, ink)
		return
	# Two bars for alike, crossed out for different.
	var arm := tall * 0.3
	for up: float in [-1.0, 1.0]:
		draw_line(at + Vector2(-arm, up * tall * 0.14), at + Vector2(arm, up * tall * 0.14), ink, tall * 0.13)
	if rule.x == Logic.DIFFER:
		draw_line(at + Vector2(-arm * 0.6, tall * 0.36), at + Vector2(arm * 0.6, -tall * 0.36), ink, tall * 0.12)
