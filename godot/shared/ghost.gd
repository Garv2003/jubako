extends Node2D
## A hand that shows, without words, what a finger does in this game. It plays
## twice and goes, and it goes at once when somebody touches the screen.
##
## A game takes part with `show_how()`, which returns what the hand does, one
## thing after another, in screen units: a point is a tap, a line of points is a
## drag, and "tilt" is a phone that leans. Work it out from the board as it is.

const Ui := preload("res://shared/ui.gd")
const Save := preload("res://shared/save.gd")

const WAIT := 0.9  # before the first one
const TAP := 0.9  # seconds for a tap
const PACE := 420.0  # units a second along a drag
const ROUNDS := 2

## Tests and pictures are quicker and cleaner without it.
static var wanted := true

var steps: Array = []

var _step := 0
var _time := 0.0
var _round := 0


func _ready() -> void:
	# Not in _init(): a node starts to process by itself when it is ready.
	stop()


## Whether the hand of this game has been seen on this device; notes it if not.
static func first_time(id: String) -> bool:
	var file := ConfigFile.new()
	file.load(Save.path)
	if file.get_value("shown", id, false):
		return false
	file.set_value("shown", id, true)
	file.save(Save.path)
	return true


func start(list: Array) -> void:
	steps = list.filter(func(step: Variant) -> bool: return not (step is PackedVector2Array) or step.size() > 1)
	_step = 0
	_round = 0
	_time = 0.0
	visible = not steps.is_empty()
	set_process(visible)


func stop() -> void:
	hide()
	set_process(false)


func _length() -> float:
	var step: Variant = steps[_step]
	if step is PackedVector2Array:
		var far := 0.0
		for i in step.size() - 1:
			far += step[i].distance_to(step[i + 1])
		return 0.7 + far / PACE
	return TAP if step is Vector2 else 2.4


func _process(delta: float) -> void:
	_time += minf(delta, 0.05)
	if _time > _length():
		_time = 0.0
		_step += 1
		if _step == steps.size():
			_step = 0
			_round += 1
			if _round == ROUNDS:
				stop()
				return
	queue_redraw()


func _draw() -> void:
	if steps.is_empty():
		return
	var step: Variant = steps[_step]
	if step is Vector2:
		var down := _time > 0.35 and _time < 0.6
		if _time > 0.35:
			_ring(step, (_time - 0.35) / (TAP - 0.35))
		_hand(step, down, minf(1.0, minf(_time, TAP - _time) * 6.0))
	elif step is PackedVector2Array:
		var gone := clampf((_time - 0.35) * PACE, 0.0, INF)
		var at: Vector2 = step[0]
		var trail := PackedVector2Array([at])
		for i in step.size() - 1:
			var far: float = step[i].distance_to(step[i + 1])
			if gone <= 0.0:
				break
			at = step[i].lerp(step[i + 1], minf(1.0, gone / maxf(far, 0.01)))
			trail.append(at)
			gone -= far
		if trail.size() > 1:
			draw_polyline(trail, Color.BLACK, 20.0, true)
			draw_polyline(trail, Ui.ACCENT, 10.0, true)
		_hand(at, _time > 0.25, minf(1.0, minf(_time, _length() - _time) * 6.0))
	else:
		_phone(sin(_time / 2.4 * TAU))


func _ring(at: Vector2, part: float) -> void:
	draw_arc(at, 20.0 + part * 50.0, 0.0, TAU, 40, Color(Ui.ACCENT, 1.0 - part), 7.0, true)


## The tip of the finger is at `at`.
func _hand(at: Vector2, down: bool, seen: float) -> void:
	if seen <= 0.05:
		return
	# It grows and shrinks, as a half clear hand would show the parts it is made of.
	var size := (0.9 if down else 1.0) * seen
	var place := Transform2D(-0.35, Vector2(size, size), 0.0, at + (Vector2.ZERO if down else Vector2(6, 12)))
	# A pointing finger, three folded ones, a thumb and a cuff.
	for edge: float in [7.0, 0.0]:
		var ink := Color.BLACK if edge > 0.0 else Color.WHITE
		_bone(place, Vector2(0, 14), Vector2(0, 76), 14.0 + edge, ink)
		_bone(place, Vector2(24, 62), Vector2(24, 92), 13.0 + edge, ink)
		_bone(place, Vector2(46, 68), Vector2(46, 94), 12.0 + edge, ink)
		_bone(place, Vector2(65, 76), Vector2(65, 98), 11.0 + edge, ink)
		_bone(place, Vector2(-22, 84), Vector2(2, 112), 12.0 + edge, ink)
		_bone(place, Vector2(16, 104), Vector2(46, 104), 30.0 + edge, ink)
	for x: float in [12.5, 35.5, 56.0]:
		draw_line(place * Vector2(x, 66), place * Vector2(x, 88), Color.BLACK, 3.5, true)
	draw_line(place * Vector2(2, 138), place * Vector2(60, 138), Color.BLACK, 14.0 * seen, true)
	draw_line(place * Vector2(4, 146), place * Vector2(58, 146), Ui.ACCENT, 14.0 * seen, true)


func _bone(place: Transform2D, from: Vector2, to: Vector2, r: float, ink: Color) -> void:
	r *= place.get_scale().x
	draw_line(place * from, place * to, ink, r * 2.0, true)
	draw_circle(place * from, r, ink, true, -1.0, true)
	draw_circle(place * to, r, ink, true, -1.0, true)


func _phone(lean: float) -> void:
	var view := get_viewport_rect().size
	var place := Transform2D(lean * 0.38, Vector2(view.x / 2.0, view.y * 0.68))
	for part: Array in [[Vector2(66, 108), Color.BLACK], [Vector2(58, 100), Color.WHITE], [Vector2(48, 82), Color.BLACK]]:
		var half: Vector2 = part[0]
		draw_colored_polygon(place * PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]), part[1])
	draw_circle(place * Vector2(lean * 34.0, 0), 12.0, Ui.ACCENT, true, -1.0, true)
	for side: float in [-1.0, 1.0]:
		var bright := clampf(side * lean, 0.15, 1.0)
		var at := Vector2(view.x / 2.0 + side * 128.0, view.y * 0.68)
		draw_polyline(PackedVector2Array([at + Vector2(-side * 10, -22), at + Vector2(side * 12, 0), at + Vector2(-side * 10, 22)]), Color(Ui.ACCENT, bright), 9.0, true)
