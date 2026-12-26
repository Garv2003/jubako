extends RefCounted

const Game := preload("res://games/back_to_door/back_to_door.gd")
const House := preload("res://games/back_to_door/house.gd")

## Turns a person can say back in the other order, seconds to decide at a fork,
## how often left and right get mixed up, and how sure they must feel to go
## deeper. Estimates.
const SPAN := {"10": 2.7, "20": 4.2, "24": 4.2, "50": 3.4}
const THINK := {"10": 1.0, "20": 0.7, "24": 0.7, "50": 1.0}
const MIXED := {"10": 0.10, "20": 0.05, "24": 0.05, "50": 0.07}

var person: RefCounted
var wild := false  # takes any way out and never uses chalk
var bold := true
var _rng := RandomNumberGenerator.new()
var _wait := 0.6
var _house: RefCounted
var _span := 99.0
var _seen := 0  # forks on the way in
var _known := {}  # fork -> way that is remembered, right or wrong
var _tried := {}  # fork -> ways that led nowhere
var _last := Vector2i(-1, -1)


func step(game: Node) -> void:
	game.advance(1.0 / 60)
	if game.over:
		return
	if game.house != _house:
		if person and _house == null:
			_rng.seed = hash([person.age, game.house.route, "back"])
		_house = game.house
		_seen = 0
		_known.clear()
		_tried.clear()
		_last = Vector2i(-1, -1)
		_span = maxf(1.5, _rng.randfn(SPAN[person.age], 0.7)) if person else 99.0
	if game.phase == Game.LOST:
		if game._time > 2.0:
			game.go_on()
		return
	if not game.still() or not game.phase in [Game.IN, Game.CHOOSE, Game.OUT]:
		_wait = 0.25 if person == null else THINK[person.age] * _rng.randf_range(0.7, 1.4)
		return
	_wait -= 1.0 / 60
	if _wait > 0.0:
		return
	_wait = 0.25 if person == null else THINK[person.age] * _rng.randf_range(0.7, 1.4)
	match game.phase:
		Game.CHOOSE: game.choose(not _dares(game))
		Game.IN: _walk_in(game)
		Game.OUT: _walk_out(game)


## Goes for the big lamp while the way so far still feels easy.
func _dares(game: Node) -> bool:
	if person == null or wild:
		return bold
	return game.house.forks.size() <= _span + 2.0 + _rng.randf_range(-0.5, 0.5)


func _walk_in(game: Node) -> void:
	var fork: bool = game.house.ways(game.cell).size() > 2
	if fork and game.cell != _last:
		_last = game.cell
		_seen += 1
		var home: int = game.way_home(game.cell)
		if _seen <= _span:
			_known[game.cell] = home
			if person and (_rng.randf() < MIXED[person.age] or person.slips()):
				_known[game.cell] = _other(game, home)
		elif not wild and game.chalk > 0 and not game.marks.has(game.cell):
			game.mark()
			return
	game.go(game.way_in())


func _other(game: Node, not_this: int) -> int:
	var ways: Array = game.house.ways(game.cell).filter(func(way: int) -> bool: return way != not_this)
	return ways[_rng.randi() % ways.size()]


func _walk_out(game: Node) -> void:
	var cell: Vector2i = game.cell
	var ways: Array = game.house.ways(cell)
	if ways.size() == 1:
		game.go(ways[0])
		return
	if wild:
		game.go(ways[_rng.randi() % ways.size()])
		return
	if person == null or game.marks.has(cell):
		game.go(game.way_home(cell))
		return
	var tried: Array = _tried.get(cell, [])
	if game.walked.size() > 1:
		# Where it came from is no way on, unless all others failed.
		var from: int = House.way_between(cell, game.walked[-2])
		if not from in tried:
			tried.append(from)
	_tried[cell] = tried
	var way: int = _known.get(cell, -1)
	if way < 0 or way in tried:
		var left := ways.filter(func(one: int) -> bool: return not one in tried)
		way = left[_rng.randi() % left.size()] if not left.is_empty() else ways[_rng.randi() % ways.size()]
	game.go(way)


func pose(game: Node) -> void:
	game.level = 1
	game.go(game.way_in())
	for frame in 60 * 6:
		game.advance(1.0 / 60)
		if game.still():
			break


func run(t: RefCounted) -> void:
	for number in 4:
		var good: Node = t.play("back_to_door", number, 120.0)
		t.check(not good.over and good.lives == Game.LIVES and good.level >= 5, "a perfect memory always gets home, run %d night %d" % [number, good.level])
		t.check(good.score >= (good.level - 1) * 9, "the deep lamp and all the chalk are worth nine a night")
		good.free()
	var points := 0
	for number in 6:
		var game: Node = t.open("back_to_door", number)
		var bot: RefCounted = get_script().new()
		bot.wild = true
		bot._rng.seed = number
		for frame in 60 * 200:
			bot.step(game)
		t.check(game.over, "any way out loses, run %d" % number)
		points += game.score
		game.free()
	t.check(points <= 6 * 14, "any way out earns little, %d" % points)

	# Houses: every cell joined, the wanted forks, made quickly.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var fine := true
	var slowest := 0.0
	for number in 60:
		var count := Game.forks_at(1 + number % 20)
		var began := Time.get_ticks_usec()
		var house := House.new(rng, count, 0.8)
		house.build(Color.WHITE)
		slowest = maxf(slowest, (Time.get_ticks_usec() - began) / 1000.0)
		fine = fine and house.links.size() == house.size.x * house.size.y and house.steps_from(house.route[0]).size() == house.links.size()
		fine = fine and house.forks.size() == count and house.near > house.forks[0] and house.near < house.route.size() - 1
		for cell: Vector2i in house.pictures:
			fine = fine and not house.is_open(cell, house.pictures[cell][0])
	t.check(fine, "houses are whole and have the wanted forks")
	t.check(slowest < 60.0, "a house is made in %.0f ms" % slowest)

	# The near lamp is a choice, and oil always reaches the door.
	var game: Node = t.open("back_to_door", 2)
	var enough := true
	for number in 12:
		game.level = 1 + number
		game._deal()
		_follow(game, Game.CHOOSE, t.DT)
		var house: RefCounted = game.house
		enough = enough and game.phase == Game.CHOOSE and game.cell == house.route[house.near]
		game.choose(number % 2 == 0)
		if number % 2 == 1:
			_follow(game, Game.FADE, t.DT)
			enough = enough and game.worth == Game.DEEP
		enough = enough and game.phase == Game.FADE and game.oil >= game._distance(game.cell) + 4
	t.check(enough, "both lamps are reached and burn long enough")

	# Chalk: one arrow a fork, given back when wiped off.
	game.restart()
	game.mark()
	t.check(game.chalk == 3, "no arrow where there is no choice")
	game.go(game.way_in())
	for frame in 600:
		game.advance(t.DT)
		if game.still():
			break
	game.mark()
	t.check(game.chalk == 2 and game.marks[game.cell] == game.way_home(game.cell), "an arrow points to the door")
	game.mark()
	t.check(game.chalk == 3 and game.marks.is_empty(), "an arrow can be wiped off")
	var before: Vector2i = game.cell
	game.go((game.face + 2) % 4)
	game.go(game.face)
	for frame in 600:
		game.advance(t.DT)
		if game.still():
			break
	t.check(game.cell != before and game.phase == Game.IN, "you may walk about on the way in")

	# Fingers and keys.
	game.restart()
	game.refresh()
	var ahead: Rect2
	for button in game.buttons():
		t.check(button[1].size.x >= 96 and button[1].size.y >= 96, "buttons are big enough")
		if button[0] == "ahead":
			ahead = button[1]
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = ahead.get_center()
	game._unhandled_input(touch)
	t.check(not game.still(), "a finger walks")
	game.restart()
	_press(game, "ui_up")
	t.check(not game.still(), "a key walks")
	game.restart()
	_follow(game, Game.CHOOSE, t.DT)
	_press(game, "ui_accept")
	t.check(game.worth == Game.NEAR, "a key takes the lamp")
	game.free()


func _follow(game: Node, phase: int, delta: float) -> void:
	for frame in 60 * 90:
		if game.phase == phase:
			break
		if game.still() and game.phase == Game.IN:
			game.go(game.way_in())
		game.advance(delta)


func _press(game: Node, action: String) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	game._unhandled_input(press)
