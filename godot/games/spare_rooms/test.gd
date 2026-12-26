extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/spare_rooms/logic.gd")
const Game := preload("res://games/spare_rooms/spare_rooms.gd")

var _wait := 0


## Follows the known way.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 24 == 0 and not game.over and game._known.has(game._key(game.state)):
		var next: Vector3i = game._known[game._key(game.state)]
		game.move(next.x, next.y, next.z)
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(12)
	for i in 24 * 24:
		step(game)


func run(t: RefCounted) -> void:
	var count := Game.list().size()
	t.check(count >= 200, "enough deals, %d" % count)
	var known := {}
	for number: int in range(1, count + 1) + [count + 1, count * 2 + 9, count * 4 + 30, count * 7 + 99]:
		var what := Game.info(number)
		if number <= count:
			t.check(not known.has(what[2]), "deal %d is new" % number)
			known[what[2]] = true
		var seen := {}
		for card: int in what[2]:
			seen[card] = card % 13 < what[0]
		t.check(seen.size() == what[0] * 4 and not false in seen.values(), "deal %d is a proper pack" % number)
		if number > 12 and number % 5 and number <= count:
			continue
		var state := Game.start_of(what[1], what[2])
		var fine := true
		for move: Vector3i in what[3]:
			fine = fine and Logic.can_move(state, move.x, move.y, move.z)
			if not fine:
				break
			state = Logic.play(state, move)
		t.check(fine and Logic.is_settled(state), "the way of deal %d wins" % number)

	# The rules. Cards: spades 0, hearts 13, clubs 26, diamonds 39.
	var state := [[PackedInt32Array([12, 6, 18, 30]), PackedInt32Array([20]), PackedInt32Array([])],
		PackedInt32Array([-1, 40, 41, 42]), PackedInt32Array([0, 0, 0, 0])]
	t.check(Logic.run_of(state[0][0]) == 3, "a run alternates")
	t.check(Logic.at_once(state, false) == 4 and Logic.at_once(state, true) == 2, "rooms and columns carry a run")
	t.check(Logic.can_move(state, 0, 3, 1) and not Logic.can_move(state, 0, 3, 2), "three on a card, but not to the empty column")
	t.check(not Logic.can_move(state, 0, 4, 2) and not Logic.can_move(state, 0, 2, 1), "only what fits")

	var game: Node = t.open("spare_rooms")
	for number: int in [1, 5, count]:
		game.deal(number)
		for i in 9000:
			step(game)
			if game.over:
				break
		t.check(game.over and game.moves == game.target, "deal %d is won on target" % number)
	for i in 100:
		game.advance(t.DT)
	t.check(game.hud.is_open() and Save.best("spare_rooms") == count, "and it is saved")
	game.hud._close_panel(true)

	# Off the way the hint finds a new one.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var frames := []
	var found := 0
	for number: int in [10, 40, 90, 140, 190, count]:
		game.deal(number)
		for i in 7:
			var list := Logic.options(game.state)
			if list.is_empty():
				break
			var next := list[rng.randi_range(0, list.size() - 1)]
			game.move(next.x, next.y, next.z)
		game._known.clear()
		game.hint()
		var need := 0
		while game._search != null and need < 900:
			need += 1
			game.advance(t.DT)
		frames.append(need)
		if game._shown != Logic.NOTHING:
			found += 1
			var moves: int = game.moves
			game.hint()
			t.check(game.moves == moves + 1, "the second press does it")
		else:
			t.check(game._back or game.stuck, "or it says to go back")
	print("spare_rooms: frames for a hint off the way %s, %d of 6 found" % [frames, found])
	t.check(found >= 3, "a hint mostly finds a way from a careless position")

	# Undo leads all the way back.
	game.deal(20)
	var start: Array = game.state
	for i in 30:
		game.send(rng.randi_range(0, 7), 1)
	while not game._undo.is_empty():
		game.undo()
	t.check(game.state == start and game.moves == 0, "undo is free and complete")

	# By touch: a tap parks a card, a drag brings it to a room and back.
	for i in 90:
		game.advance(t.DT)
	var top: int = game.state[0][3][-1]
	var at: Vector2 = game._slot(3, game.state[0][3].size() - 1) + game._size / 2.0
	_drag(game, at, game._place(Game.ROOMS + 2) + game._size / 2.0)
	t.check(game.state[1][2] == top, "a drag puts it into this room")
	game.undo()
	for i in 8:
		at = game._slot(i, game.state[0][i].size() - 1) + game._size / 2.0
		var moves: int = game.moves
		_drag(game, at, at)
		t.check(game.moves == moves + 1, "a tap on column %d does something" % i)
		game.undo()
	var widest: float = game._step
	t.check(widest >= 72.0, "columns are wide enough to touch, %d" % widest)
	# The longest column there can be still shows every card.
	var long := PackedInt32Array([1, 2, 3, 4, 5, 6])
	for rank in range(12, -1, -1):
		long.append((0 if rank % 2 else 13) + rank)
	game.state[0][0] = long
	t.check(game._strip(0) >= 26.0, "19 cards keep strips of %.0f" % game._strip(0))
	# By keys.
	game.deal(1)
	for i in 500:
		if game.over:
			break
		var event := InputEventAction.new()
		event.action = ["ui_accept", "ui_right", "ui_accept", "ui_up", "ui_accept", "ui_down", "ui_right"][rng.randi_range(0, 6)]
		event.pressed = true
		game._unhandled_input(event)
		if game.stuck:
			for k in 8:
				game.undo()
		game.advance(t.DT)
	t.check(game.moves > 5 or game.over, "keys play it")
	game.free()


func _drag(game: Node, from: Vector2, to: Vector2) -> void:
	for part in 3:
		if part == 1:
			if from != to:
				var event := InputEventScreenDrag.new()
				event.position = to
				game._unhandled_input(event)
			continue
		var event := InputEventScreenTouch.new()
		event.pressed = part == 0
		event.position = from if part == 0 else to
		game._unhandled_input(event)
