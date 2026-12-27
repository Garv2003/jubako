extends RefCounted

const Doodle := preload("res://tests/doodle.gd")
const Guest := preload("res://tests/guest.gd")
const Say := preload("res://games/say_it_like/say_it_like.gd")
const Lines := preload("res://games/say_it_like/lines.gd")

var bot := new_bot()


static func new_bot() -> Guest:
	var made := Guest.new()
	made.think = func(game: Node) -> float:
		match game.phase:
			Say.Phase.SECRET: return 7.0
			Say.Phase.READ: return 12.0
			Say.Phase.JUDGE: return 5.0
			_: return 3.0
	made.act = func(game: Node) -> void:
		if game.phase == Say.Phase.JUDGE:
			for i in game.ticks.on.size():
				if made.rng.randf() < 0.55:
					game.ticks.press(i)
		made.press_any(game)
	return made


## The mood is secret until the fingers are up.
static func hidden(game: Node) -> Array:
	return [game.sentence, game.offered[0], game.offered[1]] if game.phase == Say.Phase.SECRET else []


func step(game: Node) -> void:
	bot.step(game, 1.0 / 60, hidden(game))
	game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	Guest.matches(t, "say_it_like", new_bot, [3, 7, 10], hidden)
	Guest.secret(t, "say_it_like", 5, new_bot, "Number", func(game: Node, i: int) -> void:
		if game.phase in [Say.Phase.READ, Say.Phase.COUNT] and i > 0:
			game.mood = game.offered[i - 1]
			game.worth = i)
	Guest.unlike(t, Lines.LIST, 150, "sentences")
	Guest.unlike(t, Lines.CLEAR + Lines.SUBTLE, 36, "moods")

	var game := Guest.begun(t, "say_it_like", 6, 2)
	var pass_: Control = game.pass_round
	var before: String = game.sentence
	Guest.press(t, game, "Give me another")
	t.check(game.sentence != before and game.order[game.turn] == 0, "another sentence costs nothing")
	t.check(game.moods.size() == 6 and game.offered.all(func(one: String) -> bool: return game.moods.count(one) == 1), "both moods are among the six")
	t.check(game.moods.filter(func(one: String) -> bool: return one in Lines.CLEAR).size() == 3, "three clear, three subtle")
	Guest.press(t, game, game.offered[1])
	Guest.press(t, game, "We all know")
	Guest.wait(t, game, 2.6)
	t.check(game.phase == Say.Phase.FINGERS, "three, two, one, fingers")
	Guest.press(t, game, "What was it")
	game.ticks._age = 1.0
	for i in [0, 1, 1, 2, 3, 4]:
		game.ticks.press(i)
	Guest.press(t, game, "Done")
	t.check(pass_.points == ([6, 2, 0, 2, 2, 2] as Array[int]), "two each, the reader at most for three: %s" % [pass_.points])
	game.free()

	# The place of the mood gives nothing away.
	game = Guest.begun(t, "say_it_like", 4, 5)
	var place := [0, 0, 0, 0, 0, 0]
	for i in 600:
		game._deal()
		place[game.moods.find(game.offered[i % 2])] += 1
	t.check(place.min() > 70 and place.max() < 130, "the mood may be any of the six: %s" % [place])
	game.free()


func pose(game: Node) -> void:
	var white := Color.WHITE
	Doodle.show(game, [
		[[Vector2(18, 18), Vector2(82, 18), Vector2(82, 54), Vector2(44, 54), Vector2(30, 68), Vector2(30, 54), Vector2(18, 54), Vector2(18, 18), Vector2(82, 18)], white, 4.5],
		[Doodle.arc(Vector2(50, 40), Vector2(16, 8), 20, 160), Doodle.Ui.ACCENT, 5],
		[[Vector2(38, 30)], white, 6], [[Vector2(62, 30)], white, 6],
		[[Vector2(56, 78)], white, 9], [[Vector2(70, 78)], Doodle.Ui.ACCENT, 13], [[Vector2(84, 78)], white, 9],
	])
