extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/spot_rules/logic.gd")
const Game := preload("res://games/spot_rules/spot_rules.gd")

var _wait := 0


## Turns and lays one domino after another, as the answer has them.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 14 == 0 and not game.won:
		for i: int in game.spots.size():
			if game.spots[i] != game.board.answer[i]:
				if game.spots[i].y != game.board.answer[i].y and game.spots[i].x < 0:
					game.turn(i)
				else:
					game.put(i, game.board.answer[i])
				break
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(16)
	while game.spots[3].x < 0:
		step(game)
	for i in 40:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	var seen := {}
	var kinds := {}
	var slowest := 0
	for number in range(1, 301) + [5000, 123456]:
		var board := {}
		# The best of three, as other programs may get in between.
		var took := 1 << 40
		for go in 3:
			if took > 20000:
				var began := Time.get_ticks_usec()
				board = Logic.deal(number)
				took = mini(took, Time.get_ticks_usec() - began)
		slowest = maxi(slowest, took)
		t.check(not seen.has(str(board)), "board %d is new" % number)
		seen[str(board)] = true
		var values := Logic.values_of(board, board.answer)
		var tiles := {}
		for tile: Vector2i in board.tiles:
			tiles[Vector2i(mini(tile.x, tile.y), maxi(tile.x, tile.y))] = true
		t.check(tiles.size() == board.tiles.size(), "no domino comes twice")
		var ground := 0
		var areas := Logic.areas(board)
		for area in areas.size():
			ground += areas[area].size()
			kinds[board.rules[area].x] = true
			t.check(_joined(board, areas[area]), "an area hangs together")
			t.check(Logic.judge(board.rules[area], areas[area], values) == 1, "board %d can be solved" % number)
		t.check(ground == board.tiles.size() * 2 and values.count(-1) == values.size() - ground, "dominoes fill the ground")
		if number < 5:
			for rule: Vector2i in board.rules:
				t.check(rule.x not in [Logic.MORE, Logic.LESS], "no more or less at the start")
	t.check(kinds.size() == 6, "all rules come up")
	t.check(slowest < 30000, "a deal takes %d us" % slowest)
	t.check(Logic.deal(1).tiles.size() == 3 and Logic.deal(99).tiles.size() == 12, "from three to twelve dominoes")

	var three := PackedInt32Array([0, 1, 2])
	for row: Array in [[Logic.SUM, 9, [3, 3, 3], 1], [Logic.SUM, 9, [3, 3, -1], 0], [Logic.SUM, 9, [5, 5, -1], -1], [Logic.SUM, 9, [1, 1, -1], -1],
			[Logic.ALIKE, 0, [2, -1, 2], 0], [Logic.ALIKE, 0, [0, 0, 0], 1], [Logic.ALIKE, 0, [2, -1, 3], -1],
			[Logic.DIFFER, 0, [1, 2, 3], 1], [Logic.DIFFER, 0, [1, -1, 1], -1], [Logic.MORE, 5, [1, 2, 2], -1], [Logic.MORE, 5, [1, 2, 3], 1],
			[Logic.MORE, 9, [1, 2, -1], -1], [Logic.LESS, 5, [1, 2, 1], 1], [Logic.LESS, 5, [5, -1, -1], -1], [Logic.LESS, 5, [0, 0, -1], 0], [Logic.NONE, 0, [6, 6, 1], 1]]:
		t.check(Logic.judge(Vector2i(row[0], row[1]), three, PackedInt32Array(row[2])) == row[3], "a rule is judged right: %s" % str(row))

	var game: Node = t.open("spot_rules")
	slowest = 0
	for number: int in [1, 7, 30, 66, 99]:
		game.deal(number)
		# Something silly lies there first.
		for cell in game.board.region.size():
			if game.on_ground(Vector2i(cell, 0)):
				game.put(0, Vector2i(cell, 0))
				break
		for i in 99:
			var began := Time.get_ticks_usec()
			if not game.won:
				game.hint()
			slowest = maxi(slowest, Time.get_ticks_usec() - began)
		t.check(game.won and game.rating() < 3, "hints alone finish board %d" % number)
	t.check(slowest < 60000, "a hint takes %d us" % slowest)
	for i in 160:
		game.advance(t.DT)
	t.check(Save.best("spot_rules") == 99, "a finished board is saved")
	game.hud._close_panel(true)
	for number in [1, 12, 60]:
		game.deal(number)
		for i in 2000:
			if not game.won:
				step(game)
		t.check(game.won and game.rating() == 3, "no hints is three stars, board %d" % number)
	_rules(t, game)
	game.free()


## A ground of two rows by three, one area that takes all.
func _rules(t: RefCounted, game: Node) -> void:
	game.deal(1)
	game.board = {"cols": 3, "rows": 2, "region": PackedInt32Array([0, 0, 0, 0, 0, 0]), "rules": [Vector2i(Logic.SUM, 15)],
		"tiles": [Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 4)], "answer": [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]}
	game.spots = [Game.TRAY, Game.TRAY, Game.TRAY]
	game._plan = game.board.answer
	game._areas = Logic.areas(game.board)
	game._states = PackedInt32Array([0])
	game.refresh()
	_drag(game, game._slot_at(0), Vector2i(0, 0))
	t.check(game.spots[0] == Vector2i(0, 0), "a finger lays a domino")
	_drag(game, game._slot_at(1), Vector2i(1, 0))
	t.check(game.spots[1] == Vector2i(1, 0) and game.spots[0].x < 0, "one that is laid on another sends it back")
	game.undo()
	t.check(game.spots[0] == Vector2i(0, 0) and game.spots[1].x < 0, "undo")
	_tap(game, game._centre(0))
	t.check(game.spots[0] == Vector2i(0, 1), "a tap turns it round the half that was touched")
	_tap(game, game._centre(0))
	t.check(game.spots[0] == Vector2i(3, 3), "and swaps the halves where there is no room")
	_tap(game, game._centre(3))
	t.check(game.spots[0] == Vector2i(3, 0), "then on round that half")
	_drag(game, game._centre(3), Vector2i(-1, 0))
	t.check(game.spots[0].x < 0, "a domino can go back to the tray")
	_tap(game, game._slot_at(2))
	t.check(game.spots[2] == Vector2i(-1, 1), "and is turned there")
	game.clear()
	for name in ["ui_accept", "ui_left", "ui_up", "turn", "ui_accept"]:
		_press(game, name)
	t.check(game.spots[0].x == 0, "keys lay a domino, %s" % str(game.spots))
	game.put(1, Vector2i(1, 1))
	game.put(2, Vector2i(2, 1))
	t.check(game.won, "any way that keeps the rules wins")


func _joined(board: Dictionary, cells: PackedInt32Array) -> bool:
	var found := [cells[0]]
	for cell: int in found:
		for way in 4:
			var other := Logic.beside(cell, way, board.cols, board.rows)
			if other in cells and not other in found:
				found.append(other)
	return found.size() == cells.size()


func _press(game: Node, name: String) -> void:
	if name == "turn":
		var key := InputEventKey.new()
		key.keycode = KEY_T
		key.pressed = true
		game._unhandled_input(key)
		return
	var press := InputEventAction.new()
	press.action = name
	press.pressed = true
	game._unhandled_input(press)


func _tap(game: Node, at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.pressed = down
		event.position = at
		game._unhandled_input(event)


func _drag(game: Node, from: Vector2, spot: Vector2i) -> void:
	var to: Vector2 = (game._middle(spot) if spot.x >= 0 else game._tray.get_center()) + Vector2(0, game._unit * game.LIFT)
	var event := InputEventScreenTouch.new()
	event.pressed = true
	event.position = from
	game._unhandled_input(event)
	for i in 9:
		var drag := InputEventScreenDrag.new()
		drag.position = from.lerp(to, (i + 1) / 9.0)
		game._unhandled_input(drag)
	var up := InputEventScreenTouch.new()
	up.position = to
	game._unhandled_input(up)
