extends RefCounted

const Game := preload("res://games/junk_mail/junk_mail.gd")
const Tray := preload("res://games/junk_mail/tray.gd")
const Save := preload("res://shared/save.gd")
const Person := preload("res://tests/person.gd")

## Set by tests/ages.gd to play with human limits; null plays well.
var person: RefCounted
var style := ""  # "mash" turns and drops at once, "sleep" does nothing
var _known := false
var _beat := 0


## How a person of this age sorts: slower and with a less sure eye.
static func human(limits: Dictionary) -> Dictionary:
	return Game.mind(0.1 + limits.track * 0.9, 0.6 + limits.shake * 9.0, 1.6, 0.25 + limits.track * 1.6)


func step(game: Node) -> void:
	if not _known:
		_known = true
		var fresh: Dictionary = human(person.limits) if person else Game.mind(0.16, 0.5, 2.4, 0.3)
		for key: String in ["tempo", "wrong", "greed", "look"]:
			game.minds[0][key] = fresh[key]
			if game.duel.two:
				game.minds[1][key] = fresh[key]
	_beat += 1
	match style:
		"mash":
			if _beat % 12 == 0:
				game.drop(0)
		"":
			game.think(0, 1.0 / 60)
	if game.duel.two:
		game.think(1, 1.0 / 60)
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.duel.hide_switch()
	# A pile with letters in it, and a pair on its way down.
	var rows := ["......", "..9...", ".25.9.", "112534", "432155", "554321", "213344"]
	for y in rows.size():
		for x in Tray.COLS:
			var kind: String = rows[y][x]
			game.trays[0].cells[(Tray.ROWS - rows.size() + y) * Tray.COLS + x] = 0 if kind == "." else int(kind)
	game.trays[0].pair = [3, 1]
	game.trays[0].col = 3
	game.trays[0].row = 2
	game.trays[0].turn = 1
	game._redraw()


## mode "10/1": an age (0 for the plain bot, or a style) against a rival; or two
## people, "10v24".
func whole(t: RefCounted, number: int, mode := "0/1") -> Dictionary:
	DirAccess.remove_absolute(Save.path)
	var game: Node = t.open("junk_mail", number * 7919)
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
		bot._known = true
		for side in 2:
			game.minds[side].merge(human(Person.AGES[mode.get_slice("v", side)]), true)
	var time := 0.0
	var facts := {"rounds": 0, "longest": 0.0, "sent": 0, "got": 0, "chain": 0}
	while not game.over and time < 900.0:
		var before: float = game.rest
		bot.step(game)
		if before <= 0.0 and game.rest > 0.0:
			facts.rounds += 1
			facts.longest = maxf(facts.longest, game.clock)
			facts.sent += game.sent[0]
			facts.got += game.sent[1]
		facts.chain = maxi(facts.chain, game._chain[0])
		time += 1.0 / 60
	var points: Array = game.duel.points
	var result := {"ended": game.over, "seconds": time, "won": points[0] > points[1], "points": points.duplicate(), "facts": facts}
	game.free()
	return result


func run(t: RefCounted) -> void:
	_rules(t)
	var won := {}
	for mode: String in ["10/1", "mash/1"]:
		won[mode] = 0
		for number in 5:
			var result := whole(t, number + 1, mode)
			t.check(result.ended and result.seconds < 420.0, "%s: a match ends" % mode)
			won[mode] += int(result.won)
	t.check(won["10/1"] >= 3, "a child beats the first rival, %s of 5" % won)
	t.check(won["mash/1"] <= 1, "dropping without looking loses %s" % won)


func _rules(t: RefCounted) -> void:
	var tray := Tray.new()
	var dice := RandomNumberGenerator.new()
	var floor := (Tray.ROWS - 1) * Tray.COLS
	tray.enter([1, 2])
	t.check(tray.shift(-1) and tray.shift(-1) and not tray.shift(-1), "the wall stops a pair")
	t.check(tray.spin() and tray.col == 0 and tray.turn == 1, "a quarter turn")
	tray.spin()
	t.check(tray.spin() and tray.col == 1 and tray.turn == 3, "a turn at the wall pushes off")
	while tray.sink():
		pass
	tray.lock()
	t.check(tray.cells[floor] == 2 and tray.cells[floor + 1] == 1, "it lands on the floor")
	tray.clear()
	for i in [0, 1, 2]:
		tray.cells[floor + i] = 3
	tray.cells[floor + 3] = Tray.JUNK
	tray.cells[floor + 5] = Tray.JUNK
	tray.cells[floor - Tray.COLS] = 4
	t.check(tray.find() == 3 and tray.going.size() == 4, "three alike go, with the letter beside them")
	tray.remove()
	t.check(tray.cells[floor] == 4 and tray.cells[floor + 5] == Tray.JUNK and tray.cells[floor + 3] == 0, "and the rest drops")
	tray.waiting = 9
	t.check(tray.take_junk(dice) == 6 and tray.waiting == 3, "at most six letters fall at once")
	t.check(not tray.spills(), "junk alone does not spill")
	var kept := tray.cells.duplicate()
	tray.enter([1, 1])
	tray.best(dice, 0.0, 2.0)
	t.check(tray.cells == kept and tray.row == 1, "thinking changes nothing")

	var game: Node = t.open("junk_mail", 4)
	game.duel.two = true
	game.restart()
	t.check(game.trays[0].pair == game.trays[1].pair and game.trays[0].next == game.trays[1].next, "both get the same pairs")
	game.trays[1].waiting = 0
	game._post[0] = 4
	game.trays[0].waiting = 3
	game._send(0)
	for i in 40:
		game.advance(t.DT)
	t.check(game.trays[0].waiting == 0 and game.trays[1].waiting == 1, "own junk is thrown out first, the rest is posted")
	game.trays[1].waiting = 0
	# Two fingers at once: each tray moves its own way.
	var was := [game.trays[0].col, game.trays[1].col]
	for side in 2:
		var touch := InputEventScreenTouch.new()
		touch.index = side
		touch.pressed = true
		touch.position = Vector2(300, 1000 if side == 0 else 400)
		game._unhandled_input(touch)
	for side in 2:
		var drag := InputEventScreenDrag.new()
		drag.index = side
		drag.position = Vector2(300 + 60, 1000 if side == 0 else 400)
		game._unhandled_input(drag)
	t.check(game.trays[0].col == was[0] + 1 and game.trays[1].col == was[1] - 1, "right on the screen is left for the far side")
	for side in 2:
		var drag := InputEventScreenDrag.new()
		drag.index = side
		drag.position = Vector2(360, 1100 if side == 0 else 300)
		game._unhandled_input(drag)
	t.check(game._count == [2, 2], "a flick towards yourself drops %s" % [game._count])
	game.free()
