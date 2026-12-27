extends RefCounted

const Doodle := preload("res://tests/doodle.gd")
const Guest := preload("res://tests/guest.gd")
const Many := preload("res://games/name_that_many/name_that_many.gd")
const Topics := preload("res://shared/topics.gd")

var bot := new_bot()


static func new_bot() -> Guest:
	var made := Guest.new()
	made.think = func(game: Node) -> float:
		match game.phase:
			Many.Phase.BID: return 6.0
			Many.Phase.READY: return 6.0
			Many.Phase.NAMING: return 2.5
			_: return 3.5
	made.act = func(game: Node) -> void:
		if game.phase == Many.Phase.NAMING:
			game.count_one()
		elif game.phase == Many.Phase.BID and game.highest() >= 11:
			game.pass_round.pick(4)
		else:
			made.press_any(game)
	return made


func step(game: Node) -> void:
	bot.step(game, 1.0 / 60)
	game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	Guest.matches(t, "name_that_many", new_bot, [4, 5, 7, 10], Callable())
	Guest.unlike(t, Topics.LIST, 120, "topics")

	var game := Guest.begun(t, "name_that_many", 5, 2)
	var pass_: Control = game.pass_round
	game.first = 0
	game._ask()
	var before: String = game.topic
	Guest.press(t, game, "Other topic")
	t.check(game.topic != before and game.bidder() == 0, "another topic costs nothing")
	Guest.press(t, game, "Bid 6")
	t.check(game.bidder() == 1, "then the others")
	Guest.press(t, game, "Bid 10")
	Guest.press(t, game, "Undo")
	t.check(game.highest() == 6 and game.bidder() == 1, "a bid can be undone")
	Guest.press(t, game, "Dare them")
	t.check(pass_.covering and pass_.player % 2 == 1 and game.dared() == 0, "somebody of the daring team counts")
	pass_._open()
	Guest.press(t, game, "Start")
	t.check(is_equal_approx(pass_.time_left, 30.0), "thirty seconds")
	for i in 4:
		game.count_one()
	game.take_back()
	t.check(game.count == 3, "a wrong tap is taken back")
	for i in 3:
		game.count_one()
	var left: float = game._left
	t.check(game.phase == Many.Phase.VERDICT and left > 29.0, "done as soon as the bid is met")
	Guest.press(t, game, "One was wrong")
	t.check(game.phase == Many.Phase.NAMING and game.count == 5 and is_equal_approx(pass_.time_left, left), "a wrong one: the clock runs on")
	Guest.wait(t, game, 31.0)
	t.check(game.phase == Many.Phase.VERDICT and game.winner() == 1, "too late: the ones who dared win")
	Guest.press(t, game, "One more")
	t.check(game.winner() == 0, "unless one was missed")
	Guest.press(t, game, "One less")
	Guest.press(t, game, "Correct")
	t.check(pass_.points == ([0, 1] as Array[int]) and game.first == 1, "a point, and the others open the next: %s" % [pass_.points])
	Guest.press(t, game, "End here")
	t.check(pass_.points.max() == 0, "one topic alone decides nothing")
	game.free()

	game = Guest.begun(t, "name_that_many", 7, 1)
	t.check(game.seconds_for(0) == 30 and game.seconds_for(1) == 35, "the smaller team has five seconds more")
	game.free()
	game = Guest.begun(t, "name_that_many", 4, 1)
	game.bids.assign([40])
	game._ask()
	t.check(Guest.named(game) == ["Undo", "Dare them"], "bids do not go on for ever")
	game.free()


func pose(game: Node) -> void:
	var white := Color.WHITE
	Doodle.show(game, [
		[[Vector2(20, 84), Vector2(20, 66)], white, 14],
		[[Vector2(40, 84), Vector2(40, 52)], white, 14],
		[[Vector2(60, 84), Vector2(60, 38)], white, 14],
		[[Vector2(80, 84), Vector2(80, 24)], Doodle.Ui.ACCENT, 14],
		[[Vector2(12, 40), Vector2(34, 18)], white, 4],
		[[Vector2(20, 17), Vector2(35, 17), Vector2(35, 32)], white, 4],
	])
