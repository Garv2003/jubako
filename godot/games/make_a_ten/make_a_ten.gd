extends Node2D
## Make a Ten: drag a box round numbers that add up to ten, and they go. Two
## minutes, or no clock at all. Boxes with more numbers pay more. The field can
## always be cleared whole.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Kit := preload("res://shared/level_kit.gd")
const Save := preload("res://shared/save.gd")
const Field := preload("res://games/make_a_ten/field.gd")

const ID := "make_a_ten"
const HINT := "Drag a box over numbers that make 10"
const CLOCK := 120.0
const HINT_COST := 5.0  # seconds, with the clock
const SWEEP := 20  # points for an empty field
const STRIP := 64.0  # above the field: how many are left, and the time
const POP := 0.34
const REST := 2.0  # the last look at the field
const STREAK := 5.0  # seconds in which the next ten sounds higher
const NOWHERE := Vector2i(-1, -1)

var rng := RandomNumberGenerator.new()
var cells := PackedInt32Array()  # 0 where a number is gone
var boxes: Array[Rect2i] = []  # one way to clear it all, for the tests
var score := 0
var timed := true
var left := CLOCK
var running := false  # the clock starts with the first touch
var over := false
var rest := 0.0
var why := ""  # how the run ended

var from := NOWHERE  # the two corners of the box
var to := NOWHERE
var sum := 0

var hud := Hud.new()

var _kit := Kit.new()
var _numbers := Node2D.new()  # drawn again only when one is gone
var _finger := -1
var _at := Vector2.INF  # where the finger is
var _cursor := Vector2i(4, 6)
var _show_cursor := false
var _shown := Rect2i()  # the box of a hint
var _pops: Array = []  # [cell, number, seconds]
var _paid: Array = []  # [place in cells, points, seconds]
var _streak := 0
var _streak_for := 0.0
var _sure := 0.0  # seconds in which a second tap deals a new field
var _seen := Rect2()
var _board := Rect2()
var _changed := true


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_numbers)
	_numbers.show_behind_parent = true
	_numbers.draw.connect(_draw_numbers)
	add_child(_numbers)
	hud.setup(self, ID, "MAKE A TEN", HINT)
	_kit.setup(hud, [["No clock", clock, KEY_C], ["Hint", hint, KEY_H]])
	add_child(_kit)
	timed = Hud.Room.racing or not Save.read().get_value(ID, "calm", false)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	var made := Field.make(rng)
	cells = made.cells
	boxes = made.boxes
	score = 0
	left = CLOCK
	running = false
	over = false
	rest = 0.0
	why = ""
	_pops.clear()
	_paid.clear()
	_streak = 0
	_sure = 0.0
	_shown = Rect2i()
	_drop()
	_kit.label(0, "No clock" if timed else "Clock")
	hud.message.text = "0"
	hud.show_hint(HINT, 99.0)
	_numbers.queue_redraw()


# --- Rules ----------------------------------------------------------------------

func box() -> Rect2i:
	if from == NOWHERE:
		return Rect2i()
	var corner := Vector2i(mini(from.x, to.x), mini(from.y, to.y))
	return Rect2i(corner, (from - to).abs() + Vector2i.ONE)


func begin(cell: Vector2i) -> void:
	if over or rest > 0.0:
		return
	running = true
	from = cell
	to = cell
	_measure()


func reach(cell: Vector2i) -> void:
	if from == NOWHERE or cell == to:
		return
	to = cell
	_measure()


func _measure() -> void:
	_changed = true
	sum = Field.total(cells, box())
	if sum == Field.TEN:
		hud.play("good", 1.0)
		hud.buzz(8)
	else:
		hud.play("tick", 0.8 + minf(sum, 14.0) * 0.04)


## The finger is lifted: the box goes if it makes ten, and nothing is lost if not.
func let_go() -> void:
	if from == NOWHERE:
		return
	var now := box()
	var ten := sum == Field.TEN
	_drop()
	if ten:
		_take(now)
	elif now.get_area() > 1:
		hud.play("tick", 0.6)


func _drop() -> void:
	from = NOWHERE
	to = NOWHERE
	sum = 0
	_finger = -1
	_changed = true


## Two numbers pay two points, and each one more pays two.
static func worth(numbers: int) -> int:
	return maxi(numbers, numbers * 2 - 2)


func _take(now: Rect2i) -> void:
	var count := 0
	for y in range(now.position.y, now.end.y):
		for x in range(now.position.x, now.end.x):
			var i := y * Field.WIDE + x
			if cells[i] > 0:
				_pops.append([i, cells[i], 0.0])
				cells[i] = 0
				count += 1
	var points := worth(count)
	score += points
	_streak = _streak + 1 if _streak_for > 0.0 else 0
	_streak_for = STREAK
	_paid.append([Vector2(now.position) + Vector2(now.size) / 2.0, points, 0.0])
	_shown = Rect2i()
	hud.score(score)
	hud.play("great" if count > 3 else "tap", 1.0 + mini(_streak, 10) * 0.08)
	hud.buzz(14)
	hud.burst(_spot(_paid[-1][0]), Ui.ACCENT, 6 + count * 2)
	if count > 2:
		hud.show_hint("%d numbers at once: %d points" % [count, points], 3.0)
	else:
		hud.show_hint("", 0.0)
	_numbers.queue_redraw()
	_changed = true
	if numbers_left() == 0:
		score += SWEEP
		hud.score(score)
		_end("All clear", "Every number is gone! +%d" % SWEEP)
		hud.play("great", 1.4)
	elif Field.find(cells).size == Vector2i.ZERO:
		_end("No tens left", "No tens are left")
		hud.play("whoosh", 0.8)


func numbers_left() -> int:
	return cells.size() - cells.count(0)


func _end(how: String, words: String) -> void:
	why = how
	rest = REST
	_drop()
	_shown = Rect2i()
	hud.show_hint(words, 99.0)
	_numbers.queue_redraw()


func hint() -> void:
	if over or rest > 0.0:
		return
	if _shown.size != Vector2i.ZERO:
		hud.play("tick", 1.0)
		return
	_shown = Field.find(cells, true)
	hud.play("good", 0.9)
	if timed:
		running = true
		left = maxf(0.1, left - HINT_COST)
		hud.show_hint("This makes 10. It took %d seconds" % int(HINT_COST), 5.0)
	else:
		hud.show_hint("This makes 10", 5.0)
	_changed = true


## The clock can be switched off at any time. With it comes a new field, so
## that every run with the clock is a fair one.
func clock() -> void:
	if over or rest > 0.0:
		return
	if timed:
		if Hud.Room.racing:
			hud.play("tick", 0.7)
			hud.show_hint("The clock stays on in a race", 4.0)
			return
		timed = false
		hud.show_hint("No clock. Take your time", 5.0)
	else:
		if score > 0 and _sure <= 0.0:
			_sure = 4.0
			hud.play("tick", 0.8)
			hud.show_hint("Tap again for a new field and two minutes", 4.0)
			return
		timed = true
		restart()
	hud.play("tick", 1.2)
	_kit.label(0, "No clock" if timed else "Clock")
	var file := Save.read()
	file.set_value(ID, "calm", not timed)
	Save.write(file)
	_changed = true


func advance(delta: float) -> void:
	_sure = maxf(0.0, _sure - delta)
	_streak_for = maxf(0.0, _streak_for - delta)
	for list: Array in [_pops, _paid]:
		for i in range(list.size() - 1, -1, -1):
			list[i][2] += delta
			_changed = true
			if list[i][2] > (POP if list == _pops else 0.9):
				list.remove_at(i)
	if over:
		return
	if rest > 0.0:
		rest -= delta
		if rest <= 0.0:
			_finish()
		return
	if not timed or not running:
		return
	var before := ceili(left)
	left = maxf(0.0, left - delta)
	if ceili(left) != before:
		_changed = true
		if left <= 10.0 and left > 0.0:
			hud.play("tick", 1.3)
	if left <= 0.0:
		if sum == Field.TEN:  # a ten already in hand still counts
			let_go()
		if rest <= 0.0:
			_end("Time is up", "Time is up")
			hud.play("whoosh", 0.7)


func _finish() -> void:
	over = true
	if timed:
		var record := score > Save.best(ID)
		hud.finish(score, "" if record else why)
		return
	# A best without a clock is kept apart, or no run with the clock could beat it.
	var before := Save.best(ID + "_calm")
	Save.submit(ID + "_calm", score)
	hud.finish_match("%d points" % score, "%s. %s" % [why, "Your best without a clock" if score >= before else "Your best without a clock is %d" % before])


# --- Input ----------------------------------------------------------------------

func _notification(what: int) -> void:
	# No finger stays on the glass.
	if what == NOTIFICATION_PAUSED and _finger >= 0:
		_drop()


func resumed() -> void:
	if _finger >= 0:
		_drop()
	_kit.label(0, "No clock" if timed else "Clock")
	_changed = true
	_numbers.queue_redraw()


func _cell_at(at: Vector2) -> Vector2i:
	var cell := Vector2i(((at - _board.position) / _side()).floor())
	return cell.clamp(Vector2i.ZERO, Vector2i(Field.WIDE - 1, Field.HIGH - 1))


func _unhandled_input(event: InputEvent) -> void:
	if _kit.key(event):
		return
	if event is InputEventScreenTouch:
		_show_cursor = false
		_changed = true
		if event.pressed:
			if _finger < 0 and _board.grow(6.0).has_point(event.position):
				_drop()
				begin(_cell_at(event.position))
				if from != NOWHERE:
					_finger = event.index
					_at = event.position
		elif event.index == _finger:
			reach(_cell_at(event.position))
			if from == to:
				hud.show_hint(HINT, 5.0)
			let_go()
		return
	if event is InputEventScreenDrag:
		if event.index == _finger:
			_at = event.position
			_changed = true
			reach(_cell_at(event.position))
		return
	if _finger >= 0:
		return
	if event.is_action_pressed("ui_accept"):
		_show_cursor = true
		_changed = true
		if from == NOWHERE:
			begin(_cursor)
		else:
			let_go()
		return
	var way := Kit.way(event)
	if way != Vector2i.ZERO:
		_show_cursor = true
		_changed = true
		_cursor = (_cursor + way).clamp(Vector2i.ZERO, Vector2i(Field.WIDE - 1, Field.HIGH - 1))
		if from == NOWHERE:
			hud.play("tick", 0.9)
		else:
			reach(_cursor)


# --- Drawing --------------------------------------------------------------------

func refresh() -> void:
	var room := hud.area()
	if room != _seen:
		_seen = room
		room = _kit.place(room)
		var side := floorf(minf(room.size.x / Field.WIDE, (room.size.y - STRIP) / Field.HIGH))
		var size := Vector2(Field.WIDE, Field.HIGH) * side
		_board = Rect2(room.get_center().x - size.x / 2.0, room.position.y + STRIP + (room.size.y - STRIP - size.y) / 2.0, size.x, size.y)
		_numbers.queue_redraw()
		_changed = true
	if _changed:
		_changed = false
		queue_redraw()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func _side() -> float:
	return _board.size.x / Field.WIDE


## A place in cells on the screen.
func _spot(at: Vector2) -> Vector2:
	return _board.position + at * _side()


func _pixels(now: Rect2i) -> Rect2:
	return Rect2(_spot(now.position), Vector2(now.size) * _side())


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	var now := Field.find(cells, true)
	if now.size == Vector2i.ZERO:
		return []
	return [PackedVector2Array([_spot(Vector2(now.position) + Vector2(0.4, 0.4)), _spot(Vector2(now.end) - Vector2(0.4, 0.4))])]


func _draw_numbers() -> void:
	if not _board.has_area():
		return
	var side := _side()
	var ended := rest > 0.0 or over
	for i in cells.size():
		if cells[i] > 0:
			_tile(_numbers, _centre(i), side - 5.0, Color(0.55, 0.55, 0.55) if ended else Color(0.94, 0.94, 0.94))
	_digits(_numbers, func(i: int) -> bool: return cells[i] > 0)


func _centre(i: int) -> Vector2:
	return _spot(Vector2(i % Field.WIDE + 0.5, i / Field.WIDE + 0.5))


func _tile(canvas: CanvasItem, at: Vector2, side: float, ink: Color) -> void:
	# A thick tile: its lower edge lies in the shade.
	Shapes.tile(canvas, at + Vector2(0, side * 0.04), side, 0.2, ink.darkened(0.5))
	Shapes.tile(canvas, at - Vector2(0, side * 0.03), side * 0.96, 0.2, ink)


func _digits(canvas: CanvasItem, wanted: Callable) -> void:
	var font := ThemeDB.fallback_font
	var points := int(_side() * 0.66)
	var half := font.get_string_size("8", HORIZONTAL_ALIGNMENT_LEFT, -1, points).x / 2.0
	for i in cells.size():
		if wanted.call(i):
			canvas.draw_char(font, _centre(i) + Vector2(-half, points * 0.33), str(cells[i]), points, Color.BLACK)


func _draw() -> void:
	if not _board.has_area():
		return
	_draw_strip()
	var now := box()
	if _shown.size != Vector2i.ZERO:
		_frame(_pixels(_shown).grow(1.0), Ui.ACCENT, 7.0)
	if now.size != Vector2i.ZERO:
		var ten := sum == Field.TEN
		if ten:
			var inside := func(i: int) -> bool: return cells[i] > 0 and now.has_point(Vector2i(i % Field.WIDE, i / Field.WIDE))
			for i in cells.size():
				if inside.call(i):
					_tile(self, _centre(i), _side() - 5.0, Ui.ACCENT)
			_digits(self, inside)
		_frame(_pixels(now).grow(3.0), Ui.ACCENT if sum <= Field.TEN else Color(0.62, 0.62, 0.62), 9.0 if ten else 6.0)
	elif _show_cursor:
		_frame(_pixels(Rect2i(_cursor, Vector2i.ONE)).grow(2.0), Ui.ACCENT, 6.0)
	for pop: Array in _pops:
		var part: float = pop[2] / POP
		var big := (1.0 + sin(part * PI) * 0.3) * (1.0 - part * part)
		_tile(self, _centre(pop[0]), maxf(1.0, _side() * big), Ui.ACCENT)
		if part < 0.5:
			Kit.write(self, _centre(pop[0]), str(pop[1]), int(_side() * 0.66), Color.BLACK)
	for paid: Array in _paid:
		var at := _spot(paid[0]) - Vector2(0, 20.0 + paid[2] * 70.0)
		var size := 1.0 - clampf(paid[2] * 4.0 - 2.6, 0.0, 1.0)
		if size > 0.1:
			at.x = clampf(at.x, _board.position.x + 50.0, _board.end.x - 50.0)
			_badge(at, "+%d" % paid[1], 36.0 * size, Color.BLACK, Ui.ACCENT, Color.WHITE)
	if now.size != Vector2i.ZERO:
		_draw_sum(now)


func _frame(rect: Rect2, ink: Color, thick: float) -> void:
	draw_rect(rect, Color.BLACK, false, thick + 6.0)
	draw_rect(rect, ink, false, thick)


func _badge(at: Vector2, text: String, r: float, fill: Color, edge: Color, ink: Color) -> void:
	Shapes.disc(self, at, r + 9.0, Color.BLACK)
	Shapes.disc(self, at, r + 5.0, edge)
	Shapes.disc(self, at, r, fill)
	Kit.write(self, at, text, int(r * (1.1 if text.length() < 3 else 0.85)), ink)


## The sum, beside the finger and never under it.
func _draw_sum(now: Rect2i) -> void:
	var at := _at - Vector2(0, 128.0)
	var high := hud.area().position.y + 50.0
	if _finger < 0:  # with keys: at a corner of the box
		var rect := _pixels(now)
		at = Vector2(rect.get_center().x, rect.position.y - 62.0)
		if at.y < high:
			at = Vector2(rect.end.x + 70.0, high)
			if at.x > _board.end.x:
				at.x = rect.position.x - 70.0
	elif to.y > from.y:  # dragged down, the numbers themselves are above the finger
		var rect := _pixels(now)
		at = Vector2(rect.position.x - 74.0, _at.y - 50.0)
		if at.x < _board.position.x + 40.0:
			at.x = rect.end.x + 74.0
	elif at.y < high:
		at = Vector2(_at.x + (128.0 if _at.x < _board.get_center().x else -128.0), high)
	at.x = clampf(at.x, _board.position.x + 56.0, _board.end.x - 56.0)
	if sum == Field.TEN:
		_badge(at, "10", 54.0, Ui.ACCENT, Color.WHITE, Color.BLACK)
	elif sum < Field.TEN:
		_badge(at, str(sum), 44.0, Color.WHITE, Color.BLACK, Color.BLACK)
	else:
		_badge(at, str(sum), 44.0, Color(0.2, 0.2, 0.2), Color(0.62, 0.62, 0.62), Color.WHITE)


func _draw_strip() -> void:
	var font := ThemeDB.fallback_font
	var top := _board.position.y - STRIP
	var line := top + 34.0
	draw_string(font, Vector2(_board.position.x + 4.0, line), "%d left" % numbers_left(), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)
	var words := "No clock"
	if timed:
		words = "%d:%02d" % [ceili(left) / 60, ceili(left) % 60]
	draw_string(font, Vector2(_board.end.x - 244.0, line), words, HORIZONTAL_ALIGNMENT_RIGHT, 240, 32, Color.WHITE)
	if timed:
		var track := Rect2(_board.position.x, top + 45.0, _board.size.x, 10.0)
		Shapes.bar(self, track, 5.0, Color(0.3, 0.3, 0.3))
		track.size.x = maxf(10.0, track.size.x * left / CLOCK)
		Shapes.bar(self, track, 5.0, Ui.ACCENT if left <= 10.0 else Color.WHITE)
