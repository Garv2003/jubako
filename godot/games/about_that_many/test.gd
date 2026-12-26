extends "res://tests/trial.gd"

const Game := preload("res://games/about_that_many/about_that_many.gd")


func _init() -> void:
	id = "about_that_many"


func run(t: RefCounted) -> void:
	dt = 1.0 / 30
	var good: Dictionary = many(t, 12)
	t.check(good.share[0] >= 0.2, "a careful person wins often, %s" % good)
	t.check(good.longest < 150.0, "never too long, %s" % good)
	for way in ["mad", "hold", "idle"]:
		var bad: Dictionary = many(t, 4, way)
		t.check(bad.share[0] <= 0.1, "%s does not win, %s" % [way, bad])
	many(t, 1, "good", ["10", "24", "50", "24"])
	many(t, 1, "idle", ["24", "24", "24", "24"])

	var game: Node = t.open(id, 4)
	fingers(t, game)
	t.check(game.guess == [-1, -1, -1, -1], "presses before the numbers do nothing")

	# As many fly past as the game says, and all of them are seen.
	for number in 40:
		game.flock = number % 5
		game._ready_flock()
		t.check(game._sorts.count(game.kind) == game.amount and game._sorts.size() == game.amount + game.other, "the flock is as big as it says")
		for start: Vector2 in game._starts:
			t.check(start.x >= 0.0 and start.x < 1.0 and start.y >= 0.0 and start.y < 1.0, "everyone crosses the table")

	# 20 birds. Equally near: the first press; in one frame: a draw.
	_judge(game, 20, [18, 22, 22, 25], [3.0, 3.6, 3.6, 4.1])
	t.check(game.gains == [3, 2, 2, 0], "one draw and the first press, %s" % [game.gains])
	_judge(game, 20, [20, 20, 30, -1], [3.0, 3.1, 4.6, 0.0])
	t.check(game.gains == [4, 3, 1, 0], "one more for the exact number, %s" % [game.gains])

	# A press counts for the number that is on the table.
	game.phase = Game.CLIMB
	game.guess.fill(-1)
	game.clock = 12.0 / Game.SPEED[game.flock - 1] - 0.001
	t.check(game.number() == 11, "eleven is shown")
	game.seats._press(3)
	game.seats._press(3)
	game.advance(t.DT)
	t.check(game.guess == [-1, -1, -1, 11] and game.number() == 12, "eleven is counted, %s" % [game.guess])
	game.seats._press(3)
	game.advance(t.DT)
	t.check(game.guess[3] == 11, "only the first press counts")
	game.free()


func _judge(game: Node, amount: int, guess: Array, when: Array) -> void:
	game.amount = amount
	game.guess.assign(guess)
	for seat in 4:
		game.when[seat] = when[seat]
	game._judge()


func pose(game: Node) -> void:
	step(game)
	game.flock = 2
	game._ready_flock()
	game.phase = Game.FLY
	game.clock = 1.9
