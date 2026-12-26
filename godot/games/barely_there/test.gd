extends RefCounted

const Game := preload("res://games/barely_there/barely_there.gd")
const Save := preload("res://shared/save.gd")
const Person := preload("res://tests/person.gd")

## Set by tests/ages.gd to play with human limits; null plays well.
var person: RefCounted
var style := ""  # "wild" walks and throws at random, "sleep" does nothing
var _known := false
var _beat := 0
var _rng := RandomNumberGenerator.new()


## A person of this age: slower to decide, and sometimes lost.
static func human(mind: RefCounted, limits: Dictionary) -> void:
	Game.tune(mind, 0.1 + limits.track, 0.28, 0.01 + limits.slip * 1.5, 0.1 + limits.shake)


func step(game: Node) -> void:
	if not _known:
		_known = true
		for side in 2 if game.duel.two else 1:
			if person:
				human(game.minds[side], person.limits)
			else:
				Game.tune(game.minds[side], 0.15, 0.26, 0.01, 0.1)
	_beat += 1
	match style:
		"wild":
			if _beat % 24 == 0:
				game.walk(0, [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)][_rng.randi_range(0, 3)])
			if _beat % 24 == 12:
				game.throw(0)
		"":
			game.think(0, 1.0 / 60)
	if game.duel.two:
		game.think(1, 1.0 / 60)
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.duel.hide_switch()
	game.room.pillars.assign([Vector2i(1, 3), Vector2i(5, 5), Vector2i(5, 2), Vector2i(1, 6)])
	game.at.assign([Vector2i(3, 6), Vector2i(3, 2)])
	game.from = game.at.duplicate()
	game.shown.assign([2.0, 2.0])
	game.clock = 3.0
	game.prints.append({"at": Vector2i(2, 6), "way": Vector2i(1, 0), "side": 0, "age": 0.2})
	game.prints.append({"at": Vector2i(4, 2), "way": Vector2i(-1, 0), "side": 1, "age": 0.2})
	game.balls.append({"at": Vector2(3, 4), "way": Vector2i(0, -1), "from": 0, "gone": 2.0, "near": true})


## mode "10/1": an age (0 for the plain bot, or a style) against a rival; or two
## people, "10v24".
func whole(t: RefCounted, number: int, mode := "0/1") -> Dictionary:
	DirAccess.remove_absolute(Save.path)
	var game: Node = t.open("barely_there", number * 7919)
	var bot: RefCounted = get_script().new()
	bot._rng.seed = number
	if mode.contains("v"):
		game.duel.two = true
	else:
		game.duel.rival = int(mode.get_slice("/", 1))
		var who := mode.get_slice("/", 0)
		if who in Person.AGES:
			bot.person = Person.new(who, number)
		elif who != "0":
			bot.style = who
	game.restart()
	if mode.contains("v"):
		bot._known = true
		for side in 2:
			human(game.minds[side], Person.AGES[mode.get_slice("v", side)])
	var time := 0.0
	var facts := {"rounds": 0, "longest": 0.0, "throws": 0, "secs": 0.0}
	while not game.over and time < 900.0:
		var before: float = game.rest
		var many: int = game.balls.size()
		bot.step(game)
		facts.throws += int(game.balls.size() > many)
		if before <= 0.0 and game.rest > 0.0:
			facts.rounds += 1
			facts.longest = maxf(facts.longest, game.clock)
		time += 1.0 / 60
	facts.secs = time / maxi(1, facts.rounds)
	var points: Array = game.duel.points
	var result := {"ended": game.over, "seconds": time, "won": points[0] > points[1], "points": points.duplicate(), "facts": facts}
	game.free()
	return result


func run(t: RefCounted) -> void:
	_rules(t)
	var won := {}
	for mode: String in ["10/1", "wild/2", "sleep/1"]:
		won[mode] = 0
		for number in 9:
			var result := whole(t, number + 1, mode)
			t.check(result.ended and result.seconds < 420.0, "%s: a match ends" % mode)
			won[mode] += int(result.won)
	t.check(won["10/1"] >= 5, "a child beats the first rival, %s of 9" % won)
	t.check(won["wild/2"] <= 4 and won["sleep/1"] == 0, "luck and sleep lose %s" % won)


func _pass_time(t: RefCounted, game: Node, seconds: float) -> void:
	for i in roundi(seconds / t.DT):
		game.advance(t.DT)


func _rules(t: RefCounted) -> void:
	var game: Node = t.open("barely_there", 3)
	game.duel.two = true
	game.restart()
	t.check(game.visible_now(0) and game.visible_now(1), "both are seen at first")
	_pass_time(t, game, 1.8)
	t.check(not game.visible_now(0) and not game.visible_now(1), "then neither")
	game.room.pillars.assign([Vector2i(3, 4)])
	game.at.assign([Vector2i(3, 5), Vector2i(0, 0)])
	game.walk(0, Vector2i(0, -1))
	t.check(game.at[0] == Vector2i(3, 5) and game.visible_now(0), "a bump shows you")
	_pass_time(t, game, 1.0)
	game.walk(0, Vector2i(-1, 0))
	t.check(game.at[0] == Vector2i(2, 5) and not game.visible_now(0), "a step does not")
	_pass_time(t, game, 0.4)
	t.check(game.throw(0) and game.visible_now(0) and not game.throw(0), "a throw does, and the next has to wait")
	_pass_time(t, game, 1.5)
	t.check(game.duel.points == [0, 0], "a throw past nobody hits nobody")
	game.at.assign([Vector2i(6, 8), Vector2i(6, 0)])
	game.from = game.at.duplicate()
	game.face[0] = Vector2i(0, -1)
	game.throw(0)
	_pass_time(t, game, 0.8)
	t.check(game.duel.points == [1, 0] and game.hit == 1, "straight ahead hits, however far")
	_pass_time(t, game, 3.0)
	t.check(game.rounds == 2 and game.light() >= 0.0 or game.clock < 1.7, "the light comes in the second round")
	_pass_time(t, game, 1.7)
	game.at[0] = Vector2i(roundi(game.light()), 8)
	t.check(game.visible_now(0), "whoever stands in it is seen")
	_pass_time(t, game, 5.0)
	t.check(game._say[0] == "Achoo!", "standing still ends in a sneeze")
	# Nothing the computer knows may come from where somebody really is.
	game.restart()
	_pass_time(t, game, 2.0)
	game.minds[1].saw(Vector2i(0, 8))
	var belief: PackedFloat32Array = game.minds[1].maybe.duplicate()
	game.at[0] = Vector2i(5, 8)
	_pass_time(t, game, t.DT)
	t.check(game.minds[1].maybe == belief or game.minds[1].maybe[8 * 7 + 5] < 0.01, "a hidden player stays hidden from the computer")
	# Two fingers at once.
	game.restart()
	game.set_process(false)
	_pass_time(t, game, 0.4)
	var was: Array = game.at.duplicate()
	for side in 2:
		var touch := InputEventScreenTouch.new()
		touch.index = side
		touch.pressed = true
		touch.position = Vector2(300, 1000 if side == 0 else 400)
		game._unhandled_input(touch)
	for side in 2:
		var drag := InputEventScreenDrag.new()
		drag.index = side
		drag.position = Vector2(300, 940 if side == 0 else 460)
		game._unhandled_input(drag)
	_pass_time(t, game, 0.1)
	t.check(game.at[0] == was[0] + Vector2i(0, -1) and game.at[1] == was[1] + Vector2i(0, 1), "two swipes, two steps %s" % [game.at])
	game.free()
