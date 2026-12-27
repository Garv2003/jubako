extends RefCounted

const Doodle := preload("res://tests/doodle.gd")
const Watch := preload("res://tests/watch.gd")
const Game := preload("res://games/full_brim/full_brim.gd")
const Grip := preload("res://games/full_brim/grip.gd")
const Bowl := preload("res://games/full_brim/bowl.gd")

var bot := new_bot()
var _late: Array[Vector2] = []


static func new_bot(fill := -1) -> Watch:
	var made := Watch.new()
	made.think = func(game: Node) -> float:
		return 16.0 if game.phase == Game.Phase.CARRY else 3.0
	made.act = func(game: Node) -> void:
		var pass_: Control = game.pass_round
		if pass_.choices.is_empty():
			return
		if game.phase == Game.Phase.FILL:
			pass_.pick(fill if fill >= 0 else made.rng.randi_range(0, 2))
		else:
			pass_.pick(pass_.choices.size() - 1)
	return made


## Leans against what was seen a quarter of a second ago.
func steer(game: Node) -> Vector2:
	if game.phase != Game.Phase.CARRY:
		_late.clear()
		return Vector2.ZERO
	_late.append(game.bowl.lean - game.hand)
	if _late.size() > 15:
		_late.pop_front()
	return (_late[0] * -0.85 / Game.STEER).limit_length(1.0)


func step(game: Node) -> void:
	bot.step(game, 1.0 / 60)
	game.advance(1.0 / 60, steer(game))


## A hand that walks: a slow sway, a step, a tremble.
static func hand_at(time: float, wobble: float, seed := 0.0) -> Vector3:
	var x := sin(time * 1.3 + seed) + 0.6 * sin(time * 5.6 + seed * 2.0) + 0.1 * sin(time * 40.0)
	var y := sin(time * 1.1 + seed * 3.0) + 0.6 * sin(time * 5.9 + seed)
	return Vector3(0.05, -0.2, -1.0).normalized().rotated(Vector3.RIGHT, deg_to_rad(y * wobble)).rotated(Vector3.UP, deg_to_rad(x * wobble)) * 9.8


func run(t: RefCounted) -> void:
	for count in [3, 4, 7, 10]:
		for walk in [true, false]:
			var one := new_bot()
			var clock := [0.0]
			var game: Node = t.open("full_brim", count)
			if walk:
				game.gravity = func() -> Vector3: return hand_at(clock[0], 1.5)
			game.pass_round.people = count
			game.pass_round._show_people()
			one.people = count
			one.rng.seed = count
			while not game.hud.is_open() and one.time < 1500.0:
				one.step(game, 1.0 / 30)
				clock[0] += 1.0 / 30
				game.advance(1.0 / 60, steer(game))
				game.advance(1.0 / 60, steer(game))
			t.check(game.hud.is_open(), "a match with %d ends" % count)
			t.check(game.walking == walk and one.tight.is_empty() and one.leaks.is_empty(), "all text fits: %s" % [one.tight.keys()])
			t.check(game.carried.min() == game.laps() and game.carried.max() == game.laps(), "all carry as often: %s" % [game.carried])
			for who in count:
				var other: int = _goal_of(game, who)
				t.check(other != who and (not game.pass_round.teams or other % 2 == who % 2), "player %d walks to %d" % [who + 1, other + 1])
			print("  full_brim: %2d people, %s: %3.0f s, points %s" % [count, "walking" if walk else "sitting", one.time, game.earned])
			game.free()

	# Neither fill is best for everybody.
	var told := "  full_brim: points for two thirds / nearly / brim, walking:"
	var best := {}
	for wobble in [0.6, 1.5, 2.5, 4.0]:
		var list := []
		for fill: Array in Game.FILLS:
			var sum := 0
			for number in 8:
				var bowl := Bowl.new()
				var grip := Grip.new()
				bowl.fill(fill[1])
				grip.start(Vector3(0.05, -0.2, -1.0) * 9.8)
				for frame in 60 * 18:
					bowl.advance(t.DT, grip.lean(hand_at(frame * t.DT, wobble, number)))
				sum += bowl.points()
			list.append(sum / 8)
		best[list.find(list.max())] = true
		told += "  %.1f deg %s" % [wobble, "/".join(list.map(func(n: int) -> String: return str(n)))]
	print(told)
	t.check(best.size() == 3, "each fill is right for some hands")
	told = "  full_brim: sitting:"
	for skill in [0, 1]:
		var list := []
		for fill in 3:
			var sum := 0
			for number in 5:
				var game := _sit(t, fill, number)
				while game.phase == Game.Phase.CARRY:
					game.advance(t.DT, steer(game) if skill == 1 else Vector2.ZERO)
				sum += game.bowl.points()
				game.free()
			list.append(sum / 5)
		told += "  %s %s" % ["hands off" if skill == 0 else "steering", list]
	print(told)

	_grips(t)
	var game := _sit(t, 0, 1)
	game._end()
	game._finish()
	t.check("Not all" in _headline(game), "one walk is no win: %s" % _headline(game))
	game.free()


func _headline(game: Node) -> String:
	return " ".join(game.hud._panel.find_children("*", "Label", true, false).map(func(node: Label) -> String: return node.text))


func _goal_of(game: Node, who: int) -> int:
	var kept: int = game.turn
	game.turn = posmod(who - game.starter, game.pass_round.people)
	var other: int = game.goal()
	game.turn = kept
	return other


func _sit(t: RefCounted, fill: int, number: int) -> Node:
	var game: Node = t.open("full_brim", number)
	game.pass_round.start()
	game._choose(false)
	game.pass_round._open()
	game._filled(Game.FILLS[fill][1])
	game._carry()
	return game


func _grips(t: RefCounted) -> void:
	var now := [Vector3(0, 0, -9.8), Vector3.ZERO]
	var game: Node = t.open("full_brim", 3)
	game.gravity = func() -> Vector3: return now[0]
	game.force = func() -> Vector3: return now[1]
	game.pass_round.start()
	t.check(game.walking, "a sensor means walking")
	game._choose(true)
	game.pass_round._open()
	game._filled(100.0)
	now[0] = Vector3(0, -9.8, -1)
	_run(game, 3.0)
	t.check(game.phase == Game.Phase.LEVEL, "upright it does not begin")
	now[0] = Vector3(0, -2.0, -9.6)
	_run(game, 1.6)
	t.check(game.phase == Game.Phase.CARRY and game.bowl.water == 100.0, "a little towards the face is level too")
	# A hard shake: it rests, and no water is lost.
	for i in 12:
		now[0] = Vector3(sin(i * 2.0) * 6.0, 0, -8.0)
		game.advance(t.DT)
	t.check(game.phase == Game.Phase.REST and game.bowl.water > 99.0, "a shake rests it, water %.1f" % game.bowl.water)
	_run(game, 20.0)
	t.check(game.phase == Game.Phase.REST and game.pass_round.time_left == 0.0, "the clock waits")
	game._level()
	now[0] = Vector3(0, 0, -9.8)
	_run(game, 1.6)
	t.check(game.phase == Game.Phase.CARRY, "and it goes on")
	_run(game, 3.2)
	t.check(game.phase == Game.Phase.REST, "still on a table is no walk")
	game._level()
	_run(game, 1.6)
	now[1] = Vector3(0.2, 0.1, 0.3)
	_run(game, 0.2)
	t.check(game.phase == Game.Phase.DONE and game.carried.max() == 1, "a third knock ends the walk")
	game.free()

	# No finger stops the water while walking.
	game = t.open("full_brim", 3)
	var clock := [0.0]
	game.gravity = func() -> Vector3: return hand_at(clock[0], 4.0)
	game.pass_round.start()
	game._choose(true)
	game.pass_round._open()
	game._filled(100.0)
	for frame in 60 * 10:
		clock[0] += t.DT
		game.advance(t.DT, Vector2(1, 1))
	t.check(game.bowl.spilled > 5.0 and game.hand == Vector2.ZERO, "only the sensor counts when walking")
	game.hud.pause()
	var before: float = game.pass_round.time_left
	_run(game, 5.0)
	t.check(game.pass_round.time_left == before, "a pause stops all")
	game.hud._close_panel(true)
	game.free()

	var bowl := Bowl.new()
	bowl.fill(100.0)
	for frame in 600:
		bowl.advance(t.DT, Vector2(0.4, 0))
	t.check(bowl.spilled == 0.0, "a full bowl held level spills nothing")
	for frame in 600:
		bowl.advance(t.DT, Vector2(40, 0))
	t.check(bowl.points() == 0 and bowl.water >= 0.0, "tipped over it is empty")


func _run(game: Node, seconds: float) -> void:
	for frame in int(seconds * 60):
		game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.pass_round.start()
	game._choose(false)
	game.pass_round._open()
	game._filled(83.0)
	game._carry()
	game.bowl.lean = Vector2(7, -5)
	game.bowl.over = 3.0
	game.pass_round.offer("", [])
