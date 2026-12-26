extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/see_three/logic.gd")
const Game := preload("res://games/see_three/see_three.gd")

var _wait := 0


## Builds one certain tower after another.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 30 == 0 and not game.won:
		var next := Logic.next(game.side, game.clues, game.towers)
		game.pick(next.square)
		game.build(next.tall)
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(12)
	while game.towers.count(0) > 3:
		step(game)
	for i in 30:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	t.check(Logic.seen([1, 3, 2, 4]) == 3 and Logic.seen([4, 3, 2, 1]) == 1, "tall towers hide short ones")
	var count := Game.list().size()
	t.check(count >= 80, "enough cities, %d" % count)
	var before := 0
	var known := {}
	var began := Time.get_ticks_msec()
	for number: int in range(1, count + 1) + [count + 1, count + 90, count * 3, 5000]:
		var made := Game.city(number)
		var side := int(sqrt(made[0].size()))
		if number <= count:
			t.check(side >= before and side >= 3 and side <= 6, "cities grow")
			before = side
			t.check(not known.has(made), "city %d is new" % number)
			known[made] = true
		var views := Logic.views(side, made[0])
		for i in views.size():
			t.check(made[1][i] == 0 or made[1][i] == views[i], "the numbers of city %d are right" % number)
		for i in side * side:
			t.check(made[2][i] == 0 or made[2][i] == made[0][i], "and so are its first towers")
		for i in side * 2:
			var row := Array(Logic.lane(side, i)).map(func(square: int) -> int: return made[0][square])
			row.sort()
			t.check(row == range(1, side + 1), "no two alike in city %d" % number)
		# Certain thoughts that reach the end prove that there is one answer.
		if number <= 22 or number > count or Time.get_ticks_msec() - began < 2000:
			t.check(Logic.solve(side, made[1], made[2])[0], "city %d needs no guess" % number)
	for number in [1, 5, 14, 21]:
		var made := Game.city(number)
		t.check(_plain(int(sqrt(made[0].size())), made[1], made[2], made[2].duplicate(), 0) == 1, "city %d has one answer, counted" % number)

	var game: Node = t.open("see_three")
	var slowest := 0
	for number: int in [1, 12, 40, count]:
		game.deal(number)
		for i in 90:
			if not game.won:
				if game._shown.is_empty():
					slowest = maxi(slowest, _time(Logic.next.bind(game.side, game.clues, game.towers)))
				game.hint()
		t.check(game.won and game.towers == game.answer and game.rating() == 1, "hints alone finish city %d" % number)
	print("see_three: slowest hint %.1f ms" % (slowest / 1000.0))
	t.check(slowest < 30000, "a hint is quick")
	for i in 220:
		game.advance(t.DT)
	t.check(Save.best("see_three") == count, "a finished city is saved")
	game.hud._close_panel(true)

	game.deal(9)
	for i in 3000:
		if not game.won:
			step(game)
	t.check(game.won and game.rating() == 3, "thinking alone is three stars")
	for number in [9, 30, count]:
		game.deal(number)
		game.refresh()
		for square in game.side * game.side:
			t.check(game.square_at(game.to_screen(game._place(square))) == square, "every plot can be hit")
	t.check(game._pixels > 70.0, "plots are big enough for a finger, %d" % game._pixels)
	game.deal(9)
	game.refresh()
	var free: int = game.stands.rfind(0)
	_touch(game, game.to_screen(game._place(free)))
	_touch(game, game._keys[2].get_center())
	t.check(game.towers[free] == 3, "a finger picks a plot and a height")
	_touch(game, game._keys[2].get_center())
	t.check(game.towers[free] == 0, "the same key takes the tower away")
	_touch(game, game.to_screen(game._place(free)))
	t.check(game.towers[free] == 1, "tapping a plot again builds one floor")
	game.undo()
	game.undo()
	t.check(game.towers[free] == 3, "undo is free")
	var wrong: int = game.answer[free] % game.side + 1
	game.undo()
	game.build(wrong)
	game.hint()
	t.check(game._shown.square == free and game._shown.tall == 0, "a hint first finds a mistake")
	game.hint()
	t.check(game.towers[free] == 0, "and takes it away")
	game.look()
	for i in 60:
		game.advance(t.DT)
	game.refresh()
	t.check(game.looking and is_equal_approx(game._pitch, Game.LOW), "looking goes down to the street")
	game.build(2)
	t.check(game.towers[free] == 0, "nothing is built from there")
	for i in 5:
		_press(game, "ui_right")
	t.check(game.corner == 1, "and walks round the corners")
	for i in 90:
		game.advance(t.DT)
	t.check(absf(fposmod(game._yaw, 4.0) - 1.0) < 0.01, "the view follows")
	game.look()
	for i in 90:
		game.advance(t.DT)
	t.check(game._pitch == Game.HIGH and fposmod(game._yaw, 4.0) == 0.0, "and back up again")
	game.deal(30)
	game.refresh()
	game.pick(game.towers.find(0))
	_touch(game, game._keys[5].get_center())
	_touch(game, game._keys[1].get_center())
	t.check(game.noting and game.notes[game.picked] == 4 and game.towers[game.picked] == 0, "small numbers can be noted")
	game.toggle_notes()
	var at: int = game.picked
	_press(game, "ui_right")
	t.check(game.picked != at, "arrow keys walk over the plots")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_2
	game.pick(game.towers.find(0))
	at = game.picked
	game._unhandled_input(key)
	t.check(game.towers[at] == 2, "number keys build")
	game.free()


func _plain(side: int, clues: PackedInt32Array, stands: PackedInt32Array, towers: PackedInt32Array, square: int) -> int:
	if square == side * side:
		var views := Logic.views(side, towers)
		for i in views.size():
			if clues[i] and clues[i] != views[i]:
				return 0
		return 1
	var sum := 0
	for tall in ([stands[square]] if stands[square] else range(1, side + 1)):
		var fits := true
		for other in side * side:
			if other != square and (other < square or stands[other]) and towers[other] == tall and (other % side == square % side or other / side == square / side):
				fits = false
		if fits:
			towers[square] = tall
			sum += _plain(side, clues, stands, towers, square + 1)
			towers[square] = stands[square]
	return sum


func _press(game: Node, name: String) -> void:
	var press := InputEventAction.new()
	press.action = name
	press.pressed = true
	game._unhandled_input(press)


func _touch(game: Node, at: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.pressed = down
		event.position = at
		game._unhandled_input(event)


## For the pictures: some towers, seen from the street.
func street(game: Node) -> void:
	while game.towers.count(0) > 2:
		step(game)
	game.look()
	for i in 60:
		game.advance(1.0 / 60)


func beginner(game: Node) -> void:
	game.pick(3)
	game.build(2)
	game.pick(5)
	game.build(2)
	for i in 30:
		game.advance(1.0 / 60)
	game.hint()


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
