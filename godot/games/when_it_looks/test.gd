extends "res://tests/trial.gd"

const Game := preload("res://games/when_it_looks/when_it_looks.gd")


func _init() -> void:
	id = "when_it_looks"


func run(t: RefCounted) -> void:
	dt = 1.0 / 30
	var good: Dictionary = many(t, 8)
	t.check(good.share[0] >= 0.2, "a careful person wins often, %s" % good)
	t.check(good.longest < 260.0, "never too long, %s" % good)
	for way in ["mad", "hold", "idle"]:
		var bad: Dictionary = many(t, 2, way)
		t.check(bad.share[0] <= 0.1, "%s does not win, %s" % [way, bad])
	many(t, 1, "good", ["10", "24", "50", "24"])
	many(t, 1, "idle", ["24", "24", "24", "24"])

	var game: Node = t.open(id, 4)
	fingers(t, game)
	_ready_round(game)
	game.seats._press(0)
	game.seats._press(2)
	for i in 120:
		game.owl_clock = 0.0
		game.advance(t.DT)
	t.check(game.way[0] > 0.1 and is_equal_approx(game.way[0], game.way[2]) and game.way[1] == 0.0, "holding creeps, equally fast for all")
	game.seats._release(0)
	var before: float = game.way[0]
	game.owl_clock = 0.0
	game.advance(t.DT)
	t.check(game.way[0] == before, "letting go stops at once")
	game._look()
	game.owl_clock = 0.0
	game.lasts = 2.0
	game.advance(t.DT)
	t.check(game.stun[2] == 0.0, "eyes that are only opening see nobody")
	for i in 15:
		game.advance(t.DT)
	t.check(game.stun[2] > 0.0 and game.stun[0] == 0.0, "then they see who moves, and only them")
	for i in 60:
		game.owl_clock = 1.0
		game.advance(t.DT)
		if i == 0:
			game.seats._release(2)
	t.check(game.way[2] == 0.0 and game.way[0] == before, "back to the start")

	# Two at the lamp in the same frame both have it, and start one stone back.
	_ready_round(game)
	game.way[1] = 0.9999
	game.way[3] = 0.9999
	game.seats._press(3)
	game.seats._press(1)
	game.advance(t.DT)
	t.check(game.winners == [1, 3] and game.seats.points == [0, 1, 0, 1], "a draw at the lamp, %s" % [game.winners])
	game._ready_round()
	t.check(is_equal_approx(game.from[1], -Game.STONE) and game.from[0] == 0.0, "a lamp costs one stone")

	# A stir says nothing about whether a look follows.
	var real := [0.0, 0]
	var only := [0.0, 0]
	for i in 600:
		game._stir()
		var sum: Array = real if game._real else only
		sum[0] += game.lasts
		sum[1] += 1
	t.check(absf(real[0] / real[1] - only[0] / only[1]) < 0.06 and only[1] > 100, "real and false stirs last alike")

	# Screen places for the marks agree with the camera.
	game.refresh()
	var point := Vector3(2.0, 0.6, -3.0)
	t.check(game._flat(point).distance_to(game._camera.unproject_position(point)) < 2.0, "marks sit on the mice, %s %s" % [game._flat(point), game._camera.unproject_position(point)])
	game.free()


func _ready_round(game: Node) -> void:
	game.seats._notification(Node.NOTIFICATION_PAUSED)
	game.seats.points.fill(0)
	game._ready_round()
	game.phase = Game.CREEP
	game.clock = 0.0


func pose(game: Node) -> void:
	step(game)
	game.phase = Game.CREEP
	game.owl = Game.LOOK
	game.owl_clock = 0.6
	game.way = PackedFloat32Array([0.62, 0.35, 0.8, 0.15])
	game.stun[1] = 0.4
