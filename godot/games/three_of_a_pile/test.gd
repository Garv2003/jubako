extends RefCounted

const Save := preload("res://shared/save.gd")
const Kinds := preload("res://games/three_of_a_pile/kinds.gd")
const Heap := preload("res://games/three_of_a_pile/heap.gd")

var _wait := 0


## Takes what a hint would show.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 24 == 12 and not game.won and game._drop < 0.0:
		var i: int = game.next_step()
		if i == game.NONE:
			game.undo()
		else:
			game.take(i)
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(24)
	game.refresh()
	for i in 560:
		step(game)
	for i in 40:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	var hidden := {}
	var wins := {}
	var most := 0
	for kind in Kinds.COUNT:
		most = maxi(most, Kinds.make(kind, Color.RED).surface_get_array_index_len(0) / 3)
	t.check(most <= 950, "things are light")
	for level: int in range(1, Heap.BAKED + 1) + [101, 130, 161, 999]:
		var heap := Heap.deal(level)
		var there := PackedByteArray()
		there.resize(heap.kinds.size())
		if level <= Heap.BAKED:
			t.check(heap.kinds.size() == Heap.plan(level).things, "heap %d is as big as planned" % level)
		for kind in Kinds.COUNT:
			t.check(heap.kinds.count(kind) % 3 == 0 and heap.kinds.count(kind) <= 42, "heap %d: all come in threes" % level)
		for pose: Transform3D in heap.at:
			t.check(absf(pose.origin.x) < 3.6 and absf(pose.origin.z) < 3.5 and pose.origin.y > 0.0, "heap %d lies in the box" % level)
		if level > 15 and level % 8 > 0 and level <= Heap.BAKED:
			continue  # the tool has solved each of them; here one in eight again
		rng.seed = level
		var order := Heap.solve(heap.kinds, heap.at, there, [], rng, 20)
		t.check(order.size() == heap.kinds.size(), "heap %d can be cleared" % level)
		t.check(_holds(heap.kinds, order), "heap %d never fills the tray" % level)
		if level <= 60:
			var band := (level - 1) / 20
			var seen := Heap.seen(heap.kinds, heap.at, there)
			hidden[band] = hidden.get(band, 0) + Array(seen).filter(func(n: int) -> bool: return n < Heap.SEEN).size()
			if level % 4 == 0:
				for go in 2:
					wins[band] = wins.get(band, 0) + int(_hasty(heap, rng))
	print("      three_of_a_pile: %d triangles at most for a thing, hidden things by twenty heaps %s, wins of a hasty player %s of 10" % [most, hidden.values(), wins.values()])

	var game: Node = t.open("three_of_a_pile")
	game.refresh()
	var bot := new()
	for level in [1, 2, 3, 4, 5, 9]:
		game.deal(level)
		for i in 60 * 90:
			if game.hud.is_open():
				break
			bot.step(game)
		t.check(game.won and game.hud.is_open(), "heap %d is cleared in play" % level)
		t.check(game._kit.stars == 3, "with three stars")
		game.hud._close_panel(true)
	t.check(Save.best("three_of_a_pile") == 9, "a heap is saved")

	# A tray that is filled badly, and the way out of it.
	game.deal(12)
	game._lay()
	var start := [game.at.duplicate(), game.there.duplicate()]
	var taken := {}
	for i in game.kinds.size():
		if taken.get(game.kinds[i], 0) < 2 and not game.full():
			taken[game.kinds[i]] = taken.get(game.kinds[i], 0) + 1
			game.take(i)
	t.check(game.full() and game.costs == 1, "seven without three alike fill the tray")
	t.check(not game.take(game.there.find(0)), "nothing goes onto a full tray")
	game.hint()
	var spent := _search(game)
	t.check(not game._marks.is_empty(), "a hint leads back to a way out")
	while not game._trail.is_empty():
		game.undo()
	t.check(game.there == start[1] and game.tray.is_empty(), "undo empties the tray")
	var same := true
	for i in game.at.size():
		same = same and game.at[i].origin.distance_to(start[0][i].origin) < 0.01
	t.check(same, "and all lie as before")
	game.deal(60)
	game.hint()
	var big := _search(game)
	t.check(not game._marks.is_empty(), "a hint on a big heap")
	print("      three_of_a_pile: a hint takes %.0f ms at most in a frame on a big heap (%d frames), %.0f ms from a full tray" % [big.x / 1000.0, big.y, spent.x / 1000.0])
	t.check(big.x < 60000, "a hint does not stop the picture")
	_hands(t, game)
	game.free()


## Lets a hint look through the heap: [the longest frame, how many].
func _search(game: Node) -> Vector2i:
	var longest := 0
	var frames := 0
	while not game._search.is_empty() and frames < 2000:
		var began := Time.get_ticks_usec()
		game.advance(1.0 / 60)
		longest = maxi(longest, Time.get_ticks_usec() - began)
		frames += 1
	return Vector2i(longest, frames)


func _hands(t: RefCounted, game: Node) -> void:
	game.deal(1)
	game.refresh()
	game._lay()
	var point: Vector2 = game.show_how()[0]
	_touch(game, point, true)
	_touch(game, point, false)
	t.check(game.tray.size() == 1, "a tap takes a thing")
	_press(game, "ui_right")
	t.check(game._cursor != game.NONE and game._show_cursor, "the cursor comes")
	var was: int = game._cursor
	_press(game, "ui_left")
	t.check(game._cursor != was, "and walks")
	_press(game, "ui_accept")
	t.check(game.tray.size() == 2, "and takes")
	# What lies under another one cannot be tapped.
	game.deal(1)
	game._lay()
	game.at[0] = Transform3D(Basis.IDENTITY, Vector3(0, 0.7, 0))
	game.at[1] = Transform3D(Basis.IDENTITY, Vector3(0, 0.7, 0) + Heap.camera().z * 2.0)
	game.kinds[0] = Kinds.STAR
	game.kinds[1] = Kinds.BALL
	t.check(game.pick(game._camera.unproject_position(game.at[0].origin)) == 1, "the upper one is taken")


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


## Whether an order never leaves seven on the tray.
func _holds(kinds: PackedByteArray, order: Array) -> bool:
	var held := {}
	var full := 0
	for i: int in order:
		held[kinds[i]] = held.get(kinds[i], 0) + 1
		full += 1
		if held[kinds[i]] == 3:
			held[kinds[i]] = 0
			full -= 3
		if full >= Heap.SEATS:
			return false
	return full == 0


## Takes anything that goes with the tray, else anything at all.
func _hasty(heap: Dictionary, rng: RandomNumberGenerator) -> bool:
	var there := PackedByteArray()
	there.resize(heap.kinds.size())
	var piles: Array = Heap.looks(heap.kinds, heap.at, there).values()
	var held := {}
	var full := 0
	while there.count(0) > 0:
		var seen := PackedInt32Array()
		seen.resize(there.size())
		for pile: Array in piles:
			while not pile.is_empty() and there[pile[0][1]] != 0:
				pile.pop_front()
			if not pile.is_empty():
				seen[pile[0][1]] += 1
		var open: Array = range(seen.size()).filter(func(i: int) -> bool: return seen[i] >= Heap.SEEN)
		if open.is_empty():
			return false
		var good: Array = open.filter(func(i: int) -> bool: return held.get(heap.kinds[i], 0) > 0)
		var from := good if not good.is_empty() and rng.randf() < 0.8 else open
		var i: int = from[rng.randi_range(0, from.size() - 1)]
		there[i] = 1
		var kind: int = heap.kinds[i]
		held[kind] = held.get(kind, 0) + 1
		full += 1
		if held[kind] == 3:
			held[kind] = 0
			full -= 3
		if full >= Heap.SEATS:
			return false
	return true
