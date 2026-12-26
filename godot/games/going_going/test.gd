extends "res://tests/trial.gd"

const Game := preload("res://games/going_going/going_going.gd")


func _init() -> void:
	id = "going_going"


func run(t: RefCounted) -> void:
	dt = 1.0 / 30
	var good: Dictionary = many(t, 10)
	t.check(good.share[0] >= 0.2, "a careful person wins often, %s" % good)
	t.check(good.longest < 170.0, "never too long, %s" % good)
	for way in ["mad", "idle"]:
		var bad: Dictionary = many(t, 5, way)
		t.check(bad.share[0] <= 0.2, "%s does not win, %s" % [way, bad])
	many(t, 1, "good", ["10", "24", "50", "24"])
	many(t, 1, "idle", ["24", "24", "24", "24"])

	var game: Node = t.open(id, 4)
	fingers(t, game)
	t.check(game.leaves == [20, 20, 20, 20], "presses before the sale buy nothing")
	for number in 20:
		game._pack()
		var all: Array = []
		for lot: Array in game.lots:
			all.append_array(lot)
		t.check(game.lots.size() == 12 and game.lots[0].size() == 1 and range(4).all(func(kind: int) -> bool: return all.count(kind) == 6), "six of each in twelve lots")
	t.check(Game.worth([1, 2, 3, 0]) == 4 and Game.worth([5, 6, 0, 1]) == 10, "three alike 3, two alike 1")

	# The price on the table when the press comes is the one to pay.
	_sale(game, [2, 2])
	while game.price > 5:
		game.advance(t.DT)
	while game.clock + t.DT < (game.top_price() - 4) * Game.TICK:
		game.advance(t.DT)
	t.check(game.price == 5, "still five")
	_press(game, [1])
	game.advance(t.DT)
	t.check(game.leaves == [20, 15, 20, 20] and game.owned[1][2] == 2, "bought for five, %s" % [game.leaves])
	t.check(game.seats.points == [0, 1, 0, 0], "a pair is a point")

	_sale(game, [2])
	_press(game, [3, 1])
	game.advance(t.DT)
	t.check(game.leaves == [20, 5, 20, 10], "both in one frame buy and pay, %s" % [game.leaves])
	t.check(game.seats.points == [0, 3, 0, 0], "three alike are three points, %s" % [game.seats.points])

	_sale(game, [0, 0, 1])
	_press(game, [1])
	game.advance(t.DT)
	t.check(game.phase == Game.SALE and game.leaves[1] == 5, "nobody pays more than they have")
	_press(game, [0])
	game.advance(t.DT)
	t.check(game.buyers == [0], "and the sale goes on")

	game.leaves.assign([3, 9, 9, 0])
	game._count()
	t.check(game.richest == [1, 2], "the most leaves get the last point")
	game.free()


func _sale(game: Node, lot: Array) -> void:
	game.phase = Game.SALE
	game.sale = 2
	game.lots[1] = lot
	game.clock = 0.0
	game.price = game.top_price()
	game.buyers.clear()
	game._hits.clear()


func _press(game: Node, who: Array) -> void:
	for seat: int in who:
		game.seats._press(seat)
		game.seats._release(seat)


func pose(game: Node) -> void:
	step(game)
	_sale(game, [2, 3])
	game.price = 7
	game.clock = (game.top_price() - 7) * Game.TICK + 0.2
	game.owned = [[0, 2, 1, 1], [1, 0, 3, 0], [0, 1, 0, 2], [2, 0, 0, 1]]
