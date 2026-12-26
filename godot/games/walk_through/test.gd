extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/walk_through/logic.gd")
const Game := preload("res://games/walk_through/walk_through.gd")

var _wait := 0


## Writes the shortest plan and presses Go.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 24 == 0 and not game.won and not game.running:
		var next: Dictionary = game.advice()
		match next.what:
			"go":
				game.go()
			"add":
				game.add(next.order, next.line, next.index)
			"out":
				game.remove(next.line, next.index)
			"times":
				game.again(next.line, next.times)
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(33)
	while not game.running:
		step(game)
	while game.lit.size() < 2:
		step(game)
	for i in 12:
		step(game)


func run(t: RefCounted) -> void:
	var count := Game.list().size()
	t.check(count >= 80, "enough floors, %d" % count)
	var known := {}
	for number: int in range(1, count + 1) + [count + 1, count + 45, count + 90, count + 130, count + 170, 5000]:
		var made := Game.storey(number)
		var place := Logic.read(made[0])
		if number <= count:
			t.check(not known.has(made[0]), "floor %d is new" % number)
			known[made[0]] = true
			t.check(place.wide <= 7 and place.high <= 5, "floor %d fits" % number)
		var plan := Logic.plan(made[2])
		t.check(plan.size() <= made[1], "floor %d has lines enough" % number)
		for line: Array in plan:
			t.check(line[0].length() in range(1, 7) and line[1] in range(1, 7), "and each line fits")
		t.check(Logic.write(plan) == made[2], "a plan can be written down")
		t.check(Logic.play(place, plan) == "won", "the plan for floor %d lights all lamps" % number)
		t.check(made[3] <= made[1] * Logic.LONG or number == 5, "floor %d can be done with a plain list" % number)
		if number <= 26:
			var plain := _plain(place)
			t.check(plain.length() == made[3], "floor %d: the plain list is %d long" % [number, made[3]])
	# That no shorter plan of one line does it, counted here once more.
	for number in range(6, 12):
		var made := Game.storey(number)
		t.check(not _shorter(Logic.read(made[0]), Logic.cost(Logic.plan(made[2])) - 1), "no shorter line in floor %d" % number)

	var game: Node = t.open("walk_through")
	for number: int in [1, 5, 30, count, count + 9]:
		game.deal(number)
		game.add("L")
		for i in 60:
			if not game.won and not game.running:
				game.hint()
			for k in 30:
				game.advance(t.DT)
			if game.won:
				break
		_until(t, game)
		t.check(game.won and game.rating() == 1, "hints alone finish floor %d for one star" % number)
		for i in 220:
			game.advance(t.DT)
		t.check(game.hud.is_open(), "and it ends")
		game.hud._close_panel(true)
	t.check(Save.best("walk_through") == count + 9, "a finished floor is saved")

	game.deal(5)
	for i in 1500:
		if not game.won:
			step(game)
	t.check(game.won and game.rating() == 3, "the shortest plan is three stars")
	for i in 300:
		game.advance(t.DT)
	game.hud._close_panel(true)

	# A plain list wins as well, for fewer stars.
	game.deal(24)
	for letter in _plain(game.place):
		game.add(letter)
	game.go()
	_until(t, game)
	t.check(game.won and game.rating() < 3, "a plain list works too")
	for i in 300:
		game.advance(t.DT)
	game.hud._close_panel(true)

	# The first wrong order is marked.
	game.deal(3)
	for letter in "SSS":
		game.add(letter)
	game.go()
	_until(t, game)
	t.check(not game.won and game.wrong == Vector2i(0, 1) and game.at == game.place.at + 1, "a step into a crate is wrong")
	game.remove(0, 1)
	t.check(game.wrong.x < 0 and game.at == game.place.at, "a change sends it home")
	game.undo()
	t.check(game.lines[0][0] == "SSS", "undo is free")
	game.clear()
	t.check(Logic.cost(game.lines) == 0, "clear")

	# By touch.
	game.deal(7)
	game.refresh()
	_drag(game, game._keys[0].get_center(), game._keys[0].get_center())
	_drag(game, game._keys[1].get_center(), game._keys[1].get_center())
	t.check(game.lines[0][0] == "SL", "taps add orders")
	_drag(game, game._keys[3].get_center(), _slot(game, 0, 0))
	t.check(game.lines[0][0] == "JSL", "an order can be dragged between")
	_drag(game, _slot(game, 0, 0), _slot(game, 1, 0))
	t.check(game.lines[0][0] == "SL" and game.lines[1][0] == "J", "and to another line")
	_drag(game, _slot(game, 0, 1), Vector2(300, 300))
	t.check(game.lines[0][0] == "S", "and out")
	_drag(game, _slot(game, 0, 0), _slot(game, 0, 0))
	t.check(game.lines[0][0] == "", "a tap takes it out")
	_drag(game, _slot(game, 1, 6), _slot(game, 1, 6))
	t.check(game.lines[1][1] == 2, "a tap on x1 makes it x2")
	_drag(game, _slot(game, 0, 3), _slot(game, 0, 3))
	t.check(game.line == 0, "a tap picks a line")
	for i in 14:
		game.add("S")
	t.check(game.lines[0][0].length() == 6 and game.lines[1][0].length() == 6, "a full line flows over, and never too far")
	# By keys.
	game.deal(1)
	for key in ["ui_up", "ui_up", "ui_accept"]:
		var event := InputEventAction.new()
		event.action = key
		event.pressed = true
		game._unhandled_input(event)
	_until(t, game)
	t.check(game.won and game.rating() == 3, "keys do it all")
	game.free()


func _until(t: RefCounted, game: Node) -> void:
	for i in 3000:
		if not game.running and game._age > 0.5:
			return
		game.advance(t.DT)


func _slot(game: Node, line: int, index: int) -> Vector2:
	return game._rows[line].position + Vector2((index + 0.5) * game._slot, 40)


func _drag(game: Node, from: Vector2, to: Vector2) -> void:
	_touch(game, true, from)
	if from != to:
		var event := InputEventScreenDrag.new()
		event.position = to
		game._unhandled_input(event)
	_touch(game, false, to)


func _touch(game: Node, down: bool, at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = down
	event.position = at
	game._unhandled_input(event)


## The shortest list without any repeats.
static func _plain(place: Dictionary) -> String:
	var line := [[place.at, place.way, 0, ""]]
	var seen := {[place.at, place.way, 0]: true}
	var i := 0
	while i < line.size():
		var here: Array = line[i]
		i += 1
		for order in "SJLR":
			var to := Logic.act(place, here[0], here[1], order)
			if to[0] < 0:
				continue
			var lit: int = here[2]
			var lamp: int = place.lamps.find(to[0])
			if lamp >= 0:
				lit |= 1 << lamp
			if lit == (1 << place.lamps.size()) - 1:
				return here[3] + order
			var name := [to[0], to[1], lit]
			if not seen.has(name):
				seen[name] = true
				line.append([to[0], to[1], lit, here[3] + order])
	return ""


## Whether one line of at most so many orders does it.
static func _shorter(place: Dictionary, most: int) -> bool:
	var bodies := [""]
	for i in most:
		var longer := []
		for body: String in bodies:
			for order in "SJLR":
				if Logic.play(place, [[body + order, Logic.TIMES]]) == "won":
					return true
				longer.append(body + order)
		bodies = longer
	return false
