extends Node2D
## Tongue Out: four frogs round a pond turn slowly by themselves. Hold to
## stretch the tongue, let go to pull it back with everything its tip touched.
## The further out it went, the longer it takes to come back. A wasp on the tip
## costs the catch and two seconds of hiccups.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Seats := preload("res://shared/seats.gd")
const Shapes := preload("res://shared/shapes.gd")
const Thumb := preload("res://shared/thumb.gd")
const Table := preload("res://shared/round_table.gd")

enum { LOBBY, PLAY, LAST, SHOWN }
enum { REST, OUT, BACK }  # what a tongue does
enum { FLY, GOLD, WASP }

# Lengths: 1 is half the side of the pond.
const LENGTH := 60.0  # seconds
const CORNER := 0.82
const MOUTH := 0.13  # the tongue starts this far from the middle of the frog
const SWING := 0.68  # radians to each side
const ROUND := 4.6  # seconds from side to side and back
const STRETCH := 1.55  # a second
const FAR := 1.75
const HOME := 0.22  # seconds to pull in any tongue
const SLOW := 0.5  # and more for every length
const TIP := 0.05
const WIDE := [0.075, 0.09, 0.05]  # flies are easier to hit than they look, wasps harder
const WORTH := [1, 3, 0]
const HICCUP := 2.0
const FLIES := 6
const GOLD_AFTER := 4.0
const GROW := 0.4  # a new one can be caught after this
const STEP := 3  # points for each step ahead

var rng := RandomNumberGenerator.new()
var phase := LOBBY
var clock := 0.0
var turn := PackedFloat32Array([0, 0, 0, 0])  # where in its swing each frog is
var reach := PackedFloat32Array([0, 0, 0, 0])  # of each tongue
var does: Array[int] = [REST, REST, REST, REST]
var carried: Array[int] = [0, 0, 0, 0]  # points on the way home
var hiccup := PackedFloat32Array([0, 0, 0, 0])
var kinds := PackedInt32Array()
var at := PackedVector2Array()
var by := PackedVector2Array()
var age := PackedFloat32Array()  # below zero: not there yet
var facts := {"flies": 0, "gold": 0, "stung": 0}

var hud := Hud.new()
var seats := Seats.new()
static var _pictures := {}

var thumbs: Array = [Thumb.new(), Thumb.new(), Thumb.new(), Thumb.new()]
var ahead := Table.new()

var _speed := PackedFloat32Array([0, 0, 0, 0])  # of a tongue on its way back
var _load: Array = [[], [], [], []]  # kinds on each tip, to be drawn
var _pull := PackedByteArray([0, 0, 0, 0])  # let go before the tongue was out
var _beat := -1
var _pond := Node2D.new()  # what never moves is drawn once
var _pond_unit := 0.0
var _pond_middle := Vector2.ZERO
var _unit := 320.0
var _middle := Vector2.ZERO
var _drift := Vector2.ZERO  # where on its rounds the golden fly begins
var _tips := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
# The computer
var _wait := PackedFloat32Array([0, 0, 0, 0])
var _off := PackedFloat32Array([0, 0, 0, 0])
var _goal := PackedFloat32Array([0, 0, 0, 0])
var _bold := PackedByteArray([0, 0, 0, 0])  # does not see the wasp this time


func _ready() -> void:
	hud.setup(self, "tongue_out", "TONGUE OUT", "")
	Shapes.prepare(self)
	Shapes.prepare(_pond)
	_pond.show_behind_parent = true
	_pond.draw.connect(_draw_pond)
	add_child(_pond)
	seats.setup(hud)
	seats.started.connect(_begin)
	seats.pressed.connect(_on_press)
	# Now, so that nothing stutters later.
	for what: String in ["dots", "wings", "fly", "wasp", "frog", "dizzy"]:
		_stamp_ready(what)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	phase = LOBBY
	seats.lobby()


static func side(seat: int) -> Vector2:
	return [Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1)][seat]


func _begin() -> void:
	phase = PLAY
	clock = 0.0
	_beat = -1
	_drift = Vector2(rng.randf(), rng.randf()) * TAU
	facts = {"flies": 0, "gold": 0, "stung": 0}
	ahead.begin(seats)
	for seat in Seats.COUNT:
		turn[seat] = 0.0
		reach[seat] = 0.0
		does[seat] = REST
		carried[seat] = 0
		hiccup[seat] = 0.0
		_load[seat].clear()
		_pull[seat] = 0
		thumbs[seat].computer(seats.skill())
		_plan(seat)
		if ahead.steps[seat] > 0:
			seats.score(seat, ahead.steps[seat] * STEP)
	kinds.clear()
	at.clear()
	by.clear()
	age.clear()
	for i in FLIES:
		_add(FLY, GROW)
	_add(GOLD, -3.0)
	_add(WASP, -7.0)
	_add(WASP, -LENGTH / 2.0)
	hud.show_hint("Hold to stretch your tongue. Let go to pull it back", 9.0)


func _add(kind: int, wait: float) -> void:
	kinds.append(kind)
	at.append(Vector2.ZERO)
	by.append(Vector2.ZERO)
	age.append(wait)
	_place(kinds.size() - 1, wait)


## New ones come up anywhere that no frog has closer than the others would like.
func _place(i: int, wait: float) -> void:
	var spot := Vector2.ZERO
	match kinds[i]:
		FLY:
			for attempt in 8:
				spot = Vector2(rng.randf_range(-0.85, 0.85), rng.randf_range(-0.85, 0.85))
				if absf(spot.x) + absf(spot.y) < 1.05 and _alone(spot, i):
					break
			spot = spot.limit_length(0.85)
		WASP:
			spot = Vector2.from_angle(rng.randf() * TAU) * 0.3
	at[i] = spot
	by[i] = Vector2.from_angle(rng.randf() * TAU) * 0.2
	age[i] = wait


func _alone(spot: Vector2, i: int) -> bool:
	for other in at.size():
		if other != i and at[other].distance_squared_to(spot) < 0.06:
			return false
	return true


func look(seat: int) -> float:
	return (-side(seat)).angle() + SWING * sin(turn[seat] * TAU / ROUND)


func mouth(seat: int) -> Vector2:
	return side(seat) * CORNER + Vector2.from_angle(look(seat)) * MOUTH


func tip(seat: int) -> Vector2:
	return mouth(seat) + Vector2.from_angle(look(seat)) * reach[seat]


func _on_press(seat: int) -> void:
	if phase != PLAY or does[seat] != REST:
		return
	if hiccup[seat] > 0.0:
		hud.play("tick", 0.6)
		return
	does[seat] = OUT
	reach[seat] = 0.0
	_pull[seat] = 0
	hud.play("whoosh", 1.3 + seat * 0.06)


func advance(delta: float) -> void:
	if phase == LOBBY:
		return
	clock += delta
	if phase == SHOWN:
		if clock >= 1.5:
			phase = LOBBY
			for seat in Seats.COUNT:
				seats.badge(seat, "")
				seats.light(seat, false)
			ahead.after(seats)
			seats.finish()
		return
	for seat in Seats.COUNT:
		if not seats.human[seat]:
			seats.act(seat, phase == PLAY and wish(seat, delta))
	_fly_about(delta)
	for seat in Seats.COUNT:
		_move_tongue(seat, delta)
	_touch()
	if phase == PLAY:
		var left := ceili(LENGTH - clock)
		if left != _beat:
			_beat = left
			hud.message.text = str(maxi(0, left))
			if left <= 5 and left > 0:
				hud.play("tick", 1.0 + (5 - left) * 0.1)
			elif left == 15:
				hud.show_hint("15 seconds left", 3.0)
		if clock >= LENGTH:
			# What is on its way home still counts.
			phase = LAST
			hud.play("open", 0.7)
			hud.show_hint("Time!", 3.0)
			for seat in Seats.COUNT:
				if does[seat] == OUT:
					_pull_in(seat)
	elif does.count(REST) == Seats.COUNT:
		phase = SHOWN
		clock = 0.0
		for seat in Seats.COUNT:
			seats.light(seat, seats.points[seat] == seats.points.max())


func _move_tongue(seat: int, delta: float) -> void:
	if hiccup[seat] > 0.0:
		hiccup[seat] -= delta
		if hiccup[seat] <= 0.0:
			seats.badge(seat, "")
	match does[seat]:
		REST:
			if hiccup[seat] <= 0.0:
				turn[seat] = fmod(turn[seat] + delta, ROUND)
		OUT:
			reach[seat] = minf(FAR, reach[seat] + STRETCH * delta)
			if not seats.held[seat] or reach[seat] >= FAR:
				_pull[seat] = 1  # after the tip has touched what it reached
		BACK:
			reach[seat] -= _speed[seat] * delta
			if reach[seat] <= 0.0:
				reach[seat] = 0.0
				does[seat] = REST
				_swallow(seat)


func _pull_in(seat: int) -> void:
	does[seat] = BACK
	_pull[seat] = 0
	_speed[seat] = maxf(0.3, reach[seat] / (HOME + SLOW * reach[seat]))


func _swallow(seat: int) -> void:
	if carried[seat] > 0:
		seats.score(seat, carried[seat])
		hud.play("great" if carried[seat] >= 3 else "good", 1.0 + 0.04 * minf(carried[seat], 6))
		if carried[seat] >= 3:
			hud.burst(place(mouth(seat)), Ui.ACCENT, 18)
		if seats.human[seat]:
			hud.buzz(15)
	carried[seat] = 0
	_load[seat].clear()


## Everything the tips touch in this frame. Two tips on one fly: both have it.
func _touch() -> void:
	for seat in Seats.COUNT:
		if does[seat] == OUT:
			_tips[seat] = tip(seat)
	for i in kinds.size():
		if age[i] < GROW:
			continue
		var had := false
		for seat in Seats.COUNT:
			if does[seat] != OUT or at[i].distance_to(_tips[seat]) > TIP + WIDE[kinds[i]]:
				continue
			if kinds[i] == WASP:
				_sting(seat)
				continue
			had = true
			carried[seat] += WORTH[kinds[i]]
			_load[seat].append(kinds[i])
			facts["gold" if kinds[i] == GOLD else "flies"] += 1
			hud.play("tap", 1.5)
		if had:
			_place(i, -GOLD_AFTER if kinds[i] == GOLD else -0.5)
	for seat in Seats.COUNT:
		if does[seat] == OUT and _pull[seat] == 1:
			_pull_in(seat)


func _sting(seat: int) -> void:
	facts.stung += 1
	carried[seat] = 0
	_load[seat].clear()
	hiccup[seat] = HICCUP
	seats.badge(seat, "Hic!")
	_pull_in(seat)
	hud.play("hit", 1.3)
	hud.shake(5)
	hud.buzz(40)


## Flies wander, the golden one circles slowly in the middle with a wasp close by.
func _fly_about(delta: float) -> void:
	var busy := 1.0 + 0.35 * clock / LENGTH
	var gold := FLIES
	for i in kinds.size():
		age[i] += delta
		if age[i] < 0.0 and kinds[i] != GOLD:
			continue
		match kinds[i]:
			FLY:
				var way := by[i].rotated(rng.randf_range(-3.5, 3.5) * delta * 2.0)
				var spot := at[i]
				if absf(spot.x) + absf(spot.y) > 1.0 or maxf(absf(spot.x), absf(spot.y)) > 0.86:
					way = way.lerp(-spot.normalized() * 0.2, minf(1.0, 2.5 * delta))
				by[i] = way.normalized() * 0.17 * busy
			GOLD:
				var goal := (Vector2.from_angle(_drift.x + clock * 0.53) + Vector2.from_angle(_drift.y - clock * 0.34)) * 0.19
				by[i] = (goal - at[i]).limit_length(0.4) * 1.2
			WASP:
				# The first keeps circling the golden fly, the second the pond.
				var middle := at[gold] if i == gold + 1 else Vector2.ZERO
				var far := 0.24 if i == gold + 1 else 0.52
				var out := at[i] - middle
				if out.length() < 0.01:
					out = Vector2.RIGHT
				var goal := middle + out.normalized().rotated(0.7 if i == gold + 1 else -0.5) * far
				by[i] = by[i].lerp((goal - at[i]).normalized() * 0.3 * busy, minf(1.0, 5.0 * delta))
		at[i] += by[i] * delta
		var out_by := absf(at[i].x) + absf(at[i].y)
		if out_by > 1.12:
			at[i] *= 1.12 / out_by
		at[i] = at[i].clampf(-0.9, 0.9)


# --- The computer -----------------------------------------------------------

func _plan(seat: int) -> void:
	var thumb: Thumb = thumbs[seat]
	_wait[seat] = thumb.late * rng.randf_range(0.6, 1.6)
	_off[seat] = thumb.miss(rng) * 1.7  # radians: the arrow passes at about one a second
	_goal[seat] = 0.0
	_bold[seat] = int(thumb.slips(rng))


## Should this seat hold its button now?
func wish(seat: int, delta: float) -> bool:
	if phase != PLAY:
		return false
	if does[seat] == BACK or hiccup[seat] > 0.0:
		if _goal[seat] > 0.0:
			_plan(seat)
		return false
	if does[seat] == OUT:
		return reach[seat] < _goal[seat]
	if _goal[seat] > 0.0:
		return true
	_wait[seat] -= delta
	if _wait[seat] > 0.0:
		return false
	var from := mouth(seat)
	var way := Vector2.from_angle(look(seat) + _off[seat])
	var best := 0.0
	for i in kinds.size():
		if kinds[i] == WASP or age[i] < GROW:
			continue
		var far := from.distance_to(at[i])
		var gap := at[i] + by[i] * (far / STRETCH) - from
		var along := gap.dot(way)
		if along < 0.1 or along > FAR or absf(gap.cross(way)) > 0.07:
			continue
		if _bold[seat] == 0 and _wasp_on(from, way, along + 0.12):
			continue
		var gain: float = WORTH[kinds[i]] / (0.5 + along)
		if gain > best:
			best = gain
			_goal[seat] = along + 0.05 + absf(_off[seat]) * 0.5
	return best > 0.0


func _wasp_on(from: Vector2, way: Vector2, far: float) -> bool:
	for i in kinds.size():
		if kinds[i] == WASP and age[i] > 0.0:
			var gap := at[i] - from
			var time := gap.length() / STRETCH
			gap += by[i] * time
			var along := gap.dot(way)
			if along > 0.0 and along < far and absf(gap.cross(way)) < 0.16:
				return true
	return false


# --- Drawing ----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	Table.heal(seats, event)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	queue_redraw()
	_measure()
	_pond.visible = phase != LOBBY
	if _unit != _pond_unit or _middle != _pond_middle:
		_pond_unit = _unit
		_pond_middle = _middle
		_pond.queue_redraw()


func _draw_pond() -> void:
	var pond := Rect2(_middle - Vector2(_unit, _unit), Vector2(_unit, _unit) * 2.0)
	Shapes.bar(_pond, pond.grow(4.0), 90.0, Ui.DIM)
	Shapes.bar(_pond, pond, 86.0, Color(0.09, 0.09, 0.09))
	for seat in Seats.COUNT:
		Shapes.disc(_pond, place(side(seat) * CORNER), _unit * 0.17, Color(0.24, 0.24, 0.24))


## Where the pond is on the screen, worked out once a frame.
func _measure() -> void:
	var field := seats.field()
	_unit = minf(field.size.x, field.size.y) / 2.0 - 4.0
	_middle = field.get_center()


func place(spot: Vector2) -> Vector2:
	return _middle + spot * _unit


func _draw() -> void:
	if phase == LOBBY:
		return
	var unit := _unit
	var middle := _middle
	# The time left, along both long sides.
	if phase == PLAY:
		var wide := (unit * 2.0 - 220.0) * clampf(1.0 - clock / LENGTH, 0.0, 1.0)
		for way: float in [-1.0, 1.0]:
			draw_rect(Rect2(middle.x - wide / 2.0, middle.y + way * unit - 3.0, wide, 6.0), Color.WHITE)
	for seat in Seats.COUNT:
		_draw_dots(seat, unit)
	for i in kinds.size():
		if age[i] >= 0.0 and kinds[i] != WASP:
			_draw_fly(place(at[i]), by[i].angle(), kinds[i], unit * minf(1.0, age[i] / GROW), i)
	for seat in Seats.COUNT:
		_draw_tongue(seat, unit)
	for i in kinds.size():
		if kinds[i] == WASP and age[i] >= 0.0:
			_draw_wasp(place(at[i]), by[i].angle(), unit * minf(1.0, age[i] / GROW), i)
	for seat in Seats.COUNT:
		_draw_frog(seat, unit)


func _draw_dots(seat: int, unit: float) -> void:
	if does[seat] == REST and hiccup[seat] <= 0.0:
		# Dots show where the tongue would go.
		draw_set_transform(place(mouth(seat)), look(seat))
		_stamp("dots", Vector2(unit * 0.27, 0), unit * 0.22, Color(0.75, 0.75, 0.75))
		draw_set_transform(Vector2.ZERO)


func _draw_tongue(seat: int, unit: float) -> void:
	if does[seat] == REST:
		return
	# Rectangles in a turned frame: a line of some width is far slower to draw.
	var facing := look(seat)
	var to := place(tip(seat))
	var long := reach[seat] * unit
	draw_set_transform(to, facing)
	draw_rect(Rect2(-long, -10.0, long, 20.0), Color.BLACK)
	Shapes.disc(self, Vector2.ZERO, unit * TIP + 5.0, Color.BLACK)
	draw_rect(Rect2(-long, -5.5, long, 11.0), Color.WHITE)
	Shapes.disc(self, Vector2.ZERO, unit * TIP, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	for i in _load[seat].size():
		_draw_fly(to + Vector2.from_angle(i * 2.4) * (14.0 * minf(i, 1)), facing, _load[seat][i], unit, i)


## A round body and two wings; the golden one is bigger and has a ring.
func _draw_fly(here: Vector2, angle: float, kind: int, unit: float, number: int) -> void:
	var size: float = unit * (0.062 if kind == GOLD else 0.042)
	if kind == GOLD:
		Shapes.ring(self, here, size * 1.85, 0.15, Color.WHITE)
	draw_set_transform(here, angle, Vector2(1.0, 0.75 + 0.25 * sin(clock * 34.0 + number)))
	_stamp("wings", Vector2.ZERO, size * 2.4, Color(0.62, 0.62, 0.62))
	draw_set_transform(Vector2.ZERO)
	if kind == GOLD:
		Shapes.disc(self, here, size + 3.0, Color.BLACK)
		Shapes.disc(self, here, size, Ui.ACCENT)
	else:
		_stamp("fly", here, size * 1.4, Color.WHITE)


## Long, striped and with a sting.
func _draw_wasp(here: Vector2, angle: float, unit: float, number: int) -> void:
	var size := unit * 0.046
	draw_set_transform(here, angle, Vector2(1.0, 0.8 + 0.2 * sin(clock * 40.0 + number)))
	_stamp("wings", Vector2(size, 0), size * 3.0, Color(0.5, 0.5, 0.5))
	draw_set_transform(here, angle)
	_stamp("wasp", Vector2.ZERO, size * 3.3, Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func _draw_frog(seat: int, unit: float) -> void:
	var size := unit * 0.105
	var here := place(side(seat) * CORNER)
	var hop := 0.0
	if hiccup[seat] > 0.0:
		hop = maxf(0.0, sin(hiccup[seat] * TAU * 1.5))
	elif phase == SHOWN and seats.lit[seat]:
		hop = absf(sin(clock * 7.0))
	var tall := 1.0 + hop * 0.18
	var facing := look(seat)
	draw_set_transform(here, facing, Vector2(tall, tall))
	_stamp("dizzy" if hiccup[seat] > 0.0 else "frog", Vector2.ZERO, size * 1.7, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	# The mark stays upright for its owner.
	Seats.mark(self, seat, here - Vector2.from_angle(facing) * size * 0.28, size * 0.42, Color.BLACK, Color.WHITE)


## Many small shapes would be slow to draw one by one, so each animal is one
## picture, made once: strokes from a to b with a radius, one over the other, in
## a box from -1 to 1. The lower half mirrors the upper.
static func _strokes(what: String) -> Array:
	var skin := Color(0.6, 0.6, 0.6)
	match what:
		"dots":
			return [[-0.8, 0, -0.8, 0, 0.075, Color.WHITE], [-0.4, 0, -0.4, 0, 0.065, Color.WHITE], [0, 0, 0, 0, 0.055, Color.WHITE],
				[0.4, 0, 0.4, 0, 0.05, Color.WHITE], [0.8, 0, 0.8, 0, 0.04, Color.WHITE]]
		"wings":
			return [[-0.1, 0.3, -0.25, 0.7, 0.25, Color.WHITE]]
		"fly":
			return [[0, 0, 0, 0, 0.96, Color.BLACK], [0, 0, 0, 0, 0.71, Color.WHITE]]
		"wasp":
			return [[-0.55, 0, -0.62, 0, 0.17, Color.WHITE], [-0.62, 0, -0.76, 0, 0.1, Color.WHITE], [-0.76, 0, -0.93, 0, 0.045, Color.WHITE],
				[-0.3, 0, 0.35, 0, 0.29, Color.WHITE], [-0.34, 0, -0.34, 0.3, 0.06, Color.BLACK], [-0.08, 0, -0.08, 0.3, 0.06, Color.BLACK],
				[0.18, 0, 0.18, 0.3, 0.06, Color.BLACK]]
	var frog := [[-0.24, 0.3, -0.44, 0.76, 0.09, skin], [-0.44, 0.76, -0.06, 0.85, 0.075, skin], [0.24, 0.35, 0.5, 0.71, 0.06, skin],
		[0, 0, 0, 0, 0.66, Color.BLACK], [0, 0, 0, 0, 0.59, Color.WHITE],
		[0.42, 0.36, 0.42, 0.36, 0.32, Color.BLACK], [0.42, 0.36, 0.42, 0.36, 0.25, Color.WHITE]]
	frog.append([0.3, 0.36, 0.56, 0.36, 0.04, Color.BLACK] if what == "dizzy" else [0.47, 0.36, 0.47, 0.36, 0.12, Color.BLACK])
	return frog


func _stamp(what: String, middle: Vector2, half: float, tone: Color) -> void:
	draw_texture_rect(_pictures[what], Rect2(middle.x - half, middle.y - half, half * 2.0, half * 2.0), false, tone)


static func _stamp_ready(what: String) -> void:
	if not _pictures.has(what):
		_pictures[what] = _paint(_strokes(what), 48 if what in ["fly", "wings"] else 96)


static func _paint(strokes: Array, side_px: int) -> Texture2D:
	var image := Image.create_empty(side_px, side_px, false, Image.FORMAT_RGBA8)
	var unit := side_px / 2.0
	for y in side_px / 2:
		for x in side_px:
			var spot := Vector2(x + 0.5 - unit, y + 0.5) / unit
			var tone := Color(1, 1, 1, 0)
			for one: Array in strokes:
				var near := Geometry2D.get_closest_point_to_segment(spot, Vector2(one[0], one[1]), Vector2(one[2], one[3]))
				var cover := clampf(0.5 - (spot.distance_to(near) - one[4]) * unit, 0.0, 1.0)
				if cover > 0.0:
					var top: Color = one[5]
					tone = tone.blend(Color(top, cover)) if tone.a > 0.0 else Color(top, cover)
			image.set_pixel(x, int(unit) + y, tone)
			image.set_pixel(x, int(unit) - 1 - y, tone)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
