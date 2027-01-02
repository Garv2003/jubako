extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/all_the_way/logic.gd")
const Game := preload("res://games/all_the_way/all_the_way.gd")

var _wait := 0


## Walks the answer, one stone at a time, as a finger would.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 8 == 0 and not game.won:
		if not game._held:
			game.grab(game.path[-1])
		else:
			game.reach(game.answer[game.path.size()])
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(12)
	while game.path.size() < 24:
		step(game)
	for i in 40:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	var count := Game.list().size()
	t.check(count >= 100, "enough boards, %d" % count)
	var before := 0
	var seen := {}
	for number in range(1, count + 1) + [count + 1, count * 2, count * 4, 5000]:
		var board := Game.yard(number)
		t.check(Logic.solved(board.numbers, Logic.links(board.side, board.walls), board.path), "board %d has its answer" % number)
		t.check(number < 8 or number > count or number == 8 or board.side >= before, "boards grow")
		t.check(number >= 8 or board.walls.is_empty(), "no walls at the start")
		t.check(not seen.has(str(board)), "board %d is new" % number)
		seen[str(board)] = true
		before = board.side
	t.check(Game.yard(1).side == 4 and Game.yard(count).side == 8, "from four to eight")
	t.check(not Game.yard(8).walls.is_empty(), "walls from board 8")
	# Only one answer. It takes time, so a different part of the list each time.
	var began := Time.get_ticks_msec()
	var from := int(Time.get_unix_time_from_system()) % count
	for i in count:
		if Time.get_ticks_msec() - began > 2000:
			break
		var number: int = i + 1 if i < 12 else (from + i) % count + 1
		var found := Logic.search(Game.yard(number), 40000)
		t.check(found.whole() and found.paths.size() == 1 and found.paths[0] == Game.yard(number).path, "board %d has one answer" % number)
	# The search finds a second answer where there is one.
	var open := {"side": 4, "numbers": PackedInt32Array([1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0]), "walls": []}
	t.check(Logic.search(open).paths.size() == 2, "and a board with two is noticed")

	var game: Node = t.open("all_the_way")
	for number: int in [1, 30, count, count + 9]:
		game.deal(number)
		for i in 99:
			if not game.won:
				game.hint()
		t.check(game.won and game.rating() == 1, "hints alone finish board %d, for one star" % number)
	for i in 160:
		game.advance(t.DT)
	t.check(Save.best("all_the_way") == count + 9, "a finished board is saved")
	game.hud._close_panel(true)
	for number in [1, 9, 40, 100]:
		game.deal(number)
		for i in 2000:
			if not game.won:
				step(game)
		t.check(game.won and game.rating() == 3, "no hints is three stars, board %d" % number)

	_rules(t, game)
	game.free()


## A yard of its own: 1 at the left above, a wall, the 2 and the 3.
func _rules(t: RefCounted, game: Node) -> void:
	game.deal(1)
	game.numbers = PackedInt32Array([1, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 3, 0, 0, 0])
	game.last = 3
	game.walls = [Vector2i(1, 5)]
	game._near = Logic.links(4, game.walls)
	game.path = [0]
	game.answer = [0]
	game.refresh()
	_touch(game, true, 0)
	_drag(game, 0, 3)
	t.check(game.path == [0, 1, 2, 3], "a finger draws the path")
	_drag(game, 3, 1)
	t.check(game.path == [0, 1], "and takes it back")
	game.reach(5)
	t.check(game.path == [0, 1], "walls stop it")
	_touch(game, false, 1)
	_touch(game, true, 3)
	_touch(game, false, 3)
	t.check(game.path == [0, 1, 2, 3], "a tap straight ahead goes there")
	_touch(game, true, 15)
	_drag(game, 15, 12)
	_touch(game, false, 12)
	t.check(game.path == [0, 1, 2, 3, 7, 11, 15, 14, 13], "the 3 waits for the 2")
	game.undo()
	t.check(game.path == [0, 1, 2, 3], "undo takes back one stroke")
	_touch(game, true, 2)
	_touch(game, false, 2)
	t.check(game.path == [0, 1, 2], "a tap on the path cuts it there")
	for way in ["ui_down", "ui_left", "ui_down"]:
		_press(game, way)
	t.check(game.path == [0, 1, 2, 6, 5, 9], "keys walk")
	for way in ["ui_left", "ui_down"]:
		_press(game, way)
	t.check(game.path[-1] == 8, "the last number waits for every stone")
	_press(game, "ui_right")
	t.check(game.path[-1] == 9, "keys walk back")
	_touch(game, true, 9)
	_drag(game, 9, 10)
	_drag(game, 10, 6)
	t.check(game.path == [0, 1, 2, 6, 5, 9, 10], "sliding over the path cuts nothing")
	_touch(game, false, 6)
	game.clear()
	t.check(game.path == [0], "start over")
	game.undo()
	t.check(game.path.size() == 7, "which can be undone")


func _press(game: Node, name: String) -> void:
	var press := InputEventAction.new()
	press.action = name
	press.pressed = true
	game._unhandled_input(press)


func _touch(game: Node, down: bool, cell: int) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = down
	event.position = game._centre(cell)
	game._unhandled_input(event)


func _drag(game: Node, a: int, b: int) -> void:
	for i in 13:
		var event := InputEventScreenDrag.new()
		event.position = game._centre(a).lerp(game._centre(b), i / 12.0)
		game._unhandled_input(event)
