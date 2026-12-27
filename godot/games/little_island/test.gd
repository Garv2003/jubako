extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/little_island/logic.gd")

var _wait := 0


## Builds where the hint would.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 40 == 0 and not game.over:
		if game.picked < 0:
			game.pick(Logic.advise(game.tiles, game.near, game.kind(), game.stack[game.next + 1] if game.next < 24 else -1))
		else:
			game.build(game.picked)
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	while game.next < 19:
		step(game)
	for i in 100:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	# The points, on a small land of seven: a middle and its ring.
	var land: Array[Vector2i] = [Vector2i.ZERO]
	land.append_array(Logic.WAYS)
	var near := Logic.beside(land)
	var tiles := PackedInt32Array([-1, 0, 0, 2, 3, 1, -1])
	t.check(near[0] == PackedInt32Array([1, 2, 3, 4, 5, 6]), "six neighbours")
	t.check(Logic.gain(tiles, near, 0, 0) == 1 + 1 + 3 + 8, "a field by two fields, a mill and a house that had two kinds")
	t.check(Logic.gain(tiles, near, 0, 1) == 3 + 3 - 2 - 2, "a mill by two fields, a mill, a wood and a house that has a mill")
	t.check(Logic.gain(tiles, near, 0, 3) == 10, "a house by three kinds")
	t.check(Logic.gain(PackedInt32Array([3, 0, 0, 2, 1, -1, -1]), near, 5, 4) == 3 + 15, "a fourth kind beside a house")
	t.check(Logic.gain(PackedInt32Array([3, 0, 0, 2, 1, -1, -1]), near, 5, 0) == 3, "a kind counts once for a house")
	t.check(Logic.gain(tiles, near, 0, 4) == Logic.DRY + 8, "a dry harbour by such a house")
	t.check(Logic.gain(tiles, near, 6, 4) == 3, "a harbour on the shore")
	t.check(Logic.gain(PackedInt32Array([2, 2, -1, 2, -1, -1, -1]), near, 2, 2) == 3, "a wood counts all it joins")

	var rng := RandomNumberGenerator.new()
	var good := []
	var greedy := []
	var luck := []
	for number in 40:
		rng.seed = number
		land = Logic.shape(rng)
		t.check(land.size() == Logic.LAND, "enough land")
		near = Logic.beside(land)
		var stack := Logic.stack(rng)
		t.check(stack.size() == Logic.TILES, "25 tiles")
		for list: Array in [good, greedy, luck]:
			if is_same(list, good) and number >= 24:
				continue
			tiles.resize(land.size())
			tiles.fill(-1)
			var sum := 0
			for i in stack.size():
				var at := -1
				if is_same(list, good):
					at = Logic.advise(tiles, near, stack[i], stack[i + 1] if i < 24 else -1)
				else:
					var top := -INF
					for square in tiles.size():
						if tiles[square] < 0:
							var worth := rng.randf() * 0.5 + (0.0 if is_same(list, luck) else float(Logic.gain(tiles, near, square, stack[i])))
							if worth > top:
								top = worth
								at = square
				sum += Logic.gain(tiles, near, at, stack[i])
				tiles[at] = stack[i]
			list.append(sum)
	for list: Array in [good, greedy, luck]:
		list.sort()
	print("little_island: with foresight %d, greedy %d, blind %d" % [good[12], greedy[20], luck[20]])
	t.check(good[12] > greedy[20] * 1.15 and greedy[20] > luck[20] + 25, "thinking pays")

	var game: Node = t.play("little_island", 3, 60.0)
	t.check(game.hud.is_open() and game.score > 60, "a whole game ends, with %d" % game.score)
	t.check(Save.best("little_island") == game.score, "and is saved")
	game.hud._close_panel(true)
	game.restart()
	t.check(game.score == 0 and game.next == 0 and not game.over, "a new island")
	game.hint()
	var place: int = game.picked
	game.hint()
	t.check(game.tiles[place] == game.stack[0] and game.next == 1, "the second hint builds")
	game.undo()
	t.check(game.tiles[place] == -1 and game.next == 0 and game.score == 0, "undo takes a tile back")
	# Undo all the way gives the very same points back.
	for i in 12:
		game.hint()
		game.hint()
	for i in 12:
		game.undo()
	t.check(game.score == 0 and game.tiles.count(-1) == Logic.LAND, "undo goes all the way")
	# Touch: once to look, twice to build, a pull turns.
	game.refresh()
	for turned in 4:
		for square: int in Logic.LAND:
			t.check(game.square_at(game.to_screen(game.place_of(square) + Vector3(0, 0.24, 0))) == square, "every place can be hit")
		game.turn()
		for i in 90:
			game.advance(t.DT)
		game.refresh()
	var at: Vector2 = game.to_screen(game.place_of(7) + Vector3(0, 0.24, 0))
	_touch(game, true, at)
	_touch(game, false, at)
	t.check(game.picked == 7 and game.next == 0, "the first tap only shows")
	_touch(game, true, at)
	_touch(game, false, at)
	t.check(game.tiles[7] >= 0, "the second builds")
	var before: float = game._aim
	_touch(game, true, at)
	var drag := InputEventScreenDrag.new()
	drag.position = at + Vector2(130, 0)
	game._unhandled_input(drag)
	_touch(game, false, at + Vector2(130, 0))
	t.check(game._aim != before and game.next == 1, "a pull turns and builds nothing")
	# Keys alone fill the island.
	for i in 200:
		if game.over:
			break
		_press(game, ["ui_accept", "ui_right", "ui_accept", "ui_down", "ui_accept", "ui_left"][i % 6])
	t.check(game.over, "keys do it all")
	game.free()


func _touch(game: Node, down: bool, at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = down
	event.position = at
	game._unhandled_input(event)


func _press(game: Node, action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	game._unhandled_input(event)
