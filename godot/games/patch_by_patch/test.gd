extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/patch_by_patch/logic.gd")
const Game := preload("res://games/patch_by_patch/patch_by_patch.gd")

var _wait := 0


## Draws the right patches from corner to corner, as a finger would.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 10 == 0 and not game.won:
		var next: Rect2i = game.answer[range(game.patches.size()).filter(func(k: int) -> bool: return game.patches[k] != game.answer[k])[0]]
		if game._from == Game.NONE:
			game.grab(next.position)
		elif game._to != next.end - Vector2i.ONE:
			game.reach(game._to + (next.end - Vector2i.ONE - game._to).sign())
		else:
			game.release()
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(16)
	while game.laid() < game.patches.size() - 3:
		step(game)
	while game.draft().get_area() < 2:
		step(game)
	for i in 40:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	var count := Game.list().size()
	t.check(count >= 100, "enough cloths, %d" % count)
	var seen := {}
	var before := 0
	for number in range(1, count + 1) + [count + 1, count * 2, 5000]:
		var cloth := Game.cloth(number)
		t.check(not seen.has(str(cloth)), "cloth %d is new" % number)
		seen[str(cloth)] = true
		var area: int = cloth.wide * cloth.tall
		t.check(number > count or area >= before, "cloths grow")
		before = area
		var sum := 0
		for k: int in cloth.sizes.size():
			sum += cloth.sizes[k]
			t.check(cloth.patches[k].has_point(cloth.spots[k]) and cloth.sizes[k] > 1, "a number lies in its patch")
		t.check(sum == area, "patches fill the cloth")
		var found := Logic.search(cloth)
		t.check(found.found.size() == 1 and found.guesses < 3000, "cloth %d has one answer" % number)
		for k: int in cloth.sizes.size():
			t.check(found.found.size() == 1 and found.found[0][k] == cloth.patches[k], "and it is the one we know")
	# Two twos side by side in a square can lie both ways.
	var loose := {"wide": 2, "tall": 2, "spots": [Vector2i(0, 0), Vector2i(1, 1)], "sizes": [2, 2]}
	t.check(Logic.search(loose).found.size() == 2, "a cloth with two answers is noticed")

	var game: Node = t.open("patch_by_patch")
	for number: int in [1, 30, count, count + 9]:
		game.deal(number)
		for i in 99:
			if not game.won:
				game.hint()
		t.check(game.won and game.rating() == 1, "hints alone finish cloth %d, for one star" % number)
	for i in 160:
		game.advance(t.DT)
	t.check(Save.best("patch_by_patch") == count + 9, "a finished cloth is saved")
	game.hud._close_panel(true)
	for number in [1, 20, 100]:
		game.deal(number)
		for i in 9000:
			if not game.won:
				step(game)
		t.check(game.won and game.rating() == 3, "no hints is three stars, cloth %d" % number)
	_rules(t, game)
	game.free()


## A square of its own: 2 0 / 0 2, where both ways are right.
func _rules(t: RefCounted, game: Node) -> void:
	game.deal(1)
	game.wide = 2
	game.tall = 2
	game.spots = [Vector2i(0, 0), Vector2i(1, 1)]
	game.sizes = [2, 2]
	game.answer = [Rect2i(0, 0, 2, 1), Rect2i(0, 1, 2, 1)]
	game.patches = [Rect2i(), Rect2i()]
	game.refresh()
	_touch(game, true, Vector2i(1, 0))
	_drag(game, Vector2i(0, 0))
	_touch(game, false, Vector2i(0, 0))
	t.check(game.patches[0] == Rect2i(0, 0, 2, 1), "a finger lays a patch, from any corner")
	_touch(game, true, Vector2i(0, 0))
	_drag(game, Vector2i(1, 1))
	_touch(game, false, Vector2i(1, 1))
	t.check(game.laid() == 1, "a patch with two numbers does not stay")
	_touch(game, true, Vector2i(1, 0))
	_drag(game, Vector2i(1, 1))
	_touch(game, false, Vector2i(1, 1))
	t.check(game.patches == [Rect2i(), Rect2i(1, 0, 1, 2)], "a new patch takes away what lies under it")
	game.undo()
	t.check(game.patches[0] == Rect2i(0, 0, 2, 1) and game.laid() == 1, "undo brings both back")
	_touch(game, true, Vector2i(1, 0))
	_touch(game, false, Vector2i(1, 0))
	t.check(game.laid() == 0, "a tap takes a patch off")
	game.lay(Rect2i(1, 0, 1, 2))
	game.hint()
	game.hint()
	t.check(game.laid() == 0, "a hint takes away a wrong patch")
	game.lay(Rect2i(0, 0, 2, 1))
	game._cursor = Vector2i(0, 0)
	for name in ["ui_down", "ui_accept", "ui_right", "ui_accept"]:
		_press(game, name)
	t.check(game.won, "keys lay patches")


func _press(game: Node, name: String) -> void:
	var press := InputEventAction.new()
	press.action = name
	press.pressed = true
	game._unhandled_input(press)


func _touch(game: Node, down: bool, at: Vector2i) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = down
	event.position = game._centre(at)
	game._unhandled_input(event)


func _drag(game: Node, to: Vector2i) -> void:
	var event := InputEventScreenDrag.new()
	event.position = game._centre(to)
	game._unhandled_input(event)
