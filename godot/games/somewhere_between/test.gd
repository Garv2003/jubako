extends RefCounted

const Doodle := preload("res://tests/doodle.gd")
const Guest := preload("res://tests/guest.gd")
const Between := preload("res://games/somewhere_between/somewhere_between.gd")
const Pairs := preload("res://games/somewhere_between/pairs.gd")

var bot := new_bot()


static func new_bot() -> Guest:
	var made := Guest.new()
	made.think = func(game: Node) -> float:
		match game.phase:
			Between.Phase.SECRET: return 15.0
			Between.Phase.PIN: return 18.0 if game.pass_round.teams else 8.0
			Between.Phase.POINTS: return 5.0
			_: return 1.0
	made.act = func(game: Node) -> void:
		if game.phase == Between.Phase.PIN:
			game.move(game.target + made.rng.randfn(0.0, 14.0))
		made.press_any(game)
	return made


static func hidden(game: Node) -> Array:
	return game.ends if game.phase == Between.Phase.SECRET else []


func step(game: Node) -> void:
	bot.step(game, 1.0 / 60, hidden(game))
	game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	Guest.matches(t, "somewhere_between", new_bot, [3, 4, 7, 10], hidden)
	var make := func() -> Guest:
		var one := new_bot()
		one.act = one.press_any
		return one
	Guest.secret(t, "somewhere_between", 5, make, "And it is", func(game: Node, i: int) -> void:
		game.target = [12.0, 50.0, 88.0][i])
	Guest.unlike(t, Pairs.LIST, 120, "pairs of opposites")

	var game := Guest.begun(t, "somewhere_between", 4, 2)
	var pass_: Control = game.pass_round
	game.target = 40.0
	var before: Array = game.ends
	Guest.press(t, game, "Other opposites")
	t.check(game.ends != before and game.target == 40.0, "other opposites, the same spot")
	Guest.press(t, game, "Hide it")
	t.check(game.pinners() == [1, 2, 3], "the others pin in turn")
	game.move(42.0)
	Guest.press(t, game, "Pin it")
	game.move(42.0)
	t.check(absf(game.at - 42.0) >= 5.0, "no two pins in one place")
	Guest.press(t, game, "Take the last")
	t.check(game.pins.is_empty() and is_equal_approx(game.at, 42.0), "a pin can be taken back")
	Guest.press(t, game, "Pin it")
	game.move(49.0)
	Guest.press(t, game, "Pin it")
	game.move(90.0)
	Guest.press(t, game, "Pin it")
	Guest.wait(t, game, 1.0)
	t.check(pass_.points == ([3, 3, 2, 0] as Array[int]), "three, two or nothing, the clue as much as the best: %s" % [pass_.points])
	game.free()

	game = Guest.begun(t, "somewhere_between", 7, 2)
	game.target = 40.0
	Guest.press(t, game, "Hide it")
	game.move(70.0)
	Guest.press(t, game, "Pin it")
	game.move(20.0)
	Guest.press(t, game, "Pin it")
	Guest.wait(t, game, 1.0)
	t.check(game.pass_round.points == ([0, 1] as Array[int]), "the closer rivals get a point")
	game.free()

	# With the keys a pin gets past the others and never leaves the line.
	game = Guest.begun(t, "somewhere_between", 5, 2)
	Guest.press(t, game, "Hide it")
	game.pins = [[1, 50.0], [2, 56.0], [3, 3.0]]
	game._ask()
	for way in [1.0, -1.0]:
		for i in 160:
			game._step(way)
		t.check(absf(game.at - (100.0 if way > 0.0 else 8.0)) < 1.01, "the keys reach the end: %.1f" % game.at)
		for pin: Array in game.pins:
			t.check(absf(game.at - pin[1]) >= 4.9, "clear of the others")
	game.free()

	# Each seat pins first, second and so on just as often.
	game = Guest.begun(t, "somewhere_between", 5, 1)
	var sums := [0, 0, 0, 0, 0]
	for i in 5:
		game.turn = i
		var who: Array = game.pinners()
		for place in who.size():
			sums[who[place]] += place
	t.check(sums.min() == sums.max(), "the order of pins is fair")
	game.free()


func pose(game: Node) -> void:
	var white := Color.WHITE
	Doodle.show(game, [
		[[Vector2(8, 58), Vector2(92, 58)], white, 4],
		[[Vector2(46, 62), Vector2(46, 70), Vector2(54, 70), Vector2(54, 82), Vector2(66, 82), Vector2(66, 70), Vector2(74, 70), Vector2(74, 62)], Doodle.Ui.ACCENT, 5],
		[[Vector2(60, 58), Vector2(60, 34)], white, 3],
		[[Vector2(60, 27)], white, 14],
		[[Vector2(28, 58), Vector2(28, 42)], white, 3],
		[Doodle.arc(Vector2(28, 34), Vector2(6, 6), 0, 360), white, 3],
		[[Vector2(8, 50), Vector2(8, 66)], white, 4],
		[[Vector2(92, 50), Vector2(92, 66)], white, 4],
	])
