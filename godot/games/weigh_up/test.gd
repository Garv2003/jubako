extends RefCounted

const Game := preload("res://games/weigh_up/weigh_up.gd")
const Logic := preload("res://games/weigh_up/logic.gd")

var _wait := 0


## Gives a shape its number every second, or weighs coins as well as can be.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 60 == 0 and not game.won:
		if game.coins:
			_coin_step(game)
		elif 0 in game.guess:
			game.choose(game.guess.find(0))
			game.put(game.weights[game.pick])
		else:
			game.done()
	game.advance(1.0 / 60)


func _coin_step(game: Node) -> void:
	var open: Array = Logic.suspects(game.doubts)
	if open.size() == 1:
		if not game.naming:
			game.done()
		game.tap_coin(open[0])
		return
	var plan := Logic.best(game.doubts, game.count)
	game.left.assign(plan[0])
	game.right.assign(plan[1])
	game.weigh()


func pose(game: Node) -> void:
	game.deal(8)
	game.put(game.weights[0])


func run(t: RefCounted) -> void:
	var slow := 0
	var most := 0
	for level in range(1, 201):
		if Logic.is_coins(level):
			continue
		var began := Time.get_ticks_usec()
		var made := Logic.make(level)
		slow = maxi(slow, Time.get_ticks_usec() - began)
		t.check(not made.is_empty(), "level %d can be made" % level)
		if made.is_empty():
			continue
		most = maxi(most, made.tries)
		for scale: Array in made.scales:
			t.check(Logic.tilt(scale, made.weights) == 0, "level %d stands level" % level)
			for side in 2:
				var things := int(scale[side + 2] > 0)
				for i: int in scale[side]:
					things += i
				t.check(things >= 1 and things <= 4, "level %d fits its pans" % level)
			for i: int in made.weights.size():
				t.check(scale[0][i] == 0 or scale[1][i] == 0, "level %d has no shape on both sides" % level)
		if level % 3 == 1 or level < 20:
			t.check(_solutions(made, 0, made.weights.duplicate()) == 1, "level %d has one answer" % level)
	print("      slowest level %.1f ms, %d tries" % [slow / 1000.0, most])
	_check_coins(t)
	_check_play(t)


## Every set of weights that would keep all scales level, by plain counting.
func _solutions(made: Dictionary, at: int, guess: Array[int]) -> int:
	if at == guess.size():
		return 1
	var sum := 0
	for weight in range(1, Logic.MOST + 1):
		guess[at] = weight
		var fits := true
		for scale: Array in made.scales:
			var known := true
			for i in range(at + 1, guess.size()):
				known = known and scale[0][i] + scale[1][i] == 0
			if known and Logic.tilt(scale, guess) != 0:
				fits = false
				break
		if fits:
			sum += _solutions(made, at + 1, guess)
	return sum


func _check_coins(t: RefCounted) -> void:
	for rule: Array in Logic.COINS:
		var need := _need(Logic.doubts(rule[0], rule[2]), rule[0], 0)
		t.check(need <= rule[1], "%d coins need %d weighings, %d allowed" % [rule[0], need, rule[1]])


## Weighings a clever player needs at worst.
func _need(all: Array, count: int, deep: int) -> int:
	if Logic.suspects(all).size() <= 1:
		return 0
	if deep > 5:
		return 99
	var plan := Logic.best(all, count)
	var worst := 0
	for part: Array in Logic.split(all, plan[0], plan[1]):
		worst = maxi(worst, _need(part, count, deep + 1))
	return worst + 1


func _check_play(t: RefCounted) -> void:
	var game: Node = t.open("weigh_up")
	for level in [1, 7, 23, 27, 41, 91]:
		game.deal(level)
		game.refresh()
		t.check(game._scale(0).size.y >= 230.0, "scales stay large at level %d" % level)
		for i in 10:
			game.hint()
		t.check(game.won and game.stars() == 1, "hints solve level %d" % level)
	game.deal(6)
	game.done()
	t.check(game.wrong == 0, "trying without numbers costs nothing")
	for i: int in game.weights.size():
		game.choose(i)
		game.put(game.weights[i] % 12 + 1)
	game.done()
	t.check(game.wrong == 1 and 1.0 in game._aims.map(absf), "wrong numbers tip a scale")
	game.choose(0)
	game.weigh()
	t.check(game.spare == 1 and game.told[0].begins_with("under") or game.weights[0] == 12, "a weighing tells more or less")
	for i: int in game.weights.size():
		game.choose(i)
		game.put(game.weights[i])
	game.done()
	t.check(game.won and game.stars() == 2 and not game.bonus(), "right numbers win")
	game.deal(10)
	t.check(game.coins and game.count == 3, "level 10 hides a coin")
	game.weigh()
	t.check(game.used == 0, "empty pans are not weighed")
	game.done()
	game.tap_coin(0)
	t.check(not game.won and game.wrong == 0, "a guess is no proof, and costs nothing")
	game.tap_coin(0)
	game.tap_coin(1)
	game.tap_coin(1)
	t.check(game.left == [0] and game.right == [1], "coins go left, then right")
	game.weigh()
	var open: Array = Logic.suspects(game.doubts)
	t.check(open.size() == 1, "one weighing is enough for three")
	game.done()
	game.tap_coin((open[0] + 1) % 3)
	t.check(game.wrong == 1, "naming a good coin costs a star")
	game.done()
	game.tap_coin(open[0])
	t.check(game.won, "the false coin is found")
	game.deal(65)
	for i in 30:
		if not game.won:
			game.hint()
			if game.left.size() > 0 and not game.naming:
				game.weigh()
			if game.naming:
				game.tap_coin(game._coin)
	t.check(game.won, "hints find a coin too")
	game.free()
	game = t.play("weigh_up", 1, 40.0)
	t.check(game.hud.is_open() and game.stars() == 3 and game.bonus(), "a clean level earns every star")
	game.free()
