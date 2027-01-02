extends Node2D
## Junk Mail: both sort falling pairs of signs into threes. Every three posts a
## letter into the other tray, and chains post many. A letter goes when a three
## beside it does. The first tray to spill over loses the round.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Duel := preload("res://shared/duel.gd")
const Shapes := preload("res://shared/shapes.gd")
const Signs := preload("res://shared/signs.gd")
const Turned := preload("res://shared/turned.gd")
const Tray := preload("res://games/junk_mail/tray.gd")

enum { FALL, GO, WAIT }

const ROUNDS := 2
const KINDS := 5
const SLOW := 0.8  # seconds a row at first
const QUICK := 0.28
const RAMP := 110.0  # seconds until it is that quick
const GRACE := 0.42  # on the pile before it sticks
const GO_TIME := 0.38
const PAUSE := 0.16
const RUSH := 80.0  # then the post office sends junk to both
const RUSH_EVERY := 7.0
const REST := 2.6
const HANDICAP := 6
const PULL := 46.0  # finger travel for one column
const FLICK := 78.0
const TAP_TIME := 0.35

var rng := RandomNumberGenerator.new()
var over := false
var trays: Array[Tray] = [Tray.new(), Tray.new()]
var phase: Array[int] = [FALL, FALL]
var clock := 0.0
var rest := 0.0
var lost := -1  # whose tray spilled
var sent: Array[int] = [0, 0]  # this round, for the eye and the tests

var hud := Hud.new()
var duel := Duel.new()
var minds: Array[Dictionary] = [{}, {}]  # see mind()
var _time: Array[float] = [0.0, 0.0]  # in this phase, or since the last row
var _lies: Array[float] = [0.0, 0.0]
var _chain: Array[int] = [0, 0]
var _post: Array[int] = [0, 0]  # letters earned by the chain under way
var _count: Array[int] = [0, 0]  # pairs dealt to each
var _deal: Array = []  # the same pairs for both
var _rush := 0.0
var _fly: Array[Dictionary] = []  # letters in the air: {to, at, many}
var _say: Array[String] = ["", ""]
var _said: Array[float] = [9.0, 9.0]
var _boards: Array[Node2D] = [Node2D.new(), Node2D.new()]
var _fingers := {}
var _held: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _repeat: Array[float] = [0.0, 0.0]


func _ready() -> void:
	hud.setup(self, "junk_mail", "JUNK MAIL", "")
	duel.setup(self, hud, ROUNDS)
	Shapes.prepare(self)
	for side in 2:
		_boards[side].draw.connect(_draw_board.bind(side))
		_boards[side].texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_boards[side].show_behind_parent = true
		add_child(_boards[side])
	get_viewport().size_changed.connect(_redraw, CONNECT_DEFERRED)
	restart()
	Scenes.set_up(self)


func _redraw() -> void:
	for board in _boards:
		board.queue_redraw()


func restart() -> void:
	over = false
	_fingers.clear()
	# Never quite the best: a rival that makes no mistakes cannot be beaten.
	var skill := (1.0 - pow(1.0 - duel.skill(), 1.5)) * 0.75
	minds[1] = mind(lerpf(0.62, 0.12, skill), lerpf(5.0, 0.3, skill), lerpf(0.8, 2.8, skill), lerpf(1.0, 0.2, skill))
	duel.begin("DRAG TO MOVE, TAP TO TURN, FLICK DOWN")
	if duel.two:
		hud.show_hint("Drag to move, tap to turn, flick down", 12.0)
	_round()


func _round() -> void:
	clock = 0.0
	rest = 0.0
	lost = -1
	_rush = RUSH
	_deal.clear()
	_fly.clear()
	sent = [0, 0]
	_count = [0, 0]
	_say = ["", ""]
	var ahead := signi(duel.points[0] - duel.points[1])
	for side in 2:
		trays[side].clear()
		# Whoever won the round before begins this one with some junk to sort.
		trays[side].waiting = HANDICAP if ahead == 1 - side * 2 else 0
		_new_pair(side)
	_redraw()


## Both get the same pairs in the same order.
func _dealt(number: int) -> Array:
	while _deal.size() <= number:
		_deal.append([rng.randi_range(1, KINDS), rng.randi_range(1, KINDS)])
	return _deal[number].duplicate()


func _new_pair(side: int) -> void:
	phase[side] = FALL
	_time[side] = 0.0
	_lies[side] = 0.0
	_chain[side] = 0
	minds[side]["plan"] = []
	minds[side]["wait"] = 0.0
	var fresh := _dealt(_count[side])
	_count[side] += 1
	trays[side].next = _dealt(_count[side])
	if not trays[side].enter(fresh):
		_spill(side)


func pace() -> float:
	return lerpf(SLOW, QUICK, clampf(clock / RAMP, 0.0, 1.0))


func shift(side: int, by: int) -> void:
	if _busy(side):
		return
	if trays[side].shift(by):
		_lies[side] = maxf(0.0, _lies[side] - 0.15)
		if side == 0 or duel.two:
			hud.play("tick", 1.2)


func spin(side: int) -> void:
	if not _busy(side) and trays[side].spin() and (side == 0 or duel.two):
		hud.play("tick", 1.5)


func drop(side: int) -> void:
	if _busy(side):
		return
	while trays[side].sink():
		pass
	_lock(side)


func _busy(side: int) -> bool:
	return over or rest > 0.0 or phase[side] != FALL


func advance(delta: float) -> void:
	if over:
		return
	for side in 2:
		_said[side] += delta
		_settle(side, delta)
	if rest > 0.0:
		rest -= delta
		if rest <= 0.0:
			if duel.done():
				over = true
				duel.finish()
			else:
				_round()
		return
	clock += delta
	if clock >= _rush:
		_rush += maxf(2.5, RUSH_EVERY - (clock - RUSH) * 0.06)
		if clock - RUSH < 0.1:
			_shout(0, "Rush hour!")
			_shout(1, "Rush hour!")
		for side in 2:
			trays[side].waiting += 1
	for letter in _fly:
		letter.at += delta
		if letter.at >= 0.5:
			trays[letter.to].waiting += letter.many
			hud.play("tap", 0.6)
	_fly = _fly.filter(func(letter: Dictionary) -> bool: return letter.at < 0.5)
	if not duel.two:
		think(1, delta)
	for side in 2:
		if rest <= 0.0:
			_run(side, delta)


## Falls that are only for the eye.
func _settle(side: int, delta: float) -> void:
	var lift := trays[side].lift
	var moving := false
	for i in lift.size():
		if lift[i] > 0.0:
			lift[i] = maxf(0.0, lift[i] - delta * 24.0)
			moving = true
	trays[side].lift = lift
	if moving or phase[side] == GO:
		_boards[side].queue_redraw()


func _run(side: int, delta: float) -> void:
	var tray := trays[side]
	_time[side] += delta
	match phase[side]:
		FALL:
			if tray.fits(tray.col, tray.row + 1, tray.turn):
				_lies[side] = 0.0
				if _time[side] >= pace():
					_time[side] = 0.0
					tray.sink()
			else:
				_time[side] = minf(_time[side], pace())
				_lies[side] += delta
				if _lies[side] >= GRACE:
					_lock(side)
		GO:
			if _time[side] >= GO_TIME:
				tray.remove()
				_time[side] = 0.0
				phase[side] = WAIT
				_boards[side].queue_redraw()
		WAIT:
			if _time[side] >= PAUSE:
				_check(side)


func _lock(side: int) -> void:
	trays[side].lock()
	hud.play("tap", 0.9 if side == 0 else 0.7)
	if side == 0 or duel.two:
		hud.buzz(8)
	_check(side)


## Another step of the chain, or on to the next pair.
func _check(side: int) -> void:
	var tray := trays[side]
	_boards[side].queue_redraw()
	_time[side] = 0.0
	var signs := tray.find()
	if signs > 0:
		_chain[side] += 1
		_post[side] += Tray.worth(signs, _chain[side])
		phase[side] = GO
		var mine := side == 0 or duel.two
		hud.play("good" if _chain[side] < 3 else "great", (0.9 if mine else 0.6) + _chain[side] * 0.18)
		if _chain[side] > 1:
			_shout(side, "Chain x%d" % _chain[side])
			hud.shake(2.0 + _chain[side] * 1.5)
		return
	if _post[side] > 0:
		_send(side)
	if tray.spills():
		_spill(side)
		return
	# A turn that sorted something is safe from new junk.
	if _chain[side] == 0 and tray.waiting > 0:
		_chain[side] = -1
		if tray.take_junk(rng) > 0:
			phase[side] = WAIT
			hud.play("hit", 0.7)
			if side == 0 or duel.two:
				hud.buzz(25)
			return
	_new_pair(side)


## First it throws out what was coming, the rest goes across.
func _send(side: int) -> void:
	var many := _post[side]
	_post[side] = 0
	var saved := mini(many, trays[side].waiting)
	trays[side].waiting -= saved
	many -= saved
	if many > 0:
		sent[side] += many
		_fly.append({"to": 1 - side, "at": 0.0, "many": many})
		hud.play("whoosh", 1.0)


func _shout(side: int, text: String) -> void:
	_say[side] = text
	_said[side] = 0.0


func _spill(side: int) -> void:
	lost = side
	rest = REST
	duel.point(1 - side)
	hud.play("bad" if side == 0 and not duel.two else "great")
	hud.shake(12)
	hud.buzz(60)
	hud.burst(_box(side).get_center(), Color.WHITE, 30)


# --- The computer -----------------------------------------------------------

## A sorter who is not a person: seconds for each move, how blurred the judgement
## is, how much chains tempt it, and how long it looks before it begins.
static func mind(tempo: float, wrong: float, greed: float, look: float) -> Dictionary:
	return {"tempo": tempo, "wrong": wrong, "greed": greed, "look": look, "plan": [], "wait": 0.0}


## Chooses a place once for each pair, then moves there step by step.
func think(side: int, delta: float) -> void:
	if _busy(side):
		return
	var me: Dictionary = minds[side]
	me.wait += delta
	if me.plan.is_empty():
		me.plan = trays[side].best(rng, me.wrong, me.greed)
		me.wait = -me.look * rng.randf_range(0.6, 1.4)
		return
	if me.wait < me.tempo:
		return
	me.wait = rng.randf_range(-0.3, 0.2) * me.tempo
	var tray := trays[side]
	if tray.turn != me.plan[1]:
		spin(side)
	elif tray.col != me.plan[0]:
		var was := tray.col
		shift(side, signi(me.plan[0] - tray.col))
		if tray.col == was:
			me.plan = [tray.col, tray.turn]  # the pile is in the way
	else:
		drop(side)


# --- Input ------------------------------------------------------------------

func _process(delta: float) -> void:
	delta = minf(delta, 0.033)
	for side in 2 if duel.two else 1:
		_keys(side, delta)
	for finger in _fingers.values():
		finger.age += delta
	advance(delta)
	refresh()


## Keys go the way they point on the screen, whichever way a tray faces.
func _keys(side: int, delta: float) -> void:
	var now := (duel.keys(side) * _face(side)).round()
	var fresh := now != _held[side]
	_held[side] = now
	_repeat[side] = 0.28 if fresh else _repeat[side] - delta
	if now == Vector2.ZERO or not fresh and _repeat[side] > 0.0:
		return
	if now.x != 0.0:
		shift(side, int(now.x))
		_repeat[side] = maxf(_repeat[side], 0.1)
	elif fresh and now.y < 0.0:
		spin(side)
	elif fresh:
		drop(side)


## 1 for a tray the right way up, -1 for one turned to the far side.
func _face(side: int) -> float:
	return -1.0 if side == 1 and duel.two else 1.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_fingers[event.index] = {"side": duel.side_at(event.position), "from": event.position, "start": event.position, "age": 0.0, "used": false}
		elif _fingers.has(event.index):
			var finger: Dictionary = _fingers[event.index]
			_fingers.erase(event.index)
			if not finger.used and finger.age < TAP_TIME and event.position.distance_to(finger.start) < PULL * 0.6:
				spin(finger.side)
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		var finger: Dictionary = _fingers[event.index]
		var by: Vector2 = (event.position - finger.from) * _face(finger.side)
		if by.y > FLICK and by.y > absf(by.x) * 1.4:
			# One flick drops one pair, however long it is.
			if not finger.get("dropped", false):
				drop(finger.side)
			finger.dropped = true
			finger.used = true
			finger.from = event.position
			return
		while absf(by.x) >= PULL and not finger.get("dropped", false):
			finger.used = true
			var way := signf(by.x)
			shift(finger.side, int(way))
			by.x -= way * PULL
			finger.from = Vector2(finger.from.x + way * PULL * _face(finger.side), event.position.y)
	elif event is InputEventKey and duel.two:
		return
	elif event.is_action_pressed("ui_accept"):
		spin(0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_fingers.clear()


# --- Drawing ----------------------------------------------------------------

func refresh() -> void:
	queue_redraw()


## The tray of a side on the screen, without the two rows above the rim.
func _box(side: int) -> Rect2:
	var room := hud.area()
	if duel.two:
		var cell := minf(room.size.x / 9.4, (room.size.y - 44.0) / 2.0 / Tray.ROWS)
		var size := Vector2(Tray.COLS, Tray.ROWS - Tray.RIM) * cell
		var x := room.get_center().x - size.x / 2.0
		return Rect2(Vector2(x, room.end.y - size.y - 8.0 if side == 0 else room.position.y + 8.0), size)
	var big := minf((room.size.x - 176.0) / Tray.COLS, (room.size.y - 40.0) / Tray.ROWS)
	var all := big * Tray.COLS + 176.0
	var left := room.get_center().x - all / 2.0
	if side == 0:
		var size := Vector2(Tray.COLS, Tray.ROWS - Tray.RIM) * big
		return Rect2(Vector2(left + 6.0, room.end.y - size.y - 14.0), size)
	var small := Vector2(Tray.COLS, Tray.ROWS - Tray.RIM) * 23.0
	return Rect2(Vector2(left + all - small.x - 6.0, room.end.y - big * (Tray.ROWS - Tray.RIM) - 14.0 + 60.0), small)


## Draws the coming calls inside the tray: cell (0, RIM) begins at the origin.
func _enter(canvas: CanvasItem, side: int) -> float:
	var box := _box(side)
	var turned := _face(side) < 0.0
	canvas.draw_set_transform(box.end if turned else box.position, PI if turned else 0.0)
	return box.size.x / Tray.COLS


static func _spot(x: float, y: float, cell: float) -> Vector2:
	return Vector2(x + 0.5, y - Tray.RIM + 0.5) * cell


func _draw_board(side: int) -> void:
	var board := _boards[side]
	var cell := _enter(board, side)
	var size := _box(side).size
	var tone := Ui.ACCENT if side == 0 else Color.WHITE
	for x in Tray.COLS:
		for y in range(Tray.RIM, Tray.ROWS):
			board.draw_rect(Rect2(_spot(x, y, cell) - Vector2(3, 3), Vector2(6, 6)), Color(0.26, 0.26, 0.26))
	# Open at the top; the near side is round, the far one square.
	board.draw_polyline(PackedVector2Array([Vector2(-6, 0), Vector2(-6, size.y + 6), Vector2(size.x + 6, size.y + 6), Vector2(size.x + 6, 0)]), tone, 6.0)
	var tray := trays[side]
	var spilled := lost == side
	for i in tray.cells.size():
		var kind := tray.cells[i]
		if kind == 0:
			continue
		var at := _spot(i % Tray.COLS, i / Tray.COLS - tray.lift[i], cell)
		if tray.going.has(i):
			var left := 1.0 - _time[side] / GO_TIME
			if left > 0.55:
				Shapes.tile(board, at, cell * 0.98, 0.2, Ui.ACCENT if side == 0 else Color.WHITE)
				_draw_kind(board, kind, at, cell * 0.8)
			else:
				_draw_kind(board, kind, at, cell * maxf(0.0, left * 1.6))
			continue
		if spilled:
			at += Vector2(sin(i * 2.7), cos(i * 1.9)) * cell * 0.22
		_draw_kind(board, kind, at, cell)
	board.draw_set_transform(Vector2.ZERO)


static func _draw_kind(canvas: CanvasItem, kind: int, at: Vector2, cell: float) -> void:
	if kind == Tray.JUNK:
		_draw_letter(canvas, at, cell * 0.86)
		return
	Shapes.tile(canvas, at, cell * 0.92, 0.2, Signs.PAPER[kind - 1])
	if kind == 2 or kind == 4:
		Shapes.tile(canvas, at, cell * 0.92, 0.2, Color(0.24, 0.24, 0.24))
	Signs.draw(canvas, kind - 1, at, cell * 0.33, Signs.INK[kind - 1])


## An envelope: junk mail. An outline, so that it never looks like a sign.
static func _draw_letter(canvas: CanvasItem, at: Vector2, wide: float) -> void:
	var half := Vector2(wide, wide * 0.72) / 2.0
	var thick := maxf(2.0, wide * 0.06)
	canvas.draw_rect(Rect2(at - half, half * 2.0), Color.BLACK)
	canvas.draw_rect(Rect2(at - half, half * 2.0), Color(0.62, 0.62, 0.62), false, thick)
	canvas.draw_polyline(PackedVector2Array([at - half, at + Vector2(0, half.y * 0.25), at + Vector2(half.x, -half.y)]), Color(0.62, 0.62, 0.62), thick)


func _draw() -> void:
	for side in 2:
		_draw_live(side)
	for letter in _fly:
		_draw_flight(letter)
	if rest > 0.0:
		_draw_end()


func _draw_live(side: int) -> void:
	var tray := trays[side]
	var cell := _enter(self, side)
	var box := _box(side)
	var mine := side == 0 or duel.two
	if phase[side] == FALL and rest <= 0.0:
		var slip := 0.0
		if tray.row > 1 and tray.fits(tray.col, tray.row + 1, tray.turn):
			slip = clampf(_time[side] / pace(), 0.0, 1.0) - 1.0
		# Where it will land.
		if mine:
			var low := tray.row
			while tray.fits(tray.col, low + 1, tray.turn):
				low += 1
			for i in 2:
				var by: Vector2i = Tray.SIDES[tray.turn] if i == 1 else Vector2i.ZERO
				if low + by.y >= Tray.RIM:
					Shapes.ring(self, _spot(tray.col + by.x, low + by.y, cell), cell * 0.2, 0.25, Color(0.55, 0.55, 0.55))
		for i in 2:
			var by: Vector2i = Tray.SIDES[tray.turn] if i == 1 else Vector2i.ZERO
			var at := _spot(tray.col + by.x, tray.row + by.y + minf(0.0, slip), cell)
			if side == 0:
				Shapes.tile(self, at, cell * 1.08, 0.24, Ui.ACCENT)
			_draw_kind(self, tray.pair[i], at, cell * 0.98)
	# Beside the tray: the next pair, and the letters on their way.
	if duel.two:
		var x := box.size.x + 6.0 + (hud.area().size.x - box.size.x) / 4.0
		for i in 2:
			_draw_kind(self, tray.next[i], Vector2(x, cell * (1.9 - i)), cell * 0.8)
		_draw_waiting(-6.0 - (hud.area().size.x - box.size.x) / 4.0, box.size.y, tray.waiting)
	elif side == 0:
		var x := box.size.x + 6.0 + 88.0
		for i in 2:
			_draw_kind(self, tray.next[i], Vector2(x, box.size.y - 90.0 - i * 78.0), 76.0)
	draw_set_transform(Vector2.ZERO)
	if not duel.two:
		if side == 0:
			var x := box.end.x + 94.0
			Turned.say(self, false, Vector2(x, box.end.y - 28.0), "Next", 28, Color.WHITE, 170.0)
			draw_set_transform(Vector2(0, box.position.y))
			_draw_waiting(x, box.size.y - 250.0, tray.waiting)
			draw_set_transform(Vector2.ZERO)
		else:
			Turned.say(self, false, Vector2(box.get_center().x, box.position.y - 78.0), "Rival", 28, Color.WHITE, 170.0)
			if tray.waiting > 0:
				_draw_letter(self, Vector2(box.get_center().x - 26.0, box.end.y + 38.0), 42.0)
				Turned.say(self, false, Vector2(box.get_center().x + 26.0, box.end.y + 38.0), str(tray.waiting), 30, Color.WHITE, 60.0)
	if side == 1 and duel.two and clock < 8.0 and duel.points == [0, 0]:
		for i in 3:
			Turned.say(self, true, box.get_center() - Vector2(0, (i - 1) * 44.0), ["Drag to move", "Tap to turn", "Flick to drop"][i], 32, Color.WHITE)
	if _said[side] < 1.1 and rest <= 0.0:
		var grow := 1.0 + maxf(0.0, 0.15 - _said[side]) * 2.0
		var size := int((52.0 if mine else 28.0) * minf(grow, 1.3) / 4.0) * 4
		var at := box.position + box.size * Vector2(0.5, 0.3 if _face(side) > 0.0 else 0.7)
		var wide := size * _say[side].length() * 0.62
		draw_rect(Rect2(at - Vector2(wide, size * 1.3) / 2.0, Vector2(wide, size * 1.3)), Color.BLACK)
		Turned.say(self, _face(side) < 0.0, at, _say[side], size, Ui.ACCENT if side == 0 else Color.WHITE)


## A heap of envelopes growing upwards: these fall in after the next pair.
func _draw_waiting(x: float, bottom: float, many: int) -> void:
	for i in mini(many, 6):
		_draw_letter(self, Vector2(x + (i % 2) * 8.0 - 4.0, bottom - 74.0 - i * 26.0), 58.0)
	if many > 0:
		draw_string(ThemeDB.fallback_font, Vector2(x - 50.0, bottom - 10.0), str(many), HORIZONTAL_ALIGNMENT_CENTER, 100, 36)


func _draw_flight(letter: Dictionary) -> void:
	var share: float = letter.at / 0.5
	var from := _box(1 - letter.to).get_center()
	var to := _box(letter.to).get_center()
	var bow := (to - from).orthogonal() * 0.25 * sin(share * PI)
	for i in mini(letter.many, 5):
		var late := clampf(share * 1.3 - i * 0.07, 0.0, 1.0)
		_draw_letter(self, from.lerp(to, late) + bow + Vector2(i * 16.0 - 30.0, i * 9.0), 66.0)


## The whole post falls on whoever lost.
func _draw_end() -> void:
	var gone := REST - rest
	var box := _box(lost)
	var face := _face(lost)
	var near := box.end.y if face > 0.0 else box.position.y
	for i in 26:
		var x := box.position.x - 30.0 + fmod(i * 0.618, 1.0) * (box.size.x + 60.0)
		var pile := (i / 7) * box.size.x * 0.1
		var fall := minf(1.0, maxf(0.0, gone * 1.7 - i * 0.045))
		if fall <= 0.0:
			continue
		var y := lerpf(near - face * box.size.y * 1.15, near - face * (pile + 14.0), fall * fall)
		_draw_letter(self, Vector2(x, y), box.size.x * 0.2)
	if gone < 0.5:
		return
	for side in 2:
		if side == 1 and not duel.two:
			break
		var mine := _box(side)
		Shapes.bar(self, Rect2(mine.get_center() - Vector2(210, 44), Vector2(420, 88)), 20.0, Color.BLACK)
		Turned.say(self, _face(side) < 0.0, mine.get_center(), "Too much mail!" if side == lost else "Tidy desk!", 46, Ui.ACCENT if side == 0 else Color.WHITE)
