extends RefCounted

const Save := preload("res://shared/save.gd")
const Net := preload("res://games/loose_knots/net.gd")

var _wait := 0


## Moves one knot after another to where it frees most.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 40 == 0 and not game.won:
		var next: Array = game.better()
		game.move(next[0], next[1])
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(16)
	for i in 100:
		step(game)
	game.grab(3)
	game.pull(game.places[3] + Vector2(40, 30))


func run(t: RefCounted) -> void:
	var slowest := 0
	var before := 0
	for level: int in range(1, 61) + [80, 100, 200, 1000, 5000]:
		slowest = maxi(slowest, _time(Net.make.bind(level)))
		var net := Net.make(level)
		t.check(not net.is_empty() and net.flat.size() == Net.size_of(level), "net %d can be made" % level)
		t.check(net.flat.size() >= before, "nets grow")
		before = net.flat.size()
		t.check(Net.tangles(net.flat, net.ropes) == 0, "net %d can lie flat" % level)
		t.check(Net.tangles(net.places, net.ropes) > 0, "net %d starts tangled" % level)
		t.check(Net.whole(net.flat.size(), net.ropes), "net %d is in one piece" % level)
		var away := 0
		for knot in net.flat.size():
			away += int(net.flat[knot] != net.places[knot])
			t.check(net.ropes.filter(func(rope: Array) -> bool: return knot in rope).size() >= 2, "every knot has two ropes")
		t.check(away == net.par, "net %d can be done in %d moves" % [level, net.par])
	print("loose_knots: slowest net %.1f ms" % (slowest / 1000.0))
	t.check(slowest < 30000, "nets are made quickly")

	var game: Node = t.open("loose_knots")
	var longest := 0
	for level in [1, 6, 14, 25, 50, 120]:
		game.deal(level)
		game.refresh()
		var tries := 0
		while not game.won and tries < 60:
			if game._shown.is_empty():
				longest = maxi(longest, _time(game.better))
			game.hint()
			tries += 1
		t.check(game.won and game.moves <= game.places.size() + game.par, "hints alone loosen net %d, %d moves" % [level, game.moves])
		# From a complete mess, too.
		game.deal(level)
		for knot in game.places.size():
			game.places[knot] = Net.FIELD / 2.0 + Vector2.from_angle(knot * 2.4) * 280.0
		game._judge()
		tries = 0
		while not game.won and tries < 140:
			game.hint()
			tries += 1
		t.check(game.won, "and from any mess, net %d" % level)
	print("loose_knots: slowest hint %.1f ms" % (longest / 1000.0))
	t.check(longest < 30000, "a hint is quick")
	for i in 160:
		game.advance(t.DT)
	t.check(Save.best("loose_knots") == 120, "a finished net is saved")
	game.hud._close_panel(true)

	for level in range(1, 31):
		game.deal(level)
		for knot in game.places.size():
			if not game.won and game.places[knot] != game.flat[knot]:
				game.move(knot, game.flat[knot])
		t.check(game.won and game.rating() == 3, "each mixed knot once is three stars, net %d" % level)

	game.deal(5)
	game.refresh()
	var knot := 0
	while game.places[knot] == game.flat[knot]:
		knot += 1
	var start: Vector2 = game.places[knot]
	_touch(game, true, game.to_screen(start) + Vector2(12, 8))
	var drag := InputEventScreenDrag.new()
	drag.position = game.to_screen(Vector2(320, 400)) + Vector2(12, 8)
	game._unhandled_input(drag)
	_touch(game, false, drag.position)
	t.check(game.places[knot].distance_to(Vector2(320, 400)) < 1.0 and game.moves == 1, "a finger moves a knot")
	game.undo()
	t.check(game.places[knot] == start and game.moves == 0, "undo is free")
	_touch(game, true, game.to_screen(start))
	_touch(game, false, game.to_screen(start))
	t.check(game.moves == 0, "a tap is no move")
	var reached := {}
	for go in 200:
		_press(game, ["ui_left", "ui_right", "ui_up", "ui_down"][game.places.size() * go * 7 % 13 % 4])
		reached[game._cursor] = true
	t.check(reached.size() > 2, "keys walk from knot to knot")
	_press(game, "ui_accept")
	game.pull(game.places[game._held] + Vector2(60, 30))
	_press(game, "ui_accept")
	t.check(game._held < 0 and game.moves == 1, "and Space takes one up and lets it go")
	game.free()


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
