extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/bend_the_light/logic.gd")

var _wait := 0


## Follows the light and turns the first mirror that stands wrong, a tap at a time.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 26 == 0 and not game.won:
		game.tap(game.wrong_one())
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(13)
	while game.light.lit.size() < game.lamps.size() - 1:
		step(game)
	for i in 40:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	_rules(t)
	var worst := 0
	var all := 0
	var hardest := 0
	var numbers := range(1, 101) + [365, 1000, 5000, 99999]
	for number: int in numbers:
		var began := Time.get_ticks_usec()
		var made := Logic.make(number)
		var took := Time.get_ticks_usec() - began
		# Other programs can get in between, but not three times at the same room.
		for again in 2:
			if took > 8000:
				began = Time.get_ticks_usec()
				Logic.make(number)
				took = mini(took, Time.get_ticks_usec() - began)
		worst = maxi(worst, took)
		all += took
		hardest = maxi(hardest, made.goal)
		t.check(not made.is_empty(), "room %d is built" % number)
		var wanted := Logic.plan(number)
		for pair: Array in [[Logic.DOUBLE, wanted.doubles], [Logic.GLASS, wanted.glass]]:
			t.check(made.kind.count(pair[0]) >= pair[1], "room %d has its mirrors and glass" % number)
		t.check(made.kind.count(Logic.LAMP) == made.lamps.size(), "room %d knows its lamps" % number)
		t.check(Logic.trace(made.size, made.kind, made.turns, made.torch, made.way).lit.size() < made.lamps.size(), "room %d starts dark" % number)
		t.check(Logic.trace(made.size, made.kind, made.answer, made.torch, made.way).lit.size() == made.lamps.size(), "room %d can be lit" % number)
	print("      bend_the_light: a room takes %.1f ms, the slowest %.1f ms, most taps %d" % [all / 1000.0 / numbers.size(), worst / 1000.0, hardest])
	t.check(worst < 30000, "a room is built in one frame, %.1f ms" % (worst / 1000.0))
	t.check(Logic.make(37) == Logic.make(37), "a number always gives the same room")

	var game: Node = t.open("bend_the_light")
	for number in [1, 2, 3, 12, 30, 64, 80]:
		game.deal(number)
		for i in 60 * 60:
			if game.won:
				break
			step(game)
		t.check(game.won and game.taps == game.goal and game.rating() == 3, "room %d in %d taps, the goal is %d" % [number, game.taps, game.goal])
	game.deal(40)
	var most := 0
	while not game.won and most < 100:
		game.hint()
		most += 1
	t.check(game.won and game.rating() == 1, "hints alone light room 40, for one star")
	for i in 200:
		game.advance(t.DT)
	t.check(Save.best("bend_the_light") == 40 and game.hud.is_open(), "a lit room is saved")
	game.hud._close_panel(true)

	# Somebody who taps anywhere does not get three stars.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var lucky := 0
	for number in range(15, 35):
		game.deal(number)
		var can := range(game.kind.size()).filter(func(at: int) -> bool: return Logic.turnable(game.kind[at]))
		for i in 60:
			if not game.won:
				game.tap(can[rng.randi_range(0, can.size() - 1)])
		lucky += int(game.won and game.rating() == 3)
	t.check(lucky <= 1, "tapping blindly earns no stars, %d" % lucky)

	game.deal(8)
	game.refresh()
	var before: PackedByteArray = game.turns.duplicate()
	var at: int = game.wrong_one()
	for i in Logic.faces(game.kind[at]):
		if not game.won:
			game.tap(at)
	t.check(game.won or game.turns == before, "a full turn brings a mirror back")
	game.restart()
	at = game.light.met[0]
	game.tap(at)
	game.undo()
	t.check(game.turns == before and game.taps == 0, "undo turns it back for free")
	game.tap(at)
	game.tap(at)
	game.clear()
	t.check(game.turns == before and game.taps == 0, "start over")
	game.tap(game.torch)
	t.check(game.taps == 0, "the torch does not turn")
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.pressed = down
		event.position = game._centre(at) + Vector2(9, -7)
		game._grid._unhandled_input(event)
	t.check(game.taps == 1, "a finger turns a mirror")
	game.undo()
	game._grid.cursor = Vector2i(at % game.size.x, at / game.size.x)
	var press := InputEventAction.new()
	press.action = "ui_accept"
	press.pressed = true
	game._grid._unhandled_input(press)
	t.check(game.taps == 1, "and so does the space bar")
	game.free()


func _rules(t: RefCounted) -> void:
	# Light going right (1) comes from the left (3).
	t.check(Logic.leave(Logic.MIRROR, 3, 1) == [0] and Logic.leave(Logic.MIRROR, 2, 1) == [2], "a mirror bends light up or down")
	t.check(Logic.leave(Logic.MIRROR, 0, 1).is_empty() and Logic.leave(Logic.MIRROR, 1, 1).is_empty(), "its back stops light")
	for what: int in [Logic.MIRROR, Logic.DOUBLE]:
		for turn in Logic.faces(what):
			for way in 4:
				var out := Logic.leave(what, turn, way)
				if not out.is_empty():
					t.check(out[0] % 2 != way % 2 and Logic.leave(what, turn, (out[0] + 2) % 4) == [(way + 2) % 4], "light can go the same way back")
	t.check(Logic.leave(Logic.GLASS, 1, 1).size() == 2 and 1 in Logic.leave(Logic.GLASS, 1, 1), "glass lets half through")
