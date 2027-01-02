extends Node3D
## A football player with bones, who kicks and dives in the phases that studies of
## the real thing describe: a run at an angle, the standing foot beside the ball,
## the leg far back with a bent knee, the whip, the follow-through; and for a
## keeper a low stance, a push from the far leg, a stretch, and a fall on the side.
## Feet on the ground stay where they are: the legs are worked out from them.

const Person := preload("res://shared/people/person.gd")
const HIPS := 0.93  # how high the hips are when somebody stands straight
const ANKLE := 0.10
const ANGLE := 0.40  # of the run to the ball
const CONTACT := 1.60  # seconds from the start of the run until the ball is hit
const PLANT := Vector2(-0.27, 0.08)  # the standing foot, seen from the ball

## Where the feet come down: [second, metres still to go, which foot].
const STEPS := [[0.0, 2.90, 0], [0.0, 2.90, 1], [0.36, 2.45, 0], [0.68, 1.95, 1], [0.94, 1.42, 0], [1.17, 0.84, 1], [1.42, 0.0, 0], [2.06, -0.80, 1], [2.36, -0.98, 0]]
const WAY := [[0.0, 2.90], [0.36, 2.62], [0.68, 2.12], [0.94, 1.58], [1.17, 1.02], [1.42, 0.24], [1.60, 0.0], [1.80, -0.30], [2.06, -0.62], [2.36, -0.92], [2.6, -0.98]]
## The rest of the body: [second, turn of the hips, lean back, chest against the
## hips, lean to the side, how deep, head].
const BODY := [
	[0.00, -0.40, -0.04, 0.00, 0.00, 0.03, -0.10],
	[0.36, -0.40, -0.24, 0.00, 0.00, 0.08, -0.05],
	[1.17, -0.42, -0.18, 0.00, 0.03, 0.08, -0.22],
	[1.42, -0.72, 0.14, 0.42, 0.14, 0.11, -0.42],
	[1.60, -0.08, -0.10, 0.06, 0.20, 0.08, -0.45],
	[1.76, 0.36, -0.40, -0.44, 0.14, 0.02, -0.20],
	[2.06, 0.22, -0.20, -0.14, 0.04, 0.07, 0.08],
	[2.40, 0.00, -0.04, 0.00, 0.00, 0.03, 0.06],
]
## The leg that kicks, while it is in the air: [second, thigh forward, knee bent, toes].
const WHIP := [[1.28, -0.30, 0.60, -0.5], [1.42, -0.72, 1.45, -0.7], [1.51, -0.20, 1.80, -0.8], [1.60, 0.44, 0.46, -0.75], [1.66, 0.88, 0.10, -0.7], [1.78, 1.42, 0.12, -0.5], [1.92, 0.95, 0.60, -0.2], [2.06, 0.45, 0.50, 0.0]]
## The arms round the kick: [second, left: forward, out, elbow; right: the same].
const ARMS := [
	[1.17, 0.5, 0.35, 1.2, -0.5, 0.25, 1.2],
	[1.42, -0.75, 1.40, 0.25, 0.55, 0.45, 0.8],
	[1.60, 0.10, 1.10, 0.35, -0.30, 0.65, 0.5],
	[1.76, 0.95, 0.40, 0.75, -0.85, 0.75, 0.3],
	[2.06, 0.30, 0.30, 0.60, -0.10, 0.40, 0.5],
	[2.40, 0.00, 0.14, 0.25, 0.00, 0.14, 0.25],
]

var _all := Node3D.new()
var _who: Array[Person] = []
var _now: Person


func _init() -> void:
	add_child(_all)
	for mesh: Mesh in [preload("res://shared/people/footballer.res"), preload("res://shared/people/keeper.res")]:
		var person := Person.new()
		person.setup(mesh, Color.WHITE)
		person.position.y = -HIPS
		_all.add_child(person)
		_who.append(person)
	keep(false)


## The side above also wears bands, so the two differ in more than shade.
func wear(material: StandardMaterial3D, band: bool) -> void:
	for person in _who:
		person.look.set_shader_parameter("tint", material.albedo_color)
		person.look.set_shader_parameter("band", band)


## The keeper looks up the field and wears gloves.
func keep(keeps: bool) -> void:
	_all.rotation.y = PI if keeps else 0.0
	_who[0].visible = not keeps
	_who[1].visible = keeps
	_now = _who[1 if keeps else 0]


## A row of `table` at a moment, smoothly between the rows round it.
static func _row(table: Array, when: float) -> Array:
	if when <= table[0][0]:
		return table[0]
	for i in range(1, table.size()):
		if when < table[i][0]:
			var a: Array = table[i - 1]
			var b: Array = table[i]
			var before: Array = table[maxi(0, i - 2)]
			var after: Array = table[mini(table.size() - 1, i + 1)]
			var share: float = (when - a[0]) / (b[0] - a[0])
			var all := [when]
			for k in range(1, a.size()):
				all.append(cubic_interpolate_in_time(a[k], b[k], before[k], after[k], share, b[0] - a[0], before[0] - a[0], after[0] - a[0]) if before[0] < a[0] and after[0] > b[0] else lerpf(a[k], b[k], smoothstep(0.0, 1.0, share)))
			return all
	return table[-1]


## A spot on the line of the run, `to_go` metres before the standing foot.
static func _on_way(ball: Vector3, to_go: float, aside: float) -> Vector3:
	var back := Vector3(-sin(ANGLE), 0, cos(ANGLE))
	return Vector3(ball.x + PLANT.x, 0, ball.z + PLANT.y) + back * to_go + Vector3(cos(ANGLE), 0, sin(ANGLE)) * aside


## `when` is in seconds from the start of the run. `lean` tells where the shot will
## go. `mood` is 1 after a goal and -1 after none.
func kick(when: float, lean: float, ball: Vector3, mood: float, clock: float) -> void:
	var body := _row(BODY, when)
	var gone: float = _row(WAY, when)[1]
	var running := clampf(when / 0.3, 0.0, 1.0) * (1.0 - clampf((when - 1.9) / 0.4, 0.0, 1.0))
	# The hips stand between the feet, and over the standing foot for the kick.
	var hips := _on_way(ball, gone, lerpf(0.13, 0.15, clampf((when - 1.17) / 0.25, 0.0, 1.0)))
	var joy := clampf((when - 2.3) / 0.25, 0.0, 1.0)
	var bounce := absf(sin(clock * 9.0)) * 0.20 * joy if mood > 0.0 else 0.0
	hips.y = HIPS - body[5] + bounce + (sin(clock * 2.6) * 0.006 if when <= 0.0 else 0.0)
	position = hips
	rotation = Vector3(0, body[1], body[4] - lean * 0.42 * (1.0 - joy))
	var chest := Vector3(body[2], body[3], 0)
	var head := Vector3(body[6], -body[3] * 0.7, 0)
	var feet := [Vector3.ZERO, Vector3.ZERO]
	var tips := [0.0, 0.0]
	for side in 2:
		var at := _foot(side, when)
		feet[side] = _on_way(ball, at.x, 0.03 if side == 0 else 0.23) + Vector3(0, ANKLE + at.y, 0)
		tips[side] = at.z
	# In the run the shoulders turn against the legs.
	var reach: float = (feet[0] - feet[1]).dot(Vector3(sin(ANGLE), 0, -cos(ANGLE))) * running
	if when < 1.3:
		chest.y += reach * 0.30
		head.y -= reach * 0.2
	_now.turn("hips", Vector3(0, -reach * 0.16 if when < 1.3 else 0.0, 0))
	if mood < 0.0:
		chest.x -= 0.18 * joy
		head.x -= 0.45 * joy
	elif mood > 0.0:
		chest.x += 0.16 * joy
		head.x += 0.20 * joy
	_now.turn("chest", chest)
	_now.turn("head", head)
	for side in 2:
		var air := 0.0
		if side == 1:
			air = smoothstep(1.22, 1.32, when) * (1.0 - smoothstep(1.94, 2.06, when))
		var toe := 0.0 if side == 0 and when > 1.35 else -ANGLE * (1.0 - clampf((when - 1.9) / 0.3, 0.0, 1.0))
		_leg(side, feet[side] + Vector3(0, bounce, 0), tips[side], toe, _row(WHIP, when) if air > 0.0 else [], air)
	# Arms: bent and swinging against the legs, then wide for balance.
	var arms := _row(ARMS, when)
	var into := smoothstep(1.17, 1.32, when)
	for side in 2:
		var go := reach * (-1.5 if side == 0 else 1.5)
		var swing := Vector3(go, 0.16, lerpf(0.25, 1.45, running))
		var wide := Vector3(arms[1 + side * 3], arms[2 + side * 3], arms[3 + side * 3])
		var use := swing.lerp(wide, into)
		if mood > 0.0:
			use = use.lerp(Vector3(0.25, 2.55, 0.35), joy)
		elif mood < 0.0:
			use = use.lerp(Vector3(0.10, 0.22, 0.20), joy)
		_arm(side, use)


## How far a foot has to go, how high it is, and how its toes tip.
static func _foot(side: int, when: float) -> Vector3:
	var was: Array = STEPS[side]
	var next: Array = []
	for step: Array in STEPS:
		if step[2] != side:
			continue
		if step[0] <= when:
			was = step
		elif next.is_empty():
			next = step
	if next.is_empty():
		return Vector3(was[1], 0, 0)
	# It rolls off, flies, and comes down heel first. Running, both may be in the air.
	var leaves := maxf(was[0] + 0.14, next[0] - 0.40)
	if was[0] == 0.0:
		leaves = maxf(0.05, next[0] - 0.36)
	var share := clampf((when - leaves) / (next[0] - leaves), 0.0, 1.0)
	var roll := clampf((when - leaves + 0.10) / 0.10, 0.0, 1.0)
	return Vector3(lerpf(was[1], next[1], smoothstep(0.0, 1.0, share)), sin(share * PI) * 0.24 + roll * (1.0 - share) * 0.05, -0.55 * roll * (1.0 - share) + 0.30 * sin(share * PI) * share)


## Waits on bent knees, on the balls of the feet. `near` is how close the kick is:
## then it hops down into a wide stance, ready to push off.
func wait(at: Vector3, clock: float, near: float) -> void:
	var set_down := smoothstep(0.0, 1.0, near)
	var sway := sin(clock * 3.4) * 0.07 * (1.0 - set_down)
	var hop := maxf(0.0, sin(near * PI)) * 0.07 if near < 1.0 else 0.0
	var wide := lerpf(0.24, 0.36, set_down)
	position = Vector3(at.x + sway, HIPS - lerpf(0.13, 0.25, set_down) + hop + absf(sin(clock * 6.8)) * 0.015, at.z)
	rotation = Vector3.ZERO
	_now.turn("hips", Vector3(-0.28, 0, 0))
	_now.turn("chest", Vector3(-0.16, 0, 0))
	_now.turn("head", Vector3(0.34, 0, 0))
	for side in 2:
		var out := _out(side)
		var lift := maxf(0.0, sin(clock * 6.8 + side * PI)) * 0.03 * (1.0 - set_down) + hop
		_leg(side, Vector3(at.x + out * wide, ANKLE + lift, at.z + 0.02), -0.12, out * 0.25, [], 0.0)
		_hand(side, Vector3(at.x + sway + out * lerpf(0.42, 0.56, set_down), lerpf(0.98, 0.88, set_down) + sin(clock * 6.8) * 0.02, at.z + 0.42))


## A dive: `hands` is where they are, `since` the seconds since it began, `full`
## when the stretch is complete, `fall` from 0 to 1 how far it has come down.
func stretch(at: Vector3, hands: Vector2, middle: Vector2, since: float, full: float, fall: float, side_to: float) -> void:
	var share := clampf(since / full, 0.0, 1.0)
	var way := signf(side_to)
	if absf(side_to) < 0.5:
		_stop(at, hands, share)
		return
	var up := (hands - middle).normalized()
	# First it sinks and leans, and only then the legs throw it.
	var load := sin(clampf(share / 0.45, 0.0, 1.0) * PI) * 0.10
	var rest := Vector2(at.x, HIPS - 0.25)
	var flown := smoothstep(0.05, 0.85, share)
	var hips := rest.lerp(hands - up * 1.0, flown) - Vector2(0, load)
	position = Vector3(hips.x, maxf(0.20, hips.y), at.z)
	var tilt := -atan2(up.x, up.y) * flown
	# On the ground it lies on its side and rolls a little to the front.
	rotation = Vector3(0, 0, lerpf(tilt, -way * 1.52, fall))
	_now.turn("hips", Vector3(lerpf(-0.28, 0.06, flown) - 0.25 * fall, 0, 0))
	# The body bends like a bow towards the ball, and turns its chest to it.
	_now.turn("chest", Vector3(lerpf(-0.16, 0.10, flown) - 0.15 * fall, way * 0.28 * flown, way * 0.16 * sin(share * PI)))
	_now.turn("head", Vector3(0.20, -way * 0.20 * flown, -way * 0.25 * flown * (1.0 - fall)))
	for side in 2:
		var out := _out(side)
		var near := out == way
		var stand := Vector3(at.x + out * 0.36 + (way * 0.30 * smoothstep(0.0, 0.25, share) if near else 0.0), ANKLE, at.z + 0.02)
		# The far leg pushes first and trails, long. The near one pushes next and
		# comes up with a bent knee.
		var air := smoothstep(0.42, 0.72, share) if near else smoothstep(0.30, 0.62, share)
		var free := [0.0, lerpf(0.95, 0.75, fall), lerpf(1.35, 1.1, fall), -0.3] if near else [0.0, lerpf(-0.12, 0.25, fall), lerpf(0.18, 0.55, fall), -0.7]
		_leg(side, stand, -0.5 * share, way * 0.5, free, air, 0.10 if near else 0.30)
		var goal := Vector3(hands.x, hands.y, at.z + 0.16) + Vector3(-up.y, up.x, 0) * (0.11 * out * (1.0 if fall < 0.5 else 0.7))
		var ready := Vector3(at.x + out * 0.56, 0.88, at.z + 0.42)
		_hand(side, ready.lerp(goal, smoothstep(0.0, 0.8, share)))


## The middle needs no dive: up on the toes, or down behind the ball.
func _stop(at: Vector3, hands: Vector2, share: float) -> void:
	var low := clampf((1.2 - hands.y) / 0.9, 0.0, 1.0)
	var high := clampf((hands.y - 1.75) / 0.5, 0.0, 1.0)
	position = Vector3(at.x, HIPS - lerpf(0.25, 0.05 + low * 0.42 - high * 0.22, share), at.z)
	rotation = Vector3.ZERO
	_now.turn("hips", Vector3(-0.28 - 0.30 * low * share, 0, 0))
	_now.turn("chest", Vector3(lerpf(-0.16, 0.08, share) - 0.45 * low * share, 0, 0))
	_now.turn("head", Vector3(0.30, 0, 0))
	for side in 2:
		var out := _out(side)
		_leg(side, Vector3(at.x + out * 0.34, ANKLE + maxf(0.0, high * 0.18 * share), at.z + 0.02), -0.5 * high * share, out * 0.25, [], 0.0)
		_hand(side, Vector3(at.x + out * 0.56, 0.88, at.z + 0.42).lerp(Vector3(hands.x + out * 0.11, hands.y, at.z + 0.46), share))


## To the left or right in the world: the keeper faces us.
func _out(side: int) -> float:
	return (-1.0 if side == 0 else 1.0) * (-1.0 if _now == _who[1] else 1.0)


func _seat() -> Transform3D:
	return transform * _all.transform * _now.transform


## A leg whose foot is at `foot`, or free in the air in the shape `free`.
func _leg(side: int, foot: Vector3, tip: float, toe: float, free: Array, air: float, spread := 0.08) -> void:
	var end := "L" if side == 0 else "R"
	var out := -1.0 if side == 0 else 1.0
	var under := _seat() * _now.joint("hips")
	var bent: Array = _now.solve("leg" + end, "shin" + end, "foot" + end, under, foot, Vector3.LEFT)
	var turned := Basis(Quaternion.from_euler(Vector3(tip, toe, 0)))
	var ground := under.basis.inverse() * (_all.transform.basis * turned)
	var thigh: Quaternion = bent[0]
	var shin: Quaternion = bent[1]
	var ankle := (Basis(thigh * shin).inverse() * ground).get_rotation_quaternion()
	if air > 0.0:
		thigh = thigh.slerp(Quaternion.from_euler(Vector3(free[1], 0, out * spread)), air)
		shin = shin.slerp(Quaternion.from_euler(Vector3(-free[2], 0, 0)), air)
		ankle = ankle.slerp(Quaternion.from_euler(Vector3(free[3], 0, 0)), air)
	_now.pose("leg" + end, thigh)
	_now.pose("shin" + end, shin)
	_now.pose("foot" + end, ankle)


## An arm by its angles: forward, out, and how far the elbow is bent.
func _arm(side: int, how: Vector3) -> void:
	var end := "L" if side == 0 else "R"
	var out := -1.0 if side == 0 else 1.0
	_now.pose("arm" + end, Quaternion(Vector3.BACK, out * (how.y - 0.3)) * Quaternion(Vector3.RIGHT, how.x))
	_now.pose("fore" + end, Quaternion(Vector3.RIGHT, how.z))


## An arm whose hand is at a place.
func _hand(side: int, at: Vector3) -> void:
	var end := "L" if side == 0 else "R"
	var under := _seat() * _now.joint("hips") * _now.joint("chest")
	var bent: Array = _now.solve("arm" + end, "fore" + end, "", under, at, Vector3.RIGHT, Vector3.LEFT if side == 0 else Vector3.RIGHT)
	_now.pose("arm" + end, bent[0])
	_now.pose("fore" + end, bent[1])
