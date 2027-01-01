extends Node2D
## About That Many: a flock crosses the table, too many to count. Then a number
## climbs from zero, and everybody presses when it is about as big as the flock.
## The nearest scores most. Equally near: whoever pressed first.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Seats := preload("res://shared/seats.gd")
const Shapes := preload("res://shared/shapes.gd")
const Thumb := preload("res://shared/thumb.gd")
const Table := preload("res://shared/round_table.gd")

enum { LOBBY, READY, FLY, CLIMB, SHOWN }
enum { BIRD, KITE }

const FLOCKS := 5
const LEAST := [11, 18, 16, 14, 22]  # of the kind that counts
const MOST := [17, 34, 34, 30, 46]
const OTHERS := [0, 0, 9, 22, 22]  # of the other kind, about
const READY_TIME := 2.0
const BREATH := 0.6  # between the last wing and the first number
const SPEED := [5.0, 6.0, 6.5, 6.5, 7.5]  # numbers a second
const FLIGHT := [2.9, 2.5, 2.4, 2.4, 2.3]  # seconds one of them needs to cross
const SPREAD := 0.75  # share of a crossing between the first and the last
const REST := 4.0
const PRIZES := [3, 2, 1, 0]
const PICTURE := 64

var rng := RandomNumberGenerator.new()
var phase := LOBBY
var flock := 0
var clock := 0.0
var kind := BIRD  # the kind that counts
var amount := 0
var other := 0
var guess: Array[int] = [-1, -1, -1, -1]  # the number each seat pressed at
var when := PackedFloat32Array([0, 0, 0, 0])
var gains: Array[int] = [0, 0, 0, 0]
var facts := {"off": 0.0, "spot on": 0}

var hud := Hud.new()
var seats := Seats.new()
var thumbs: Array = [Thumb.new(), Thumb.new(), Thumb.new(), Thumb.new()]

var _hits: Array[int] = []
var _plan := PackedFloat32Array([INF, INF, INF, INF])
var _seen := 0
var _way := 1.0
var _sorts := PackedByteArray()  # of each flyer, in the order they are drawn
var _starts := PackedVector2Array()  # how long after the first (share), and how high
var _waves := PackedVector2Array()  # how wide it swings, and where in the swing it is

static var _made: Array = [null, null]


func _ready() -> void:
	hud.setup(self, "about_that_many", "ABOUT THAT MANY", "")
	Shapes.prepare(self)
	seats.setup(hud)
	seats.started.connect(_begin)
	seats.pressed.connect(func(seat: int) -> void: _hits.append(seat))
	restart()
	Scenes.set_up(self)


func restart() -> void:
	phase = LOBBY
	_hits.clear()
	seats.lobby()


func _begin() -> void:
	flock = 0
	facts = {"off": 0.0, "spot on": 0}
	for seat in Seats.COUNT:
		thumbs[seat].computer(seats.skill())
		thumbs[seat].slip *= 2.0  # here a slip is a bad eye for numbers
	_ready_flock()


func _ready_flock() -> void:
	flock += 1
	kind = KITE if flock == 4 else BIRD if flock < 5 else rng.randi_range(0, 1)
	amount = rng.randi_range(LEAST[flock - 1], MOST[flock - 1])
	other = maxi(0, OTHERS[flock - 1] + rng.randi_range(-5, 5)) if flock > 2 else 0
	_gather()
	phase = READY
	clock = 0.0
	_seen = 0
	_hits.clear()
	guess.fill(-1)
	gains.fill(0)
	_plan.fill(INF)
	for seat in Seats.COUNT:
		seats.badge(seat, "")
		seats.light(seat, false)
	hud.score("Flock %d of %d" % [flock, FLOCKS])
	hud.show_hint(["How many birds? You cannot count them all", "More of them now", "Count only the birds", "Count only the kites",
		"Watch both. You see later which counts"][flock - 1], 99.0)


## Spread evenly over the height, so they hardly cover each other.
func _gather() -> void:
	var all := amount + other
	_way = 1.0 if rng.randf() < 0.5 else -1.0
	_sorts.resize(all)
	_starts.resize(all)
	_waves.resize(all)
	var turn := rng.randf()
	for i in all:
		_sorts[i] = kind if i < amount else 1 - kind
		# Two steady steps that never line up fill the sky without a pattern.
		_starts[i] = Vector2(fposmod(turn + i * 0.7549, 1.0), fposmod(turn * 3.0 + i * 0.5698, 1.0))
		_waves[i] = Vector2(rng.randf_range(6.0, 20.0), rng.randf() * TAU)
	# Mixed, so neither kind lies on top.
	for i in range(all - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var sort := _sorts[i]
		_sorts[i] = _sorts[j]
		_sorts[j] = sort


func crossing() -> float:
	return FLIGHT[flock - 1] * (1.0 + SPREAD)


## The number on the table now.
func number() -> int:
	return int(clock * SPEED[flock - 1]) if phase == CLIMB else 0


func advance(delta: float) -> void:
	if phase == LOBBY:
		return
	for seat in Seats.COUNT:
		if not seats.human[seat]:
			seats.act(seat, wish(seat, delta))
	# A press counts for the number that was on the table when it came.
	if phase == CLIMB:
		for seat in _hits:
			if guess[seat] < 0 and number() > 0:
				guess[seat] = number()
				when[seat] = clock
				seats.badge(seat, "OK")
				hud.play("tap", 1.0)
				hud.buzz(10)
	_hits.clear()
	clock += delta
	match phase:
		READY:
			if clock >= READY_TIME:
				phase = FLY
				clock = 0.0
				hud.play("whoosh", 0.8)
		FLY:
			var beat := int(clock / 0.3)
			if beat != _seen and clock < crossing() * 0.8:
				_seen = beat
				hud.play("tick", 1.5 + rng.randf() * 0.4)
			if clock >= crossing() + BREATH:
				phase = CLIMB
				clock = 0.0
				_seen = 0
				hud.show_hint("Press at the number of %s you saw" % ["birds", "kites"][kind], 99.0)
				for seat in Seats.COUNT:
					_plan[seat] = _guess_time(seat)
		CLIMB:
			if number() != _seen:
				_seen = number()
				hud.play("tick", 0.8 + minf(_seen * 0.012, 0.8))
			if guess.count(-1) == 0 or number() >= amount * 2 + 8:
				_judge()
		SHOWN:
			if clock >= REST:
				if flock >= FLOCKS:
					phase = LOBBY
					for seat in Seats.COUNT:
						seats.badge(seat, "")
						seats.light(seat, false)
					seats.finish()
				else:
					_ready_flock()


func off(seat: int) -> int:
	return absi(guess[seat] - amount)


## 3, 2 and 1 for the nearest. Equally near: the first press wins, and two in
## the same frame share the better prize. One more for the exact number.
func _judge() -> void:
	phase = SHOWN
	clock = 0.0
	_plan.fill(INF)
	for seat in Seats.COUNT:
		if guess[seat] < 0:
			gains[seat] = 0
			continue
		var better := 0
		for rival in Seats.COUNT:
			if guess[rival] >= 0 and (off(rival) < off(seat) or off(rival) == off(seat) and when[rival] < when[seat] - 0.0001):
				better += 1
		gains[seat] = PRIZES[better] + int(off(seat) == 0)
		facts.off += off(seat) / float(amount) / FLOCKS / 4.0
		facts["spot on"] += int(off(seat) == 0)
	for seat in Seats.COUNT:
		seats.badge(seat, "")
		seats.light(seat, gains[seat] >= 3)
		if gains[seat] > 0:
			seats.score(seat, gains[seat])
	seats.queue_redraw()
	hud.play("great" if gains.max() > 0 else "bad", 1.0 + 0.2 * int(gains.max() > 3))
	hud.show_hint("Spot on!" if gains.max() > 3 else "Equally near? The first press wins" if flock == 1 else "", REST)


# --- The computer -----------------------------------------------------------

func wish(seat: int, _delta: float) -> bool:
	return phase == CLIMB and clock >= _plan[seat] and clock < _plan[seat] + 0.12


## What a player believes to have seen. Everybody is about a sixth off, mostly
## too low, and the clumsy only a little more. Nobody reads the real number.
func _guess_time(seat: int) -> float:
	var thumb: Thumb = thumbs[seat]
	var spread := 0.13 + thumb.slip * 0.7
	var felt := amount * exp(rng.randfn() * spread - 0.05) + other * absf(rng.randfn()) * 0.05
	return maxf(0.6, (felt + 0.5) / SPEED[flock - 1] + thumb.miss(rng))


# --- Drawing ----------------------------------------------------------------

func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	queue_redraw()


func _draw() -> void:
	if phase == LOBBY:
		return
	var field := seats.field()
	var middle := field.get_center()
	var twice := Table.both(seats)
	match phase:
		READY:
			_draw_question(middle, twice)
		FLY:
			_draw_flock(field)
		CLIMB:
			var alone := 0.0 if not twice else 128.0
			if flock == FLOCKS:
				# Only now they hear which kind counts.
				_draw_flyer(kind, middle + Vector2(-210, 0), 46.0, 1.0, 0.0, Ui.ACCENT)
				_draw_flyer(kind, middle + Vector2(210, 0), 46.0, -1.0, 0.0, Ui.ACCENT)
			Table.say(self, twice, middle, Vector2(0, alone), str(number()), 190, Color.WHITE)
		SHOWN:
			_draw_guesses(field, twice)


func _draw_question(middle: Vector2, twice: bool) -> void:
	var said: String = ["How many birds?", "How many kites?"][kind] if flock < FLOCKS else "How many? Which?"
	Table.say(self, twice, middle, Vector2(0, 190), said, 52, Color.WHITE)
	var grow := 1.0 + 0.06 * sin(clock * 5.0)
	if flock == FLOCKS:
		_draw_flyer(BIRD, middle + Vector2(-110, 0), 74.0 * grow, 1.0, clock, Ui.ACCENT)
		_draw_flyer(KITE, middle + Vector2(110, 0), 74.0 * grow, -1.0, clock, Ui.ACCENT)
	elif flock < 3:
		_draw_flyer(kind, middle, 96.0 * grow, _way, clock, Ui.ACCENT)
	else:
		# The kind that counts, and beside it, struck out, the one that does not.
		_draw_flyer(kind, middle + Vector2(-110, 0), 84.0 * grow, 1.0, clock, Ui.ACCENT)
		_draw_flyer(1 - kind, middle + Vector2(130, 0), 56.0, 1.0, clock, Color.WHITE)
		draw_line(middle + Vector2(70, 60), middle + Vector2(190, -60), Color.BLACK, 22.0)
		draw_line(middle + Vector2(70, 60), middle + Vector2(190, -60), Color.WHITE, 10.0)


## Seen from above, so they look the same from every side of the table.
func _draw_flock(field: Rect2) -> void:
	var wide := field.size.x + 200.0
	var from := field.get_center().x - _way * wide / 2.0
	var fast: float = 1.0 / FLIGHT[flock - 1]
	for i in _sorts.size():
		var part := clock * fast - _starts[i].x * SPREAD
		if part <= 0.0 or part >= 1.0:
			continue
		var wave := _waves[i]
		var spot := Vector2(from + _way * wide * part,
			lerpf(field.position.y + 34.0, field.end.y - 34.0, _starts[i].y) + sin(part * 7.0 + wave.y) * wave.x)
		_draw_flyer(_sorts[i], spot, 34.0, _way, clock + wave.y, Color.WHITE)


## Birds beat their wings, kites tremble a little.
func _draw_flyer(sort: int, spot: Vector2, radius: float, way: float, time: float, tone: Color) -> void:
	if _made[sort] == null:
		_made[sort] = _make(sort)
	var high := radius * (0.8 + 0.2 * sin(time * 11.0) if sort == BIRD else 0.95 + 0.05 * sin(time * 17.0))
	draw_texture_rect(_made[sort], Rect2(spot.x - radius * way, spot.y - high, radius * 2.0 * way, high * 2.0), false, tone)


## Everybody's number on one line, the right one in the middle.
func _draw_guesses(field: Rect2, twice: bool) -> void:
	var middle := field.get_center()
	var ease_in := ease(clampf(clock / 0.7, 0.0, 1.0), 0.4)
	var reach := maxf(6.0, amount * 0.5)
	var half := field.size.x / 2.0 - 50.0
	draw_line(middle - Vector2(half + 20.0, 0), middle + Vector2(half + 20.0, 0), Ui.DIM, 6.0)
	Shapes.bar(self, Rect2(middle - Vector2(5, 122), Vector2(10, 244)), 5.0, Ui.ACCENT)
	var lanes := [-78.0, -26.0, 26.0, 78.0]
	var fair := [2, 1, 0, 3]
	for lane in Seats.COUNT:
		var seat: int = fair[lane]
		if guess[seat] < 0:
			continue
		var x := clampf((guess[seat] - amount) / reach, -1.0, 1.0) * half * ease_in
		var here := middle + Vector2(x, lanes[lane])
		Shapes.disc(self, here, 27.0, Color.BLACK)
		Seats.mark(self, seat, here, 19.0)
	Table.say(self, twice, middle, Vector2(0, 178), "%d %s" % [amount, ["birds", "kites"][kind]], 60, Ui.ACCENT)
	# In front of every corner: what its owner said, and what it brought.
	for seat in Seats.COUNT:
		var far := seat in [1, 2]
		var spot := Vector2(seats.corner(seat).x, field.position.y + 36.0 if far else field.end.y - 36.0)
		var said := "Late" if guess[seat] < 0 else str(guess[seat])
		if gains[seat] > 0:
			said += "  +%d" % gains[seat]
		Table.Turned.say(self, far and twice, spot, said, 40, Color.WHITE if gains[seat] > 0 else Color(0.7, 0.7, 0.7), 240.0)


static func _make(sort: int) -> Texture2D:
	var image := Image.create_empty(PICTURE, PICTURE, false, Image.FORMAT_RGBA8)
	var unit := PICTURE / 2.0
	for y in PICTURE:
		for x in PICTURE:
			var spot := Vector2(x + 0.5, y + 0.5) / unit - Vector2.ONE
			spot.y = absf(spot.y)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(0.5 - _edge(sort, spot) * unit, 0.0, 1.0)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Distance to the outline of a flyer going right, in a box from -1 to 1.
static func _edge(sort: int, spot: Vector2) -> float:
	if sort == KITE:
		# A diamond with a tail of two bows.
		var body := (absf(spot.x - 0.28) / 0.66 + spot.y / 0.62 - 1.0) * 0.45
		var tail := maxf(spot.y - 0.05, absf(spot.x + 0.66) - 0.3)
		var bow := minf(Vector2(spot.x + 0.6, spot.y - 0.14).length(), Vector2(spot.x + 0.88, spot.y - 0.14).length()) - 0.11
		return minf(body, minf(tail, bow))
	# Two bent wings that end in a point, a short body and a fan for a tail.
	var y := spot.y
	var front := 0.26 + 0.4 * y - 1.0 * y * y
	var back := -0.24 + 0.42 * y - 0.5 * y * y
	var wing := maxf(maxf(spot.x - front, back - spot.x) * 0.75, y - 0.97)
	var trunk := (Vector2((spot.x - 0.08) / 0.62, y / 0.2).length() - 1.0) * 0.2
	var fan := maxf(absf(spot.x + 0.6) - 0.22, (y - 0.04 + (spot.x + 0.38) * 0.75) * 0.8)
	return minf(wing, minf(trunk, fan))
