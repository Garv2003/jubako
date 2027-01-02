extends RefCounted

const Save := preload("res://shared/save.gd")
const Shop := preload("res://games/tidy_shelf/shop.gd")

var _wait := 0


## Moves what a hint would move.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 30 == 15 and not game.won:
		var next: Array = game._next_step()
		if next.is_empty():
			game.undo()
		else:
			game.move(next[0], next[1])
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(9)
	game.refresh()
	for i in 190:
		step(game)
	for i in 60:
		game.advance(1.0 / 60)
	# One of them in the hand, between two shelves.
	var next: Array = game._next_step()
	game._pick = next[0]
	game._drag = true
	game._from = Vector2.ZERO
	game._at = (game._spot(next[0]) + game._spot(next[1])) / 2.0 - Vector2(0, 30)


func run(t: RefCounted) -> void:
	var slowest := 0
	var blind := {}
	var rng := RandomNumberGenerator.new()
	for level: int in range(1, 101) + [300, 999, 5000, 99999]:
		var least := 1 << 40
		for i in 2:
			var began := Time.get_ticks_usec()
			Shop.make(level)
			least = mini(least, Time.get_ticks_usec() - began)
		slowest = maxi(slowest, least)
		var shop := Shop.make(level)
		t.check(shop.hash() == Shop.make(level).hash(), "shop %d is the same again" % level)
		var count := {}
		for rows: Array in shop.shelves:
			for row: PackedInt32Array in rows:
				t.check(rows.size() == 1 or row.count(Shop.FREE) < 3, "no empty row stands in the way")
				t.check(row[0] == Shop.FREE or row.count(row[0]) < 3, "shop %d: no set lies ready" % level)
				for kind in row:
					count[kind] = count.get(kind, 0) + 1
		count.erase(Shop.FREE)
		for kind: int in count:
			t.check(count[kind] % 3 == 0, "shop %d: all come in threes" % level)
		t.check(Shop.left(shop) == Shop.plan(level).sets * 3, "shop %d is as full as planned" % level)
		# The answer clears it, move by move.
		var play := Shop.copy(shop)
		for step_by: Array in shop.answer:
			t.check(Shop.can(play, step_by[0], step_by[1]), "shop %d: the answer works" % level)
			Shop.move(play, step_by[0], step_by[1])
		t.check(Shop.left(play) == 0, "shop %d can be cleared" % level)
		if level <= 50:
			var band := (level - 1) / 10
			for go in 4:
				rng.seed = level * 50 + go
				blind[band] = blind.get(band, 0) + int(_blind(shop, rng))
	print("      tidy_shelf: a shop in %.1f ms at most, cleared by moving anything anywhere, by ten shops: %s of 40" % [slowest / 1000.0, blind.values()])
	t.check(slowest < 30000, "no long pause")
	t.check(blind[4] < 8, "later shops need thought")

	var game: Node = t.open("tidy_shelf")
	var bot := new()
	for level in range(1, 21):
		game.deal(level)
		for i in 60 * 90:
			if game.hud.is_open():
				break
			bot.step(game)
		t.check(game.won and game.hud.is_open(), "shop %d is cleared in play" % level)
		t.check(game._kit.stars == 3 and game.moves == game.shop.par, "with three stars")
		game.hud._close_panel(true)
	t.check(Save.best("tidy_shelf") == 20, "a shop is saved")

	# Hints lead out of every muddle, and never think for long.
	var longest := 0
	for level in range(2, 60, 5):
		game.deal(level)
		rng.seed = level
		for i in 60:
			game.move(rng.randi_range(0, game.shop.shelves.size() * 3 - 1), rng.randi_range(0, game.shop.shelves.size() * 3 - 1))
		for i in 200:
			if game.won:
				break
			var began := Time.get_ticks_usec()
			game.hint()
			longest = maxi(longest, Time.get_ticks_usec() - began)
			game.advance(t.DT)
		t.check(game.won and game.stars_for(game.moves) < 3, "hints clear shop %d, for a star" % level)
	print("      tidy_shelf: a hint takes %.1f ms at most" % (longest / 1000.0))

	game.deal(6)
	var start: String = var_to_str(game.shop.shelves)
	var next: Array = game._next_step()
	t.check(not game.move(next[1], next[0]), "nothing comes from a free spot")
	t.check(game.move(next[0], next[1]) and game.moves == 1, "a thing goes to a free spot")
	game.undo()
	t.check(var_to_str(game.shop.shelves) == start and game.moves == 0, "undo puts it back and takes the move off")
	game.deal(8)
	var shut: int = Array(game.shop.shut).find_custom(func(n: int) -> bool: return n > 0)
	t.check(shut >= 0 and not Shop.can(game.shop, shut * 3, next[1]), "a shutter keeps things in")
	_hands(t, game)
	game.free()


func _hands(t: RefCounted, game: Node) -> void:
	game.deal(1)
	game.refresh()
	var way: PackedVector2Array = game.show_how()[0]
	_touch(game, way[0], true)
	for i in 6:
		var drag := InputEventScreenDrag.new()
		drag.position = way[0].lerp(way[1], (i + 1) / 6.0)
		game._unhandled_input(drag)
	_touch(game, way[1], false)
	t.check(game.moves == 1, "a drag moves a thing")
	var next: Array = game._next_step()
	var up := Vector2(0, 40)
	for spot: int in next:
		_touch(game, game._spot(spot) - up, true)
		_touch(game, game._spot(spot) - up, false)
	t.check(game.moves == 2, "two taps do too")
	next = game._next_step()
	for spot: int in next:
		game._cursor = 0
		for i in spot / 3 % 2 * 3 + spot % 3:
			_press(game, "ui_right")
		for i in spot / 6:
			_press(game, "ui_down")
		t.check(game._cursor == spot, "the cursor gets there")
		_press(game, "ui_accept")
	t.check(game.moves == 3, "and keys")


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


## Moves anything to any free spot, 400 times.
func _blind(shop: Dictionary, rng: RandomNumberGenerator) -> bool:
	var play := Shop.copy(shop)
	for i in 400:
		var from := rng.randi_range(0, play.shelves.size() * 3 - 1)
		var to := rng.randi_range(0, play.shelves.size() * 3 - 1)
		if Shop.can(play, from, to):
			Shop.move(play, from, to)
	return Shop.left(play) == 0
