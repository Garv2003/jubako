extends RefCounted

const Game := preload("res://games/follow_that/follow_that.gd")

## How many moving things a person can keep hold of, and how easily one is mixed
## up with a neighbour that passes close by. Estimates.
const HOLD := {"10": 2.7, "20": 3.7, "24": 3.7, "50": 3.1}
const MIX := {"10": 0.055, "20": 0.026, "24": 0.026, "50": 0.038}
const THINK := {"10": 0.75, "20": 0.5, "24": 0.5, "50": 0.7}
const NEAR := 88.0

var person: RefCounted
var timid := false  # always stops at the first chance
var wild := false  # never looks
var _rng := RandomNumberGenerator.new()
var _level := 0
var _mind: Array[int] = []  # the sheep it believes are its own
var _touching := {}
var _goal := 5
var _wait := 0.0
var _set := false


func step(game: Node) -> void:
	game.advance(1.0 / 60)
	if game.over:
		return
	if game.level != _level or game.phase == Game.MEET:
		if not _set and person:
			_rng.seed = hash([person.age, game.pos, "follow_that"])
		_set = true
		_level = game.level
		_mind.assign(range(game.mine))
		_touching.clear()
		# Bolder while it feels easy, warier with mistakes behind.
		_goal = 1 if timid else 8 if person == null else clampi(roundi(_rng.randfn(5.6 - game.level * 0.2 - (3 - game.lives) * 0.7, 1.2)), 1, 8)
		_wait = 0.7
	match game.phase:
		Game.ROAM:
			if person:
				_track(game)
			if game.worth >= _goal:
				game.stop()
				_wait = 0.6
		Game.PICK:
			_wait -= 1.0 / 60
			if _wait <= 0.0:
				_wait = 0.3 if person == null else THINK[person.age] * _rng.randf_range(0.7, 1.4)
				var to: int = _mind.pop_front() if not _mind.is_empty() else 0
				if wild:
					to = _rng.randi() % game.pos.size()
				elif person and person.slips():
					to = _rng.randi() % game.pos.size()
				while to in game.picked:
					to = (to + 1) % game.pos.size()
				game.pick(to)


## Each time a stranger passes close, the eye may go along with the wrong one.
## Fast flocks and more sheep than the mind can hold make that likelier.
func _track(game: Node) -> void:
	for k in _mind.size():
		for j in game.pos.size():
			if j in _mind:
				continue
			var key: int = _mind[k] * 100 + j
			if game.pos[_mind[k]].distance_to(game.pos[j]) > NEAR:
				_touching.erase(key)
			elif not _touching.has(key):
				_touching[key] = true
				var risk: float = MIX[person.age] * pow(game.pace_now() / 130.0, 2.0)
				risk *= pow(2.2, game.mine - HOLD[person.age])
				if _rng.randf() < risk:
					_mind[k] = j
					break


func pose(game: Node) -> void:
	game.level = 5
	game._deal()
	for frame in 14:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	for number in 4:
		var good: Node = t.play("follow_that", number, 120.0)
		t.check(not good.over and good.lives == 3 and good.level >= 6, "sharp eyes never miss, run %d round %d" % [number, good.level])
		good.free()
	var points := 0
	for number in 6:
		var game: Node = t.open("follow_that", number)
		var bot: RefCounted = get_script().new()
		bot.wild = true
		bot._rng.seed = number
		for frame in 60 * 120:
			bot.step(game)
		t.check(game.over, "tapping any sheep loses, run %d" % number)
		points += game.score
		game.free()
	t.check(points < 6 * 30, "tapping any sheep earns little, %d" % points)

	# Nobody leaves the meadow, nobody hides behind another, whatever the speed.
	var game: Node = t.open("follow_that", 3)
	var least := 999.0
	var inside := true
	for number in [1, 6, 12, 25]:
		game.level = number
		game._deal()
		for frame in 60 * 12:
			game.advance(t.DT)
			if game.phase != Game.ROAM or game.roamed < 0.5:
				continue
			for i in game.pos.size():
				inside = inside and Game.MEADOW.has_point(game.pos[i])
				for j in i:
					least = minf(least, game.pos[i].distance_to(game.pos[j]))
	t.check(inside, "the flock stays in the meadow")
	t.check(least > 52.0, "two sheep never cover each other, nearest %.0f" % least)

	# Waiting pays more, up to a limit, and then the dog barks by itself.
	game.restart()
	for frame in 60 * 60:
		game.advance(t.DT)
		if game.phase == Game.PICK:
			break
	t.check(game.phase == Game.PICK and game.worth == Game.MOST_WORTH, "the longest wait pays most")
	game.pick(0)
	game.pick(0)
	t.check(game.score == Game.MOST_WORTH and game.picked.size() == 1, "one sheep counts once")
	game.pick(game.pos.size() - 1)
	t.check(game.lives == 2 and game.phase == Game.SHOW, "a stranger costs a mistake and the round ends")

	# Fingers and keys.
	game.restart()
	_until(game, t.DT)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = game.to_screen(Game.BUTTON.get_center())
	game._unhandled_input(touch)
	t.check(game.phase == Game.PICK and game.worth == 1, "a finger on the dog stops them")
	touch.position = game.to_screen(game.pos[1] + Vector2(14, 10))
	game._unhandled_input(touch)
	t.check(game.score == 1, "a finger picks a sheep")
	game.restart()
	_until(game, t.DT)
	_press(game, "ui_accept")
	t.check(game.phase == Game.PICK, "a key stops them")
	# Every sheep can be reached with the arrows.
	var seen := {}
	var queue: Array[int] = [game.cursor]
	while not queue.is_empty():
		var at: int = queue.pop_back()
		if seen.has(at):
			continue
		seen[at] = true
		for action in ["ui_left", "ui_right", "ui_up", "ui_down"]:
			game.cursor = at
			_press(game, action)
			queue.append(game.cursor)
	t.check(seen.size() == game.pos.size(), "the arrows reach all sheep")
	game.cursor = 1
	_press(game, "ui_accept")
	t.check(game.picked == [1], "a key picks a sheep")
	game.free()


func _until(game: Node, delta: float) -> void:
	for frame in 60 * 20:
		game.advance(delta)
		if game.phase == Game.ROAM and game.worth > 0:
			break


func _press(game: Node, action: String) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	game._unhandled_input(press)
