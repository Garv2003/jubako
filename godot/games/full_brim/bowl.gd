extends RefCounted
## A bowl of water seen from above. Leaning it sends the water to the low side,
## where it sways a little before it rests, and whatever stands higher than the
## rim runs over. All numbers are in hundredths of a full bowl.

const SWAY := 6.6  # how quickly the water follows, radians a second
const CALM := 0.24  # and how soon it stops swaying, 1 is at once
const RAISE := 3.6  # the low side rises this much for each degree of lean
const RIM := 103.0  # a full bowl stands a hair below the rim
const RUN := 0.42  # share of what is too high that runs over each second

var water := 0.0
var spilled := 0.0
var lean := Vector2.ZERO  # of the water now, in degrees
var over := 0.0  # how far it stands above the rim now

var _by := Vector2.ZERO
var _past: Array[Vector2] = []  # water and spilled of the last half second


func fill(amount: float) -> void:
	water = amount
	spilled = 0.0
	still()


func still() -> void:
	lean = Vector2.ZERO
	_by = Vector2.ZERO
	over = 0.0
	_past.clear()


## `to` is how the bowl leans, in degrees, towards its low side. Returns what
## ran over.
func advance(delta: float, to: Vector2) -> float:
	_past.append(Vector2(water, spilled))
	if _past.size() > 36:
		_past.pop_front()
	_by += ((to - lean) * SWAY * SWAY - _by * 2.0 * CALM * SWAY) * delta
	lean += _by * delta
	over = maxf(0.0, water + lean.length() * RAISE - RIM)
	var gone := minf(water, over * RUN * delta)
	water -= gone
	spilled += gone
	return gone


## How fast the water sways, in degrees a second.
func speed() -> float:
	return _by.length()


## Gives back what a knock threw out in the last half second.
func undo() -> void:
	if not _past.is_empty():
		water = _past[0].x
		spilled = _past[0].y
	still()


## Water that is still there counts, water on the floor counts against it.
func points() -> int:
	return maxi(0, roundi(water) - roundi(spilled))
