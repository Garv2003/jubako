extends Node2D
## What Changed: look at the things in a cupboard, then shut your eyes. A mouse
## changes one thing while it is dark. Tap it. The less you looked, the more a
## right answer is worth.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const GridInput := preload("res://shared/grid_input.gd")
const Shapes := preload("res://shared/shapes.gd")
const Things := preload("res://games/what_changed/things.gd")

enum { LOOK, SHUT, ASK, SHOW }
enum Kind { GONE, UPSIDE, MOVED, SECOND, OTHER, TRADED, MIRROR }

const FIELD := Vector2(660, 960)
const BOARD := Rect2(22, 74, 616, 680)
const BUTTON := Rect2(130, 796, 400, 150)
const LIVES := 3
const MOST_THINGS := 15
const TOP_WORTH := 4
const LID := 0.34  # seconds for the eyelids to close, and to open
const DARK := 0.4
const SHOWN := 3.2
const SHOWN_RIGHT := 1.3
const FLICK := 0.45  # the answer changes back and forth this often
## Kinds join one a round in this order.
const ORDER := [Kind.GONE, Kind.UPSIDE, Kind.OTHER, Kind.SECOND, Kind.MOVED, Kind.TRADED, Kind.MIRROR]

var rng := RandomNumberGenerator.new()
var hud := Hud.new()
var score := 0
var over := false
var level := 1
var lives := LIVES
var phase := LOOK
var cells := Vector2i(3, 2)
var before: Array = []  # per place [thing, upside, mirrored, second look] or []
var after: Array = []
var kind := Kind.GONE
var places: Array[int] = []  # where a tap is right, the changed thing first
var worth := TOP_WORTH
var looked := 0.0
var streak := 0

var _time := 0.0
var _tapped := -1
var _right := false
var _drawn: Array = []
var _grid := GridInput.new()
var _font: Font


func _ready() -> void:
	Shapes.prepare(self)
	hud.setup(self, "what_changed", "WHAT CHANGED", "LOOK WELL, THEN SHUT YOUR EYES")
	_font = hud.title.get_theme_font(&"font")
	_grid.instant = true
	_grid.tapped.connect(_on_cell)
	add_child(_grid)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	score = 0
	over = false
	level = 1
	lives = LIVES
	streak = 0
	hud.score(0)
	_deal()


static func things_at(number: int) -> int:
	return mini(4 + number * 2 / 3, MOST_THINGS)


static func cells_for(count: int) -> Vector2i:
	if count <= 5:
		return Vector2i(3, 2)
	if count <= 8:
		return Vector2i(3, 3)
	return Vector2i(3, 4) if count <= 10 else Vector2i(4, 4)


func _deal() -> void:
	var count := things_at(level)
	cells = cells_for(count)
	_grid.cells = cells
	_grid.cursor = _grid.cursor.clamp(Vector2i.ZERO, cells - Vector2i.ONE)
	var order := _shuffled(Things.COUNT)
	var spots := _shuffled(cells.x * cells.y)
	before.clear()
	for i in cells.x * cells.y:
		before.append([])
	for i in count:
		before[spots[i]] = [order[i], false, rng.randf() < 0.5, rng.randf() < 0.5]
	_change(order[count], spots.slice(0, count), spots[count])
	phase = LOOK
	looked = 0.0
	worth = TOP_WORTH
	_time = 0.0
	_tapped = -1
	if level == 1:
		hud.show_hint("LOOK WELL, THEN SHUT YOUR EYES", 9999.0)
	elif level == 2:
		hud.show_hint("Shut them sooner for more points", 9999.0)
	else:
		hud.show_hint("", 0.0)


func _shuffled(count: int) -> Array:
	var list := range(count)
	for i in range(count - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept: int = list[i]
		list[i] = list[j]
		list[j] = kept
	return list


## Works out what the mouse will do. A new kind of prank joins each round, and
## its first showing is that round.
func _change(spare: int, full: Array, empty: int) -> void:
	kind = ORDER[mini(level, ORDER.size()) - 1]
	if level > ORDER.size():
		kind = ORDER[rng.randi_range(0, ORDER.size() - 1)]
	var at: int = full[0]
	if kind == Kind.MIRROR:
		var sided := full.filter(func(place: int) -> bool: return before[place][0] in Things.SIDED)
		if sided.is_empty():
			kind = Kind.SECOND
		else:
			at = sided[0]
	after = before.duplicate(true)
	places.assign([at])
	match kind:
		Kind.GONE: after[at] = []
		Kind.UPSIDE: after[at][1] = true
		Kind.MIRROR: after[at][2] = not after[at][2]
		Kind.SECOND: after[at][3] = not after[at][3]
		Kind.OTHER: after[at] = [spare, false, false, false]
		Kind.MOVED:
			after[empty] = after[at]
			after[at] = []
			places.assign([empty, at])
		Kind.TRADED:
			var with: int = full[1]
			after[at] = before[with]
			after[with] = before[at]
			places.append(with)


## Seconds after which looking costs a point.
func stretch() -> float:
	return 1.2 + things_at(level) * 0.3


## Shuts the eyes. What the answer is worth is fixed now.
func blink() -> void:
	if over or phase != LOOK or looked < 0.25:
		return
	phase = SHUT
	_time = 0.0
	hud.play("whoosh", 0.8)
	hud.buzz()


func tap(place: int) -> void:
	if over or phase != ASK or place < 0 or place >= before.size():
		return
	_tapped = place
	_right = place in places
	phase = SHOW
	_time = 0.0
	if _right:
		streak += 1
		score += worth
		hud.score(score)
		hud.play("great" if worth == TOP_WORTH else "good", 0.9 + minf(streak, 8) * 0.1)
		hud.buzz(15)
		hud.burst(_middle(places[0]), Ui.ACCENT, 5 + worth * 3)
		hud.show_hint(said(), 9999.0)
	else:
		streak = 0
		lives -= 1
		hud.play("hit", 0.8)
		hud.shake(8)
		hud.buzz(40)
		hud.show_hint(said(), 9999.0)


## The answer in words.
func said() -> String:
	var first: int = before[places[0]][0] if not before[places[0]].is_empty() else after[places[0]][0]
	var name: String = Things.NAMES[first]
	match kind:
		Kind.GONE: return "The %s is gone" % name
		Kind.UPSIDE: return "The %s is upside down" % name
		Kind.MIRROR: return "The %s turned round" % name
		Kind.MOVED: return "The %s moved" % name
		Kind.OTHER: return "The %s became a %s" % [name, Things.NAMES[after[places[0]][0]]]
		Kind.TRADED: return "The %s and the %s changed places" % [name, Things.NAMES[before[places[1]][0]]]
	if after[places[0]][3]:
		return Things.NEWS[first]
	return "The %s looks different" % name


## Leaves the answer sooner.
func go_on() -> void:
	if phase == SHOW and not over and _time > 0.5:
		_time = SHOWN


func advance(delta: float) -> void:
	if over:
		return
	_time += delta
	match phase:
		LOOK:
			looked += delta
			var now := maxi(1, TOP_WORTH - int(looked / stretch()))
			if now != worth:
				worth = now
				hud.play("tick", 0.6 + worth * 0.1)
		SHUT:
			if _time >= LID * 2.0 + DARK:
				phase = ASK
				_time = 0.0
				hud.play("tap")
				hud.show_hint("Tap what changed", 9999.0)
		SHOW:
			if _time >= (SHOWN_RIGHT if _right else SHOWN):
				if lives <= 0:
					over = true
					hud.finish(score)
					return
				level += 1
				hud.play("tick", 1.2)
				_deal()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func _on_cell(cell: Vector2i) -> void:
	if phase == LOOK:
		if _grid.show_cursor:
			blink()
	elif phase == ASK:
		tap(cell.y * cells.x + cell.x)


func _unhandled_input(event: InputEvent) -> void:
	if phase == SHOW and (event is InputEventScreenTouch and event.pressed or event.is_action_pressed("ui_accept")):
		go_on()
	elif event is InputEventScreenTouch and event.pressed and phase == LOOK:
		var field := hud.fit(FIELD)
		var at: Vector2 = (event.position - field.position) * FIELD.x / field.size.x
		if BUTTON.grow(16).has_point(at):
			blink()


## Only the ring round the eye moves while somebody looks.
func refresh() -> void:
	var field := hud.fit(FIELD)
	var by := field.size.x / FIELD.x
	_grid.rect = Rect2(field.position + BOARD.position * by, BOARD.size * by)
	var now := [field, phase, level, lives, over, _grid.cursor, _grid.show_cursor, worth, ceili(looked / stretch() * 24.0) if phase == LOOK and worth > 1 else 0,
		int(_time / FLICK) if phase == SHOW else 0]
	if phase == SHUT or phase == SHOW and _time < 0.4 or now != _drawn:
		_drawn = now
		queue_redraw()


func _middle(place: int) -> Vector2:
	return _grid.cell_rect(Vector2i(place % cells.x, place / cells.x)).get_center()


## Which picture is on show. The answer flicks between the two.
func shows_after() -> bool:
	match phase:
		LOOK: return false
		SHUT: return _time > LID + DARK / 2.0
		SHOW: return _right or int(_time / FLICK) % 2 == 0
	return true


func _draw() -> void:
	var field := hud.fit(FIELD)
	var by := field.size.x / FIELD.x
	var board := Rect2(field.position + BOARD.position * by, BOARD.size * by)
	var cell := board.size / Vector2(cells)
	_draw_cupboard(board, cell, by)
	var shown := after if shows_after() else before
	var side := minf(cell.x, cell.y) * 0.8
	for i in shown.size():
		if not shown[i].is_empty():
			var foot := board.position + Vector2(i % cells.x + 0.5, i / cells.x + 1) * cell
			Things.draw(self, shown[i][0], foot - Vector2(0, side * 0.5 + 9.0 * by), side, shown[i][1], shown[i][2], shown[i][3])
	if phase == SHOW:
		_draw_answer(cell, by)
	elif phase == SHUT:
		_draw_lids(board.grow(20.0 * by), by)
	_draw_top(field, by)
	_draw_button(field, by)
	if phase == ASK:
		_grid.draw_cursor(self)


func _draw_cupboard(board: Rect2, cell: Vector2, by: float) -> void:
	var wood := Color(0.62, 0.62, 0.62)
	for x: float in [0.1, 0.84]:
		draw_rect(Rect2(board.position.x + board.size.x * x, board.end.y, 40.0 * by, 28.0 * by), wood)
	draw_rect(board.grow(14.0 * by), wood)
	draw_rect(board, Color.BLACK)
	for y in range(1, cells.y):
		draw_rect(Rect2(board.position.x, board.position.y + y * cell.y - 8.0 * by, board.size.x, 8.0 * by), wood)
	draw_rect(Rect2(board.position - Vector2(26, 24) * by, Vector2(board.size.x + 52.0 * by, 14.0 * by)), wood)


## The mouse sits on the cupboard, and beside it an eye for every mistake left.
func _draw_top(field: Rect2, by: float) -> void:
	var shelf := field.position + Vector2(0, BOARD.position.y - 24.0) * by
	if phase != SHUT and phase != SHOW:
		mouse(shelf + Vector2(86, -2) * by, by * 0.8, phase == ASK)
	for i in LIVES:
		_eye(shelf + Vector2(620 - (LIVES - 1 - i) * 66, -30) * by, 26.0 * by, 1.0 if i < lives else 0.0, Color.WHITE if i < lives else Ui.DIM)


## `at` is between the feet. The mouse covers its mouth when it has been busy.
func mouse(at: Vector2, by: float, giggle: bool) -> void:
	for side: float in [-1.0, 1.0]:
		Shapes.disc(self, at + Vector2(side * 24, -66) * by, 23.0 * by, Color.BLACK)
		Shapes.disc(self, at + Vector2(side * 24, -66) * by, 18.0 * by, Ui.ACCENT)
		Shapes.disc(self, at + Vector2(side * 24, -66) * by, 9.0 * by, Color.BLACK)
	Shapes.disc(self, at + Vector2(0, -32) * by, 37.0 * by, Color.BLACK)
	Shapes.disc(self, at + Vector2(0, -32) * by, 32.0 * by, Ui.ACCENT)
	for side: float in [-1.0, 1.0]:
		var eye := at + Vector2(side * 12, -40) * by
		if giggle:
			draw_line(eye + Vector2(-6, 3) * by, eye + Vector2(0, -4) * by, Color.BLACK, 4.0 * by)
			draw_line(eye + Vector2(0, -4) * by, eye + Vector2(6, 3) * by, Color.BLACK, 4.0 * by)
		else:
			Shapes.disc(self, eye, 5.0 * by, Color.BLACK)
		draw_line(at + Vector2(side * 10, -24) * by, at + Vector2(side * 30, -26) * by, Color.BLACK, 2.5 * by)
	Shapes.disc(self, at + Vector2(0, -27) * by, 5.5 * by, Color.BLACK)
	draw_rect(Rect2(at + Vector2(-5, -20) * by, Vector2(10, 9) * by), Color.WHITE)


## Lids with lashes come down over the cupboard and up from below.
func _draw_lids(room: Rect2, by: float) -> void:
	var shut := clampf(_time / LID, 0.0, 1.0)
	if _time > LID + DARK:
		shut = clampf(1.0 - (_time - LID - DARK) / LID, 0.0, 1.0)
	shut = ease(shut, -1.8)
	var skin := Color(0.3, 0.3, 0.3)
	var top := room.size.y * 0.62 * shut
	var low := room.size.y * 0.38 * shut
	draw_rect(Rect2(room.position, Vector2(room.size.x, top)), skin)
	draw_rect(Rect2(room.position.x, room.end.y - low, room.size.x, low), skin)
	var line := room.position.y + top
	draw_rect(Rect2(room.position.x, line - 10.0 * by, room.size.x, 10.0 * by), Color.WHITE)
	for i in 9:
		var x := room.position.x + room.size.x * (i + 0.5) / 9.0
		draw_line(Vector2(x, line), Vector2(x + (i - 4) * 7.0 * by, line + 46.0 * by * shut), Color.WHITE, 8.0 * by)


func _draw_answer(cell: Vector2, by: float) -> void:
	for place in places:
		var box := Rect2(_middle(place) - cell / 2.0, cell).grow(-5.0 * by)
		draw_rect(box, Color.BLACK, false, 16.0 * by)
		draw_rect(box, Ui.ACCENT, false, 8.0 * by)
	var peek := _middle(places[0]) + Vector2(cell.x * 0.5 - 34.0 * by, cell.y * 0.5 - 6.0 * by)
	if places[0] % cells.x == cells.x - 1:
		peek.x = _middle(places[0]).x - cell.x * 0.5 + 34.0 * by
	mouse(peek, by * 0.62 * minf(1.0, 0.4 + _time * 3.0), true)
	if not _right:
		var at := _middle(_tapped)
		var arm := 34.0 * by
		for layer: Array in [[Color.BLACK, 26.0, 7.0 * by], [Color.WHITE, 12.0, 0.0]]:
			for flip: float in [-1.0, 1.0]:
				var end := Vector2(arm + layer[2], (arm + layer[2]) * flip)
				draw_line(at - end, at + end, layer[0], layer[1] * by)
	elif _time < 1.2:
		var spot := _middle(places[0]) - Vector2(0, cell.y * 0.2 + _time * 24.0 * by)
		_text(spot, "+%d" % worth, roundi(64 * by))


## An eye to press. The dots over it are what the answer is worth.
func _draw_button(field: Rect2, by: float) -> void:
	var box := Rect2(field.position + BUTTON.position * by, BUTTON.size * by)
	var middle := box.get_center()
	if phase == LOOK:
		Shapes.bar(self, box, 40.0 * by, Ui.ACCENT)
		Shapes.bar(self, box.grow(-7.0 * by), 34.0 * by, Color.BLACK)
		_eye(middle - Vector2(104, 0) * by, 62.0 * by, 1.0, Color.WHITE)
		var share := 1.0 - fmod(looked / stretch(), 1.0) if worth > 1 else 1.0
		_text(middle + Vector2(86, -22) * by, "+%d" % worth, roundi(64 * by))
		draw_rect(Rect2(middle.x + 6.0 * by, middle.y + 36.0 * by, 160.0 * by, 14.0 * by), Ui.DIM)
		draw_rect(Rect2(middle.x + 6.0 * by, middle.y + 36.0 * by, 160.0 * by * share, 14.0 * by), Color.WHITE)
	elif phase == SHUT:
		_eye(middle, 62.0 * by, 0.0, Color.WHITE)
	elif phase == ASK:
		_eye(middle - Vector2(60, 0) * by, 62.0 * by, 1.0, Color.WHITE)
		_text(middle + Vector2(70, 0) * by, "?", roundi(96 * by))


func _eye(at: Vector2, r: float, open: float, ink: Color) -> void:
	if open > 0.0:
		var top: Array[Vector2] = []
		for i in 9:
			var x := lerpf(-1.0, 1.0, i / 8.0)
			top.append(Vector2(x * r, (1.0 - x * x) * r * 0.62))
		for i in 8:
			draw_primitive(PackedVector2Array([at + top[i] * Vector2(1, -1), at + top[i + 1] * Vector2(1, -1), at + top[i + 1], at + top[i]]),
				PackedColorArray([ink, ink, ink, ink]), PackedVector2Array())
		Shapes.disc(self, at, r * 0.46, Color.BLACK)
		Shapes.disc(self, at + Vector2(r, -r) * 0.15, r * 0.13, ink)
		return
	var from := at - Vector2(r, 0)
	for i in range(1, 7):
		var x := lerpf(-1.0, 1.0, i / 6.0)
		var to := at + Vector2(x * r, (1.0 - x * x) * r * 0.4)
		draw_line(from, to, ink, r * 0.14)
		from = to
	for x: float in [-0.6, 0.0, 0.6]:
		var foot := at + Vector2(x * r, (1.0 - x * x) * r * 0.4)
		draw_line(foot, foot + Vector2(x * 0.3, 0.32) * r, ink, r * 0.12)


func _text(at: Vector2, text: String, points: int) -> void:
	var wide := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var spot := at + Vector2(-wide / 2.0, points * 0.36)
	draw_string_outline(_font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 14, Color.BLACK)
	draw_string(_font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color.WHITE)
