extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/screw_loose/logic.gd")

var _wait := 0


## Takes the next screw of an order that works.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 40 == 0 and not game.won:
		for i: int in game.board.answer:
			if not game.state.out >> i & 1:
				game.take(i)
				break
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(23)
	game.refresh()
	for i in 9:
		game.take(game.board.answer[i])
		for k in 130:
			game.advance(1.0 / 60)
	game.take(game.board.answer[9])
	for k in 15:
		game.advance(1.0 / 60)
	game.hud._fx.clear()


func hero(game: Node) -> Vector2:
	return game._rect.get_center() - Vector2(0, 90)


func run(t: RefCounted) -> void:
	var slowest := 0
	var seen := {}
	var levels := range(1, 121) + [121, 180, 181, 1000, 99999]
	for level: int in levels:
		var least := 1 << 40
		for i in 2:
			var began := Time.get_ticks_usec()
			Logic.make(level)
			least = mini(least, Time.get_ticks_usec() - began)
		slowest = maxi(slowest, least)
		var board := Logic.make(level)
		t.check(not board.is_empty(), "board %d is made" % level)
		var asked := Logic.plan(level if level <= 120 else 61 + (level - 121) % 60)
		t.check(board.of.size() == asked[0] and board.boxes.size() * 3 == asked[0], "board %d has its screws" % level)
		t.check(not seen.has(str(board.spots) + str(board.signs)), "board %d is new" % level)
		seen[str(board.spots) + str(board.signs)] = true
		var state := Logic.start(board)
		for i: int in board.answer:
			t.check(Logic.open_screws(board, state.out).has(i) and not Logic.take(board, state, i).is_empty(), "board %d: the kept order works" % level)
		t.check(state.out == (1 << asked[0]) - 1 and state.open == [[-1, 0], [-1, 0]] and state.spare.count(-1) == board.room, "board %d ends with nothing left over" % level)
	print("      screw_loose: a board in %.1f ms at most" % (slowest / 1000.0))
	t.check(slowest < 45000, "no long pause")

	var game: Node = t.open("screw_loose")
	game.refresh()
	for level: int in [1, 4, 30]:
		game.deal(level)
		for i in 9000:
			if not game.won:
				step(game)
		t.check(game.won and game.rating() == 3, "no hints is three stars")
	for i in 400:
		game.advance(t.DT)
	t.check(Save.best("screw_loose") == 30 and game.hud.is_open(), "a solved board is saved")
	t.check(game._shown.out == game.state.out and game._story.is_empty(), "what is shown is what is")
	game.hud._close_panel(true)
	_rules(t, game)
	# Hints lead out of every muddle.
	var rng := RandomNumberGenerator.new()
	for level: int in [7, 26, 60]:
		game.deal(level)
		rng.seed = level
		for i in 60:
			game.take(rng.randi_range(0, game.board.of.size() - 1))
		var longest := 0
		for i in 3000:
			if game.won:
				break
			var began := Time.get_ticks_usec()
			if game._mind.is_empty():
				game.hint()
			game.advance(t.DT)
			longest = maxi(longest, Time.get_ticks_usec() - began)
		t.check(game.won and game.rating() == (3 if game.hinted == 0 else 2 if game.hinted < 3 else 1), "hints finish board %d from a muddle" % level)
		print("      screw_loose: the longest frame of hints on board %d: %.1f ms" % [level, longest / 1000.0])
	game.free()


func _rules(t: RefCounted, game: Node) -> void:
	# A plate in front hides a screw until it is gone.
	game.deal(30)
	var closed := Logic.hidden(game.board, 0)
	t.check(closed != 0, "some screws are hidden")
	for i: int in game.board.of.size():
		if closed >> i & 1:
			t.check(not game.take(i) and game._no_plate > game.board.of[i], "a hidden screw stays, and the plate in front of it says so")
			break
	# One that fits no box goes to the spare row, until that is full.
	var spare := 0
	for go in 30:
		for i in Logic.open_screws(game.board, game.state.out):
			if game.state.open[0][0] != game.board.signs[i] and game.state.open[1][0] != game.board.signs[i]:
				if game.take(i):
					spare += 1
				break
	t.check(spare == game.board.room and not game.state.spare.has(-1), "the spare row fills up")
	while not game._trail.is_empty():
		game.undo()
	t.check(game.state == Logic.start(game.board), "undo takes all back")
	# The last screw lets a plate swing down, and then fall.
	game.deal(1)
	var mine: PackedInt32Array = game.board.own[0]
	game.take(mine[0])
	game.advance(t.DT)
	t.check(game._swings.has(0), "a plate on one screw swings")
	var weight: Vector2 = Logic.pose(game.board, 0, mine[1]) * Logic._middles[game.board.plates[0][0]] - game.board.spots[mine[1]]
	t.check(absf(weight.x) < 0.01 and weight.y > 0.0, "its weight below")
	# A finger, and then keys.
	game.deal(1)
	game.refresh()
	for i: int in game.board.answer.slice(0, 3):
		_touch(game, game._spot(i))
	t.check(game._trail.size() == 3, "a finger takes screws out")
	for i in 40:
		if game.won:
			break
		_press(game, "ui_accept")
		_press(game, ["ui_up", "ui_down", "ui_left", "ui_right"][i % 4])
	t.check(game.won, "keys take out the rest")


func _touch(game: Node, at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = down
		game._unhandled_input(event)


func _press(game: Node, action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	game._unhandled_input(event)
