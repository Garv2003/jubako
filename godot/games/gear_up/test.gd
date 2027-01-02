extends RefCounted

const Save := preload("res://shared/save.gd")
const Works := preload("res://games/gear_up/works.gd")

var _wait := 0


## Does what a hint would do next.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 45 == 0 and not game.won:
		var next: Array = game._next_step()
		game.move(next[0], next[1])
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(5)
	game.refresh()
	while not game.won:
		var next: Array = game._next_step()
		game.move(next[0], next[1])
	for i in 60:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	var slowest := 0
	var two := 0
	var wins := {}  # how often cogs put down without thinking ring the bell
	var rng := RandomNumberGenerator.new()
	for level in [1, 27, 44, 118]:
		t.check(Works.search(level, 0)[0] == Works.make(level), "tries.txt fits works.gd: run generate.gd")
	for level: int in range(1, 121) + [500, 1000, 1001, 1600, 2100, 5000, 99999]:
		var board := Works.make(level)
		var least := 1 << 40  # the best of three, as a busy PC may interrupt one
		for i in 3:
			var began := Time.get_ticks_usec()
			Works.make(level)
			least = mini(least, Time.get_ticks_usec() - began)
		slowest = maxi(slowest, least)
		t.check(board.at.size() > 3 or level == 1, "box %d is a real one" % level)
		t.check(board.kind.count(Works.BELL) == (1 if Works.plan(level).second < 0 else 2) and board.answer.size() == board.at.size(), "box %d has the bells it should" % level)
		two += int(board.kind.count(Works.BELL) == 2)
		var empty := PackedInt32Array()
		empty.resize(board.at.size())
		empty.fill(-1)
		t.check(not Works.solved(board, Works.run(board, empty)), "box %d starts unsolved" % level)
		t.check(Works.solved(board, Works.run(board, board.answer)), "box %d can be solved" % level)
		for i in board.at.size():
			if board.answer[i] >= 0:
				t.check(Works.refusal(board, board.answer, i, board.answer[i]) == "", "its cogs fit")
				empty[i] = board.answer[i]
		for size in 3:
			t.check(board.tray[size] >= board.answer.count(size), "the tray has them")
		# No two cogs may nearly meet.
		for i in board.at.size():
			for j in i:
				for a in 3:
					for b in 3:
						if board.kind[i] in [Works.MOTOR, Works.BLOCKED] or board.kind[j] in [Works.MOTOR, Works.BLOCKED] or Works.BELL in [board.kind[i], board.kind[j]]:
							continue
						var gap: float = board.at[i].distance_to(board.at[j]) - Works.RADIUS[a] - Works.RADIUS[b]
						t.check(gap < Works.TOUCH or gap > 1.8, "box %d: cogs meet or are clearly apart" % level)
		if level <= 120:
			rng.seed = level
			var band := (level - 1) / 20
			for go in 30:
				wins[band] = wins.get(band, 0) + int(_blind(board, rng))
	var shares := []
	for band: int in wins:
		shares.append("%d %%" % (wins[band] / 6))
	print("      gear_up: a box in %.1f ms at most, %d with two bells, blind tries that ring: %s" % [slowest / 1000.0, two, ", ".join(shares)])
	t.check(slowest < 30000, "no long pause")
	t.check(wins[5] < 600 * 0.2, "later boxes need thought")

	var game: Node = t.open("gear_up")
	var bot := new()
	for level in range(1, 31):
		game.deal(level)
		var moves := 0
		while not game.won and moves < 20:
			bot.step(game)
			moves += int(bot._wait % 45 == 0)
		t.check(game.won, "box %d is solved in play" % level)
		_teeth(t, game)
	for i in 200:
		game.advance(t.DT)
	t.check(Save.best("gear_up") == 30, "a solved box is saved")

	# Hints lead out of every muddle.
	rng.seed = 9
	for level in range(3, 60, 3):
		game.deal(level)
		for i in 8:
			if game.won:
				break
			game.move(-2 - rng.randi_range(0, 2), rng.randi_range(0, game.on.size() - 1))
		for i in 25:
			game.hint()
		t.check(game.won, "hints solve box %d from a muddle" % level)

	game.deal(4)
	var start: PackedInt32Array = game.on.duplicate()
	var next: Array = game._next_step()
	t.check(not game.move(next[0], 0), "nothing goes on the motor")
	t.check(game.move(next[0], next[1]) and game.on != start, "a cog goes on a peg")
	var size: int = game.on[next[1]]
	t.check(game.in_tray(size) == game.board.tray[size] - 1, "and is gone from the tray")
	t.check(game.move(next[1], -1) and game.on == start, "and comes back")
	game.undo()
	game.undo()
	t.check(game.on == start and game._trail.is_empty(), "undo takes all back")

	# Three in a ring jam, and taking one away frees them.
	var ring := {"at": PackedVector2Array([Vector2(20, 20), Vector2(38, 20), Vector2(29, 20 + sqrt(18.0 * 18.0 - 81.0)), Vector2(75, 75)]),
		"kind": PackedInt32Array([1, 0, 0, 2]), "want": PackedInt32Array([0, 0, 0, 1]), "answer": PackedInt32Array([-1, 1, 1, -1]), "tray": PackedInt32Array([0, 2, 0]), "motor": 1}
	game.deal(3)
	game.board = ring
	game.on = PackedInt32Array([-1, -1, -1, -1])
	game._turns = PackedFloat64Array([0, 0, 0, 0])
	game._settle()
	game.move(-3, 1)
	t.check(game.train.ways[1] == -1 and game.train.jams.is_empty(), "the next cog turns the other way")
	game.move(-3, 2)
	t.check(game.train.jams.size() == 1, "a ring of three jams")
	var still: float = game._turns[0]
	game.advance(t.DT)
	t.check(game._turns[0] == still, "and nothing turns")
	game.undo()
	for i in 60:
		game.advance(t.DT)
	t.check(game.train.jams.is_empty() and game._turns[0] != still, "undo frees it")
	# Taps do what drags do.
	game.tap(-3)
	game.tap(2)
	t.check(game.on[2] == 1 and game._pick == -1, "tap a cog, tap a peg")
	_hands(t, game)
	game.free()


## The first box with a finger, and then with keys only.
func _hands(t: RefCounted, game: Node) -> void:
	game.deal(1)
	game.refresh()
	var next: Array = game._next_step()
	var from: Vector2 = game._middle(next[0])
	var to: Vector2 = game._middle(next[1]) + Vector2(0, 50)
	_touch(game, from, true)
	for i in 6:
		var move := InputEventScreenDrag.new()
		move.position = from.lerp(to, (i + 1) / 6.0)
		game._unhandled_input(move)
	t.check(game._drag and game._target() == next[1], "a dragged cog finds the peg")
	_touch(game, to, false)
	t.check(game.won, "and rings the bell")
	game.deal(1)
	for spot: int in next:
		for i in 20:  # the cursor gets everywhere with arrows
			if game._cursor == spot:
				break
			var gap: Vector2 = game._middle(spot) - game._middle(game._cursor)
			var side := absf(gap.x) > absf(gap.y)
			_press(game, ("ui_right" if gap.x > 0 else "ui_left") if side else ("ui_down" if gap.y > 0 else "ui_up"))
		_press(game, "ui_accept")
	t.check(game.won, "keys ring it too")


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


## After any time of turning the teeth still sit in the gaps.
func _teeth(t: RefCounted, game: Node) -> void:
	for i: int in game.train.order:
		var from: int = game.train.from[i]
		if from < 0:
			continue
		var one: int = Works.TEETH[Works.size_at(game.board, game.on, from)]
		var two: int = Works.TEETH[Works.size_at(game.board, game.on, i)]
		var right := Works.meshed(game.board.at[from], game.board.at[i], one, game._turns[from], two, game._turns[i])
		t.check(absf(right - game._turns[i]) < 0.001, "teeth stay in the gaps")


## Puts random cogs from the tray on random pegs until nothing more fits.
func _blind(board: Dictionary, rng: RandomNumberGenerator) -> bool:
	var on := PackedInt32Array()
	on.resize(board.at.size())
	on.fill(-1)
	var left: PackedInt32Array = board.tray.duplicate()
	for go in 12:
		var size := rng.randi_range(0, 2)
		var peg := rng.randi_range(0, on.size() - 1)
		if left[size] > 0 and on[peg] < 0 and Works.refusal(board, on, peg, size) == "":
			on[peg] = size
			left[size] -= 1
			if Works.solved(board, Works.run(board, on)):
				return true
	return false
