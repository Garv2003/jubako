extends RefCounted

const Game := preload("res://games/all_four/all_four.gd")
const Logic := preload("res://games/all_four/logic.gd")

## Seconds to find an answer to an easy and to a triple deal, and the chance to
## need a hint. Guesses, only good for comparing.
const HEAD := {"10": [16.0, 60.0, 0.35], "20": [9.0, 32.0, 0.1], "24": [9.0, 32.0, 0.1], "50": [11.0, 38.0, 0.12]}

## Set by tests/ages.gd to play with human limits.
var person: RefCounted
var _noise := RandomNumberGenerator.new()
var _wait := 1.0
var _round := 0


## Thinks, then makes the sums of one answer. Without a person it swaps every
## deal but the first two.
func step(game: Node) -> void:
	if game.rest <= 0.0 and not game.over:
		_wait -= 1.0 / 60
		if _round != game.round_number:
			_round = game.round_number
			if _round > 2 and (person == null or person.age != "10"):
				game.swap()
			if person:
				var head: Array = HEAD[person.age]
				_wait = head[int(game.triple)] * _noise.randf_range(0.4, 1.8)
				if _noise.randf() < head[2] * (2.0 if game.triple else 1.0):
					game.hint()
			else:
				_wait = 1.5
		if _wait <= 0.0:
			_wait = 0.7
			_act(game)
	game.advance(1.0 / 60)


func _act(game: Node) -> void:
	if game.cards.size() == 1:
		game.undo()
		return
	var next: Array = game._step()
	if next.is_empty():
		game.undo()
		return
	if game.first != next[0]:
		game.first = -1
		game.sign = -1
		game.choose(game.cards[next[0]].spot)
	elif game.sign != next[2]:
		game.choose_sign(next[2])
	else:
		game.choose(game.cards[next[1]].spot)


func pose(game: Node) -> void:
	game.round_number = 6
	game._next()
	game.choose(0)
	game.choose_sign(2)


func run(t: RefCounted) -> void:
	# Every deal got its answer in generate.gd. One in five is solved again here
	# and played back sum by sum.
	var began := Time.get_ticks_msec()
	var total := 0
	for kind in ["a", "b", "c", "d", "e"]:
		var all: Array = Game.deals(kind)
		t.check(all.size() >= 30, "enough deals of kind %s: %d" % [kind, all.size()])
		var target := 10 if kind in ["a", "b"] else 24
		var ops: int = {"a": 2, "b": 3}.get(kind, 4)
		for number in range(0, all.size(), 5):
			var deal: Array = all[number]
			total += 1
			var now := deal.map(func(n: int) -> Vector2i: return Vector2i(n, 1))
			while now.size() > 1:
				var next := Logic.step(now, target, ops)
				if next.is_empty():
					break
				now = Logic.merged(now, next[0], next[1], Logic.reckon(now[next[0]], now[next[1]], next[2]))
			if now != [Vector2i(target, 1)]:
				t.check(false, "%s has an answer" % [deal])
	print("      all_four: %d deals checked in %d ms" % [total, Time.get_ticks_msec() - began])

	t.check(Logic.reckon(Vector2i(1, 2), Vector2i(1, 3), Logic.MINUS) == Vector2i(1, 6), "a half less a third is a sixth")
	t.check(Logic.reckon(Vector2i(8, 1), Vector2i(1, 3), Logic.OVER) == Vector2i(24, 1), "eight over a third is 24")
	t.check(Logic.reckon(Vector2i(3, 1), Vector2i(0, 1), Logic.OVER) == Logic.NONE, "nothing is divided by zero")

	var game: Node = t.open("all_four", 1)
	t.check(game.target == 10 and game.signs == 2, "the first deal makes 10 with plus and minus")
	game.choose_sign(0)
	t.check(game.sign == -1, "a sign needs a number first")
	# A wrong way, then hints alone solve it.
	game.choose(0)
	game.choose_sign(1)
	game.choose(1)
	t.check(game.cards.size() == 3 and game.first == 2, "a sum joins two cards, and its result is chosen")
	game.undo()
	t.check(game.cards.size() == 4, "undo brings them back")
	for i in 3:
		game.hint()
		var next: Array = game._shown
		var spots := [game.cards[next[0]].spot, game.cards[next[1]].spot]
		game.hint()
		game.choose(spots[0])
		game.choose_sign(next[2])
		game.choose(spots[1])
	t.check(game.rest > 0.0 and game.score == 1, "three hints solve it for one point, got %d" % game.score)
	game.restart()
	game.swap()
	t.check(game.worth() == 30, "a swapped deal is worth three times as much")
	var before: Array = game.cards.duplicate()
	game.swap()
	t.check(game.cards == before, "only one swap")
	# From every dead end a hint leads back.
	for i in 12:
		game.round_number = i % 10
		game._next()
		while game.cards.size() > 1:
			game.choose(-1)
			game.first = 0
			game.sign = 0
			game.choose(game.cards[1].spot)
			if game.rest > 0.0:
				break
		if game.rest <= 0.0:
			game.hint()
			t.check(not game._shown.is_empty(), "a hint finds a way back")
		game.rest = 0.0
	game.free()
	game = t.play("all_four", 4, 120.0)
	t.check(game.over and game.score == 20 + 8 * 30, "all triples solved is 260, got %d" % game.score)
	game.free()
