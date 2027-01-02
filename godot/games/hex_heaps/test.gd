extends RefCounted

const Logic := preload("res://games/hex_heaps/logic.gd")

var _wait := 0


## Lays the best heap of one step ahead.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 30 == 0 and not game.over and game._story.is_empty():
		var next := Logic.best(game.heaps, game.offer)
		game.lay(next[0], next[1])
	game.advance(1.0 / 60)


## A board half full, with tiles in the air.
func pose(game: Node) -> void:
	game.rng.seed = 12
	game.restart()
	game.refresh()
	for i in 60 * 200:
		step(game)
		var flow: bool = not game._story.is_empty() and game._story[0][0] == Logic.FLOW and game._story[0][3] > 3
		if game.laid > 24 and flow and game._clock > 0.24 and game._seen.count(PackedInt32Array()) < 11:
			game.hud._fx.clear()
			return


func hero(game: Node) -> Vector2:
	return game._centre - Vector2(0, 130)


func run(t: RefCounted) -> void:
	_logic(t)
	var rng := RandomNumberGenerator.new()
	var careful := []
	var careless := []
	for go in 8:
		rng.seed = go
		careful.append(_play(t, rng, 1.0, 260)[0])
	for go in 30:
		rng.seed = 100 + go
		careless.append(_play(t, rng, 0.0, 400)[1])
	careful.sort()
	careless.sort()
	print("      hex_heaps: points after 260 heaps with care %d to %d; without, the board is full after %d to %d heaps" % [careful[0], careful[-1], careless[0], careless[-1]])
	t.check(careful[4] > 700, "care pays")
	t.check(careless[0] >= 25, "nobody is out at once")
	t.check(careless[15] < 200, "a careless player loses")
	_game(t)


func _logic(t: RefCounted) -> void:
	t.check(Logic.cells.size() == 19 and Logic.near[9].size() == 6, "19 places, six round the middle")
	var heaps := Logic.bare()
	var beside: int = Logic.near[9][0]
	heaps[beside] = PackedInt32Array([1, 0, 0, 0, 0])
	heaps[9] = PackedInt32Array([0, 0, 0])
	var story := Logic.settle(heaps, 9)
	t.check(story == [[Logic.FLOW, beside, 9, 4, 0]] and heaps[9].size() == 7 and heaps[beside] == PackedInt32Array([1]), "like tops flow to the heap of one sign")
	heaps[9].append_array([0, 0])
	heaps[beside] = PackedInt32Array([2, 0])
	story = Logic.settle(heaps, beside)
	t.check(story[-1][0] == Logic.GO and story[-1][2] == 10 and heaps[9].is_empty(), "ten alike go")
	t.check(heaps[beside] == PackedInt32Array([2]), "what lay below stays")
	# Nothing is lost or made on the way, and no like tops stay side by side.
	var rng := RandomNumberGenerator.new()
	for go in 60:
		rng.seed = go
		heaps = Logic.bare()
		for lay in 19:
			var at := rng.randi_range(0, 18)
			if heaps[at].is_empty():
				heaps[at] = Logic.deal(heaps, go * 20, rng)[0]
				var before := _count(heaps)
				for event: Array in Logic.settle(heaps, at):
					if event[0] == Logic.GO:
						before -= event[2]
						t.check(event[2] >= 10, "only ten or more go")
				t.check(_count(heaps) == before, "no tile gets lost")
				for one in 19:
					for other in Logic.near[one]:
						t.check(heaps[one].is_empty() or Logic.top(heaps[one]) != Logic.top(heaps[other]), "like tops never stay apart")


func _count(heaps: Array) -> int:
	return heaps.reduce(func(sum: int, heap: PackedInt32Array) -> int: return sum + heap.size(), 0)


## Plays by the rules alone. Returns points and heaps laid.
func _play(_t: RefCounted, rng: RandomNumberGenerator, care: float, most: int) -> Array:
	var heaps := Logic.bare()
	var score := 0
	var laid := 0
	while laid < most:
		var offer := Logic.deal(heaps, score, rng)
		for i in 3:
			if Logic.full(heaps):
				return [score, laid]
			var next := Logic.best(heaps, offer) if care > 0.0 else []
			if next.is_empty():
				var free := range(19).filter(func(at: int) -> bool: return heaps[at].is_empty())
				next = [i, free[rng.randi_range(0, free.size() - 1)]]
			heaps[next[1]] = offer[next[0]]
			offer[next[0]] = PackedInt32Array()
			laid += 1
			var combo := 0
			for event: Array in Logic.settle(heaps, next[1]):
				if event[0] == Logic.GO:
					combo += 1
					score += event[2] * combo
	return [score, laid]


func _game(t: RefCounted) -> void:
	var game: Node = t.open("hex_heaps", 3)
	game.refresh()
	for i in 60 * 40:
		step(game)
		if game._story.is_empty():
			t.check(game._seen == game.heaps and game._shown_score == game.score, "what is shown is what is")
	t.check(game.score > 30 and game.hud.message.text == str(game.score), "points are shown")
	# Undo brings back the board, the heaps and what comes next.
	game.restart()
	var before := [game.heaps.duplicate(true), game.offer.duplicate(true), game.rng.state]
	game.hint()
	game.hint()
	t.check(game.laid == 1, "a hint asked twice lays a heap")
	game.undo()
	t.check([game.heaps, game.offer, game.rng.state] == before, "undo takes it back")
	# A finger drags a heap.
	var next := Logic.best(game.heaps, game.offer)
	var to: Vector2 = game._middle(next[1]) + Vector2(0, game.LIFT)
	_touch(game, game._slot_middle(next[0]), true)
	for i in 6:
		var move := InputEventScreenDrag.new()
		move.position = game._slot_middle(next[0]).lerp(to, (i + 1) / 6.0)
		game._unhandled_input(move)
	t.check(game._target() == next[1], "a dragged heap finds the place above the finger")
	_touch(game, to, false)
	t.check(game.laid == 1, "and lies there")
	# Two taps do the same, and so do the keys.
	game.restart()
	next = Logic.best(game.heaps, game.offer)
	for at: Vector2 in [game._slot_middle(next[0]), game._middle(next[1])]:
		_touch(game, at, true)
		_touch(game, at, false)
	t.check(game.laid == 1, "tap a heap, tap a place")
	_press(game, "ui_right")
	_press(game, "ui_accept")
	for way in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_left"]:
		if game.heaps[game._cursor].is_empty():
			break
		_press(game, way)
	_press(game, "ui_accept")
	t.check(game.laid == 2, "keys lay a heap")
	# A full board ends the game.
	while not game.over:
		game.lay(range(3).filter(func(i: int) -> bool: return not game.offer[i].is_empty())[0], game.heaps.find(PackedInt32Array()))
	for i in 900:
		game.advance(t.DT)
	t.check(game.hud.is_open(), "a full board ends it")
	game.free()


func _touch(game: Node, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = down
	game._unhandled_input(event)


func _press(game: Node, action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	game._unhandled_input(event)
