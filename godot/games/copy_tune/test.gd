extends RefCounted

const Game := preload("res://games/copy_tune/copy_tune.gd")

## Notes a person holds after one hearing, how many one more hearing adds, how
## often a note they are sure of is a wire off, and seconds per bird. Estimates.
const SPAN := {"10": 4.3, "20": 6.0, "24": 6.0, "50": 5.1}
const MORE := {"10": 1.8, "20": 2.5, "24": 2.5, "50": 2.1}
const OFF := {"10": 0.045, "20": 0.02, "24": 0.02, "50": 0.03}
const PACE := {"10": 1.0, "20": 0.75, "24": 0.75, "50": 1.0}

var person: RefCounted
var wild := false  # puts birds anywhere
var _rng := RandomNumberGenerator.new()
var _wait := 0.0
var _phase := -1
var _level := 0
var _heard := 0
var _plan: Array[int] = []


func step(game: Node) -> void:
	game.advance(1.0 / 60)
	if game.over:
		return
	if game.phase != _phase:
		_phase = game.phase
		if _phase == Game.BUILD:
			if game.level != _level or game.placed() == 0 and game.stars == Game.STARS:
				_level = game.level
				_heard = 0
			_learn(game)
			_wait = 0.7
	if game.phase != Game.BUILD:
		return
	_wait -= 1.0 / 60
	if _wait > 0.0:
		return
	_wait = 0.25 if person == null else PACE[person.age] * _rng.randf_range(0.7, 1.3)
	if _plan.is_empty():
		game.again()
		return
	for i in _plan.size():
		if _plan[i] != game.birds[i]:
			game.put(i, _plan[i] if _plan[i] >= 0 else game.birds[i])
			return
	game.sing()


## Makes up the tune from what stuck. Notes past the span are filled in near
## the one before. An empty plan asks to hear it again.
func _learn(game: Node) -> void:
	_heard += 1
	_plan.clear()
	if person and _level == 1 and _heard == 1:
		_rng.seed = hash([person.age, game.tune, "copy_tune"])
	var count: int = game.notes()
	var span := 99.0
	if person:
		span = _rng.randfn(SPAN[person.age], 0.8) + (_heard - 1) * MORE[person.age]
		# Birds that fly off one by one are harder to keep.
		span -= 0.25 * (Game.MOST - mini(game.trail(), Game.MOST)) * 0.5
		if count > span + 0.4 and game.stars > 1 and _rng.randf() < 0.85:
			return
	var known := 0
	var last := 1
	for wire: int in game.tune:
		if wire < 0:
			_plan.append(-1)
			continue
		known += 1
		var to := wire
		if wild:
			to = _rng.randi() % game.wires
		elif person:
			var hard := 1.0 + absi(wire - last) * 0.6
			if known > span and _rng.randf() < 0.55 or _rng.randf() < OFF[person.age] * hard or person.slips():
				to = clampi(wire + (1 if _rng.randf() < 0.5 else -1), 0, game.wires - 1)
		last = wire
		_plan.append(to)


func pose(game: Node) -> void:
	game.level = 5
	game._deal()
	game.phase = Game.BUILD
	game.tune.assign([0, 1, 3, 2, 1])
	game.steps = 5
	game.birds.assign([0, 1, 3, 2, 1])


func run(t: RefCounted) -> void:
	for number in 4:
		var good: Node = t.play("copy_tune", number, 120.0)
		t.check(not good.over and good.lives == 3 and good.level >= 9, "a perfect ear never misses, run %d tune %d" % [number, good.level])
		good.free()
	for number in 6:
		var game: Node = t.open("copy_tune", number)
		var bot: RefCounted = get_script().new()
		bot.wild = true
		bot._rng.seed = number
		for frame in 60 * 100:
			bot.step(game)
		t.check(game.over and game.score <= 24, "birds anywhere lose, run %d" % number)
		game.free()

	# Every tune can be built and is worth hearing.
	var game: Node = t.open("copy_tune", 3)
	var fine := true
	for number in 300:
		game.level = 1 + number % 25
		game._deal()
		fine = fine and game.tune.size() == game.steps and game.steps <= Game.MOST and game.notes() == Game.notes_at(game.level)
		var heights := {}
		for wire: int in game.tune:
			fine = fine and wire >= -1 and wire < game.wires
			heights[wire] = true
		heights.erase(-1)
		fine = fine and heights.size() >= 2 and game.tune[0] >= 0 and game.tune[-1] >= 0
	t.check(fine, "tunes fit the wires, start and end on a note, and move")

	# Stars go down with every hearing, never below one.
	game.restart()
	_until(game, t.DT)
	for i in 4:
		game.again()
		_until(game, t.DT)
	t.check(game.stars == 1, "hearing again costs a star, one is left")
	game.sing()
	t.check(game.phase == Game.BUILD, "it sings only when every bird is placed")
	for i in game.tune.size():
		game.put(i, game.tune[i])
	game.sing()
	for frame in 60 * 8:
		game.advance(t.DT)
		if game.phase == Game.CHEER:
			break
	t.check(game.score == 3, "one star times three birds, got %d" % game.score)
	_until(game, t.DT)
	for i in game.tune.size():
		game.put(i, (game.tune[i] + 1) % game.wires)
	game.sing()
	for frame in 60 * 8:
		game.advance(t.DT)
		if game.phase == Game.SHOW:
			break
	t.check(game.lives == 2 and game.phase == Game.SHOW, "a wrong tune is shown right")

	# The page of one's own leaves the tune alone.
	game.restart()
	_until(game, t.DT)
	game.put(0, 1)
	var before: Array = [game.steps, game.wires, game.birds.duplicate(), game.tune.duplicate(), game.lives]
	game.write_own()
	for i in 7:
		game.put(i, i % 6)
	game.sing()
	for frame in 60 * 8:
		game.advance(t.DT)
	t.check(game.singing and game.phase == Game.OWN, "one's own tune goes round and round")
	game.write_own()
	t.check(before == [game.steps, game.wires, game.birds.duplicate(), game.tune.duplicate(), game.lives], "the game goes on where it was")
	game.write_own()
	t.check(game.birds == [0, 1, 2, 3, 4, 5, 0], "one's own tune is kept")

	# Fingers and keys.
	game.restart()
	_until(game, t.DT)
	for i in game.tune.size():
		_touch(game, game.to_screen(game.spot(i, game.tune[i]) - Vector2(0, 30)))
	t.check(game.birds == game.tune, "fingers place birds")
	var drag := InputEventScreenDrag.new()
	drag.position = game.to_screen(game.spot(2, 1) - Vector2(0, 30))
	game._unhandled_input(drag)
	t.check(game.birds[2] == 1, "a bird follows the finger")
	_touch(game, game.to_screen(Game.BUTTONS[1].get_center()))
	t.check(game.phase == Game.SING, "a finger makes them sing")
	game.restart()
	_until(game, t.DT)
	for i in game.tune.size():
		while game.cursor.x != i:
			_press(game, "ui_right")
		while game.cursor.y != game.tune[i]:
			_press(game, "ui_down" if game.cursor.y > game.tune[i] else "ui_up")
		_press(game, "ui_accept")
	t.check(game.birds == game.tune, "keys place birds")
	while game.cursor.y >= 0:
		_press(game, "ui_down")
	_press(game, "ui_accept")
	t.check(game.phase == Game.SING, "a key makes them sing")
	game.free()


func _until(game: Node, delta: float) -> void:
	for frame in 60 * 30:
		game.advance(delta)
		if game.phase == Game.BUILD:
			break


func _touch(game: Node, at: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = at
	game._unhandled_input(touch)


func _press(game: Node, action: String) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	game._unhandled_input(press)
