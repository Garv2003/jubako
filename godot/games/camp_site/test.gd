extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/camp_site/logic.gd")
const Game := preload("res://games/camp_site/camp_site.gd")

var _wait := 0


## Reasons its way through with the same thoughts a hint explains, but taps.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 10 == 0 and not game.won:
		var next: Dictionary = game.next_step()
		game.tap(next.cells[0])
		if next.put == Logic.TENT and not game.won:
			game.tap(next.cells[0])
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(10)
	while game.tents().size() < 4:
		step(game)
	for i in 40:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	var count := Game.list().size()
	t.check(count >= 80, "enough camps, %d" % count)
	var before := 0
	var seen := {}
	for number in range(1, count + 1):
		var text := Game.ground(number)
		var camp := Logic.read(text)
		t.check(camp.side >= before and camp.side >= 5 and camp.side <= 8, "camps grow")
		before = camp.side
		t.check(not seen.has(text), "camp %d is new" % number)
		seen[text] = true
		t.check(camp.trees.size() == camp.tents.size(), "camp %d has a tree for each tent" % number)
	# The plain counter shares nothing with the one that reasons.
	var began := Time.get_ticks_msec()
	var from := int(Time.get_unix_time_from_system()) % count
	var looked := 0
	for i in count:
		if Time.get_ticks_msec() - began > 2200:
			break
		var number := i + 1 if i < 8 else (from + i) % count + 1
		var camp := Logic.read(Game.ground(number))
		t.check(_answers(camp) == 1, "camp %d has one answer" % number)
		var uses := Logic.rate(camp)
		t.check(not uses.is_empty(), "camp %d needs no guess" % number)
		t.check(number > 8 or uses[Logic.TAKEN] + uses[Logic.CLOSE] + uses[Logic.LINE] == 0, "camp %d is easy" % number)
		looked += 1
	print("      camp_site: %d of %d camps solved twice" % [looked, count])
	for number in [count + 1, count * 2, 5000]:
		t.check(_answers(Logic.read(Game.ground(number))) == 1, "camp %d, past the list, has one answer" % number)
	t.check(_answers(Logic.read("At.....tA")) > 1, "and the counter does find two")

	var game: Node = t.open("camp_site")
	for number: int in [1, 20, count, count + 9]:
		game.deal(number)
		var presses := 0
		while not game.won and presses < 400:
			game.hint()
			presses += 1
		t.check(game.won and game.rating() == 1, "hints alone finish camp %d, for one star" % number)
	for i in 150:
		game.advance(t.DT)
	t.check(Save.best("camp_site") == count + 9, "a finished camp is saved")
	game.hud._close_panel(true)
	game.deal(12)
	for i in 6000:
		if not game.won:
			step(game)
	t.check(game.won and game.rating() == 3, "without hints it is three stars")

	game.deal(1)
	game.refresh()
	var spot: int = game.camp.tents[0]
	game.tap(spot)
	t.check(game.marks[spot] == Logic.GRASS, "one tap is grass")
	game.tap(spot)
	t.check(game.marks[spot] == Logic.TENT and game._wrong.is_empty(), "two are a tent")
	game.fill(spot / game.side)
	var full: bool = game.camp.counts[spot / game.side] == 1
	t.check(game.marks.has(Logic.GRASS) == full, "a number fills its line only when its tents stand")
	if full:
		game.undo()
	game.undo()
	game.undo()
	t.check(game.marks.count(0) == game.marks.size(), "undo goes back")
	for tree: int in game.camp.trees:
		game.tap(tree)
		t.check(game.marks[tree] == 0, "nothing goes on a tree")
	var free := range(25).filter(func(at: int) -> bool: return not game.camp.trees.has(at) and not at in game.camp.tents)
	for at: int in free:
		for to: int in Logic.around(at, 5):
			if to in free:
				game.put(at, Logic.TENT)
				game.put(to, Logic.TENT)
				t.check(game._wrong.has(at) and game._wrong.has(to), "tents that touch are shown")
				game.hint()
				t.check(game._shown.put == 0, "a hint first finds a mistake")
				game.clear()
				break
	t.check(not game.won, "wrong tents do not win")

	# A finger: a tap, and a quick drag along a row.
	game.restart()
	var row := 0
	while Logic.line(row, 5).any(func(at: int) -> bool: return game.camp.trees.has(at)) and row < 4:
		row += 1
	var open := Logic.line(row, 5).filter(func(at: int) -> bool: return not game.camp.trees.has(at))
	_touch(game, true, game._centre(row * 5))
	for i in 3:
		var drag := InputEventScreenDrag.new()
		drag.position = game._centre(row * 5).lerp(game._centre(row * 5 + 4), i / 2.0)
		game._unhandled_input(drag)
	_touch(game, false, game._centre(row * 5 + 4))
	t.check(open.all(func(at: int) -> bool: return game.marks[at] == Logic.GRASS), "a drag marks grass")
	game.undo()
	t.check(game.marks.count(0) == 25, "one undo takes the whole drag back")
	_touch(game, true, game._centre(spot))
	_touch(game, false, game._centre(spot) + Vector2(5, 5))
	t.check(game.marks[spot] == Logic.GRASS, "a tap with a finger")
	game._cursor = Vector2i(posmod(spot % 5 - 1, 5), spot / 5)
	for name in ["ui_right", "ui_accept"]:
		var press := InputEventAction.new()
		press.action = name
		press.pressed = true
		game._unhandled_input(press)
	t.check(game.marks[spot] == Logic.TENT, "keys put up a tent")
	game.free()


func _touch(game: Node, down: bool, at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = down
	event.position = at
	game._unhandled_input(event)


## Counts answers by giving the trees their tents one after another, without any
## reasoning. Stops at two different sets of tents.
func _answers(camp: Dictionary) -> int:
	var found := {}
	_give(camp, camp.trees.keys(), 0, [], camp.counts.duplicate(), found)
	return found.size()


func _give(camp: Dictionary, trees: Array, next: int, tents: Array, left: PackedInt32Array, found: Dictionary) -> void:
	if found.size() > 1:
		return
	var side: int = camp.side
	if next == trees.size():
		var all := tents.duplicate()
		all.sort()
		found[all] = true
		return
	for at in Logic.beside(trees[next], side):
		if camp.trees.has(at) or left[at / side] == 0 or left[side + at % side] == 0:
			continue
		if tents.any(func(to: int) -> bool: return absi(to % side - at % side) < 2 and absi(to / side - at / side) < 2):
			continue
		var rest := left.duplicate()
		rest[at / side] -= 1
		rest[side + at % side] -= 1
		_give(camp, trees, next + 1, tents + [at], rest, found)
