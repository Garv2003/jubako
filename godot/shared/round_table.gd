extends RefCounted
## Small helpers for games that people read from both long sides of the device.
## See `same_same`.

const Turned := preload("res://shared/turned.gd")
const Seats := preload("res://shared/seats.gd")
const MOST := 3

## Steps ahead that each person starts the next match with, as long as the same
## people stay at the table: one more after coming last, one less after winning.
## The game decides what a step is and must show it. Never for one person alone,
## where the computers adapt instead.
var steps: Array[int] = [0, 0, 0, 0]


## Call right before seats.finish().
func after(seats: Seats) -> void:
	if not both(seats):
		steps.fill(0)
		return
	var top: int = seats.points.max()
	var least := top
	for seat in Seats.COUNT:
		if seats.human[seat]:
			least = mini(least, seats.points[seat])
	for seat in Seats.COUNT:
		if not seats.human[seat]:
			steps[seat] = 0
		elif seats.points[seat] == top:
			steps[seat] = maxi(0, steps[seat] - 1)
		elif seats.points[seat] == least:
			steps[seat] = mini(MOST, steps[seat] + 1)


## Call when a match begins: somebody may have left or come.
func begin(seats: Seats) -> void:
	for seat in Seats.COUNT:
		if not seats.human[seat] or not both(seats):
			steps[seat] = 0


## Who starts ahead, in words, or "".
func words(what: String) -> String:
	var names: Array[String] = []
	for seat in Seats.COUNT:
		if steps[seat] > 0:
			names.append("%s +%d" % [Seats.NAMES[seat], steps[seat]])
	return "" if names.is_empty() else "%s: %s" % [what, ", ".join(names)]


## Whether words are needed a second time, turned round for the far side.
static func both(seats: Seats) -> bool:
	return seats.human.count(true) > 1


## Words `off` from the middle, and for the far side the same thing seen from there.
static func say(canvas: CanvasItem, twice: bool, middle: Vector2, off: Vector2, text: String, size: int, color: Color, wide := 640.0) -> void:
	Turned.say(canvas, false, middle + off, text, size, color, wide)
	if twice:
		Turned.say(canvas, true, middle - off, text, size, color, wide)


## A phone can lose the end of a touch. When a new touch comes and no finger or
## key is left on a corner that still counts as held, that corner is let go.
## Call it from _unhandled_input(), which runs after the one in seats.gd.
static func heal(seats: Seats, event: InputEvent) -> void:
	if not (event is InputEventScreenTouch and event.pressed) or seats.waiting:
		return
	for seat in Seats.COUNT:
		if seats.human[seat] and seats.held[seat] and not seats._fingers.values().has(seat) \
				and not Input.is_physical_key_pressed(Seats.KEYS[seat]) \
				and not Input.is_action_pressed("ui_accept") and not Input.is_joy_button_pressed(seat, JOY_BUTTON_A):
			seats._release(seat)
