extends RefCounted

const Doodle := preload("res://tests/doodle.gd")
const Guest := preload("res://tests/guest.gd")
const Word := preload("res://games/word_by_word/word_by_word.gd")

var bot := new_bot()


static func new_bot() -> Guest:
	var made := Guest.new()
	made.think = func(game: Node) -> float:
		match game.phase:
			Word.Phase.PLAY: return made.rng.randf_range(4.0, 12.0)
			Word.Phase.READY: return 6.0
			_: return 3.0
	made.act = made.press_any
	return made


func step(game: Node) -> void:
	bot.step(game, 1.0 / 60, [game.word])
	game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	Guest.matches(t, "word_by_word", new_bot, [4, 7, 10], func(game: Node) -> Array: return [game.word])
	Guest.secret(t, "word_by_word", 7, new_bot, "Time!", func(game: Node, i: int) -> void:
		if game.phase == Word.Phase.PLAY:
			game.word = ["Cat", "Hot air balloon", "Sun"][i])

	for people in range(4, 11):
		var teams: bool = people >= Word.TEAMS_FROM
		var order := Word.order_for(people, teams)
		var each := range(people).map(func(who: int) -> int: return order.filter(func(pair: Array) -> bool: return who in pair).size())
		t.check(order.all(func(pair: Array) -> bool: return pair[0] != pair[1] and (not teams or pair[0] % 2 == pair[1] % 2)), "%d: pairs of one side %s" % [people, order])
		t.check(each.min() >= 2 and each.max() - each.min() <= (1 if people % 2 == 0 or not teams else 2), "%d: everybody gives clues about as often %s" % [people, each])
		if teams:
			t.check(order.filter(func(pair: Array) -> bool: return pair[0] % 2 == 0).size() * 2 == order.size(), "%d: both teams have as many turns" % people)
		elif each.max() != each.min():
			t.check(false, "%d alone: the same number each %s" % [people, each])

	var game := Guest.begun(t, "word_by_word", 7, 2)
	var pass_: Control = game.pass_round
	Guest.press(t, game, "Harder")
	var first: String = game.word
	t.check(game.starter() == game.pairs[0][0], "one of the two starts")
	Guest.press(t, game, "They got it")
	t.check(game.word != first and game.starter() == game.pairs[0][1], "the other starts the next word")
	Guest.press(t, game, "Undo")
	t.check(game.word == first and game.count_right() == 0, "undo brings the word back")
	Guest.press(t, game, "They got it")
	Guest.press(t, game, "Skip")
	Guest.wait(t, game, 61.0)
	t.check(game.phase == Word.Phase.REVIEW, "time is up")
	Guest.press(t, game, "Yes")
	Guest.press(t, game, "Change it")
	Guest.press(t, game, "No")
	Guest.press(t, game, "Done")
	t.check(pass_.points == ([2, 0] as Array[int]), "one harder word, two points: %s" % [pass_.points])
	Guest.press(t, game, "End here")
	t.check(game.hud.is_open() and pass_.points.max() == 0, "half a round does not count")
	game.free()

	game = Guest.begun(t, "word_by_word", 4, 2)
	game.start(0)
	game.answer(3)
	Guest.wait(t, game, 61.0)
	Guest.press(t, game, "Nobody")
	Guest.press(t, game, "Done")
	t.check(game.pass_round.points == ([1, 1, 0, 1] as Array[int]), "alone: who guessed and both who gave the clue score")
	game.free()


func pose(game: Node) -> void:
	var white := Color.WHITE
	Doodle.show(game, [
		[[Vector2(12, 24), Vector2(44, 24)], white, 15],
		[[Vector2(56, 24), Vector2(88, 24)], Doodle.Ui.ACCENT, 15],
		[[Vector2(12, 46), Vector2(34, 46)], white, 15],
		[[Vector2(46, 46), Vector2(80, 46)], Doodle.Ui.ACCENT, 15],
		[[Vector2(58, 24), Vector2(86, 24)], Color.BLACK, 8],
		[[Vector2(48, 46), Vector2(78, 46)], Color.BLACK, 8],
		[Doodle.arc(Vector2(28, 80), Vector2(11, 11), 0, 360), white, 4],
		[Doodle.arc(Vector2(72, 80), Vector2(11, 11), 0, 360), Doodle.Ui.ACCENT, 4],
		[[Vector2(24, 79)], white, 3.5], [[Vector2(33, 79)], white, 3.5],
		[[Vector2(67, 79)], Doodle.Ui.ACCENT, 3.5], [[Vector2(76, 79)], Doodle.Ui.ACCENT, 3.5],
	])
