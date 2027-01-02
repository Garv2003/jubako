extends Node2D
## Full to the Brim: the phone is a bowl of water. Fill it, carry it flat across
## the room to somebody and back. Water left counts for you, water spilled counts
## against you, and time counts for nothing. Without a sensor, or for people who
## would rather sit, the bowl rocks by itself and a finger keeps it level.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Pass := preload("res://shared/pass.gd")
const Shapes := preload("res://shared/shapes.gd")
const Page := preload("res://shared/page.gd")
const Tilt := preload("res://shared/tilt.gd")
const Bowl := preload("res://games/full_brim/bowl.gd")
const Grip := preload("res://games/full_brim/grip.gd")
const Closing := preload("res://shared/closing.gd")

const FILLS := [["Two thirds: easy", 66.0], ["Nearly full", 83.0], ["To the brim: brave", 100.0]]
const TEAMS_FROM := 6
const HOLD := 1.4  # seconds held flat before it begins
const WALK := 45.0  # at most this long, which is plenty
const NEAR := 6.0  # before this nobody can be back yet
const SIT := 20.0  # seconds a bowl rocks for people who sit
const STEER := 13.0  # degrees a finger can lean it
const FOLLOW := 5.0  # how quickly it follows the finger
const PUSH := 15.0  # degrees a second a held key leans it further
const EASE := 0.5  # and how slowly it comes back after a key
const KNOCKS := 2  # knocks forgiven in one walk
const POINTS := 48  # corners of the water

enum Phase { NONE, MODE, FILL, LEVEL, CARRY, REST, DONE }

var rng := RandomNumberGenerator.new()
var phase := Phase.NONE
var walking := true  # or sitting
var bowl := Bowl.new()
var grip := Grip.new()
var tilt := Tilt.new()
var starter := 0
var turn := 0
var carried: Array[int] = []  # walks of each player
var earned: Array[int] = []  # and their points
var knocks := 0
var hand := Vector2.ZERO  # lean a finger or the keys give, in degrees
## The sensors, replaced by the tests.
var gravity := func() -> Vector3: return Input.get_gravity()
var force := func() -> Vector3: return Input.get_accelerometer()

var hud := Hud.new()
var pass_round := Pass.new()
var _time := 0.0
var _keyed := false  # steered by keys, not by a finger
var _done := 0.0  # seconds walked before a rest
var _flat := 0.0
var _drip := 0.0
var _number := -1  # water as shown
var _offered := false
var _drops: Array = []  # spilled drops: place, way, age
var _rock: Array = []  # how the bowl rocks by itself, the same for everybody
var _water := PackedVector2Array()
var _shine := PackedVector2Array()


func _ready() -> void:
	hud.setup(self, "full_brim", "FULL TO THE BRIM", "WALK, DON'T RUN. TWO HANDS")
	Shapes.prepare(self)
	add_child(tilt)
	_water.resize(POINTS)
	_shine.resize(POINTS + 1)
	pass_round.setup(hud, "Carry a bowl of water across the room\nWalk, don't run, two hands\nSpilled water counts against you", 3, TEAMS_FROM)
	pass_round.started.connect(_start)
	pass_round.opened.connect(_fill_it)
	get_viewport().size_changed.connect(queue_redraw)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	_go(Phase.NONE)
	pass_round.lobby()


func _go(to: Phase) -> void:
	phase = to
	_time = 0.0
	queue_redraw()


func private() -> bool:
	return false


## Walks for each person.
func laps() -> int:
	return 3 if pass_round.people <= 4 else (2 if pass_round.people <= 7 else 1)


func player() -> int:
	return (starter + turn) % pass_round.people


## Who stands at the other side of the room: in teams, somebody of the same one.
func goal() -> int:
	var next := player() + (2 if pass_round.teams else 1)
	if next < pass_round.people:
		return next
	return player() % 2 if pass_round.teams else 0


func has_sensor() -> bool:
	return Tilt.Settings.use_tilt and gravity.call().length() > Tilt.LIVE_THRESHOLD


func _start() -> void:
	carried.resize(pass_round.people)
	carried.fill(0)
	earned.resize(pass_round.people)
	earned.fill(0)
	turn = 0
	starter = rng.randi_range(0, pass_round.people - 1)
	_rock.clear()
	for i in 4:
		_rock.append([rng.randf_range(0.0, TAU), rng.randf_range(0.0, TAU)])
	walking = has_sensor()
	_go(Phase.MODE)
	if walking:
		hud.message.text = "Clear the way"
		pass_round.say("Make some room", "Move chairs and bags out of the way.\nWalk, don't run. Use two hands")
		pass_round.offer("", [["We would rather sit", _choose.bind(false)], ["Walk with the bowl", _choose.bind(true), Ui.Kind.ACCENT]])
	else:
		hud.message.text = "Take a seat"
		pass_round.say("The bowl rocks", "No tilt sensor here, so please sit down.\nA finger, the mouse or arrow keys steer it")
		pass_round.offer("", [["Begin", _choose.bind(false), Ui.Kind.ACCENT]])


func _choose(walk: bool) -> void:
	walking = walk
	_hand()


func _hand() -> void:
	_go(Phase.NONE)
	pass_round.say("")
	pass_round.hand(player(), "Take the bowl in two hands" if walking else "Your turn with the bowl")


func _fill_it() -> void:
	_go(Phase.FILL)
	hud.message.text = "How full?"
	bowl.fill(66.0)
	pass_round.offer("Water left is plus, water spilled is minus",
		FILLS.map(func(fill: Array) -> Array: return [fill[0], _filled.bind(fill[1])]))


func _filled(amount: float) -> void:
	bowl.fill(amount)
	knocks = 0
	_done = 0.0
	_level()


func _level() -> void:
	bowl.still()
	hand = Vector2.ZERO
	_flat = 0.0
	_drops.clear()
	_go(Phase.LEVEL)
	hud.message.text = "Hold it flat"
	_number = -1
	if walking:
		pass_round.offer("Two hands, like a bowl. It begins by itself", [])
	else:
		pass_round.offer("When the water moves, drag the other way", [["Go", _carry, Ui.Kind.ACCENT]])


func _carry() -> void:
	if walking:
		grip.start(gravity.call())
	_go(Phase.CARRY)
	hud.play("great", 0.8)
	hud.buzz(30)
	_offered = false
	pass_round.offer(_way(), [])
	pass_round.clock((WALK if walking else SIT) - _done)


func _way() -> String:
	if not walking:
		return "Keep it level: drag against the water"
	return "Walk to player %d and back. Don't run" % (goal() + 1)


func _back() -> void:
	if phase == Phase.CARRY:
		_end()


## Shaken, dropped or put on a table: nothing more runs out until it is held
## again, and what the knock threw out comes back.
func _knocked(put_down: bool) -> void:
	knocks += 1
	bowl.undo()
	_done += _time
	pass_round.stop_clock()
	hud.play("bad")
	if knocks > KNOCKS:
		_end()
		return
	_go(Phase.REST)
	hud.message.text = "Stop a moment"
	pass_round.offer("Is it on a table? Carry it in two hands" if put_down else "Slowly! Stand still, then take it in two hands",
		[["I have it", _level, Ui.Kind.ACCENT]])


func _end() -> void:
	var who := player()
	pass_round.stop_clock()
	bowl.still()
	var got := bowl.points()
	carried[who] += 1
	earned[who] += got
	pass_round.score(Pass.team_of(who) if pass_round.teams else who, got)
	turn += 1
	_go(Phase.DONE)
	hud.message.text = "%d points" % got
	hud.play("great" if got >= 50 else "good")
	hud.buzz(30)
	hud.burst(_middle(), Ui.ACCENT, 6 + got / 6)
	var more := turn < laps() * pass_round.people
	Closing.offer(pass_round, "%d left, %d on the floor: %d points" % [roundi(bowl.water), roundi(bowl.spilled), got], more, "Next player", _hand, _finish)


## Points for each walk, so that teams of three and four, or a match stopped
## early, are still fair.
func _finish() -> void:
	var sums := {}
	var walks := {}
	for who in pass_round.people:
		var side := Pass.team_of(who) if pass_round.teams else who
		sums[side] = sums.get(side, 0) + earned[who]
		walks[side] = walks.get(side, 0) + carried[who]
	var sides := sums.keys().filter(func(side: int) -> bool: return walks[side] > 0)
	var mean := func(side: int) -> int: return roundi(float(sums[side]) / walks[side])
	var best: int = sides.map(mean).max()
	var top := sides.filter(func(side: int) -> bool: return mean.call(side) == best)
	var headline := "All equal"
	if sides.size() < (2 if pass_round.teams else pass_round.people):  # nobody can win yet
		headline = "Not all had a turn"
	elif top.size() < sides.size():
		headline = "%s win" % Pass.TEAMS[top[0]] if pass_round.teams else Closing.winners(top)
	var notes := sides.map(func(side: int) -> String: return "%s: %d" % [Pass.TEAMS[side] if pass_round.teams else str(side + 1), mean.call(side)])
	pass_round.played()
	hud.won(range(pass_round.people).filter(func(who: int) -> bool: return (Pass.team_of(who) if pass_round.teams else who) in top))
	hud.finish_match(headline, "Points for each walk\n" + Closing.table(notes, 1 if pass_round.teams else 5))


## How far the bowl leans by itself while everybody sits: gentle at first, with a
## bump now and then.
func rock(at: float) -> Vector2:
	var strong := 1.8 + 2.9 * minf(1.0, at / 14.0)
	var way := Vector2(
		sin(at * 1.1 + _rock[0][0]) + 0.6 * sin(at * 1.9 + _rock[1][0]) + 0.35 * sin(at * 3.1 + _rock[2][0]),
		sin(at * 0.9 + _rock[0][1]) + 0.6 * sin(at * 1.7 + _rock[1][1]) + 0.35 * sin(at * 2.7 + _rock[2][1]))
	return way * strong * minf(1.0, at / 1.5)


## `steer` is a finger, from -1 to 1 each way, or the arrow keys, which know only
## all or nothing and so push the bowl bit by bit.
func advance(delta: float, steer := Vector2.ZERO, by_keys := false) -> void:
	if hud.is_open():
		return
	pass_round.advance(delta)
	if pass_round.covering or pass_round.waiting:
		return
	_time += delta
	match phase:
		Phase.LEVEL:
			if walking:
				_level_step(delta)
		Phase.CARRY:
			_carry_step(delta, steer, by_keys)
	if not _drops.is_empty():
		_move_drops(delta)


func _level_step(delta: float) -> void:
	var now: Vector3 = gravity.call()
	if Grip.is_flat(now):
		_flat += delta
		if _flat >= HOLD:
			_carry()
	elif _flat > 0.0:
		_flat = 0.0
		hud.play("tick", 0.6)
	queue_redraw()


func _carry_step(delta: float, steer: Vector2, by_keys: bool) -> void:
	if pass_round.time_left <= 0.0:
		_end()
		return
	var to := Vector2.ZERO
	if walking:
		var now: Vector3 = gravity.call()
		var how := grip.watch(now, force.call(), delta)
		if how != Grip.FINE:
			_knocked(how == Grip.PUT_DOWN)
			return
		to = grip.lean(now)
		if not _offered and _time + _done >= NEAR:
			_offered = true
			pass_round.offer(_way(), [["I am back", _back]])
	else:
		if steer != Vector2.ZERO:
			_keyed = by_keys
		if _keyed:
			hand = (hand * (1.0 - EASE * delta) + steer * PUSH * delta).limit_length(STEER)
		else:
			hand = hand.lerp(steer.limit_length(1.0) * STEER, minf(1.0, FOLLOW * delta))
		to = rock(_time + _done) + hand
	var gone := bowl.advance(delta, to)
	_drip += gone
	if _drip >= 0.8:
		_drip = 0.0
		hud.play("tick", 0.6)
		hud.buzz(8)
		if _drops.size() < 24:
			for i in 3:
				var way := bowl.lean.normalized().rotated((i - 1) * 0.3 + fmod(_time, 0.2))
				_drops.append([_middle() + way * _rim() * 1.02, way * (150.0 + 60.0 * i), 0.0])
	var shown := roundi(bowl.water)
	if shown != _number:
		_number = shown
		hud.message.text = "Water %d" % shown
	queue_redraw()


func _move_drops(delta: float) -> void:
	for i in range(_drops.size() - 1, -1, -1):
		var drop: Array = _drops[i]
		drop[0] += drop[1] * delta
		drop[2] += delta
		if drop[2] > 0.5:
			_drops.remove_at(i)
	queue_redraw()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033), tilt.value, keys_held())


func keys_held() -> bool:
	return Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down") != Vector2.ZERO


func refresh() -> void:
	pass


func _stage() -> Rect2:
	return Page.stage(hud, 3 if phase == Phase.FILL else 1).grow_individual(0, -10, 0, -10)


func _middle() -> Vector2:
	return _stage().get_center()


## Inner radius of the bowl.
func _rim() -> float:
	var room := _stage()
	return minf(minf(room.size.x, room.size.y) / 2.0 - 34.0, 400.0)


func _draw() -> void:
	if pass_round.covering or phase in [Phase.NONE, Phase.MODE]:
		return
	var middle := _middle()
	var rim := _rim()
	_draw_bowl(middle, rim)
	match phase:
		Phase.LEVEL:
			if walking:  # a ring that closes while it is held flat
				draw_arc(middle, rim + 27.0, -PI / 2.0, -PI / 2.0 + TAU * minf(1.0, _flat / HOLD), 48, Ui.ACCENT, 12.0)
				Page.words(self, middle, "Hold it flat" if _flat == 0.0 else "Good, keep it", 56, Color.BLACK)
			else:
				Page.words(self, middle, "Ready?", 80, Color.BLACK)
		Phase.REST:
			Page.words(self, middle, "Resting", 80, Color.BLACK)
		Phase.DONE:
			Page.words(self, middle, str(bowl.points()), 170, Color.BLACK)
	for drop: Array in _drops:
		Shapes.disc(self, drop[0], 13.0 * (1.0 - drop[2]), Ui.ACCENT)


## The rim, the empty wall inside it, and the water: a round sheet that slides to
## the low side and swells there, with rings of light that sway along.
func _draw_bowl(middle: Vector2, rim: float) -> void:
	Shapes.disc(self, middle, rim + 16.0, Color.WHITE)
	Shapes.disc(self, middle, rim, Color(0.13, 0.13, 0.13))
	Shapes.ring(self, middle, rim * 0.8, 0.05, Color(0.24, 0.24, 0.24))
	if bowl.water <= 0.5:
		return
	var level := rim * (0.42 + 0.56 * bowl.water / Bowl.RIM)
	var low := bowl.lean / 100.0 * Bowl.RAISE * rim * 0.5
	var steep := low.length()
	var side := low.angle()
	var rough := 0.9 + minf(2.2, bowl.speed() * 0.12)
	for i in POINTS:
		var angle := TAU * i / POINTS
		var wave := (sin(angle * 5.0 + _time * 3.1) + sin(angle * 8.0 - _time * 4.3)) * rough
		var far := minf(level + steep * cos(angle - side) + wave, rim + 9.0)
		_water[i] = middle + Vector2(cos(angle), sin(angle)) * far
	draw_colored_polygon(_water, Ui.ACCENT)
	# Rings of light, further apart where the water is deep.
	for ring: Array in [[0.82, 5.0, 0.55], [0.52, 4.0, 0.4]]:
		var share: float = ring[0]
		for i in POINTS + 1:
			_shine[i] = middle.lerp(_water[i % POINTS], share) + low * (1.0 - share) * 0.9
		draw_polyline(_shine, Color(1, 1, 1, ring[2]), ring[1])
	var glint := middle + low * 0.5 + Vector2(-0.3, -0.42) * level
	draw_arc(glint, level * 0.2, PI * 0.95, PI * 1.6, 10, Color.WHITE, 9.0)
	if bowl.over > 0.0:  # the rim is wet where it runs over
		draw_arc(middle, rim + 7.0, side - 0.5, side + 0.5, 14, Ui.ACCENT, 20.0)
