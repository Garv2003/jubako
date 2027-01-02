extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/down_the_hole/logic.gd")

var _wait := 0


## Does what a hint would do next, without asking for one.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 24 == 0 and not game.won and game._ways.all(func(way: Array) -> bool: return way.is_empty()):
		if not game._mind.is_empty():
			pass
		elif game._hint.is_empty():
			game.hint()
			game.hinted -= 1
		else:
			game.hint()
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(25)
	game.refresh()
	for i in 60 * 60:
		step(game)
		if game._there.count(-1) > 24 and game._falls.size() > 0 and game._falls[0][3] > 0.1 and game._falls[0][3] < 0.2:
			break
	game._hint = []
	game.hud.show_hint("", 0.0)
	game.hud._fx.clear()


func hero(game: Node) -> Vector2:
	return game._rect.position + Vector2(3.0, 2.7) * game._cell


func run(t: RefCounted) -> void:
	var count := Logic.list().size()
	t.check(count >= 100, "enough squares, %d" % count)
	var seen := {}
	var parks := {}
	for level: int in range(1, count + 1) + [count + 1, count + 61, count * 2, 5000]:
		var board := Logic.make(level)
		var key := str(board.crowd, board.holes)
		t.check(not seen.has(key), "square %d is new" % level)
		seen[key] = true
		t.check(level > count or Logic.write(board) == Logic.list()[level - 1], "a square reads as it was written")
		var state := Logic.start(board)
		for h: int in board.holes.size():
			t.check(state.left[h] > 0, "every hole has people")
			t.check(Logic.stopped(board, state, h, board.holes[h][1]) == Logic.NONE, "a hole lies on free slabs")
			for other in h:
				t.check(board.holes[h][0] != board.holes[other][0], "every hole has a sign of its own")
		for sign: int in board.crowd:
			t.check(sign == -1 or board.holes.any(func(hole: Array) -> bool: return hole[0] == sign), "everybody has a hole")
		if level <= count or level == 5000:
			var mind := Logic.solve(board, state)
			t.check(mind.parks >= 0, "square %d can be solved" % level)
			if level <= count:
				parks[mind.parks] = parks.get(mind.parks, 0) + 1
			t.check(level > 5 or mind.parks == 0, "no hole has to be parked at first")
	print("      down_the_hole: squares by holes that have to be parked: ", parks)

	# Played out by the moves of the game, so the search and the rules agree.
	var game: Node = t.open("down_the_hole")
	for level: int in [1, 2, 3, 4, 5, 6, 9, 18, 26, 37, 54, 72, 84, 101, count]:
		game.deal(level)
		var bot := new()
		for i in 9000:
			if not game.won:
				bot.step(game)
		t.check(game.won and game.rating() == 3, "square %d is solved in play" % level)
	for i in 400:
		game.advance(t.DT)
	t.check(Save.best("down_the_hole") == count and game.hud.is_open(), "a solved square is saved")
	t.check(game._there == game.state.crowd and game._seen_at.count(null) == game._seen_at.size(), "what is shown is what is")
	game.hud._close_panel(true)
	_rules(t, game)
	game.free()


func _rules(t: RefCounted, game: Node) -> void:
	# a hole for a, then b, a hedge: the second waits for the first.
	game.deal(1)
	game.board = Logic.read("5x1 .ab.. a0011 b3011")
	game.state = Logic.start(game.board)
	game._still()
	game._seen_room = Rect2()
	game.refresh()
	t.check(Logic.stopped(game.board, game.state, 1, Vector2i(1, 0)) == 2, "other people stop a hole")
	t.check(Logic.stopped(game.board, game.state, 0, Vector2i(-1, 0)) == 0, "the edge does too")
	# A finger drags the first hole over its person, who falls. It is full and closes.
	_touch(game, game._centre(0, Vector2(0, 0)), true)
	_drag(game, game._centre(0, Vector2(3, 0)))
	t.check(game.state.at[0] == Logic.GONE and game.state.crowd[1] == -1 and game.state.at[1] == Vector2i(3, 0), "a full hole closes")
	_touch(game, game._centre(0, Vector2(3, 0)), false)
	t.check(game._trail.size() == 1, "a drag is one move")
	game.undo()
	t.check(game.state == Logic.start(game.board), "undo brings all back")
	# The same with keys.
	_press(game, "ui_right")
	t.check(game.state.at[0] == Logic.GONE and game._pick == 1, "a key slides a hole, and then the next has its turn")
	_press(game, "ui_left")
	t.check(game.won, "the last one goes in")
	# A hole of two by two takes all it covers.
	var board := Logic.read("4x2 ..aa..aa a0022")
	var state := Logic.start(board)
	t.check(Logic.slide(board, state, 0, Vector2i(1, 0)).size() == 2 and state.left[0] == 2, "a big hole takes two at once")


func _touch(game: Node, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = down
	game._unhandled_input(event)


func _drag(game: Node, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = to
	game._unhandled_input(event)


func _press(game: Node, action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	game._unhandled_input(event)
