extends Node2D
## Arm's Length: two fencers on a line of tiles. Drag to step, tap to lunge. A
## lunge reaches exactly two tiles, and then you stand stretched out for a
## moment: one tile too close and unable to move.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Duel := preload("res://shared/duel.gd")
const Shapes := preload("res://shared/shapes.gd")
const Turned := preload("res://shared/turned.gd")

enum { STAND, STEP, WIND, OUT, BACK }

const TILES := 11
const REACH := 2
const STARTS: Array[int] = [2, 8]
const FIRST_TO := 5
const STEP_TIME := 0.17
const WIND_TIME := 0.27  # the arm goes back: too short to answer, long enough to guess
const OUT_TIME := 0.14
const BACK_TIME := 0.72
const CLASH := 0.07  # two lunges this close together meet in the middle
const KEEP := 0.22  # a press this early still counts
const CALM := 7.0  # then the ends of the floor start to fall
const FALL_EVERY := 3.4
const WARN := 1.3
const LEAST := 3  # tiles left at last: always in reach
const REST := 1.7
const READY := 0.7
const PULL := 52.0  # finger travel for one step
const TAP_TIME := 0.32
const TAP_FAR := 26.0

var rng := RandomNumberGenerator.new()
var over := false
var spot: Array[int] = [2, 8]
var from: Array[int] = [2, 8]
var state: Array[int] = [STAND, STAND]
var since: Array[float] = [0.0, 0.0]  # in this state
var fallen := 0  # tiles gone at each end
var clock := 0.0  # of this bout
var rest := 0.0
var last := -1  # who scored last

var hud := Hud.new()
var duel := Duel.new()
var minds: Array[Dictionary] = [{}, {}]  # see mind()
var _ask: Array[int] = [0, 0]  # steps waiting to be made, forward above 0
var _tap: Array[float] = [9.0, 9.0]  # since a lunge was asked for
var _asked: Array[float] = [9.0, 9.0]
var _past: Array = []  # what both looked like, newest last
var _fingers := {}
var _near := [false, false]
var _shown: Array[float] = [2.0, 8.0]  # as drawn
var _spark := 9.0


func _ready() -> void:
	hud.setup(self, "arms_length", "ARM'S LENGTH", "")
	duel.setup(self, hud, FIRST_TO)
	Shapes.prepare(self)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	over = false
	last = -1
	_fingers.clear()
	minds[1] = mind(lerpf(0.44, 0.2, duel.skill()), lerpf(0.75, 0.3, duel.skill()), lerpf(0.42, 0.04, duel.skill()))
	duel.begin("DRAG TO STEP, TAP TO LUNGE")
	if duel.two and DisplayServer.is_touchscreen_available():
		hud.show_hint("Drag to step, tap to lunge")
	elif duel.two:
		hud.show_hint("Up and down step, left or right lunges")
	_bout()


func _bout() -> void:
	spot = STARTS.duplicate()
	from = STARTS.duplicate()
	state = [STAND, STAND]
	since = [0.0, 0.0]
	_shown = [float(spot[0]), float(spot[1])]
	_ask = [0, 0]
	_tap = [9.0, 9.0]
	_near = [false, false]
	_past.clear()
	fallen = 0
	clock = -READY
	rest = 0.0
	for one in minds:
		one["wait"] = 0.5
		one["then"] = []


## Which way is forward for this side.
static func ahead(side: int) -> int:
	return 1 - side * 2


## The tile a fencer can be hit on. A step counts from its middle, and a lunge
## carries the body one tile along.
func body(side: int) -> int:
	if state[side] == STEP and since[side] < STEP_TIME / 2.0:
		return from[side]
	return spot[side] + (ahead(side) if state[side] in [OUT, BACK] else 0)


func gap() -> int:
	return body(1) - body(0)


## Tiles from the lunger's own feet to the other one.
func distance(side: int) -> int:
	return absi(body(1 - side) - spot[side])


## Asks for a step: 1 is forward, -1 back.
func step(side: int, way: int) -> void:
	_ask[side] = clampi(_ask[side] + way if signi(_ask[side]) == way else way, -2, 2)
	_asked[side] = 0.0


func lunge(side: int) -> void:
	_tap[side] = 0.0
	_ask[side] = 0


func advance(delta: float) -> void:
	if over:
		return
	_spark += delta
	if rest > 0.0:
		rest -= delta
		since[0] += delta
		since[1] += delta
		if rest <= 0.0:
			if duel.done():
				over = true
				duel.finish()
			else:
				_bout()
		return
	clock += delta
	if clock < 0.0:
		return
	_past.append([body(0), body(1), state[0], state[1]])
	if _past.size() > 60:
		_past.pop_front()
	if not duel.two:
		think(1, delta)
	_floor()
	var hits := [false, false]
	for side in 2:
		since[side] += delta
		_tap[side] += delta
		_asked[side] += delta
		hits[side] = _move(side)
	if hits[0] or hits[1]:
		_strike(hits)
	for side in 2:
		var near := distance(side) <= REACH
		if near and not _near[side] and side == 0:
			hud.play("tick", 1.3)
		_near[side] = near


## Moves one fencer on. True at the moment the sword is out.
func _move(side: int) -> bool:
	match state[side]:
		STEP:
			if since[side] >= STEP_TIME:
				_be(side, STAND)
		WIND:
			if since[side] >= WIND_TIME:
				_be(side, OUT)
				return true
		OUT:
			if since[side] >= OUT_TIME:
				_be(side, BACK)
		BACK:
			if since[side] >= BACK_TIME:
				_be(side, STAND)
	if state[side] != STAND:
		return false
	if _tap[side] < KEEP:
		_tap[side] = 9.0
		_be(side, WIND)
		hud.play("whoosh", 1.0 if side == 0 else 0.8)
	elif _ask[side] != 0 and _asked[side] < 0.6:
		var way := signi(_ask[side])
		_ask[side] -= way
		_go(side, way * ahead(side))
	return false


func _be(side: int, what: int) -> void:
	state[side] = what
	since[side] = 0.0


func _go(side: int, by: int) -> bool:
	var to := spot[side] + by
	var other := mini(spot[1], body(1)) if side == 0 else maxi(spot[0], body(0))
	if to < fallen or to >= TILES - fallen or (to >= other if side == 0 else to <= other):
		_ask[side] = 0
		return false
	from[side] = spot[side]
	spot[side] = to
	_be(side, STEP)
	hud.play("tap", 0.8 if side == 0 else 0.65)
	return true


## Both at once is a clash; else whoever is out first has it.
func _strike(hits: Array) -> void:
	for side in 2:
		if hits[side] and state[1 - side] == WIND and WIND_TIME - since[1 - side] < CLASH:
			_be(1 - side, OUT)
			hits[1 - side] = true
	var lands: Array = [hits[0] and absi(spot[0] - _was(1)) <= REACH, hits[1] and absi(spot[1] - _was(0)) <= REACH]
	if hits[0] and hits[1] and (lands[0] or lands[1]):
		_spark = 0.0
		hud.play("hit", 1.6)
		hud.buzz(25)
		hud.shake(5)
		hud.burst(_at((spot[0] + spot[1]) / 2.0), Color.WHITE, 12)
		for side in 2:
			_be(side, STAND)
			_ask[side] = 0
			_tap[side] = 9.0
			_go(side, -ahead(side))
		return
	for side in 2:
		if lands[side]:
			_touch(side)


## Where this side stands, without its own lunge if that began this moment.
func _was(side: int) -> int:
	return spot[side] if state[side] == OUT and since[side] == 0.0 else body(side)


func _touch(side: int) -> void:
	last = side
	rest = REST
	since = [0.0, 0.0]
	duel.point(side)
	hud.play("great" if side == 0 or duel.two else "bad")
	hud.buzz(45)
	hud.shake(9)
	hud.burst(_at(body(1 - side)), Color.WHITE if side == 0 else Ui.ACCENT, 20)


## The longer a bout lasts, the less floor there is.
func _floor() -> void:
	if TILES - fallen * 2 <= LEAST or clock < CALM + fallen * FALL_EVERY:
		return
	fallen += 1
	hud.play("bad", 0.6)
	hud.shake(4)
	for side in 2:
		if spot[side] < fallen or spot[side] >= TILES - fallen:
			var busy := state[side]
			if busy in [STAND, STEP]:
				_be(side, STAND)
				_go(side, ahead(side))
			else:
				spot[side] += ahead(side)
				from[side] = spot[side]
	# Nobody may be pushed through the other.
	if spot[1] <= spot[0]:
		spot = [TILES / 2 - 1, TILES / 2 + 1]
		from = spot.duplicate()


## Seconds until the next tiles fall, or 99.
func until_fall() -> float:
	return CALM + fallen * FALL_EVERY - clock if TILES - fallen * 2 > LEAST else 99.0


# --- The computer -----------------------------------------------------------

## A fencer who is not a person: how late it sees, how long it ponders between
## moves, and how often it does something silly. The tests use it for people.
static func mind(late: float, ponder: float, slip: float) -> Dictionary:
	return {"late": late, "ponder": ponder, "slip": slip, "wait": 0.5, "then": [], "mood": -1}


## Decides once, then goes through with it.
func think(side: int, delta: float) -> void:
	var me: Dictionary = minds[side]
	if state[side] != STAND or _past.is_empty() or clock < 0.0:
		return
	me.wait -= delta
	var plan: Array = me.then
	if not plan.is_empty():
		if me.wait <= 0.0:
			_do(side, plan.pop_front())
			me.wait = 0.02
		return
	var seen: Array = _past[maxi(0, _past.size() - 1 - int(me.late * 60.0))]
	var them: int = seen[2 + 1 - side]
	var far := absi(seen[1 - side] - spot[side])
	# Something sudden is answered at once, or not noticed at all.
	if them != me.mood:
		me.mood = them
		if rng.randf() >= me.slip * 1.3:
			if them in [OUT, BACK] and far <= REACH:
				me.then = ["lunge"]
				me.wait = 0.0
				return
			if them == WIND and far <= REACH + 1:
				me.then = ["back"]
				me.wait = 0.0
				return
	if me.wait > 0.0:
		return
	me.wait = me.ponder * rng.randf_range(0.6, 1.5)
	if rng.randf() < me.slip:
		me.then = [["on"], ["lunge"], [], ["on", "on"]][rng.randi_range(0, 3)]
		return
	var dice := rng.randf()
	if far > REACH + 3:
		me.then = ["on"]
	elif far == REACH + 3:
		me.then = ["on"] if dice < 0.65 else []
	elif far == REACH + 2:
		me.then = ["on"] if dice < 0.4 else ["on", "on", "lunge"] if dice < 0.55 else ["back"] if dice < 0.65 else []
	elif far == REACH + 1:
		me.then = ["on", "lunge"] if dice < 0.3 else ["lunge"] if dice < 0.45 else ["on", "back"] if dice < 0.62 else ["back"] if dice < 0.8 else []
	else:
		me.then = ["lunge"] if dice < 0.75 else ["back"]


func _do(side: int, what: String) -> void:
	match what:
		"on":
			step(side, 1)
		"back":
			step(side, -1)
		"lunge":
			lunge(side)


# --- Input ------------------------------------------------------------------

func _process(delta: float) -> void:
	for side in 2 if duel.two else 1:
		var held := -duel.keys(side).y
		if absf(held) > 0.5 and state[side] == STAND and _ask[side] == 0:
			step(side, int(signf(held)) * ahead(side))
	for finger in _fingers.values():
		finger.age += delta
	advance(minf(delta, 0.033))
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_fingers[event.index] = {"side": duel.side_at(event.position), "from": event.position, "age": 0.0, "moved": false}
		elif _fingers.has(event.index):
			var finger: Dictionary = _fingers[event.index]
			_fingers.erase(event.index)
			if not finger.moved and finger.age < TAP_TIME and event.position.distance_to(finger.from) < TAP_FAR:
				lunge(finger.side)
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		var finger: Dictionary = _fingers[event.index]
		var by: float = finger.from.y - event.position.y
		while absf(by) >= PULL:
			finger.moved = true
			step(finger.side, int(signf(by)) * ahead(finger.side))
			finger.from.y -= signf(by) * PULL
			by -= signf(by) * PULL
	elif event is InputEventKey and duel.two:
		if event.pressed and not event.echo:
			if event.physical_keycode in [KEY_A, KEY_D]:
				lunge(1)
			elif event.physical_keycode in [KEY_LEFT, KEY_RIGHT] or event.is_action_pressed("ui_accept"):
				lunge(0)
	elif event.is_action_pressed("ui_accept"):
		lunge(0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_fingers.clear()


# --- Drawing ----------------------------------------------------------------

func refresh() -> void:
	queue_redraw()


## The lane on the screen; above it there is a line of words for the far side.
func lane() -> Rect2:
	var room := hud.area()
	return Rect2(room.get_center().x - 190.0, room.position.y + 56.0, 380.0, room.size.y - 62.0)


func _tall() -> float:
	return lane().size.y / TILES


func _at(tile: float) -> Vector2:
	var floor := lane()
	return Vector2(floor.get_center().x, floor.end.y - (tile + 0.5) * _tall())


func _draw() -> void:
	var floor := lane()
	var tall := _tall()
	var soon := until_fall()
	for i in range(fallen, TILES - fallen):
		var shift := Vector2.ZERO
		var tone := Color(0.17, 0.17, 0.17)
		if soon < WARN and (i == fallen or i == TILES - fallen - 1):
			shift.x = sin(clock * 50.0) * 5.0
			tone = Color(0.45, 0.45, 0.45)
		Shapes.bar(self, Rect2(floor.position.x + shift.x, _at(i).y - tall / 2.0 + 4.0, floor.size.x, tall - 8.0), 14.0, tone)
	if rest <= 0.0:
		for side in 2:
			_draw_reach(side)
	# Whoever was touched lies under the winner.
	var order := [1, 0] if last == 0 and rest > 0.0 else [0, 1]
	for side: int in order:
		_draw_fencer(side)
	if rest > 0.0:
		for side in 2:
			var turned: bool = side == 1 and duel.two
			var y := floor.end.y - tall * 0.5 if side == 0 else floor.position.y + tall * 0.5
			if side == 0 or duel.two:
				Turned.say(self, turned, Vector2(floor.get_center().x, y), "Touch!" if side == last else "My hat!", 52, Color.WHITE)
	elif duel.two and duel.points == [0, 0]:
		Turned.say(self, true, Vector2(floor.get_center().x, floor.position.y - 32.0), "Drag to step, tap to lunge", 30, Color.WHITE)


## A line at the end of the sword's reach. It fills when the other one is inside.
func _draw_reach(side: int) -> void:
	var way := -ahead(side)
	var tone := Ui.ACCENT if side == 0 else Color.WHITE
	var near := distance(side) <= REACH
	var y := _at(_shown[side]).y + way * _tall() * (REACH + 0.5)
	var floor := lane()
	# Each line keeps to its own half of the lane, so the two never cover each other.
	var wide := floor.size.x / 2.0 - 8.0
	var x := floor.position.x if side == 1 else floor.end.x - wide
	if near:
		draw_rect(Rect2(x, y - 7.0, wide, 14.0), tone)
	else:
		draw_dashed_line(Vector2(x, y), Vector2(x + wide, y), tone, 6.0, 14.0)


func _draw_fencer(side: int) -> void:
	var way := Vector2(0, -ahead(side))
	var right := Vector2(-way.y, way.x)
	var tall := _tall()
	var goal := float(spot[side])
	if state[side] == STEP:
		goal = lerpf(from[side], spot[side], clampf(since[side] / STEP_TIME, 0.0, 1.0))
	var stretch := 0.0  # 0 on guard, 1 fully out, below 0 drawn back
	match state[side]:
		WIND:
			stretch = -0.45 * minf(1.0, since[side] / WIND_TIME * 1.6)
		OUT:
			stretch = 1.0
		BACK:
			stretch = 1.0 - smoothstep(0.55, 1.0, since[side] / BACK_TIME)
	var beaten := rest > 0.0 and last == 1 - side
	var won := rest > 0.0 and last == side
	if won:
		stretch = 1.0 - smoothstep(0.25, 0.6, since[side])
	_shown[side] = goal
	var feet := _at(goal)
	var at := feet + way * tall * stretch * (0.9 if stretch > 0.0 else 0.35)
	var tone := Ui.ACCENT if side == 0 else Color.WHITE
	var spin := 0.0
	if beaten:
		spin = minf(since[side], 0.8) * 13.0
		at -= way * minf(since[side], 0.5) * 70.0
	var front := way.rotated(spin)
	var arm := right.rotated(spin)
	# Feet: the back one stays where it was, so a lunge looks long.
	var swing := sin(clampf(since[side] / STEP_TIME, 0.0, 1.0) * PI) * 14.0 if state[side] == STEP else 0.0
	_foot(feet - way * (30.0 + swing) - right * 20.0, tone)
	_foot(at + way * (24.0 + swing + maxf(stretch, 0.0) * 16.0) + right * 18.0, tone)
	if stretch > 0.0 and not won and not beaten:
		draw_line(feet - way * 30.0 - right * 20.0, at, Color.BLACK, 30.0)
		draw_line(feet - way * 30.0 - right * 20.0, at, tone, 18.0)
	# The sword reaches just as far as the line shows.
	var hand := at + arm * 34.0 + front * (24.0 + stretch * 16.0)
	var tip := hand + front * tall * (0.62 + maxf(stretch, 0.0) * 0.75)
	if beaten:
		tip = hand + front * tall * 0.4
	draw_line(hand, tip, Color.BLACK, 14.0)
	draw_line(hand, tip, Color.WHITE, 6.0)
	Shapes.disc(self, tip, 7.0, Color.WHITE)
	draw_line(at + arm * 20.0, hand, Color.BLACK, 24.0)
	draw_line(at + arm * 20.0, hand, tone, 14.0)
	Shapes.disc(self, hand, 13.0, Color.BLACK)
	Shapes.disc(self, hand, 9.0, tone)
	if beaten:
		Shapes.disc(self, at, 45.0, Color.BLACK)
		# A bald head, and stars going round it.
		Shapes.disc(self, at, 27.0, tone)
		for x: float in [-9.0, 9.0]:
			Shapes.disc(self, at + front * 10.0 + arm * x, 5.0, Color.BLACK)
		for i in 3:
			var star := at + Vector2.from_angle(since[side] * 7.0 + i * TAU / 3.0) * 44.0
			draw_rect(Rect2(star - Vector2(6, 6), Vector2(12, 12)), Color.WHITE)
	else:
		_hat(at, front, side, 1.0)
	if won:
		# The hat of the other one, on the sword.
		var lift := minf(1.0, since[side] * 4.0)
		_hat(tip + Vector2(0, sin(since[side] * 9.0) * 5.0), front.rotated(since[side] * 5.0), 1 - side, 0.6 + lift * 0.4)


func _foot(at: Vector2, tone: Color) -> void:
	Shapes.disc(self, at, 17.0, Color.BLACK)
	Shapes.disc(self, at, 12.0, tone)


## Seen from above: a wide brim, a crown and a feather. Round below, square above.
func _hat(at: Vector2, front: Vector2, side: int, by: float) -> void:
	var tone := Ui.ACCENT if side == 0 else Color.WHITE
	var across := front.orthogonal()
	if side == 0:
		Shapes.disc(self, at, 45.0 * by, Color.BLACK)
		Shapes.disc(self, at, 39.0 * by, tone)
		Shapes.ring(self, at, 21.0 * by, 0.25, Color.BLACK)
	else:
		draw_set_transform(at, front.angle(), Vector2(by, by))
		draw_rect(Rect2(-40, -40, 80, 80), Color.BLACK)
		draw_rect(Rect2(-34, -34, 68, 68), tone)
		draw_rect(Rect2(-17, -17, 34, 34), Color.BLACK, false, 6.0)
		draw_set_transform(Vector2.ZERO)
	# The feather trails behind.
	var root := at + across * 16.0 * by - front * 6.0 * by
	var end := root - front * 52.0 * by + across * 16.0 * by
	draw_line(root, end, Color.BLACK, 16.0 * by)
	draw_line(root, end, Color.WHITE if side == 0 else Color(0.6, 0.6, 0.6), 8.0 * by)
