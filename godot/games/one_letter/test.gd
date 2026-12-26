extends RefCounted

const Game := preload("res://games/one_letter/one_letter.gd")
const Words := preload("res://shared/dictionary.gd")
const Ladders := preload("res://games/one_letter/ladders.gd")

var _wait := 0


## Climbs a shortest way, one step a second.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 60 == 30 and not game.won:
		var next := _next(game)
		for i in next.length():
			if next[i] != game.word()[i]:
				game.choose(i)
	elif _wait % 60 == 0 and not game.won:
		game.type(_next(game)[game.pick])
	game.advance(1.0 / 60)


func _next(game: Node) -> String:
	for i in game.goal.length():
		for code in 26:
			var next: String = game.word().left(i) + char(65 + code) + game.word().substr(i + 1)
			if game._toward.get(next, 99) == game._toward[game.word()] - 1:
				return next
	return ""


func pose(game: Node) -> void:
	game.deal(range(1, 60).filter(func(n: int) -> bool: return Game.plan(n)[1] == "WARM")[0])
	for i in 2:
		var next := _next(game)
		for at in next.length():
			if next[at] != game.word()[at]:
				game.pick = at
		game.type(next[game.pick])
	game._fresh = 0.0


func run(t: RefCounted) -> void:
	var seen := {}
	for one: Array in Ladders.LIST:
		t.check(one[0].length() == one[1].length() and one[0] != one[1], "%s and %s fit" % [one[0], one[1]])
		t.check(Words.knows(one[0]) and Words.knows(one[1]), "%s and %s are words" % [one[0], one[1]])
		t.check(not seen.has(one[0] + one[1]) and not seen.has(one[1] + one[0]), "%s to %s comes once" % [one[0], one[1]])
		seen[one[0] + one[1]] = true
		t.check(Game.distances(one[1], one[0]).get(one[0], -1) == one[2], "%s to %s takes %d" % one)
	for word: String in Words.easy():
		if word.length() < 6:
			t.check(Words.knows(word), "%s is accepted" % word)
	t.check(Game.plan(5000).size() == 3 and Game.plan(1)[2] <= 2, "levels start small and never run out")
	var slow := 0
	for number in range(1, 400, 9):
		var quick := 9999999
		for go in 3:
			var began := Time.get_ticks_usec()
			Game.distances(Game.plan(number)[1])
			quick = mini(quick, Time.get_ticks_usec() - began)
		slow = maxi(slow, quick)
	print("      slowest way %.1f ms, %d ladders" % [slow / 1000.0, Ladders.LIST.size()])
	t.check(slow < 30000, "ways are found quickly")
	_check_play(t)


func _check_play(t: RefCounted) -> void:
	var game: Node = t.open("one_letter")
	game.deal(3)
	t.check(game.word() == "CAT" and game.goal == "DOG", "level 3 is cat to dog")
	game.pick = 0
	game.type("X")
	t.check(game.steps() == 0 and game.stars() == 3, "an unknown word costs nothing")
	game.type("H")
	t.check(game.word() == "HAT", "a letter changes")
	game.type("C")
	t.check(game.word() == "CAT" and game.steps() == 0, "going back is an undo")
	game.pick = 0
	game.type("B")
	game.undo()
	t.check(game.word() == "CAT", "undo works")
	for number in [1, 30, 90, 160, 240, 260]:
		game.deal(number)
		var times := 0
		while not game.won and times < 40:
			game.hint()
			times += 1
		t.check(game.won, "hints alone solve level %d" % number)
		t.check(game.stars() == 1 or number < 9, "but cost stars")
	# Wander away, then let the hints lead home.
	game.deal(60)
	for turn in 40:
		var tries: Array = []
		for i in game.goal.length():
			for code in 26:
				var next: String = game.word().left(i) + char(65 + code) + game.word().substr(i + 1)
				if next != game.word() and next != game.goal and Words.knows(next) and not next in game.ladder:
					tries.append([i, char(65 + code)])
		if tries.is_empty():
			break
		var one: Array = tries[turn * 7 % tries.size()]
		game.pick = one[0]
		game.type(one[1])
	t.check(game.steps() > 5, "a long way round is allowed")
	for i in 200:
		if not game.won:
			game.hint()
	t.check(game.won, "hints lead home from anywhere")
	game.free()
	game = t.play("one_letter", 1, 60.0)
	t.check(game.hud.is_open() and game.stars() == 3, "the shortest way earns three stars")
	game.free()
