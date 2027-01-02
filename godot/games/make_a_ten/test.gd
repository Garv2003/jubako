extends RefCounted

const Save := preload("res://shared/save.gd")
const Field := preload("res://games/make_a_ten/field.gd")

var _wait := 0.0
var _goal := Rect2i()


## Finds a ten, drags over it a cell at a time and lets go.
func step(game: Node) -> void:
	_wait += 1.0 / 60
	if game.rest <= 0.0 and not game.over:
		if game.from == game.NOWHERE:
			if _wait > 1.1:
				_goal = Field.find(game.cells, true)
				game.begin(_goal.position)
				_wait = 0.0
		elif _wait > 0.12:
			_wait = 0.0
			var last: Vector2i = _goal.end - Vector2i.ONE
			if game.to == last:
				game.let_go()
			else:
				game.reach(game.to + (last - game.to).sign())
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	for i in 9:
		drag(game, game.boxes[i * 4 % game.boxes.size()])
	for i in 80:
		game.advance(1.0 / 60)
	for box: Rect2i in game.boxes:
		if box.get_area() == 4 and box.position.y in range(5, 9) and Field.total(game.cells, box) == 10:
			game.begin(box.position)
			game.reach(box.end - Vector2i.ONE)
			return


func drag(game: Node, box: Rect2i) -> void:
	game.begin(box.position)
	game.reach(box.end - Vector2i.ONE)
	game.let_go()


func run(t: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	var slowest := 0
	var look := 0
	var greedy := 0
	for number in 200:
		var made := {}
		slowest = maxi(slowest, _cost(func() -> void:
			rng.seed = number
			made.assign(Field.make(rng))))
		var cells: PackedInt32Array = made.cells
		t.check(cells.size() == 117 and not cells.has(0), "field %d is full" % number)
		var seen := {}
		for box: Rect2i in made.boxes:
			t.check(Field.total(cells, box) == 10, "every part of field %d makes ten" % number)
			for y in box.size.y:
				for x in box.size.x:
					seen[box.position + Vector2i(x, y)] = true
		t.check(seen.size() == 117, "the parts of field %d cover it" % number)
		if number < 25:  # somebody who never thinks ahead
			while true:
				var box := Field.find(cells, true)
				if number < 4:
					look = maxi(look, _cost(func() -> void: Field.find(cells, true)))
				if box.size == Vector2i.ZERO:
					break
				for y in range(box.position.y, box.end.y):
					for x in range(box.position.x, box.end.x):
						cells[y * 9 + x] = 0
			greedy += cells.count(0)
	print("      make_a_ten: a field in %.1f ms at most, a look for tens in %.1f ms, without a plan %d of 117 go" % [slowest / 1000.0, look / 1000.0, greedy / 25])
	t.check(slowest < 30000 and look < 30000, "no long pause")
	t.check(greedy / 25 >= 70, "most of a field goes without a plan")

	# find() against looking at every box.
	rng.seed = 3
	for number in 30:
		var cells := PackedInt32Array()
		for i in 117:
			cells.append(0 if rng.randf() < number / 32.0 else rng.randi_range(1, 9))
		var any := false
		for i in 117:
			for w in range(1, 10 - i % 9):
				for h in range(1, 14 - i / 9):
					any = any or Field.total(cells, Rect2i(i % 9, i / 9, w, h)) == 10
		var found := Field.find(cells)
		t.check(any == (found.size != Vector2i.ZERO) and (not any or Field.total(cells, found) == 10), "a ten is found if there is one")

	var game: Node = t.open("make_a_ten", 2)
	for i in 300:
		game.advance(t.DT)
	t.check(game.left == game.CLOCK, "the clock waits for the first touch")
	var box: Rect2i = game.boxes[0]
	game.begin(box.end - Vector2i.ONE)
	game.reach(box.position)
	t.check(game.sum == 10 and game.box() == box, "a box can be dragged from any corner")
	game.let_go()
	t.check(game.score == game.worth(box.get_area()) and game.numbers_left() == 117 - box.get_area(), "ten goes and pays")
	var before: int = game.score
	var other := Rect2i(0, 8, 9, 1)
	game.begin(other.position)
	game.reach(other.end - Vector2i.ONE)
	t.check(game.sum != 10, "a whole row is no ten here")
	game.let_go()
	t.check(game.score == before and game.numbers_left() == 117 - box.get_area(), "a wrong box costs nothing")
	t.check(game.worth(2) == 2 and game.worth(3) == 4 and game.worth(5) == 8, "more numbers pay a bonus")
	before = ceili(game.left)
	game.hint()
	t.check(Field.total(game.cells, game._shown) == 10 and game.left < before - 4, "a hint shows a ten for five seconds")
	game.clock()
	t.check(not game.timed and game.score > 0, "the clock goes off without losing the field")
	before = game.left
	for i in 600:
		game.advance(t.DT)
	t.check(game.left == before, "and stays off")
	game.clock()
	t.check(not game.timed, "one tap does not throw the field away")
	game.clock()
	t.check(game.timed and game.score == 0 and game.numbers_left() == 117, "the second deals a new one with the clock")
	# The same with keys: Space, arrows, Space.
	box = game.boxes[0]
	game._cursor = box.position
	var keys: Array[String] = ["ui_accept"]
	for i in box.size.x - 1:
		keys.append("ui_right")
	for i in box.size.y - 1:
		keys.append("ui_down")
	for key: String in keys + ["ui_accept"]:
		var event := InputEventAction.new()
		event.action = key
		event.pressed = true
		game._unhandled_input(event)
	t.check(game.score == game.worth(box.get_area()), "keys take a ten")
	game.restart()
	# All parts one after another empty the field.
	game.clock()
	var sum := 0
	for part: Rect2i in game.boxes:
		sum += game.worth(part.get_area())
		drag(game, part)
	t.check(game.numbers_left() == 0 and game.score == sum + game.SWEEP, "a field can go whole")
	for i in 150:
		game.advance(t.DT)
	t.check(game.over and Save.best("make_a_ten") == 0 and Save.best("make_a_ten_calm") == game.score, "a best without the clock is kept apart")
	game.free()

	Save.wipe()
	# No move left: 9s only.
	game = t.open("make_a_ten", 3)
	game.cells.fill(9)
	game.cells[0] = 1
	drag(game, Rect2i(0, 0, 2, 1))
	t.check(game.why == "No tens left" and game.rest > 0.0, "it says when no ten is left")
	game.free()
	# Somebody who drags without looking gets little.
	game = t.open("make_a_ten", 4)
	rng.seed = 4
	while not game.over:
		if game.rest <= 0.0:
			drag(game, Rect2i(rng.randi_range(0, 7), rng.randi_range(0, 11), 2, 1))
		for i in 60:
			game.advance(t.DT)
	var careless: int = game.score
	game.free()
	game = t.play("make_a_ten", 4, 130.0)
	t.check(game.over and game.score > 80 and game.score > careless * 2, "the bot gets %d, a careless player %d" % [game.score, careless])
	t.check(Save.best("make_a_ten") == maxi(game.score, careless), "the best is saved")
	print("      make_a_ten: the bot gets %d points, a careless player %d" % [game.score, careless])
	game.free()


## Microseconds for the same work, the best of three: other programs on a busy PC
## may interrupt one of them.
func _cost(work: Callable) -> int:
	var least := 1 << 40
	for i in 3:
		var began := Time.get_ticks_usec()
		work.call()
		least = mini(least, Time.get_ticks_usec() - began)
	return least
