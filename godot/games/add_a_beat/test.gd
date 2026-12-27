extends RefCounted

const Doodle := preload("res://tests/doodle.gd")
const Watch := preload("res://tests/watch.gd")
const Game := preload("res://games/add_a_beat/add_a_beat.gd")

var bot := new_bot()


## Keeps about seven notes in mind; a mistake gets likelier with each more.
static func new_bot(span := 7.5, pace := 0.5) -> Watch:
	var made := Watch.new()
	made.think = func(game: Node) -> float:
		return 3.0 if game.phase == Game.Phase.LOST else 1.2
	made.act = func(game: Node) -> void:
		var pass_: Control = game.pass_round
		if game.phase == Game.Phase.REPEAT:
			var length: int = game.tune.size()
			var chance := 0.04 / (1.0 + exp(-(length - 3.0))) + 1.0 / (1.0 + exp(-(length - span) * 1.1))
			var wrong: bool = made.rng.randf() < chance / length
			game.press((game.tune[game.at] + (1 if wrong else 0)) % 4)
			made._wait = pace
			made._state = "%s %d" % [false, game.phase]
			made._offered = pass_.choices
		elif game.phase == Game.Phase.ADD:
			game.press(made.rng.randi_range(0, 3))
		elif not pass_.choices.is_empty():
			pass_.pick(pass_.choices.size() - 1)
	return made


func step(game: Node) -> void:
	bot.step(game, 1.0 / 60)
	game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	for count in [3, 4, 7, 10]:
		var one := new_bot()
		var game: Node = one.match_of(t, "add_a_beat", count, count)
		t.check(game.turns.max() - game.turns.min() <= 1, "all have as many turns, out or not: %s" % [game.turns])
		t.check(game.alive().size() == 1, "one is left")
		print("  add_a_beat: %2d people %3.0f s, %d hand-overs, longest %d" % [count, one.time, one.covers, game.longest.size()])
		game.free()

	var game: Node = t.open("add_a_beat", 1)
	var pass_: Control = game.pass_round
	pass_.people = 3
	pass_.start()
	game.starter = 0
	pass_._open()
	_wait(game, 0.1)
	game.press(2)
	t.check(game.tune.is_empty(), "a stray tap right after the cover adds nothing")
	_wait(game, 0.3)
	game.press(2)
	game.press(1)
	t.check(game.tune == ([2] as Array[int]) and game.phase == Game.Phase.ADDED, "one note only")
	_wait(game, 1.0)
	t.check(pass_.covering and game.player() == 1, "then the next one")
	pass_._open()
	_wait(game, 90.0)
	t.check(game.phase == Game.Phase.REPEAT, "a slow tapper has all the time")
	game.press(2)
	game.press(2)
	t.check(game.tune.size() == 1 and game.phase == Game.Phase.ADD, "one shaky finger is one tap")
	game.press(3)
	t.check(game.tune == ([2, 3] as Array[int]), "a hasty tapper is not held up")
	_wait(game, 1.0)
	pass_._open()
	_wait(game, 0.3)
	game._hear()
	t.check(game.phase == Game.Phase.PLAY and game.plays[2] == 0, "it plays the tune once")
	game.press(2)
	t.check(game.at == 0, "no taps while it plays")
	_wait(game, 3.0)
	game.press(2)
	_wait(game, 0.1)
	game.press(0)
	t.check(game.lives[2] == 2 and game.phase == Game.Phase.WRONG, "a mistake costs a life")
	_wait(game, 3.0)
	t.check(game.tune == ([2] as Array[int]) and game.phase == Game.Phase.LOST, "and cuts the tune")
	game._stop()
	t.check(game.phase == Game.Phase.SONG, "at the end of a lap it can stop at once")
	game.free()

	# Fast and slow notes, two of the same: only the order counts.
	game = t.open("add_a_beat", 1)
	game.pass_round.start()
	game.pass_round._open()
	game.tune.assign([1, 1, 0, 1])
	game._repeat()
	_wait(game, 0.3)
	for pad in [1, 1, 0, 1]:
		game.press(pad)
		_wait(game, 0.1 if pad == 1 else 9.0)
	t.check(game.phase == Game.Phase.ADD, "order, not rhythm")
	game.free()

	# Whoever sits where wins as often.
	var wins := [0, 0, 0, 0]
	for number in 20:
		var one := new_bot()
		game = t.open("add_a_beat", number)
		game.pass_round.people = 4
		one.people = 4
		one.rng.seed = number
		game.pass_round.start()
		game.starter = 0
		game.pass_round.hand(0)
		while not game.hud.is_open() and one.time < 2000.0:
			if game.pass_round.covering:
				game.pass_round._open()
			one._wait = minf(one._wait, 0.3)
			one.step(game, 0.1)
			game.advance(0.1)
		wins[game.lives.find(game.lives.max())] += 1
		game.free()
	print("  add_a_beat: wins by seat of 20: %s" % [wins])
	t.check(wins.max() <= 14, "no seat wins nearly always")


func _wait(game: Node, seconds: float) -> void:
	for frame in int(seconds * 60):
		game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.pass_round.start()
	game.pass_round._open()
	var layer := CanvasLayer.new()
	layer.layer = 90
	game.add_child(layer)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.size = game.get_viewport().get_visible_rect().size
	layer.add_child(back)
	var node := Node2D.new()
	Game.Shapes.prepare(node)
	layer.add_child(node)
	var room: Rect2 = game.hud.area()
	var side := minf(room.size.x, room.size.y)
	node.draw.connect(func() -> void:
		for pad in 4:
			var at: Vector2 = room.get_center() + Game.WAYS[pad] * side * 0.32
			var on := pad == 1
			Game.Shapes.tile(node, at, side * 0.34, 0.2, Doodle.Ui.ACCENT if on else Color.WHITE)
			if not on:
				Game.Shapes.tile(node, at, side * 0.29, 0.17, Color.BLACK)
			Game.Signs.draw(node, Game.SIGN[pad], at, side * 0.09, Color.BLACK if on else Color.WHITE))
