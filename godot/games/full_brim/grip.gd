extends RefCounted
## Watches the phone while somebody walks with it: how far it leans from the way
## it was held at the start, and whether it was shaken, dropped or put down.
## Gravity is in the axes of the phone, as in shared/tilt.gd.

const Tilt := preload("res://shared/tilt.gd")

const FLAT := deg_to_rad(28.0)  # a bowl held worse than this cannot be filled
const SPIN := 6.0  # radians a second, far more than a careful hand turns
const FALL := 3.0  # m/s2: hardly any weight, so it is falling
const KNOCK := 24.0  # and this is a hard shake
const TREMBLE := 0.0012  # radians: a hand moves more than this, a table less
const TABLE := 3.0  # seconds without a tremble

enum { FINE, SHAKEN, PUT_DOWN }

var rest := Vector3(0, 0, -1)

var _last := Vector3.ZERO
var _wild := 0.0
var _anchor := Vector3.ZERO
var _calm := 0.0


static func is_flat(gravity: Vector3) -> bool:
	return gravity.length() > 0.05 and gravity.angle_to(Vector3(0, 0, -1)) < FLAT


func start(gravity: Vector3) -> void:
	rest = gravity
	_last = gravity
	_anchor = gravity
	_wild = 0.0
	_calm = 0.0


## In degrees, x to the right and y down the screen.
func lean(gravity: Vector3) -> Vector2:
	return Tilt.lean(rest, gravity) * 180.0 / PI


## `force` is what the accelerometer says, or zero where there is none.
func watch(gravity: Vector3, force: Vector3, delta: float) -> int:
	var turned := gravity.angle_to(_last) if _last.length() > 0.05 else 0.0
	_last = gravity
	var pull := force.length()
	if turned / delta > SPIN or pull > 0.05 and (pull < FALL or pull > KNOCK):
		_wild += delta
		if _wild > 0.05:  # one odd reading is nothing
			return SHAKEN
	else:
		_wild = maxf(0.0, _wild - delta * 0.5)
	if gravity.angle_to(_anchor) > TREMBLE:
		_anchor = gravity
		_calm = 0.0
	_calm += delta
	return PUT_DOWN if _calm > TABLE else FINE
