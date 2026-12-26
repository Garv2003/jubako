extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/turn_the_room/logic.gd")
const Game := preload("res://games/turn_the_room/turn_the_room.gd")

var _wait := 0


## Goes the shortest way.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 60 == 0 and not game.won:
		var found := Logic.solve(game.room, game.things, game.turns)
		game.turn(1 if found.way[0] == "R" else -1)
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(12)
	game.turn(1)
	for i in 11:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	var count := Game.list().size()
	t.check(count >= 80, "enough rooms, %d" % count)
	var seen := {}
	var slowest := 0
	for number: int in range(1, count + 1) + [count + 1, count + 2, count * 2, 777, 5000]:
		var made := Game.chamber(number)
		var room := Logic.read(made[0])
		if number <= count:
			t.check(not seen.has(made[0]), "room %d is new" % number)
			seen[made[0]] = true
		t.check(room.door >= 0 and room.keys >= 1, "room %d has a key and a door" % number)
		t.check(Logic.fall(room, room.things, 0) == room.things, "in room %d nothing hangs in the air" % number)
		# The way in the file works, and none is shorter.
		var things: PackedInt32Array = room.things
		var turns := 0
		for letter in made[1]:
			t.check(not Logic.out(room, things), "room %d is not over early" % number)
			turns = posmod(turns + (1 if letter == "R" else -1), 4)
			things = Logic.fall(room, things, turns)
		t.check(Logic.out(room, things), "room %d can be done" % number)
		slowest = maxi(slowest, _time(Logic.solve.bind(room, room.things, 0)))
		var found := Logic.solve(room, room.things, 0)
		t.check(found.found and found.way.length() == made[1].length(), "room %d needs %d turns" % [number, made[1].length()])
	print("turn_the_room: slowest search %.1f ms" % (slowest / 1000.0))
	t.check(slowest < 30000, "a hint is quick")
	for number in 4:
		t.check(Game.chamber(number + 1)[1].length() <= 3, "the first rooms are short")

	# A plain check of falling: a crate lands on a crate, a wall stops both.
	var small := Logic.read("C.K/C../#D.")
	var fell := Logic.fall(small, small.things, 0)
	t.check(fell == PackedInt32Array([8, 0, 3]), "crates rest on walls and on each other")
	small = Logic.read("K../.../D..")
	t.check(Logic.out(small, Logic.fall(small, small.things, 0)), "a key falls out through the door")
	small = Logic.read("K../D../C..")
	t.check(Logic.out(small, Logic.fall(small, small.things, 0)), "even in passing")
	small = Logic.read("K../.../C..")
	small.door = 6
	t.check(not Logic.out(small, Logic.fall(small, small.things, 0)), "but not past a crate")

	var game: Node = t.open("turn_the_room")
	for number: int in [1, 4, 20, count]:
		game.deal(number)
		for i in 60:
			if not game.won:
				game.hint()
		t.check(game.won and game.moves == game.par, "hints alone finish room %d the shortest way" % number)
		t.check(game.rating() < 3, "but not for three stars")
	for i in 220:
		game.advance(t.DT)
	t.check(Save.best("turn_the_room") == count, "a finished room is saved")
	game.hud._close_panel(true)
	# Turns made at random never break a room, and hints find a way back.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for number in [7, 26, 60]:
		game.deal(number)
		for i in 9:
			game.turn(1 if rng.randf() < 0.5 else -1)
		for i in 120:
			if not game.won:
				game.hint()
		t.check(game.won, "hints lead out of a muddle, room %d" % number)
	for i in 1500:
		if game.hud.is_open():
			break
		game.advance(t.DT)
	game.hud._close_panel(true)

	game.deal(5)
	for i in 1200:
		if not game.won:
			step(game)
	t.check(game.won and game.rating() == 3, "the shortest way is three stars")
	for i in 300:
		game.advance(t.DT)
	game.hud._close_panel(true)
	game.deal(5)
	game.refresh()
	_touch(game, true, game._pads[1].get_center())
	_touch(game, false, game._pads[1].get_center())
	t.check(game.turns == 1 and game.moves == 1, "a button turns the room")
	_touch(game, true, game._middle)
	_touch(game, false, game._middle - Vector2(120, 10))
	t.check(game.turns == 0 and game.moves == 2, "a swipe turns it, too")
	game.undo()
	t.check(game.turns == 1 and game.moves == 1, "undo is free")
	var press := InputEventAction.new()
	press.action = "ui_left"
	press.pressed = true
	game._unhandled_input(press)
	t.check(game.turns == 0, "and so do the arrow keys")
	for i in 120:
		game.advance(t.DT)
	t.check(is_equal_approx(game._angle, game._aim) and game._landed, "everything comes to rest")
	game.free()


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
