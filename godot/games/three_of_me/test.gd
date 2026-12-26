extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/three_of_me/logic.gd")
const Game := preload("res://games/three_of_me/three_of_me.gd")

var _wait := 0


## Walks the shortest way, one self after another.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 14 == 0 and not game.won:
		var wanted: String = game.answer[game.past.size()]
		if game.walk.length() < wanted.length():
			game.order(wanted[game.walk.length()])
		else:
			game.rewind()
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(12)
	while game.past.is_empty() or game.walk.length() < 3:
		step(game)
	for i in 30:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	var count := Game.list().size()
	t.check(count >= 80, "enough rooms, %d" % count)
	var known := {}
	for number: int in range(1, count + 1) + [count + 1, count + 45, count + 90, count + 170, 5000]:
		var made := Game.chamber(number)
		var room := Logic.read(made[0])
		if number <= count:
			t.check(not known.has(made[0]), "room %d is new" % number)
			known[made[0]] = true
		t.check(room.start >= 0 and room.door >= 0 and room.wide <= 7 and room.high <= 7, "room %d has a start and a door" % number)
		t.check(made[1].size() >= 2 and made[1].size() <= 3, "room %d needs two or three" % number)
		var earlier := []
		for i in made[1].size():
			var spots := Logic.walk(room, earlier, made[1][i])
			t.check(not spots.is_empty(), "room %d: walk %d can be done" % [number, i + 1])
			t.check((not spots.is_empty() and spots[-1] == room.door) == (i == made[1].size() - 1), "room %d: the last walk, and only that, ends at the door" % number)
			earlier.append(spots)
		t.check(Logic.way(room, [], room.start, 0, room.door, true) == "-", "nobody gets out of room %d alone" % number)
	# That two are not enough where three are said to be: every place and turn
	# of a pair, searched here once more with the rules of the game.
	var began := Time.get_ticks_msec()
	for number: int in range(20, 60):
		if Time.get_ticks_msec() - began > 1200:
			break
		var made := Game.chamber(number)
		if made[1].size() == 3 and Logic.read(made[0]).tiles.count("#") >= 17:
			t.check(not _pair(Logic.read(made[0])), "two are not enough in room %d" % number)

	var game: Node = t.open("three_of_me")
	for number: int in [1, 3, 9, 30, 55, count, count + 7]:
		game.deal(number)
		for i in 150:
			if not game.won:
				game.hint()
				game._rush()
		t.check(game.won and game.past.size() == game.par - 1, "hints alone finish room %d" % number)
		t.check(game.rating() == 1, "for one star")
	for i in 220:
		game.advance(t.DT)
	t.check(Save.best("three_of_me") == count + 7, "a finished room is saved")
	game.hud._close_panel(true)
	# Hints find the way back after nonsense.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for number in [2, 8, 21, 48, 70]:
		game.deal(number)
		for i in 60:
			if game.won:
				break
			game.order("LRUDW"[rng.randi_range(0, 4)])
			if rng.randf() < 0.08:
				game.rewind()
			t.check(game.past.size() < game.most, "never more than allowed")
		for i in 200:
			if not game.won:
				game.hint()
				game._rush()
		t.check(game.won, "hints lead out of a muddle, room %d" % number)
	for i in 300:
		game.advance(t.DT)
	game.hud._close_panel(true)

	game.deal(1)
	for i in 1500:
		if not game.won:
			step(game)
	t.check(game.won and game.rating() == 3, "the fewest selves without a hint are three stars")
	for i in 300:
		game.advance(t.DT)
	game.hud._close_panel(true)

	# By touch: the plate, rewind, wait on oneself, the door.
	game.deal(1)
	game.refresh()
	_tap(game, _at(game, "a"))
	_rest(t, game)
	t.check(game.here == game.room.plates[0][0] and game.walk == "LL", "a tap walks to a square")
	_tap(game, _at(game, "E"))
	_rest(t, game)
	t.check(not game.won, "the gate holds while the plate is left")
	_tap(game, game._pads[1].get_center())
	t.check(game.past == PackedStringArray(["LL"]) and game.walk == "", "rewinding makes a second self")
	_tap(game, _at(game, "E"))
	_rest(t, game)
	t.check(game.won and game.rating() == 3, "and then the way is open")
	for i in 300:
		game.advance(t.DT)
	game.hud._close_panel(true)
	game.deal(2)
	game.refresh()
	_tap(game, _at(game, "a"))
	_tap(game, game._pads[1].get_center())
	_tap(game, _at(game, "E"))
	_rest(t, game)
	t.check(not game.won and game.walk == "", "no way while the gate is shut")
	_tap(game, _at(game, "S"))
	t.check(game.walk == "W", "a tap on oneself waits")
	game.undo()
	t.check(game.walk == "", "undo takes a turn back")
	_touch(game, true, game._pads[0].get_center())
	_rest(t, game)
	_touch(game, false, game._pads[0].get_center())
	t.check(game.walk.length() > 3, "holding Wait goes on waiting")

	# By keys and by swipe.
	game.deal(2)
	for key: String in ["ui_left", "ui_left"]:
		_press(game, key)
	t.check(game.walk == "LL", "arrows walk")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	game._unhandled_input(enter)
	t.check(game.past.size() == 1, "Enter rewinds")
	_press(game, "ui_accept")
	_press(game, "ui_accept")
	t.check(game.walk == "WW", "Space waits")
	game.refresh()
	_touch(game, true, Vector2(300, 600))
	_touch(game, false, Vector2(310, 760))
	_touch(game, true, Vector2(300, 600))
	_touch(game, false, Vector2(310, 760))
	t.check(game.won, "a swipe is a step")
	for i in 300:
		game.advance(t.DT)
	game.hud._close_panel(true)

	# One self more is allowed, then the last walk only starts anew.
	game.deal(1)
	for i in 3:
		game.order("L")
		game.rewind()
	t.check(game.past.size() == 2 and game.walk == "", "three at most in a room for two")
	game.clear()
	t.check(game.past.is_empty(), "start over")
	game.undo()
	t.check(game.past.size() == 2, "can be taken back, too")
	game.free()


## Whether two selves can do it, by trying everything.
static func _pair(room: Dictionary) -> bool:
	var line := [Vector2i(room.start, room.start)]
	var seen := {line[0]: true}
	var i := 0
	while i < line.size():
		var here: Vector2i = line[i]
		i += 1
		var firsts := []
		var seconds := []
		for letter in "WLRUD":
			var a := Logic.next(room, here.x, letter)
			if a >= 0 and a != room.door and (a == here.x or not Logic.shut(room, a, [here.x])):
				firsts.append(a)
			var b := Logic.next(room, here.y, letter)
			if b >= 0 and (b == here.y or not Logic.shut(room, b, [here.x, here.y])):
				seconds.append(b)
		if room.door in seconds:
			return true
		for a: int in firsts:
			for b: int in seconds:
				var to := Vector2i(a, b)
				if not seen.has(to):
					seen[to] = true
					line.append(to)
	return false


func _at(game: Node, tile: String) -> Vector2:
	return game._corner + game._middle(game.room.tiles.find(tile)) * game._unit


func _rest(t: RefCounted, game: Node) -> void:
	for i in 120:
		game.advance(t.DT)


func _tap(game: Node, at: Vector2) -> void:
	_touch(game, true, at)
	_touch(game, false, at)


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
