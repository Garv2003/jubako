extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/take_them_all/logic.gd")
const Search := preload("res://games/take_them_all/search.gd")
const Game := preload("res://games/take_them_all/take_them_all.gd")

var _wait := 0


## Goes the known way.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 45 == 0 and not game.won and game._known.has(game.board):
		var move: Vector2i = game._known[game.board]
		if game.picked != move.x:
			game.pick(move.x)
		else:
			game.take(move.x, move.y)
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(18)
	game.pick(game.path[0].x)
	game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	# The moves, on a board of five.
	var empty := ".".repeat(25)
	for each: Array in [["K", 8, 3], ["Q", 16, 5], ["R", 8, 8], ["B", 8, 4], ["N", 8, 2]]:
		var middle := empty
		middle[12] = each[0]
		t.check(Logic.reach(middle, 5, 12)[1].size() == each[1], "%s from the middle" % each[0])
		var corner := empty
		corner[0] = each[0]
		t.check(Logic.reach(corner, 5, 0)[1].size() == (12 if each[0] == "Q" else each[2]), "%s from the corner" % each[0])
	t.check(Logic.reach("R.N/B".replace("/", "") + "....." , 3, 0)[0] == PackedInt32Array([2, 3]), "a rook takes the first in its way")
	t.check(Logic.reach("R#N" + "......", 3, 0)[0].is_empty(), "nobody slides over a gap")
	t.check(Logic.reach("NRR" + "RRR" + "RRR", 3, 0)[0] == PackedInt32Array([7, 5]), "a knight jumps")

	var count := Game.list().size()
	t.check(count >= 80, "enough boards, %d" % count)
	var known := {}
	var pieces := 0
	for number: int in range(1, count + 1) + [count + 1, count + 50, count + 100, count + 150, count + 200, 5000]:
		var made := Game.table(number)
		if number <= count:
			t.check(not known.has(made[0]), "board %d is new" % number)
			known[made[0]] = true
		var board: String = made[0]
		pieces = maxi(pieces, Logic.count(board))
		t.check(made[2].size() == Logic.count(board) - 1, "board %d: as many moves as needed" % number)
		for move: Vector2i in made[2]:
			t.check(move in Logic.moves(board, made[1]), "board %d: every move of its way takes" % number)
			board = Logic.take(board, move.x, move.y)
		t.check(Logic.count(board) == 1, "board %d can be won" % number)
		t.check((board != board.to_upper()) == (made[0] != made[0].to_upper()), "and the crown stays")
	t.check(pieces >= 8, "it grows to %d pieces" % pieces)

	var game: Node = t.open("take_them_all")
	for number: int in [1, 5, 40, count, count + 3]:
		game.deal(number)
		_hints(t, game)
		t.check(game.won, "hints alone finish board %d" % number)
	for i in 300:
		game.advance(t.DT)
	t.check(Save.best("take_them_all") == count + 3 and game.hud.is_open(), "a finished board is saved")
	game.hud._close_panel(true)
	# After careless moves the hints find a way, or back to one.
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var most := 0
	for number in [9, 30, 61, 78, 88]:
		game.deal(number)
		for i in 3:
			var moves := Logic.moves(game.board, game.side)
			if not moves.is_empty():
				var move: Vector2i = moves[rng.randi_range(0, moves.size() - 1)]
				game.take(move.x, move.y)
		var search := Search.new(game.board, game.side)
		var began := Time.get_ticks_usec()
		search.run(Game.STEPS)
		most = maxi(most, Time.get_ticks_usec() - began)
		_hints(t, game)
		t.check(game.won, "hints lead out of a muddle, board %d" % number)
	print("take_them_all: a frame of thinking takes %.1f ms" % (most / 1000.0))
	t.check(most < 30000, "thinking does not hold up the picture")
	for i in 300:
		game.advance(t.DT)
	game.hud._close_panel(true)

	game.deal(4)
	for i in 600:
		if not game.won:
			step(game)
	t.check(game.won and game.rating() == 3, "three stars without hints")
	for i in 300:
		game.advance(t.DT)
	game.hud._close_panel(true)

	# By touch: tap and tap, or drag.
	game.deal(3)
	game.refresh()
	var move: Vector2i = game.path[0]
	_touch(game, true, game._middle(move.x))
	_touch(game, false, game._middle(move.x))
	t.check(game.picked == move.x, "a tap picks a piece")
	_touch(game, true, game._middle(move.y))
	_touch(game, false, game._middle(move.y))
	t.check(Logic.count(game.board) == 2, "a second tap takes")
	move = game.path[1]
	_touch(game, true, game._middle(move.x))
	var drag := InputEventScreenDrag.new()
	drag.position = game._middle(move.y)
	game._unhandled_input(drag)
	_touch(game, false, game._middle(move.y))
	t.check(game.won, "a drag takes, too")
	for i in 300:
		game.advance(t.DT)
	game.hud._close_panel(true)
	# An empty square is no move.
	game.deal(6)
	game.refresh()
	for i in game.board.length():
		if Logic.is_piece(game.board[i]):
			for to: int in Logic.reach(game.board, game.side, i)[1]:
				t.check(not game.take(i, to), "no move without taking")
	t.check(Logic.count(game.board) == Logic.count(game.start), "all are still there")
	# By keys.
	game.deal(1)
	_press(game, "ui_accept")
	t.check(game.picked == game.path[0].x, "Space picks the piece at the cursor")
	for i in 9:
		if game._cursor == game.path[0].y:
			break
		_press(game, "ui_right")
		if i % 3 == 2:
			_press(game, "ui_down")
	_press(game, "ui_accept")
	t.check(game.won, "and takes")
	game.free()


func _hints(t: RefCounted, game: Node) -> void:
	for i in 4000:
		if game.won:
			return
		if game._search == null:
			game.hint()
		game.advance(t.DT)


func _touch(game: Node, down: bool, at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = down
	event.position = at
	game._unhandled_input(event)


func _press(game: Node, action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	game._unhandled_input(event)
