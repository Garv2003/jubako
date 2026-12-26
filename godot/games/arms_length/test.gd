extends RefCounted

const Game := preload("res://games/arms_length/arms_length.gd")
const Save := preload("res://shared/save.gd")
const Person := preload("res://tests/person.gd")

## Set by tests/ages.gd to play with human limits; null plays well.
var person: RefCounted
var style := ""  # "rush" lunges all the time, "sleep" does nothing, "far" backs away
var _ready_now := false


## How a person of this age fences: later and less sure than the best rival.
static func human(limits: Dictionary) -> Dictionary:
	return Game.mind(limits.track + 0.08, 0.36 + limits.track * 0.5, limits.slip * 3.0 + 0.04)


func step(game: Node) -> void:
	if not _ready_now:
		_ready_now = true
		game.minds[0] = human(person.limits) if person else Game.mind(0.2, 0.35, 0.03)
	match style:
		"rush":
			if game.gap() > 3:
				game.step(0, 1)
			else:
				game.lunge(0)
		"far":
			game.step(0, -1)
		"":
			game.think(0, 1.0 / 60)
	if game.duel.two:
		game.think(1, 1.0 / 60)
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.duel.hide_switch()
	game.spot.assign([4, 6])
	game.from.assign([4, 6])
	game.clock = 2.0
	game._be(0, Game.OUT)
	game.since[0] = 0.05


## mode "10/1": an age (0 for the plain bot, or a style) against a rival; or two
## people, "10v24".
func whole(t: RefCounted, number: int, mode := "0/1") -> Dictionary:
	DirAccess.remove_absolute(Save.path)
	var game: Node = t.open("arms_length", number * 7919)
	var bot: RefCounted = get_script().new()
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
		bot._ready_now = true
		for side in 2:
			game.minds[side] = human(Person.AGES[mode.get_slice("v", side)])
	var time := 0.0
	var facts := {"bouts": 0, "longest": 0.0, "crumbs": 0}
	while not game.over and time < 400.0:
		var before: float = game.rest
		bot.step(game)
		if before <= 0.0 and game.rest > 0.0:
			facts.bouts += 1
			facts.longest = maxf(facts.longest, game.clock)
			facts.crumbs += game.fallen
		time += 1.0 / 60
	var points: Array = game.duel.points
	var result := {"ended": game.over, "seconds": time, "won": points[0] > points[1], "points": points.duplicate(), "facts": facts}
	game.free()
	return result


func run(t: RefCounted) -> void:
	_rules(t)
	var won := {}
	for mode: String in ["10/1", "rush/3", "sleep/1", "far/1"]:
		won[mode] = 0
		for number in 7:
			var result := whole(t, number + 1, mode)
			t.check(result.ended and result.seconds < 240.0, "%s: a match ends" % mode)
			won[mode] += int(result.won)
	t.check(won["10/1"] >= 4, "a child beats the first rival, %s of 7" % won)
	t.check(won["rush/3"] <= 3, "only attacking loses in the end %s" % won)
	t.check(won["sleep/1"] == 0 and won["far/1"] <= 1, "doing nothing or running loses %s" % won)


func _pass_time(t: RefCounted, game: Node, seconds: float) -> void:
	for i in roundi(seconds / t.DT):
		game.advance(t.DT)


func _rules(t: RefCounted) -> void:
	var game: Node = t.open("arms_length", 1)
	game.duel.two = true
	var fresh := func(low: int, high: int) -> void:
		game.restart()
		game.spot.assign([low, high])
		game.from.assign([low, high])
		game.clock = 0.0
	for case in [[2, 1], [3, 0], [1, 1]]:
		fresh.call(3, 3 + case[0])
		game.lunge(0)
		_pass_time(t, game, 0.5)
		t.check(game.duel.points[0] == case[1], "a lunge over %d tiles" % case[0])
		fresh.call(7 - case[0], 7)
		game.lunge(1)
		_pass_time(t, game, 0.5)
		t.check(game.duel.points[1] == case[1], "and from above over %d tiles" % case[0])
	# Out of the way in time, then the answer.
	fresh.call(4, 6)
	game.lunge(0)
	_pass_time(t, game, 0.1)
	game.step(1, -1)
	_pass_time(t, game, 0.25)
	t.check(game.duel.points == [0, 0], "one step back is enough")
	game.lunge(1)
	_pass_time(t, game, 0.4)
	t.check(game.duel.points == [0, 1], "and the one stretched out is hit")
	fresh.call(4, 6)
	game.lunge(0)
	game.lunge(1)
	_pass_time(t, game, 0.4)
	t.check(game.duel.points == [0, 0] and game.gap() == 4, "two at once clash, and both go back")
	fresh.call(0, 10)
	game.step(0, -1)
	_pass_time(t, game, 0.3)
	t.check(game.spot[0] == 0, "nobody steps off the end")
	fresh.call(4, 5)
	game.step(0, 1)
	_pass_time(t, game, 0.3)
	t.check(game.spot[0] == 4, "or through the other one")
	fresh.call(0, 10)
	_pass_time(t, game, 40.0)
	t.check(game.gap() == 2 and game.fallen == 4, "the floor falls until both are in reach, %d" % game.gap())
	# Fingers: two at once.
	fresh.call(2, 8)
	for side in 2:
		var touch := InputEventScreenTouch.new()
		touch.index = side
		touch.pressed = true
		touch.position = Vector2(300, 1000 if side == 0 else 400)
		game._unhandled_input(touch)
	for side in 2:
		var drag := InputEventScreenDrag.new()
		drag.index = side
		drag.position = Vector2(300, 1000 - 60 if side == 0 else 400 + 60)
		game._unhandled_input(drag)
	_pass_time(t, game, 0.3)
	t.check(game.spot[0] == 3 and game.spot[1] == 7, "two fingers step at once %s" % [game.spot])
	for side in 2:
		var touch := InputEventScreenTouch.new()
		touch.index = side
		touch.position = Vector2(300, 940 if side == 0 else 460)
		game._unhandled_input(touch)
	_pass_time(t, game, 0.05)
	t.check(game.state[0] == Game.STAND, "the end of a drag is no lunge")
	game.free()
