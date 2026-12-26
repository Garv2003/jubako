extends "res://tests/trial.gd"

const Game := preload("res://games/same_same/same_same.gd")


func _init() -> void:
	id = "same_same"


func run(t: RefCounted) -> void:
	dt = 1.0 / 30
	var good: Dictionary = many(t, 6)
	t.check(good.share[0] >= 0.2, "a careful person wins often, %s" % good)
	t.check(good.longest < 270.0, "never too long, %s" % good)
	for way in ["mad", "hold", "idle"]:
		var bad: Dictionary = many(t, 3, way)
		t.check(bad.share[0] <= 0.1, "%s does not win, %s" % [way, bad])
	many(t, 2, "good", ["10", "24", "50", "24"])
	var nobody: Dictionary = many(t, 1, "idle", ["24", "24", "24", "24"])
	t.check(nobody.longest < 400.0, "ends even when nobody presses, %s" % nobody)

	var game: Node = t.open(id, 4)
	fingers(t, game)
	t.check(game.seats.points == [0, 0, 0, 0], "presses before the cards do nothing")

	# Every deal ends with the only pair, whatever the rule.
	for number in 60:
		game._deal()
		for i in range(1, game.cards.size()):
			t.check((game.cards[i][game.rule] == game.cards[i - 1][game.rule]) == (i == game.cards.size() - 1), "one pair, at the end")

	_pair(game)
	_press(game, [2, 1])
	game.advance(t.DT)
	t.check(game.seats.points == [0, 1, 1, 0], "the same frame is a draw, %s" % [game.seats.points])

	_pair(game)
	game.missed.fill(0)
	_press(game, [0, 0])
	game.advance(t.DT)
	_press(game, [3])
	game.advance(t.DT)
	t.check(game.seats.points == [1, 1, 1, 0], "one frame sooner wins, two fingers count once, %s" % [game.seats.points])

	game.shown = 2
	game.phase = Game.TURN
	game._clear()
	game.cards = [Vector3i(0, 1, 1), Vector3i(1, 1, 1)] as Array[Vector3i]
	game.rule = 0
	game.since = 0.5
	_press(game, [0, 3])
	game.advance(t.DT)
	t.check(game.seats.points == [1, 2, 2, 0], "a wrong press gives the others a point, %s" % [game.seats.points])

	# Far behind: three arrows, so 0.4 s later still wins, 0.5 s does not.
	for late: int in [24, 30]:
		game.seats.points.assign([0, 5, 1, 1])
		game.missed.assign([9, 0, 2, 1])
		t.check(game.arrows(0) == 3 and game.arrows(1) == 0, "arrows for who waited long")
		_pair(game)
		_press(game, [1])
		for i in late:
			game.advance(t.DT)
		_press(game, [0])
		for i in 30:
			game.advance(t.DT)
		t.check(game.seats.points[0] == (1 if late == 24 else 0), "the head start is what it says, %d" % late)

	# Three people: who came last starts the next match ahead, who won does not.
	game.seats.human.assign([true, true, true, false])
	game.seats.points.assign([7, 2, 4, 1])
	game.ahead.after(game.seats)
	t.check(game.ahead.steps == [0, 1, 0, 0], "the last one starts ahead, %s" % [game.ahead.steps])
	game.restart()
	game.seats.start()
	t.check(game.seats.points == [0, 1, 0, 0], "by one point")
	game.free()


func _pair(game: Node) -> void:
	game.seats._notification(Node.NOTIFICATION_PAUSED)
	game._clear()
	game.cards = [Vector3i(0, 1, 1), Vector3i(0, 0, 2)] as Array[Vector3i]
	game.rule = 0
	game.shown = 2
	game.phase = Game.TURN
	game.since = 0.6


func _press(game: Node, who: Array) -> void:
	for seat: int in who:
		game.seats._press(seat)
		game.seats._release(seat)


func pose(game: Node) -> void:
	step(game)
	_pair(game)
	game.cards = [Vector3i(0, 1, 2), Vector3i(0, 1, 0)] as Array[Vector3i]
	game.phase = Game.SHOWN
	game.winners.append(0)
	game.since = 1.0
