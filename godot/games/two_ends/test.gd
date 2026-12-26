extends RefCounted

const Game := preload("res://games/two_ends/two_ends.gd")
const Wall := preload("res://games/two_ends/wall.gd")
const Save := preload("res://shared/save.gd")
const Person := preload("res://tests/person.gd")

## Set by tests/ages.gd to play with human limits; null plays well.
var person: RefCounted
var other: RefCounted  # holds the right end, when two people play
var style := ""  # "yank" lifts both as fast as it can, "sleep" does nothing
var _stray := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _wait := 0.0


## Two hands on two ends: both late, and neither quite where it should be.
func step(game: Node) -> void:
	var lift := Vector2.ZERO
	match style:
		"yank":
			lift = Vector2.ONE
		"":
			var careful := 0.0 if person == null else clampf(person.limits.track * 2.6 - 0.1, 0.0, 1.0) * clampf((game.lit_for() - 12.0) / 20.0, 0.0, 1.0)
			lift = game.guide(careful)
			if person:
				# A slip: for a moment one hand pulls the wrong way.
				_wait -= 1.0 / 60
				if _wait <= 0.0:
					_wait = _rng.randf_range(1.6, 2.4)
					_stray = Vector2.ZERO
					if person.slips():
						_stray = Vector2(_rng.randfn(), _rng.randfn()) * 0.7
				if _wait < 1.4:
					_stray = Vector2.ZERO
				var ideal: Vector2 = (lift * person.pace() * 0.3).limit_length(1.0)
				var both: Vector2 = person.steer(ideal)
				lift = Vector2(both.x, other.steer(ideal).y) if other else both
				lift += _stray
	game.advance(1.0 / 60, lift)


func pose(game: Node) -> void:
	game.level = 5
	game._new_wall()
	game.wall.goal = Vector2(330, 250)
	game.wall.star = Vector2(500, 430)
	game.wall.holes.assign([Vector2(120, 200), Vector2(520, 230), Vector2(110, 420), Vector2(400, 560), Vector2(150, 640), Vector2(540, 620), Vector2(230, 330)].map(
		func(at: Vector2) -> Dictionary: return {"at": at, "slide": 0.0, "phase": 0.0}))
	game.ends.assign([520.0, 455.0])
	game.along = 300.0
	game.clock = 2.0


## mode "10": one age with both hands, "10v24": two people, "10/l" or "10/r":
## the robot at the other end; "0" is the plain bot; or a style.
func whole(t: RefCounted, number: int, mode := "0") -> Dictionary:
	DirAccess.remove_absolute(Save.path)
	var game: Node = t.open("two_ends", number * 7919)
	var bot: RefCounted = get_script().new()
	bot._rng.seed = number
	var who := mode.get_slice("/", 0).get_slice("v", 0)
	if who in Person.AGES:
		bot.person = Person.new(who, number)
	elif who != "0":
		bot.style = who
	if mode.contains("v"):
		bot.other = Person.new(mode.get_slice("v", 1), number + 500)
	if mode.contains("/"):
		game.hold = Game.Hold.LEFT if mode.ends_with("l") else Game.Hold.RIGHT
		game.restart()
	var time := 0.0
	while not game.over and time < 500.0:
		bot.step(game)
		time += 1.0 / 60
	var result := {"ended": game.over, "seconds": time, "won": false, "points": [game.score, 0], "facts": {"score": game.score, "level": game.level}}
	game.free()
	return result


func run(t: RefCounted) -> void:
	_rules(t)
	var sum := {}
	for mode: String in ["10", "24", "yank", "10/l", "10/r"]:
		sum[mode] = 0
		for number in 2:
			var result := whole(t, number + 1, mode)
			sum[mode] += result.points[0]
	t.check(sum["yank"] < sum["10"] / 2 and sum["10"] < sum["24"], "care pays, and practice %s" % sum)
	t.check(sum["10/l"] > 60 and sum["10/r"] > 60, "the robot helps at either end %s" % sum)
	for number in 2:
		t.check(whole(t, number + 1, "0").facts.level >= 8, "the plain bot climbs wall %d" % number)


func _rules(t: RefCounted) -> void:
	var game: Node = t.open("two_ends", 1)
	for level in range(1, 40):
		game.level = level
		game._new_wall()
		var clear := true
		for i in range(1, game.wall.way.size()):
			for share in 11:
				var at: Vector2 = game.wall.way[i - 1].lerp(game.wall.way[i], share / 10.0)
				for hole in game.wall.holes:
					for side in [-1, 0, 1]:
						clear = clear and at.distance_to(hole.at + Vector2(hole.slide * side, 0)) > Wall.CATCH + 13.0
		t.check(clear, "wall %d can be climbed" % level)
		t.check(game.wall.holes.size() >= mini(4, level + 1), "wall %d has holes" % level)
	game.restart()
	for i in 60:
		game.advance(t.DT, Vector2(0.4, 0.0))
	t.check(game.along > 170.0 and game.speed > 0.0, "the ball rolls away from the end that goes up")
	for i in 200:
		game.advance(t.DT, Vector2(1.0, 0.0))
	t.check(game.ends[1] - game.ends[0] <= Game.STEEP + 0.1, "one end cannot leave the other")
	game.restart()
	game.wall.holes.assign([{"at": Vector2(160, 800), "slide": 0.0, "phase": 0.0}])
	game.wall.goal = Vector2(400, 100)
	for i in 60:
		game.advance(t.DT, Vector2.ONE)
	t.check(game.balls == 2 and game.score == 0, "a dark hole costs a ball")
	for i in 120:
		game.advance(t.DT, Vector2.ZERO)
	t.check(game.balls == 2 and game.rest <= 0.0 and game.level == 1, "then the same wall again")
	game.wall.holes.clear()
	game.wall.goal = Vector2(160, 800)
	for i in 60:
		game.advance(t.DT, Vector2.ONE)
	t.check(game.score == 20 and game.balls == 2, "the lit one pays, more when quick, %d" % game.score)
	for i in 120:
		game.advance(t.DT, Vector2.ZERO)
	t.check(game.level == 2 and game.wall.star != Vector2.INF, "on to the next wall, with a star")
	# Two fingers, one on each half.
	game.restart()
	for side in 2:
		var touch := InputEventScreenTouch.new()
		touch.index = side
		touch.pressed = true
		touch.position = Vector2(150 + side * 420, 1000)
		game._unhandled_input(touch)
	for side in 2:
		var drag := InputEventScreenDrag.new()
		drag.index = side
		drag.relative = Vector2(0, -40 + side * 30)
		game._unhandled_input(drag)
	for i in 12:
		game._process(t.DT)
	t.check(game.ends[0] < Game.LOW - 35.0 and absf(game.ends[1] - Game.LOW + 10.0) < 3.0, "each finger lifts its own end %s" % [game.ends])
	game.free()
