extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/fold_flat/logic.gd")
const Game := preload("res://games/fold_flat/fold_flat.gd")

var _wait := 0


## Folds along the known way.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 60 == 0 and not game.won:
		game.fold(next(game))
	elif _wait % 60 == 30 and not game.won:
		game._held = next(game)
		game._moving = true
	game.advance(1.0 / 60)


func next(game: Node) -> int:
	var on: int = game.way.find(game.sheet)
	for which: int in game._open:
		if Logic.fold(game.sheet, which) == game.way[on + 1]:
			return which
	return -1


func pose(game: Node) -> void:
	game.deal(8)
	while not game.won:
		step(game)
	for i in 100:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	var count := Game.list().size()
	t.check(count >= 80, "enough shapes, %d" % count)
	t.check(Logic.creases().size() == 32, "all creases are there, %d" % Logic.creases().size())
	# Folding over a crease and back again finds every triangle once more.
	for crease: Dictionary in Logic.creases():
		for i in Logic.COUNT:
			if crease.to[i] >= 0:
				t.check(crease.to[crease.to[i]] == i and crease.side[i] != crease.side[crease.to[i]], "a crease is a mirror")
	var before := 0
	var seen := {}
	for number: int in range(1, count + 1) + [count + 1, count * 2 + 5, 5000]:
		var way := Game.shape(number)
		if number <= count:
			t.check(way.size() >= before, "shapes need more and more folds")
			before = way.size()
			t.check(not seen.has(Game.list()[number - 1]), "shape %d is new" % number)
			seen[Game.list()[number - 1]] = true
		t.check(way[0] == Logic.start(), "shape %d starts with the flat sheet" % number)
		for i in range(1, way.size()):
			var made := Array(Logic.folds(way[i - 1])).any(func(which: int) -> bool: return Logic.fold(way[i - 1], which) == way[i])
			t.check(made, "shape %d can be folded" % number)
	t.check(before - 1 == 5, "the last ones need five folds")
	# No shape needs fewer folds than it says: tried out for all up to three,
	# and for a few of the others.
	for number in range(1, 35):
		var way := Game.shape(number)
		if way.size() > 2:
			t.check(Logic.search(way[0], way[-1], way.size() - 2) < 0, "shape %d needs %d folds" % [number, way.size() - 1])
	var far := Game.shape(40 + int(Time.get_unix_time_from_system()) % 20)
	t.check(Logic.search(far[0], far[-1], far.size() - 2) < 0, "a later shape needs all its folds")

	var game: Node = t.open("fold_flat")
	var slowest := 0
	for number: int in [1, 5, 30, count]:
		game.deal(number)
		for i in 60:
			if not game.won:
				game.hint()
		t.check(game.won and game.folds == game.par and game.rating() < 3, "hints alone finish shape %d" % number)
	for i in 220:
		game.advance(t.DT)
	t.check(Save.best("fold_flat") == count, "a finished shape is saved")
	game.hud._close_panel(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for number in [12, 33, 70]:
		game.deal(number)
		for i in 5:
			if not game._open.is_empty():
				game.fold(game._open[rng.randi() % game._open.size()])
			# The pictures of the layers agree with the paper.
			for k in Logic.COUNT:
				t.check(game._layers[k].is_empty() == (game.sheet[k] == 0), "layers lie where the paper is")
			var all := 0
			for pile: Array in game._layers:
				all += pile.size()
			t.check(all == 64, "no paper is lost")
		for i in 60:
			if not game.won:
				if game._shown == -1 and not game.sheet in game.way:
					slowest = maxi(slowest, _time(Logic.search.bind(game.sheet, game.goal, 2)))
				game.hint()
		t.check(game.won, "hints lead out of a wrong way, shape %d" % number)
	print("fold_flat: slowest hint %.1f ms" % (slowest / 1000.0))
	t.check(slowest < 30000, "a hint is quick")
	for i in 220:
		game.advance(t.DT)
	game.hud._close_panel(true)

	# Every shape can be folded with a finger.
	game.refresh()
	for number in range(1, count + 1, 3):
		game.deal(number)
		while not game.won:
			var which := next(game)
			if not _drag_fold(game, which):
				t.check(false, "shape %d can be folded by dragging" % number)
				break
		t.check(game.rating() == 3, "the fewest folds are three stars")
	game.deal(6)
	var first: int = next(game)
	game.fold(first)
	game.undo()
	t.check(game.sheet == Logic.start() and game.folds == 0, "unfolding is free")
	var reached := {}
	for i in game._open.size():
		_press(game, "ui_right")
		reached[game._held] = true
	t.check(reached.size() == game._open.size(), "keys walk through the folds")
	var slope: Vector2 = Logic.creases()[game._held >> 1].way
	_press(game, "ui_down")
	t.check(Logic.creases()[game._held >> 1].way != slope, "down goes to another kind of crease")
	while game._held != first:
		_press(game, "ui_right")
	_press(game, "ui_accept")
	t.check(game.folds == 1, "and Space folds")
	game.free()


## Tries bits of paper until one of them, dragged to where it lands, makes the
## wanted fold.
func _drag_fold(game: Node, which: int) -> bool:
	for i in Logic.COUNT:
		if not game.sheet[i] or Logic.creases()[which >> 1].side[i] != which & 1:
			continue
		var at := (Logic.points(i)[0] + Logic.points(i)[1] + Logic.points(i)[2]) / 3.0
		var to := Game.over(at, which)
		if game.aim(at, to) == which:
			var folds: int = game.folds
			_touch(game, true, game.to_screen(at))
			var drag := InputEventScreenDrag.new()
			drag.position = game.to_screen(to)
			game._unhandled_input(drag)
			_touch(game, false, game.to_screen(to))
			return game.folds == folds + 1
	return false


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
