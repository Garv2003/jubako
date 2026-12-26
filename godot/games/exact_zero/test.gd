extends RefCounted

const Game := preload("res://games/exact_zero/exact_zero.gd")
const Board := preload("res://games/exact_zero/board.gd")
const Save := preload("res://shared/save.gd")
const Person := preload("res://tests/person.gd")

## Set by tests/ages.gd to play with human limits; null plays well.
var person: RefCounted
var style := ""  # "blind" throws somewhere, at once
var _known := false


## The hand of a person this age, and now and then a bad idea.
static func human(limits: Dictionary) -> Dictionary:
	return Game.mind(0.04 + limits.shake * 0.45, limits.slip * 3.0)


func step(game: Node) -> void:
	if not _known:
		_known = true
		for side in 2 if game.duel.two else 1:
			game.minds[side] = human(person.limits) if person else Game.mind(0.03, 0.0)
	if game.turn == 0 or game.duel.two:
		if style == "blind":
			game.raise()
			if game.held > 0.3:
				game.throw()
		else:
			game.think(game.turn, 1.0 / 60)
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.duel.hide_switch()
	game.left.assign([24, 41])
	game._take_turn(0)
	var spots := [Vector2(0.03, 0.6), Vector2(0.62, 0.33), Vector2(-0.28, 0.2)]
	game._spots = PackedVector2Array(spots)
	game.darts = 0
	game.landed = spots[2]
	game.phase = Game.STUCK
	game.clock = 0.5
	game._board.mark(24, true)


## mode "10/1": an age (0 for the plain bot, or a style) against a rival; or two
## people, "10v24".
func whole(t: RefCounted, number: int, mode := "0/1") -> Dictionary:
	DirAccess.remove_absolute(Save.path)
	var game: Node = t.open("exact_zero", number * 7919)
	var bot: RefCounted = get_script().new()
	if mode.contains("v"):
		game.duel.two = true
		game.first = number % 2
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
			game.minds[side] = human(Person.AGES[mode.get_slice("v", side)])
	var began: int = game.first
	var time := 0.0
	var facts := {"rounds": 0, "voids": 0, "again": 0, "beginner_won": 0}
	while game.phase != Game.OVER and time < 900.0:
		var void_before: bool = game.void_turn
		bot.step(game)
		facts.voids += int(game.void_turn and not void_before)
		time += 1.0 / 60
	var points: Array = game.duel.points
	facts.rounds = game.number
	facts.again = int(game.hud.message.text.begins_with("Both"))
	facts.beginner_won = int(points[began] > points[1 - began])
	var result := {"ended": game.phase == Game.OVER, "seconds": time, "won": points[0] > points[1], "points": points.duplicate(), "facts": facts}
	game.free()
	return result


func run(t: RefCounted) -> void:
	_rules(t)
	var won := {}
	for mode: String in ["10/1", "blind/2"]:
		won[mode] = 0
		for number in 8:
			var result := whole(t, number + 1, mode)
			t.check(result.ended and result.seconds < 420.0, "%s: a match ends" % mode)
			won[mode] += int(result.won)
	t.check(won["10/1"] >= 4, "a child beats the first rival, %s of 8" % won)
	t.check(won["blind/2"] <= 3, "throwing blindly loses %s" % won)


## A dart straight to a place, without the sway.
func _dart(t: RefCounted, game: Node, to: Vector2) -> void:
	while game.phase != Game.AIM:
		game.advance(t.DT)
	game.raise()
	game.held = 1.0
	game.throw()
	game.landed = to
	game._spots[-1] = to
	while game.phase == Game.FLY:
		game.advance(t.DT)


func _rules(t: RefCounted) -> void:
	t.check(Board.value(Vector2(0, 0.3))[0] == 12 and Board.value(Vector2(0, 0.6))[0] == 36 and Board.value(Vector2(0, 0.93))[0] == 24, "top is 12, three times and twice")
	t.check(Board.value(Vector2.ZERO)[0] == 25 and Board.value(Vector2(0, 1.1))[0] == 0, "the middle is 25, beside is nothing")
	t.check(Board.value(Vector2(0.3, 0))[0] == 4 and Board.value(Vector2(0, -0.3))[0] == 8, "right is 4, below is 8")
	var game: Node = t.open("exact_zero", 2)
	game.duel.two = true
	game.first = 1
	game.restart()
	t.check(game.turn == 0, "below begins")
	_dart(t, game, Vector2(0, 0.6))
	t.check(game.left[0] == 65, "101 less 36")
	game.left[0] = 10
	game.before = 30
	_dart(t, game, Vector2(0, 0.3))
	t.check(game.left[0] == 30 and game.void_turn, "too many: the turn is void")
	for i in 60 * 4:
		game.advance(t.DT)
	t.check(game.turn == 1 and game.left[1] == 101, "and the other one throws")
	game.left.assign([50, 12])
	_dart(t, game, Vector2(0, 0.3))
	t.check(game.left[1] == 0, "exactly zero")
	for i in 60 * 3:
		game.advance(t.DT)
	t.check(game.phase == Game.OVER, "the second one to throw wins at once")
	# The first to throw has to wait for the answer.
	for answer in [[Vector2(0, 0.3), false], [Vector2(0.3, 0), true]]:
		game.first = 1
		game.restart()
		game.hud._close_panel(true)
		game.left.assign([12, 12])
		_dart(t, game, Vector2(0, 0.3))
		for i in 60 * 4:
			game.advance(t.DT)
		t.check(game.phase == Game.AIM and game.turn == 1, "the other one gets a last turn")
		for i in 3:
			if game.turn == 1 and game.left[1] > 0:
				_dart(t, game, answer[0] if i == 0 else Vector2(0, 1.2))
		for i in 60 * 4:
			game.advance(t.DT)
		t.check((game.phase == Game.OVER) == answer[1], "a missed answer ends it, a good one plays on")
		if not answer[1]:
			t.check(game.left == [25, 25] and game.first == 1 and game.turn == 1, "from 25, the other one first")
	# The hand gets steadier, then tired.
	game.held = 0.1
	var early: float = game.sway()
	game.held = 2.0
	var calm: float = game.sway()
	game.held = 6.0
	t.check(calm < early / 2.0 and game.sway() > calm * 1.8, "steadier, then tired")
	# A finger: down, drag, up. From above everything is turned round.
	game.hud._close_panel(true)
	game.first = 1
	game.restart()
	for side in 2:
		if side == 1:
			game._take_turn(1)
		var touch := InputEventScreenTouch.new()
		touch.pressed = true
		touch.position = Vector2(300, 900)
		game._unhandled_input(touch)
		var drag := InputEventScreenDrag.new()
		drag.relative = Vector2(50, -80)
		game._unhandled_input(drag)
		t.check((game.hand.x > 0.0) == (side == 0) and (game.hand.y > 0.0) == (side == 0), "a drag moves the hand as its owner sees it")
		for i in 30:
			game.advance(t.DT)
		var lift := InputEventScreenTouch.new()
		lift.position = Vector2(350, 820)
		game._unhandled_input(lift)
		t.check(game.phase == Game.FLY, "letting go throws")
	game.free()
