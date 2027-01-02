extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/lamp_each_room/logic.gd")
const Game := preload("res://games/lamp_each_room/lamp_each_room.gd")

var _wait := 0


## Reasons its way through with the same thoughts a hint explains, but taps.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 16 == 0 and not game.won:
		var next: Dictionary = game.next_step()
		game.tap(next.cells[0])
		if next.put == Logic.DOT and not game.won:
			game.tap(next.cells[0])
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(12)
	while game.lamps().size() < game.house.lamps.size() / 2 + 1:
		step(game)
	for i in 40:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	var count := Game.list().size()
	t.check(count >= 80, "enough houses, %d" % count)
	var before := 0
	var seen := {}
	for number in range(1, count + 1):
		var text := Game.floor_of(number)
		var house := Logic.read(text)
		t.check(house.side >= before and house.side >= 5 and house.side <= 8, "houses grow")
		before = house.side
		t.check(not seen.has(text), "house %d is new" % number)
		seen[text] = true
		var marks := PackedByteArray()
		marks.resize(text.length())
		for lamp: int in house.lamps:
			marks[lamp] = Logic.LAMP
		t.check(Logic.lit(house, marks).count(1) == text.length() - house.walls.size(), "house %d is lit by its lamps" % number)
	# The plain counter shares nothing with the one that reasons.
	var began := Time.get_ticks_msec()
	var from := int(Time.get_unix_time_from_system()) % count
	var looked := 0
	for i in count:
		if Time.get_ticks_msec() - began > 2200:
			break
		var number := i + 1 if i < 8 else (from + i) % count + 1
		var house := Logic.read(Game.floor_of(number))
		t.check(_answers(house) == 1, "house %d has one answer" % number)
		var uses := Logic.rate(house)
		t.check(not uses.is_empty(), "house %d needs no guess" % number)
		t.check(number > 8 or uses[Logic.SHORT] + uses[Logic.DARK] == 0, "house %d is easy" % number)
		looked += 1
	print("      lamp_each_room: %d of %d houses solved twice" % [looked, count])
	for number in [count + 1, count * 2, 5000]:
		t.check(_answers(Logic.read(Game.floor_of(number))) == 1, "house %d, past the list, has one answer" % number)
	t.check(_answers(Logic.read("o..#")) > 1, "and the counter does find two")

	var game: Node = t.open("lamp_each_room")
	for number: int in [1, 20, count, count + 9]:
		game.deal(number)
		var presses := 0
		while not game.won and presses < 400:
			game.hint()
			presses += 1
		t.check(game.won and game.rating() == 1, "hints alone light house %d, for one star" % number)
	for i in 150:
		game.advance(t.DT)
	t.check(Save.best("lamp_each_room") == count + 9, "a lit house is saved")
	game.hud._close_panel(true)
	game.deal(12)
	for i in 6000:
		if not game.won:
			step(game)
	t.check(game.won and game.rating() == 3, "without hints it is three stars")

	game.deal(1)
	game.refresh()
	var spot: int = game.house.lamps[0]
	var dark: int = game.dark()
	game.tap(spot)
	t.check(game.marks[spot] == Logic.LAMP and game.dark() == dark - 1 - game.house.sees[spot].size(), "a lamp lights its row and column")
	var other: int = game.house.sees[spot][0]
	game.tap(other)
	t.check(game._wrong.has(spot) and game._wrong.has(other) and game._clash.size() == 1, "lamps that shine on each other are shown")
	game.hint()
	t.check(game._shown.put == 0 and game._shown.cells == [other], "a hint first finds a mistake")
	game.undo()
	game.tap(spot)
	t.check(game.marks[spot] == Logic.DOT and game.dark() == dark, "two taps are a dot")
	game.undo()
	game.undo()
	t.check(game.marks.count(0) == game.marks.size(), "undo goes back")
	for wall: int in game.house.walls:
		game.tap(wall)
		t.check(game.marks[wall] == 0, "nothing goes on a wall")

	# A finger: a tap, and a quick drag along a row.
	var row := 0
	while Logic.read(Game.floor_of(1)).walls.has(row * 5):
		row += 1
	_touch(game, true, game._centre(row * 5))
	for i in 3:
		var drag := InputEventScreenDrag.new()
		drag.position = game._centre(row * 5).lerp(game._centre(row * 5 + 4), i / 2.0)
		game._unhandled_input(drag)
	_touch(game, false, game._centre(row * 5 + 4))
	for at in range(row * 5, row * 5 + 5):
		t.check(game.marks[at] == (Logic.OPEN if game.house.walls.has(at) else Logic.DOT), "a drag draws dots")
	game.undo()
	t.check(game.marks.count(0) == 25, "one undo takes the whole drag back")
	_touch(game, true, game._centre(spot))
	_touch(game, false, game._centre(spot) + Vector2(5, 5))
	t.check(game.marks[spot] == Logic.LAMP, "a tap with a finger")
	game._cursor = Vector2i(posmod(spot % 5 - 1, 5), spot / 5)
	for name in ["ui_right", "ui_accept"]:
		var press := InputEventAction.new()
		press.action = name
		press.pressed = true
		game._unhandled_input(press)
	t.check(game.marks[spot] == Logic.DOT, "keys work too")
	game.free()


func _touch(game: Node, down: bool, at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = down
	event.position = at
	game._unhandled_input(event)


## Counts answers by lighting one dark square after another in every way, without
## any reasoning. Stops at two.
func _answers(house: Dictionary) -> int:
	var found := {}
	var never := {}
	_light(house, {}, never, found)
	return found.size()


func _light(house: Dictionary, lamps: Dictionary, never: Dictionary, found: Dictionary) -> void:
	if found.size() > 1:
		return
	var side: int = house.side
	for wall: int in house.walls:
		var many := 0
		var open := 0
		for at in Logic.beside(wall, side):
			many += int(lamps.has(at))
			open += int(not lamps.has(at) and not never.has(at) and not house.walls.has(at))
		if house.walls[wall] >= 0 and (many > house.walls[wall] or many + open < house.walls[wall]):
			return
	var best: Array = []
	var any := false
	for at in side * side:
		if house.walls.has(at) or lamps.has(at) or house.sees[at].any(func(to: int) -> bool: return lamps.has(to)):
			continue
		var ways: Array = (house.sees[at] + [at]).filter(func(to: int) -> bool: return not never.has(to))
		if not any or ways.size() < best.size():
			best = ways
		any = true
	if not any:
		var all := lamps.keys()
		all.sort()
		found[all] = true
		return
	# Each place in turn, and not again in the ways after it.
	var out := never.duplicate()
	for at: int in best:
		var more := lamps.duplicate()
		more[at] = true
		var shut := out.duplicate()
		for to: int in house.sees[at]:
			shut[to] = true
		_light(house, more, shut, found)
		out[at] = true
