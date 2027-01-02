extends RefCounted

const Save := preload("res://shared/save.gd")
const Weave := preload("res://games/yarn_ends/weave.gd")

var _wait := 0


## Pulls what a hint would pull.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 50 == 20 and not game.won:
		var way := Weave.way_out(game.made, game.state)
		if way.is_empty():
			game.undo()
		else:
			game.pull(way[0])
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(6)
	game.refresh()
	for i in 360:
		step(game)
	while game._acts.is_empty() or game._acts[0][1] < 9.0:
		step(game)


func run(t: RefCounted) -> void:
	var slowest := 0
	var wins := {}
	var neat := {}  # of somebody who first feeds the open spools
	var rng := RandomNumberGenerator.new()
	for level: int in range(1, 61) + [200, 501, 999, 5000, 99999]:
		var least := 1 << 40
		for i in 2:
			var began := Time.get_ticks_usec()
			Weave.make(level)
			least = mini(least, Time.get_ticks_usec() - began)
		slowest = maxi(slowest, least)
		var made := Weave.make(level)
		t.check(made.hash() == Weave.make(level).hash(), "picture %d is the same again" % level)
		var count: int = made.paths.size()
		t.check(count == Weave.plan(level).threads and count % 3 == 0 and made.queue.size() * 3 == count, "picture %d has its threads: %d" % [level, count])
		for kind in Weave.KINDS:
			t.check(made.kinds.count(kind) == made.queue.count(kind) * 3, "picture %d: three for every spool" % level)
		for path: PackedInt32Array in made.paths:
			t.check(path.size() >= 3, "no thread is tiny")
			for i in path.size() - 1:
				t.check(Weave._touch(path[i], path[i + 1]) and not path.slice(i + 1).has(path[i]), "picture %d: a thread is one line" % level)
		# The answer works, step by step.
		var state := Weave.begin(made)
		for thread: int in made.answer:
			t.check(Weave.can_pull(made, state, thread), "picture %d: the answer works" % level)
			Weave.pull(made, state, thread)
		t.check(state.gone.size() == count and state.waiting.is_empty() and state.slots.count(-1) == state.slots.size(), "picture %d comes off whole" % level)
		if level <= 60:
			var band := (level - 1) / 10
			for go in 6:
				rng.seed = level * 100 + go
				wins[band] = wins.get(band, 0) + int(_blind(made, rng))
				neat[band] = neat.get(band, 0) + int(_blind(made, rng, true))
	print("      yarn_ends: a picture in %.1f ms at most, wins of somebody who pulls anything free, by ten pictures: %s %%, and who feeds open spools first: %s %%" % [slowest / 1000.0, wins.values().map(func(n: int) -> int: return n * 100 / 60), neat.values().map(func(n: int) -> int: return n * 100 / 60)])
	t.check(slowest < 30000, "no long pause")
	t.check(wins[5] < 30, "later pictures need thought")

	var game: Node = t.open("yarn_ends")
	var bot := new()
	for level in range(1, 13):
		game.deal(level)
		for i in 60 * 60:
			if game.hud.is_open():
				break
			bot.step(game)
		t.check(game.won and game.hud.is_open(), "picture %d is wound up in play" % level)
		t.check(game._kit.stars == 3, "with three stars")
		for i in game.made.queue.size():
			t.check(absf(game._wound[i] - 3.0) < 0.01, "every spool is seen full")
		game.hud._close_panel(true)
	t.check(Save.best("yarn_ends") == 12, "a picture is saved")

	# Hints lead out of every muddle, and never think for long.
	var longest := 0
	for level in range(3, 50, 4):
		game.deal(level)
		rng.seed = level
		for i in 8:
			game.pull(rng.randi_range(0, game.made.paths.size() - 1))
		for i in 80:
			if game.won:
				break
			var began := Time.get_ticks_usec()
			game.hint()
			longest = maxi(longest, Time.get_ticks_usec() - began)
			for k in 12:
				game.advance(t.DT)
		t.check(game.won, "hints finish picture %d" % level)
	print("      yarn_ends: a hint takes %.1f ms at most" % (longest / 1000.0))

	game.deal(2)
	var start: String = var_to_str(game.state)
	var under := -1
	for i in game.made.paths.size():
		if not Weave.is_free(game.made, game.state.gone, i):
			under = i
	t.check(under >= 0 and not game.pull(under), "a thread under another stays")
	t.check(game.pull(Weave.way_out(game.made, game.state)[0]), "one on top comes")
	game.undo()
	t.check(var_to_str(game.state) == start and game._acts.is_empty(), "undo puts it back")
	_hands(t, game)
	game.free()


func _hands(t: RefCounted, game: Node) -> void:
	game.deal(1)
	game.refresh()
	for i in 30:
		game.advance(t.DT)
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = game.show_how()[0]
		event.pressed = down
		game._unhandled_input(event)
	t.check(game.state.gone.size() == 1, "a tap pulls")
	for i in 20:
		var event := InputEventAction.new()
		event.action = "ui_right" if i % 2 else "ui_accept"
		event.pressed = true
		game._unhandled_input(event)
		if i % 2 == 0:
			for k in 20:
				game.advance(t.DT)
	t.check(game.state.gone.size() > 3, "keys pull")


## Pulls anything that is free until all is gone or nothing fits.
func _blind(made: Dictionary, rng: RandomNumberGenerator, tidy := false) -> bool:
	var state := Weave.begin(made)
	while state.gone.size() < made.paths.size():
		var free := []
		for i in made.paths.size():
			if Weave.can_pull(made, state, i):
				free.append(i)
		if free.is_empty():
			return false
		if tidy:
			var fits := free.filter(func(i: int) -> bool: return Weave.spool_for(made, state, made.kinds[i]) >= 0)
			free = free if fits.is_empty() else fits
		Weave.pull(made, state, free[rng.randi() % free.size()])
	return true
