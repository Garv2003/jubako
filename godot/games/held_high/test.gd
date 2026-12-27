extends RefCounted

const Doodle := preload("res://tests/doodle.gd")
const Guest := preload("res://tests/guest.gd")
const High := preload("res://games/held_high/held_high.gd")
const Tip := preload("res://shared/tip.gd")
const Evening := preload("res://shared/evening.gd")
const Words := preload("res://shared/guess_words.gd")

var bot := new_bot()


static func new_bot() -> Guest:
	var made := Guest.new()
	made.think = func(game: Node) -> float:
		match game.phase:
			High.Phase.PLAY: return made.rng.randf_range(2.0, 6.0) + game.level * 1.5
			High.Phase.RAISE: return 5.0
			High.Phase.REVIEW: return 6.0
			_: return 3.0
	made.act = func(game: Node) -> void:
		if game.phase == High.Phase.PLAY:
			game.answer(made.rng.randf() < 0.75)
		else:
			made.press_any(game)
	return made


func step(game: Node) -> void:
	bot.step(game, 1.0 / 60, [game.word])
	game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	Guest.matches(t, "held_high", new_bot, [3, 7, 10], func(game: Node) -> Array: return [game.word])
	# The one who guesses hears nothing of the word.
	Guest.secret(t, "held_high", 5, new_bot, "Time! Tap", func(game: Node, i: int) -> void:
		if game.phase == High.Phase.PLAY:
			game.word = ["Cat", "Hot air balloon", "Sun"][i])
	Guest.unlike(t, Words.EASY + Words.MIDDLE + Words.TRICKY, 450, "words")
	_tips(t)
	_turn(t)
	_fairness(t)
	_deck(t)
	_sizes(t)


## Gravity for a phone on its long side: `angle` to the floor, `side` which edge
## is down.
static func held(angle: float, side := 1.0) -> Vector3:
	var a := deg_to_rad(angle)
	return Vector3(cos(a) * side, 0, sin(a)) * 9.8


static func feed(tip: Tip, gravity: Vector3, seconds: float) -> Array:
	var got := []
	for frame in int(seconds * 60.0):
		var way := tip.feed(gravity, 1.0 / 60)
		if way != 0:
			got.append(way)
	return got


func _tips(t: RefCounted) -> void:
	for side in [1.0, -1.0]:
		var tip := Tip.new()
		t.check(feed(tip, held(70, side), 1.0) == [], "nothing counts before it was upright")
		feed(tip, held(5, side), 0.3)
		t.check(feed(tip, held(70, side), 2.0) == [1], "down counts once however long it is held")
		t.check(feed(tip, held(30, side), 0.5) + feed(tip, held(70, side), 0.5) == [], "and not again from half way up")
		feed(tip, held(0, side), 0.3)
		t.check(feed(tip, held(-60, side), 1.0) == [-1], "up skips")
		feed(tip, held(0, side), 0.3)
		t.check(feed(tip, held(-60, side), 0.03) + feed(tip, held(0, side), 0.1) == [], "a knock does not count")
		t.check(is_equal_approx(tip.turn, -PI / 2.0 * side), "the word stands on the lower edge")
		# A shaking hand: noise of ten degrees never counts, a real tip always does.
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		var wrong := 0
		var missed := 0
		for i in 60:
			for frame in 40:
				wrong += absi(tip.feed(held(rng.randfn(0, 10), side), 1.0 / 60))
			var way := 1 if i % 2 == 0 else -1
			var got := 0
			for frame in 24:
				got += tip.feed(held(way * minf(frame * 8.0, 65.0) + rng.randfn(0, 5), side), 1.0 / 60)
			missed += int(got != way)
		t.check(wrong == 0 and missed == 0, "60 shaky tips: %d wrong, %d missed" % [wrong, missed])
	var upright := Tip.new()
	feed(upright, Vector3(0, -9.8, 0), 0.5)
	t.check(is_zero_approx(upright.turn), "held on its short side the word stands too")
	var leaning := Tip.new()
	leaning.level(held(-18))
	feed(leaning, held(-18), 0.3)
	t.check(leaning.ready and feed(leaning, held(-35), 0.5) == [], "a leaning brow is taken as upright")


func _turn(t: RefCounted) -> void:
	var game := Guest.begun(t, "held_high", 4, 3)
	var pass_: Control = game.pass_round
	Guest.press(t, game, "Tricky")
	Guest.press(t, game, "Ready")
	t.check(game.word == "", "no word before the count")
	Guest.wait(t, game, 2.6)
	t.check(game.phase == High.Phase.PLAY and game.word != "", "three, two, one, go")
	var left: float = pass_.time_left
	var first: String = game.word
	game.answer(true)
	game.answer(true)
	Guest.wait(t, game, 0.4)
	t.check(game.said.size() == 1 and is_equal_approx(pass_.time_left, left), "one answer a word, and the clock waits")
	Guest.wait(t, game, 0.4)
	t.check(game.word != first and game.phase == High.Phase.PLAY, "then the next word")
	game.answer(false)
	Guest.wait(t, game, 1.0)
	left = pass_.time_left
	game.hud.pause()
	Guest.wait(t, game, 3.0)
	t.check(is_equal_approx(pass_.time_left, left), "a pause stops the clock")
	game.hud._close_panel(true)
	Guest.wait(t, game, 61.0)
	t.check(game.phase == High.Phase.REVIEW and game.said.size() == 3 and game.count_right() == 1, "time is up, the open word is listed as not guessed")
	game.ticks.press(2)
	t.check(game.count_right() == 2, "it can still be put right")
	game.ticks.press(0)
	t.check(game.count_right() == 1, "and a wrong one taken away")
	Guest.press(t, game, "Done")
	t.check(pass_.points == ([4, 0, 0, 0] as Array[int]), "a tricky word is worth four, skips cost nothing: %s" % [pass_.points])
	Guest.press(t, game, "End here")
	t.check(pass_.points.max() == 0, "no full round, no winner")
	game.free()

	# With the sensor: starts only when upright, and touching does nothing.
	game = Guest.begun(t, "held_high", 3, 8)
	game.tipping = true
	game.choose(0)
	game.count_down()
	for i in 120:
		game.advance(t.DT, held(80))
	t.check(game.phase == High.Phase.COUNT, "it waits until it is upright")
	for i in 170:
		game.advance(t.DT, held(0))
	t.check(game.phase == High.Phase.PLAY, "then it counts down")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = Vector2(400, 600)
	game._unhandled_input(touch)
	t.check(game.said.is_empty(), "a hand on the screen is no answer")
	for angle in [70, 0, -70, 0, 70, 0]:
		for i in 50:
			game.advance(t.DT, held(angle))
	t.check(game.said.map(func(one: Array) -> bool: return one[1]) == [true, false, true], "down, up, down: %s" % [game.said])
	game.free()

	# Many words go on a second page, and ticks land on the right word.
	game = Guest.begun(t, "held_high", 3, 8)
	game.choose(0)
	for i in 30:
		game.said.append(["Word %d" % i, true])
	game.word = "Last"
	game._go(High.Phase.PLAY)
	game._review()
	Guest.press(t, game, "More words")
	Guest.wait(t, game, 0.5)
	game.ticks.press(1)
	var at: int = game._rows() * 2 + 1
	t.check(game.said[at][1] == false and game.count_right() == 29, "the second page changes its own words")
	game.free()


func _fairness(t: RefCounted) -> void:
	for people in range(3, 11):
		var plain := Evening.turns(people, false, 2)
		t.check(range(people).all(func(who: int) -> bool: return plain.count(who) == 2), "%d alone: as many turns" % people)
		var teams := Evening.turns(people, true, 1)
		var odd := teams.filter(func(who: int) -> bool: return who % 2 == 0).size()
		t.check(odd * 2 == teams.size() and range(people).all(func(who: int) -> bool: return teams.count(who) in [1, 2]), "%d in teams: as many turns %s" % [people, teams])


func _deck(t: RefCounted) -> void:
	Guest.fresh()
	var rng := RandomNumberGenerator.new()
	var seen := {}
	for evening in 10:
		var deck := Evening.Deck.new("trial", Words.EASY, rng)
		for i in 15:
			seen[deck.next()] = true
		deck.keep()
	t.check(seen.size() == 150, "ten evenings without a word twice, %d" % seen.size())
	var once := Evening.Deck.new("trial", Words.EASY, rng)
	var last := ""
	var twice := 0
	for i in 500:
		var now: String = once.next()
		twice += int(now == last)
		last = now
	t.check(twice == 0, "never the same word twice in a row")


## Every word is large: capitals at least 9 mm on a phone 68 mm wide.
func _sizes(t: RefCounted) -> void:
	var least := 1000
	var which := ""
	for word: String in Words.EASY + Words.MIDDLE + Words.TRICKY:
		var made := Evening.fitted(word, Vector2(980, 664 - 170))
		if made[1] < least:
			least = made[1]
			which = word
	var tall := least * 0.7 * 68.0 / 720.0
	print("  held_high: smallest word %s, capitals %.0f mm" % [which, tall])
	t.check(tall >= 9.0, "every word can be read from afar")


func pose(game: Node) -> void:
	var white := Color.WHITE
	Doodle.show(game, [
		[Doodle.arc(Vector2(50, 66), Vector2(20, 20), 0, 360), white, 4],
		[[Vector2(43, 68)], white, 5],
		[[Vector2(57, 68)], white, 5],
		[Doodle.arc(Vector2(50, 71), Vector2(9, 7), 20, 160), white, 3.5],
		[[Vector2(18, 92), Vector2(12, 62), Vector2(20, 40)], white, 4],
		[[Vector2(82, 92), Vector2(88, 62), Vector2(80, 40)], white, 4],
		[[Vector2(20, 16), Vector2(80, 16), Vector2(80, 46), Vector2(20, 46), Vector2(20, 16), Vector2(80, 16)], Color.BLACK, 12],
		[[Vector2(20, 16), Vector2(80, 16), Vector2(80, 46), Vector2(20, 46), Vector2(20, 16), Vector2(80, 16)], Doodle.Ui.ACCENT, 5],
		[[Vector2(32, 27), Vector2(68, 27)], white, 5],
		[[Vector2(40, 36), Vector2(60, 36)], white, 5],
	])
