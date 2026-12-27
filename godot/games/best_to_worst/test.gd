extends RefCounted

const Doodle := preload("res://tests/doodle.gd")
const Watch := preload("res://tests/watch.gd")
const Game := preload("res://games/best_to_worst/best_to_worst.gd")
const Things := preload("res://games/best_to_worst/things.gd")

var bot := new_bot()


## Ranks at random; the others know roughly how much each thing is liked.
static func new_bot(blur := 1.2, bold := 0.5) -> Watch:
	var made := Watch.new()
	made.think = func(game: Node) -> float:
		if game.phase == Game.Phase.GUESS:
			return 7.0  # they talk about every place
		if game.phase == Game.Phase.RANK:
			return 3.0
		return 4.0
	made.act = func(game: Node) -> void:
		var pass_: Control = game.pass_round
		if game.phase == Game.Phase.RANK and game.truth.size() < 5:
			game.touch(made.rng.randi_range(0, 4))
		elif game.phase == Game.Phase.GUESS and game.guess.size() < 5:
			game.touch(expect(game, made.rng, blur))
		elif game.phase == Game.Phase.SURE and game.sure.size() < 2:
			game.touch(0 if game.sure.is_empty() else 4)  # the ends are easiest
		elif game.phase == Game.Phase.CHOOSE:
			pass_.pick(1 if made.rng.randf() < bold else 0)
		elif not pass_.choices.is_empty():
			pass_.pick(pass_.choices.size() - 1)
	return made


static func expect(game: Node, luck: RandomNumberGenerator, blur: float) -> int:
	var best := -1
	var least := 100.0
	for thing in 5:
		var feel: float = game.truth.find(thing) + luck.randfn(0.0, blur)
		if not thing in game.guess and feel < least:
			least = feel
			best = thing
	return best


func step(game: Node) -> void:
	bot.step(game, 1.0 / 60)
	game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	for count in [3, 4, 7, 10]:
		var one := new_bot()
		var game: Node = one.match_of(t, "best_to_worst", count, count)
		t.check(game.turns.all(func(n: int) -> bool: return n == game.turns[0]), "everybody ranks as often")
		print("  best_to_worst: %2d people %3.0f s, %d hand-overs, points %s" % [count, one.time, one.covers, game.pass_round.points])
		game.free()
	_lists(t)
	_secret(t)

	var game: Node = t.open("best_to_worst", 1)
	game.pass_round.people = 5
	game.pass_round.start()
	game.pass_round._open()
	for row in [3, 1, 1, 1, 0]:
		game.touch(row)
	t.check(game.truth == ([3, 1, 0] as Array[int]), "a second tap takes it off again: %s" % [game.truth])
	game.touch(4)
	t.check(game.truth == ([3, 1, 0, 4, 2] as Array[int]), "the last one follows by itself")
	game.touch(0)
	game.touch(4)
	t.check(game.truth == ([2, 1, 0, 4, 3] as Array[int]), "two taps swap")
	game._ranked()
	game._guess()
	for case: Array in [[[2, 1, 0, 4, 3], [], 5], [[1, 2, 0, 4, 3], [], 0], [[1, 0, 2, 4, 3], [], 0],
			[[2, 1, 0, 3, 4], [0, 1], 2], [[2, 1, 0, 3, 4], [0, 4], 1], [[1, 2, 0, 3, 4], [0, 4], 0]]:
		game.guess.assign(case[0])
		game.sure.assign(case[1])
		t.check(game.worth() == case[2], "%s sure of %s is %d, not %d" % [case[0], case[1], case[2], game.worth()])
	game._show()
	for frame in 60 * 8:
		game.advance(t.DT)
	t.check(game.phase == Game.Phase.END and game.played == 1, "it turns over and ends")
	game.free()

	# The safe way and the bold one, for people who know each other this well.
	var told := "  best_to_worst: points, sure ones / all five:"
	var luck := RandomNumberGenerator.new()
	luck.seed = 4
	for blur in [3.0, 1.6, 1.0, 0.6]:
		var safe := 0.0
		var all := 0.0
		for time in 3000:
			var feel := range(5).map(func(i: int) -> Array: return [i + luck.randfn(0.0, blur), i])
			feel.sort()
			var hits := range(5).filter(func(i: int) -> bool: return feel[i][1] == i).size()
			all += 5 if hits == 5 else 0
			safe += int(feel[0][1] == 0) + int(feel[4][1] == 4)
		told += "  %.2f / %.2f" % [safe / 3000, all / 3000]
	print(told)


## Other people like other things, but nobody can see or hear which.
func _secret(t: RefCounted) -> void:
	var traces := []
	for shift in 2:
		var one := new_bot()
		one.rng.seed = 8
		var usual := one.act
		one.act = func(game: Node) -> void:
			if game.phase == Game.Phase.RANK and game.truth.size() < 5:
				game.touch((game.truth.size() + shift) % 5)
			elif game.phase == Game.Phase.GUESS and game.guess.size() < 5:
				game.touch(game.guess.size())
			elif game.phase == Game.Phase.SHOW:
				pass
			else:
				usual.call(game)
		var game: Node = t.open("best_to_worst", 8)
		game.pass_round.people = 4
		game.pass_round._show_people()
		one.people = 4
		load("res://shared/sfx.gd").heard = one.hear
		while game.phase != Game.Phase.SHOW and one.time < 300.0:
			one.step(game, 1.0 / 30)
			game.advance(1.0 / 30)
		load("res://shared/sfx.gd").heard = Callable()
		t.check(game.truth[0] == shift and one.leaks.is_empty(), "another order")
		traces.append(one.trace)
		game.free()
	traces[0].append("end")
	traces[1].append("end")
	var gap := Watch.same(traces[0], traces[1], "end")
	t.check(traces[0].size() > 10 and gap == "", "nothing tells the order: %s" % gap)


func _lists(t: RefCounted) -> void:
	var seen := {}
	for kind: String in Things.KINDS:
		for one: String in Things.KINDS[kind]:
			t.check(not seen.has(one.to_lower()), "twice: %s" % one)
			t.check(one.length() <= 26 and one == one.strip_edges(), "long: %s" % one)
			seen[one.to_lower()] = true
	t.check(seen.size() >= 250, "%d things" % seen.size())
	var sets: Array = Things.deck(RandomNumberGenerator.new(), load("res://shared/words.gd").shuffle)
	var used := {}
	for five: Array in sets:
		for one: String in five:
			t.check(not used.has(one), "dealt twice: %s" % one)
			used[one] = true
	t.check(used.size() >= seen.size() - 10, "%d of %d things are dealt" % [used.size(), seen.size()])
	print("  best_to_worst: %d things, %d fives" % [seen.size(), sets.size()])


func pose(game: Node) -> void:
	var lines := []
	for i in 5:
		var y := 16.0 + i * 17.0
		var ink: Color = Doodle.Ui.ACCENT if i == 0 else Color.WHITE
		lines.append([[Vector2(16, y)], ink, 11])
		lines.append([[Vector2(34, y), Vector2(88 - i * 11, y)], ink, 9])
	Doodle.show(game, lines)
