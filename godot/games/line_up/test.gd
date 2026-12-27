extends RefCounted

const Doodle := preload("res://tests/doodle.gd")
const Watch := preload("res://tests/watch.gd")
const Game := preload("res://games/line_up/line_up.gd")
const Scales := preload("res://games/line_up/scales.gd")

var bot := new_bot()


## People hear how high an example sounds, a few numbers off. `pieces` turn over
## as soon as a few stand.
static func new_bot(off := 5.0, pieces := false, seed := 1) -> Watch:
	var made := Watch.new()
	var ear := RandomNumberGenerator.new()
	ear.seed = seed
	var heard := {}
	made.think = func(game: Node) -> float:
		match game.phase:
			Game.Phase.LOOK: return 7.0
			Game.Phase.LINE: return 9.0 * game.pass_round.people if game.line.is_empty() else 3.0
		return 4.0
	made.act = func(game: Node) -> void:
		var pass_: Control = game.pass_round
		if game.phase == Game.Phase.LINE and game.line.size() < pass_.people:
			if game.line.is_empty():
				for who in pass_.people:
					heard[who] = game.numbers[who] + ear.randfn(0.0, off)
			if pieces and game.line.size() - game.known >= maxi(1, pass_.people / 3):
				game.turn_over()
				return
			var best := -1
			for who in pass_.people:
				if not who in game.line and (best < 0 or heard[who] < heard[best]):
					best = who
			game.place(best)
		elif not pass_.choices.is_empty():
			pass_.pick(pass_.choices.size() - 1)
	return made


func step(game: Node) -> void:
	bot.step(game, 1.0 / 60)
	game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	for count in [3, 4, 7, 10]:
		var one := new_bot(5.0, count == 7)
		var game: Node = one.match_of(t, "line_up", count, count)
		print("  line_up: %2d people %3.0f s, %d hand-overs, %d stars" % [count, one.time, one.covers, game.stars])
		game.free()
	_lists(t)

	# Other numbers for all, and nobody can tell before the cards turn.
	var a := new_bot(0.0)
	var b := new_bot(0.0)
	for one: Watch in [a, b]:
		one.stop = "Turn them over|"
		var before := one.act
		one.act = func(game: Node) -> void:
			if game.phase == Game.Phase.LINE and game.line.size() < game.pass_round.people:
				game.place(game.line.size())
			else:
				before.call(game)
	a.match_of(t, "line_up", 5, 7).free()
	var other := func(game: Node) -> void:
		if game.phase == Game.Phase.LOOK and game.turn == 0 and game.pass_round.covering:
			game.numbers.reverse()
			for who in game.numbers.size():
				game.numbers[who] = 101 - game.numbers[who] / 2
	b.match_of(t, "line_up", 5, 7, Callable(), other).free()
	var gap := Watch.same(a.trace, b.trace, a.stop)
	t.check(gap == "", "nothing gives a number away: %s" % gap)

	var game: Node = t.open("line_up", 1)
	_deal(game, [10, 20, 30, 40, 50])
	_line(t, game, [0, 1, 2, 3, 4])
	t.check(game.won == 3 and game.stars == 3 and game.lives == 3, "all in one go is three stars")
	_deal(game, [10, 20, 30, 40, 50])
	_line(t, game, [0, 1])
	t.check(game.known == 2 and game.phase == Game.Phase.LINE, "two are sure, the rest go on")
	game.place(0)
	t.check(game.line == ([0, 1] as Array[int]), "a card turned over stays")
	_line(t, game, [2, 3, 4])
	t.check(game.won == 2, "in pieces is two stars")
	_deal(game, [10, 20, 30, 40, 50])
	_line(t, game, [1, 0, 2, 3])
	t.check(game.won == 1 and game.missed.size() == 1 and game.lives == 3, "one of five out of place is forgiven")
	t.check(game.line == ([0, 1, 2, 3, 4] as Array[int]), "the line is put right, and the last one follows")
	_deal(game, [10, 20, 30, 40, 50])
	_line(t, game, [4, 3, 2, 1, 0])
	t.check(game.lives == 2 and game.won == 0 and game.missed.size() == 4, "all wrong costs a life: %s" % [game.missed])
	_deal(game, [10, 20, 30, 40, 50])
	_line(t, game, [2])
	t.check(game.missed.size() == 2 and game.known == 3 and game.lives == 2, "two missed with one card")
	_line(t, game, [3, 4])
	t.check(game.won == 1 and game.lives == 2, "in pieces one more is forgiven")
	_deal(game, [10, 20, 30, 40, 50])
	for who in [0, 2, 3]:
		game.place(who)
	game.place(2)
	game.place(1)
	game.place(2)
	t.check(game.line == ([0, 1, 3, 2] as Array[int]), "a player put in where another was taken out")
	game.free()

	# Numbers are far enough apart, and every one of them comes up.
	game = t.open("line_up", 3)
	for count in [3, 4, 7, 10]:
		game.pass_round.people = count
		var least := 100
		var low := 100
		var high := 0
		for time in 300:
			game._draw_scale()
			game._deal()
			var list: Array = game.numbers.duplicate()
			list.sort()
			low = mini(low, list[0])
			high = maxi(high, list[-1])
			for i in count - 1:
				least = mini(least, list[i + 1] - list[i])
		t.check(least >= 5 and low == 1 and high == 100, "%d numbers from %d to %d, %d apart" % [count, low, high, least])
	game.free()

	# How it goes with people who are this many numbers off.
	for count in [4, 10]:
		var told := "  line_up: %2d people, stars a row (rows with a life lost):" % count
		for off in [8.0]:
			for pieces in [false, true]:
				var sum := 0.0
				var lost := 0
				game = t.open("line_up", 9)
				game.pass_round.people = count
				var one := new_bot(off, pieces, count)
				for row in 25:
					game.lives = 3
					game.played = 0
					game._draw_scale()
					game._deal()
					game._go(Game.Phase.LINE)
					game.pass_round.covering = false
					while game.phase != Game.Phase.END:
						if game.phase == Game.Phase.TURN:
							game._wait = 0.0
							game.advance(0.01)
						elif game.line.size() == count:
							game.turn_over()
						else:
							one.act.call(game)
					sum += game.won
					lost += 3 - game.lives
				told += "  off %d %s %.1f (%d%%)" % [off, "pieces" if pieces else "one go", sum / 25, lost * 100 / 25]
				game.free()
		print(told)


func _deal(game: Node, numbers: Array) -> void:
	game.pass_round.people = 5
	if game.pass_round.waiting:
		game.pass_round.start()
	game.played = 0
	game._deal()
	game.numbers.assign(numbers)
	game.pass_round._open()
	game.turn = 4
	game._seen()


func _line(t: RefCounted, game: Node, players: Array) -> void:
	for who in players:
		game.place(who)
	game.turn_over()
	for frame in 60 * 8:
		game.advance(t.DT)


func _lists(t: RefCounted) -> void:
	var seen := {}
	for item: Array in Scales.LIST:
		var key := "%s %s %s" % item
		t.check(not seen.has(key) and item.size() == 3 and item[1] != item[2], "twice: %s" % key)
		seen[key] = true
		t.check(item[0].length() <= 34 and item[1].length() <= 20 and item[2].length() <= 20, "long: %s" % key)
	t.check(Scales.LIST.size() >= 120, "%d scales" % Scales.LIST.size())


func pose(game: Node) -> void:
	var lines := []
	for i in 4:
		var x := 17.0 + i * 22.0
		var top := 66.0 - i * 15.0
		var ink: Color = Doodle.Ui.ACCENT if i == 2 else Color.WHITE
		lines.append([[Vector2(x, 86), Vector2(x, top)], ink, 13])
		lines.append([[Vector2(x, top - 14)], ink, 14])
	Doodle.show(game, lines)
