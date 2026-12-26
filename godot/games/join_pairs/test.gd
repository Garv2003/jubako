extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/join_pairs/logic.gd")
const Game := preload("res://games/join_pairs/join_pairs.gd")

var _wait := 0
var _pair := 0
var _at := 0


## Draws the right vines, one square at a time, as a finger would.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 6 == 0 and not game.won:
		if game._held < 0:
			_pair = range(game.vines.size()).filter(func(k: int) -> bool: return game.vines[k].size() != game.answer[k].size() or not game.joined(k))[0]
			_at = 0
			game.grab(game.answer[_pair][0])
		else:
			_at += 1
			game.reach(game.answer[_pair][_at])
			if game.won or _at == game.answer[_pair].size() - 1:
				game.release()
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(7)
	while game.bare() > 7:
		step(game)
	for i in 40:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	var count := Game.list().size()
	t.check(count >= 90, "enough gardens, %d" % count)
	var before := 0
	var seen := {}
	for text in Game.list():
		var side := int(sqrt(text.length()))
		t.check(side >= before and side >= 4 and side <= 8, "gardens grow")
		before = side
		t.check(not seen.has(text), "a garden is new")
		seen[text] = true
		var lines := Logic.vines(text)
		var all := {}
		for line: Array in lines:
			t.check(line.size() >= 3, "no vine is too short")
			for cell: int in line:
				all[cell] = true
		t.check(all.size() == side * side and lines.size() <= 10, "vines fill the garden")
	for number in range(1, count + 1) + [count + 1, count * 3, 5000]:
		_one_way(t, number)
	# The clever counter agrees with a plain one that tries everything.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var many := {}
	while many.size() < 30:
		var text := Logic.make(rng, 4, 8)
		if text != "" and not many.has(text):
			var ends := Logic.vines(text).map(func(line: Array) -> Array: return [line[0], line[-1]])
			many[text] = Logic.ways(4, ends)
			t.check(many[text] == _plain(ends, 0, [ends[0][0]], {ends[0][0]: true}), "both counts agree on %s" % text)
	var most := 0
	for ends: Array in [[[0, 3]], [[0, 12]], [[0, 15], [1, 14]], [[0, 5], [3, 15]], [[0, 11]], [[5, 6]]]:
		var sum := Logic.ways(4, ends)
		most = maxi(most, sum)
		t.check(sum == _plain(ends, 0, [ends[0][0]], {ends[0][0]: true}), "both counts agree on %s" % str(ends))
	t.check(most > 1, "and some of these have more answers than one")

	var game: Node = t.open("join_pairs")
	for number: int in [1, 9, count, count + 9]:
		game.deal(number)
		var kinds := {}
		for kind: int in game._kind:
			kinds[kind] = true
		t.check(kinds.size() == game.ends.size(), "no two pairs look alike in garden %d" % number)
		for i in 60:
			if not game.won:
				game.hint()
		t.check(game.won and game.rating() == 1, "hints alone finish garden %d, for one star" % number)
	for i in 160:
		game.advance(t.DT)
	t.check(Save.best("join_pairs") == count + 9, "a finished garden is saved")
	game.hud._close_panel(true)

	for number in [1, 5, 30]:
		game.deal(number)
		for i in 9000:
			if game.won:
				break
			step(game)
		t.check(game.won and game.rating() == 3, "each vine once is three stars, garden %d" % number)

	# The first garden has four straight ways.
	game.deal(1)
	game.refresh()
	_touch(game, true, game._centre(0))
	_drag(game, game._centre(0), game._centre(3))
	_touch(game, false, game._centre(3))
	t.check(game.vines[0] == [0, 1, 2, 3] and game.joined(0), "a finger joins a pair")
	_touch(game, true, game._centre(4))
	_drag(game, game._centre(4), game._centre(5))
	_drag(game, game._centre(5), game._centre(1))
	t.check(game.vines[0].size() == 1, "a vine drawn over another cuts it")
	_drag(game, game._centre(1), game._centre(5))
	t.check(game.joined(0), "and going back lets it grow again")
	_drag(game, game._centre(5), game._centre(0))
	t.check(not 0 in game.vines[1], "a vine never runs over a strange flower")
	_drag(game, game._centre(4), game._centre(5))
	_touch(game, false, game._centre(5))
	game.undo()
	t.check(game.joined(0) and game.vines[1].is_empty() and game.strokes == 1, "undo takes the whole stroke back")
	_touch(game, true, game._centre(0))
	_touch(game, false, game._centre(0))
	t.check(game.vines[0].is_empty(), "a tap on a flower takes its vine away")
	game.clear()
	game._cursor = 0
	for name in ["ui_accept", "ui_right", "ui_right", "ui_right"]:
		_press(game, name)
	t.check(game.joined(0) and game._held < 0, "keys join a pair")
	game.free()


func _one_way(t: RefCounted, number: int) -> void:
	var lines := Game.garden(number)
	var cells := 0
	for line: Array in lines:
		cells += line.size()
	t.check(Logic.ways(int(sqrt(cells)), lines.map(func(line: Array) -> Array: return [line[0], line[-1]])) == 1, "garden %d has one answer" % number)


func _plain(ends: Array, k: int, line: Array, used: Dictionary) -> int:
	if line[-1] == ends[k][1]:
		if k == ends.size() - 1:
			return int(used.size() == 16)
		var first: int = ends[k + 1][0]
		used[first] = true
		var found := _plain(ends, k + 1, [first], used)
		used.erase(first)
		return found
	var sum := 0
	for cell in Logic.near(line[-1], 4):
		var other := false
		for i in ends.size():
			if cell in ends[i] and not (i == k and cell == ends[k][1]):
				other = true
		if not used.has(cell) and not other:
			used[cell] = true
			sum += _plain(ends, k, line + [cell], used)
			used.erase(cell)
	return sum


func _press(game: Node, name: String) -> void:
	var press := InputEventAction.new()
	press.action = name
	press.pressed = true
	game._unhandled_input(press)


func _touch(game: Node, down: bool, at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = down
	event.position = at
	game._unhandled_input(event)


func _drag(game: Node, a: Vector2, b: Vector2) -> void:
	for i in 13:
		var event := InputEventScreenDrag.new()
		event.position = a.lerp(b, i / 12.0)
		game._unhandled_input(event)
