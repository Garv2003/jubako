extends RefCounted

const Save := preload("res://shared/save.gd")
const Counter := preload("res://games/merge_orders/counter.gd")

var _wait := 0
var pace := 16


## Does what a hint would point at.
func step(game: Node) -> void:
	_wait += 1
	if _wait % pace == 0 and not game._busy():
		act(game)
	game.advance(1.0 / 60)


func act(game: Node) -> void:
	var next: Array = game.best()
	match next[0]:
		"serve":
			game.serve(next[1])
		"join":
			game.move(next[1], next[2])
		"give":
			game.give()


func pose(game: Node) -> void:
	game.rng.seed = 12
	game.restart()
	game.refresh()
	# A counter in the middle of the evening.
	game.state.served = 22
	game.state.score = 1240
	for seat in 3:
		game.state.guests[seat] = {}
	for seat in 3:
		game.state.guests[seat] = Counter.guest(game.state, game.rng)
	game.hud.message.text = "1240"
	game.state.cells.fill(Counter.FREE)
	var some := [4, 10, 18, 25, 2, 8, 15, 22, 9, 24, 3, 11, 20, 23, 12, 5]
	for i in some.size():
		game.state.cells[[0, 1, 2, 3, 5, 6, 8, 9, 10, 11, 13, 15, 18, 19, 21, 23][i]] = some[i]
	game.state.cells[20] = game.state.cells[8]
	game._made = PackedInt32Array([5, 6, 4, 4])
	for i in 60:
		game.advance(1.0 / 60)
	game._pick = 20
	game._drag = true
	game._from = Vector2.ZERO
	game._at = game._middle(20).lerp(game._middle(8), 0.5) + Vector2(0, 30)
	game._see(game.state.cells[20])


func run(t: RefCounted) -> void:
	t.check(Counter.CHAINS * Counter.STEPS < Counter.WIDE * Counter.HIGH, "a full counter always holds two alike")
	var game: Node = t.open("merge_orders")
	# Long runs by somebody who follows the hints.
	var taps: Array = []
	var fullest := 0
	var slowest := 0
	for go in 4:
		game.rng.seed = go + 1
		game.restart()
		game.refresh()
		var steps := 0
		var at := 0
		for i in 6000:
			if game.state.served >= 40:
				break
			var served: int = game.state.served
			var began := Time.get_ticks_usec()
			act(game)
			slowest = maxi(slowest, Time.get_ticks_usec() - began)
			steps += 1
			fullest = maxi(fullest, 30 - game.state.cells.count(Counter.FREE))
			for k in 3:
				game.advance(0.3)
			if game.state.served > served and served % 10 == 9:
				taps.append((steps - at) / 10.0)
				at = steps
		t.check(game.state.served >= 40, "go %d serves forty guests" % go)
		for guest: Dictionary in game.state.guests:
			t.check(guest.wants.size() in [1, 2], "each guest wants one or two things")
	var mean := [0.0, 0.0, 0.0, 0.0]
	for i in taps.size():
		mean[i % 4] += taps[i] / (taps.size() / 4)
	print("      merge_orders: moves for a guest, by ten guests: %s, at most %d of 30 places taken, %.1f ms a move" % [mean.map(func(v: float) -> String: return "%.0f" % v), fullest, slowest / 1000.0])
	t.check(mean[0] < 15.0 and mean.max() < 45.0, "a guest never takes too long")
	game._store()
	t.check(Save.best("merge_orders") == game.state.score or Save.best("merge_orders") > 1000, "the best is kept")

	# Somebody who joins nothing until all is full, over and over.
	game.restart()
	for i in 4000:
		if Counter.place(game.state.cells) != Counter.FREE:
			t.check(game.give(), "the crate gives while there is room")
		else:
			var two := Counter.pair(game.state)
			t.check(two.size() == 2, "a full counter has a pair")
			t.check(not game.give(), "and the crate waits")
			game.move(two[0], two[1])
		game.advance(0.3)

	game.rng.seed = 5
	game.restart()
	var start := var_to_str(game.state)
	game.give()
	var first := var_to_str(game.state)
	game.undo()
	t.check(var_to_str(game.state) == start, "undo takes a thing back")
	game.give()
	t.check(var_to_str(game.state) == first, "and the crate gives the same again")
	game.undo()
	game.move(8, 15)
	t.check(game.state.cells[15] == 1 and game.state.cells[8] == Counter.FREE, "two alike make the next")
	game.move(15, 9)
	t.check(game.state.cells[9] == 1 and game.state.cells[15] == 7, "others change places")
	game.state.cells[0] = 6
	game.state.cells[1] = 6
	game.move(0, 1)
	t.check(game.state.cells[1] == Counter.FREE and game.state.score == Counter.PAIR_OF_LAST, "two of the last are sold")
	game.undo()
	t.check(game.state.score == 0, "undo takes the points back")
	_hands(t, game)
	game.free()


func _hands(t: RefCounted, game: Node) -> void:
	game.rng.seed = 7
	game.restart()
	game.refresh()
	_drag_to(game, game._middle(8), game._middle(15))
	t.check(game.state.cells[15] == 1, "a drag joins")
	for at: int in [9, 19]:
		_touch(game, game._middle(at), true)
		_touch(game, game._middle(at), false)
	t.check(game.state.cells[19] == 8, "two taps do too")
	_touch(game, game._crate_at(), true)
	_touch(game, game._crate_at(), false)
	t.check(game.state.cells[24] != Counter.FREE, "a tap on the crate")
	game.state.cells[0] = game.state.guests[1].wants[0]
	_drag_to(game, game._middle(0), game._seat(1).get_center())
	t.check(game.state.served == 1 and game.state.score > 0, "a drag serves a guest")
	game.advance(1.0)
	game.state.cells[0] = game.state.guests[2].wants[0]
	game._cursor = 4
	_press(game, "ui_up")
	t.check(game._cursor == game.SEAT + 2, "the cursor reaches the guests")
	_press(game, "ui_accept")
	t.check(game.state.served == 2, "and a key serves")
	game._cursor = 24
	_press(game, "ui_down")
	var had: int = game.state.cells.count(Counter.FREE)
	_press(game, "ui_accept")
	t.check(game.state.cells.count(Counter.FREE) == had - 1, "and opens the crate")


func _drag_to(game: Node, from: Vector2, to: Vector2) -> void:
	_touch(game, from, true)
	for i in 6:
		var drag := InputEventScreenDrag.new()
		drag.position = from.lerp(to, (i + 1) / 6.0)
		game._unhandled_input(drag)
	_touch(game, to, false)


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
