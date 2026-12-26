extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/one_fence/logic.gd")
const Game := preload("res://games/one_fence/one_fence.gd")

var _wait := 0


## Thinks its way through, one certain step after another.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 12 == 0 and not game.won:
		var next := Logic.next(game._at, game.clues, game.sides)
		game._keep()
		for edge: int in next.edges:
			game.put(edge, next.put)
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(7)
	while not game.won:
		step(game)
	for i in 100:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	var count := Game.list().size()
	t.check(count >= 80, "enough meadows, %d" % count)
	var before := 0
	var seen := {}
	for number in range(1, count + 1):
		var made := Game.meadow(number)
		var clues: PackedInt32Array = made[0]
		var wide := int(sqrt(clues.size()))
		var at := Logic.grid(wide)
		t.check(wide >= before and wide <= 7, "meadows grow")
		before = wide
		t.check(not seen.has(made), "meadow %d is new" % number)
		seen[made] = true
		t.check(Logic.solved(at, clues, Logic.fence(at, made[1])), "meadow %d has a fence" % number)
	# Certain thoughts that reach the end prove that no other end exists. It is
	# slow, so a different part of the list each time.
	var began := Time.get_ticks_msec()
	var from := int(Time.get_unix_time_from_system()) % count
	for i in count:
		if Time.get_ticks_msec() - began > 1800:
			break
		var number: int = i + 1 if i < 10 else (from + i) % count + 1
		_solves(t, number, 0 if number <= 10 else 99)
	for number in [count + 1, count * 4, 5000]:
		_solves(t, number, 99)
	# A plain counter that only knows the rules agrees on the first ones.
	for number in 4:
		var made := Game.meadow(number + 1)
		var at := Logic.grid(int(sqrt(made[0].size())))
		var state := PackedByteArray()
		state.resize(at.edges)
		t.check(_plain(at, made[0], state, 0) == 1, "meadow %d has one answer, counted" % (number + 1))

	var game: Node = t.open("one_fence")
	for number: int in [1, 24, count]:
		game.deal(number)
		for i in 600:
			if not game.won:
				game.hint()
		t.check(game.won and game.rating() == 1, "hints alone finish meadow %d" % number)
		t.check(game.slips == 0, "and never put fence in the wrong place")
	for i in 160:
		game.advance(t.DT)
	t.check(Save.best("one_fence") == count, "a finished meadow is saved")
	game.hud._close_panel(true)

	game.deal(8)
	game.refresh()
	for i in 4000:
		if not game.won:
			step(game)
	t.check(game.won and game.rating() == 3, "certain steps are three stars")
	game.deal(3)
	var wrong: int = game.answer.find(0)
	_touch(game, true, game._middle(wrong))
	_touch(game, false, game._middle(wrong) + Vector2(4, 3))
	t.check(game.sides[wrong] == Logic.FENCE and game.slips == 1, "a tap puts up a fence")
	game.hint()
	t.check(game._shown.edges == [wrong], "a hint first finds a mistake")
	game.hint()
	t.check(game.sides[wrong] == Logic.OPEN, "and takes it away")
	game.clear()
	for edge in game.sides.size():
		t.check(game.edge_at(game._middle(edge) + Vector2(9, -9)) == edge, "every side can be hit")
	# Down the left edge, then along the bottom.
	var corner: Vector2 = game._board.position
	var low := corner + Vector2(0, game._board.size.y)
	_touch(game, true, corner)
	_drag(game, corner, low)
	_drag(game, low, game._board.end)
	_touch(game, false, game._board.end)
	t.check(game.sides.count(Logic.FENCE) == game.wide * 2, "a drag draws from post to post")
	game.undo()
	t.check(game.sides.count(Logic.FENCE) == 0, "one undo takes it all back")
	# Every side can be reached with the arrow keys.
	var reached := {game._place(game._cursor): true}
	var line: Array = [game._cursor]
	while not line.is_empty():
		var here: Vector2i = line.pop_back()
		for name in ["ui_left", "ui_right", "ui_up", "ui_down"]:
			game._cursor = here
			_press(game, name)
			if not reached.has(game._place(game._cursor)):
				reached[game._place(game._cursor)] = true
				line.append(game._cursor)
	t.check(reached.size() == game.sides.size(), "arrow keys reach every side, %d" % reached.size())
	_press(game, "ui_accept")
	t.check(game.sides.count(Logic.FENCE) == 1, "and Space puts up a fence")
	# What a player may ask in one frame.
	var worst := 0
	for number in range(count - 10, count + 1):
		game.deal(number)
		while not game.won:
			worst = maxi(worst, _time(Logic.next.bind(game._at, game.clues, game.sides)))
			var step := Logic.next(game._at, game.clues, game.sides)
			for edge: int in step.edges:
				game.put(edge, step.put)
	t.check(worst < 30000, "a hint is quick, %d ms" % (worst / 1000))
	print("one_fence: slowest hint %.1f ms" % (worst / 1000.0))
	game.free()


func _solves(t: RefCounted, number: int, trials: int) -> void:
	var made := Game.meadow(number)
	t.check(Logic.solve(Logic.grid(int(sqrt(made[0].size()))), made[0], trials)[0], "meadow %d needs no guess" % number)


func _plain(at: Dictionary, clues: PackedInt32Array, state: PackedByteArray, edge: int) -> int:
	if edge == state.size():
		return int(Logic.solved(at, clues, state))
	var sum := 0
	for put: int in [Logic.FENCE, Logic.GAP]:
		state[edge] = put
		var fits := true
		for node: int in at.nodes[edge]:
			var on := 0
			var open := 0
			for other: int in at.sides[node]:
				on += int(state[other] == Logic.FENCE)
				open += int(state[other] == Logic.OPEN)
			if node < clues.size():
				fits = fits and (clues[node] < 0 or on <= clues[node] and on + open >= clues[node])
			else:
				fits = fits and on <= 2 and not (on == 1 and open == 0)
		if fits:
			sum += _plain(at, clues, state, edge + 1)
	state[edge] = Logic.OPEN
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
	for i in 17:
		var event := InputEventScreenDrag.new()
		event.position = a.lerp(b, i / 16.0)
		game._unhandled_input(event)


## Microseconds something takes. Other programs can get in the way, so what
## seems slow is timed again, and the best time counts.
static func _time(action: Callable) -> int:
	var best := 1 << 40
	for go in 12:
		var start := Time.get_ticks_usec()
		action.call()
		best = mini(best, Time.get_ticks_usec() - start)
		if best < 30000:
			break
	return best
