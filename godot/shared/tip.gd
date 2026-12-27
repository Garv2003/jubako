extends RefCounted
## Reads a phone held up on its long side with the screen to the others. Tipping
## the screen to the floor is 1, to the ceiling -1. Each counts once, and the
## next one only after the phone was upright again.
##
## Gravity is in the axes of the phone, as in shared/tilt.gd: x to the right
## edge, y to the top edge, z out of the screen.

const DOWN := deg_to_rad(48.0)
const UP := deg_to_rad(42.0)  # tipping back is harder on the wrists
const UPRIGHT := deg_to_rad(24.0)
const SETTLE := 0.15  # seconds upright before the next one counts
const SURE := 0.06  # seconds tipped, so that a knock does not count
const LEEWAY := deg_to_rad(18.0)  # a brow is not quite upright

var ready := false  # upright and waiting for a tip
var turn := -PI / 2.0  # how far to turn the word for those who read it

var _level := 0.0
var _still := 0.0
var _tipped := 0.0
var _side := 0


## Lean of the screen in radians: 0 upright, more to the floor, less to the sky.
static func lean(gravity: Vector3) -> float:
	return asin(clampf(gravity.normalized().z, -1.0, 1.0))


## Forgets everything until the phone is upright once more.
func rest() -> void:
	ready = false
	_still = 0.0
	_tipped = 0.0
	_side = 0


## Takes the way it is held now as upright, within reason.
func level(gravity: Vector3) -> void:
	_level = clampf(lean(gravity), -LEEWAY, LEEWAY)


func feed(gravity: Vector3, delta: float) -> int:
	if gravity.length() < 0.05:
		return 0
	var now := lean(gravity) - _level
	if absf(now) < UPRIGHT:
		_tipped = 0.0
		_still += delta
		_face(gravity)
		if _still >= SETTLE:
			ready = true
		return 0
	_still = 0.0
	var side := 1 if now > DOWN else (-1 if now < -UP else 0)
	if side != _side:
		_side = side
		_tipped = 0.0
	if side == 0:
		return 0
	_tipped += delta
	if not ready or _tipped < SURE:
		return 0
	ready = false
	return side


## Text stands on whichever edge is lowest. A little sway changes nothing.
func _face(gravity: Vector3) -> void:
	var flat := Vector2(gravity.x, -gravity.y).normalized()  # to the ground, on the screen
	var stands := Vector2.DOWN.rotated(turn)
	if flat.dot(stands) > 0.6:
		return
	turn = -PI / 2.0 * signf(flat.x) if absf(flat.x) > absf(flat.y) else (0.0 if flat.y > 0.0 else PI)
