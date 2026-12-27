extends RefCounted

const Doodle := preload("res://tests/doodle.gd")
const Guest := preload("res://tests/guest.gd")
const Say := preload("res://games/say_and_pass/say_and_pass.gd")

var bot := new_bot()


static func new_bot() -> Guest:
	var made := Guest.new()
	made.think = func(game: Node) -> float:
		match game.phase:
			Say.Phase.TOPIC: return 5.0
			Say.Phase.RUN: return made.rng.randf_range(1.5, 5.5)
			_: return 3.5
	made.act = made.press_any
	return made


func step(game: Node) -> void:
	bot.step(game, 1.0 / 60, [game.topic])
	game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	Guest.matches(t, "say_and_pass", new_bot, [3, 7, 10], func(game: Node) -> Array: return [game.topic])
	# Nothing tells how much time is left.
	_hidden(t)
	_table(t)

	var game := Guest.begun(t, "say_and_pass", 4, 2)
	var pass_: Control = game.pass_round
	var before: String = game.topic
	Guest.press(t, game, "Other topic")
	t.check(game.topic != before, "another topic costs nothing")
	Guest.press(t, game, "Go")
	game.fuse = 5.0
	var first: int = game.holder
	Guest.press(t, game, "Said it")
	t.check(game.holder == (first + 1) % 4, "on to the next")
	Guest.press(t, game, "Does not count")
	t.check(game.holder == first and game.said == 0, "a repeat comes back")
	game.hud.pause()
	Guest.wait(t, game, 6.0)
	t.check(is_equal_approx(game.fuse, 5.0), "a pause stops the hidden timer")
	game.hud._close_panel(true)
	Guest.wait(t, game, 5.1)
	t.check(game.phase == Say.Phase.BUZZ and pass_.choices.is_empty(), "time, and no button to hit by accident")
	game.pass_on()
	Guest.wait(t, game, 1.5)
	t.check(game.phase == Say.Phase.VERDICT and game.holder == first, "a late tap changes nothing")
	Guest.press(t, game, "It was player")
	Guest.press(t, game, "It was player %d" % (first + 1))
	Guest.press(t, game, "Right")
	t.check(pass_.points[first] == 1 and pass_.points.count(0) == 3, "one mark")
	Guest.press(t, game, "End here")
	t.check(game.hud.is_open(), "it can end after any topic")
	game.free()


## Matches alike but for the timer look and sound the same until it ends.
func _hidden(t: RefCounted) -> void:
	var traces: Array = []
	for seconds: float in [14.0, 30.0, 44.0]:
		Guest.fresh()
		var one := new_bot()
		one.odd = 0.0
		one.stop = "hit 0.700"
		one.match_of(t, "say_and_pass", 5, 11, Callable(), func(game: Node) -> void:
			if game.phase == Say.Phase.RUN and game.said == 0 and game._time < 0.15:
				game.fuse = seconds).free()
		traces.append(one.trace)
	var until := 0
	while not "hit 0.700" in traces[0][until]:
		until += 1
	t.check(until > 8, "%d things seen and heard before the end" % until)
	for other in [1, 2]:
		t.check(traces[0].slice(0, until) == traces[other].slice(0, until), "nothing tells how much time is left")


## Many matches on paper with people who take 2 to 6 seconds: which seat takes
## the marks, and how often a first or a fifth holder is hit.
func _table(t: RefCounted) -> void:
	for people in [3, 4, 7, 10]:
		var game := Guest.begun(t, "say_and_pass", people, 7)
		var rng: RandomNumberGenerator = game.rng
		var marks := []
		marks.resize(people)
		marks.fill(0)
		var from_start := marks.duplicate()
		var long := 0.0
		var most := 0.0
		const MATCHES := 1000
		var step_by: int = game.step()
		var count: int = game.topics()
		for number in MATCHES:
			var start := rng.randi_range(0, people - 1)
			for k in count:
				var fuse: float = game.draw_fuse()
				long += fuse
				most = maxf(most, fuse)
				var who := 0
				var gone := rng.randf_range(2.0, 6.0)
				while gone < fuse:
					gone += rng.randf_range(2.0, 6.0)
					who += 1
				from_start[who % people] += 1
				marks[(start + who) % people] += 1
				start = (start + step_by) % people
		var fair: float = MATCHES * count / float(people)
		var seat := marks.map(func(n: int) -> int: return roundi(n / fair * 100))
		var place := from_start.map(func(n: int) -> int: return roundi(n / fair * 100))
		print("  say_and_pass: %2d people, timer %.0f s, at most %.0f. Marks by seat %s, by place after the first %s (100 is fair)" % [people, long / MATCHES / count, most, seat, place])
		t.check(seat.min() >= 91 and seat.max() <= 109, "%d people: no seat is hit more often %s" % [people, seat])
		var starts := {}
		for k in people:
			starts[k * step_by % people] = true
		t.check(starts.size() == people, "%d people: everybody starts once before anybody twice" % people)
		game.free()


func pose(game: Node) -> void:
	var white := Color.WHITE
	var ring := []
	for i in 6:
		ring.append([[Vector2(50, 50) + Vector2.from_angle(TAU * i / 6.0 - PI / 2.0) * 34.0], Doodle.Ui.ACCENT if i == 1 else white, 15 if i == 1 else 11])
	ring.append([Doodle.arc(Vector2(50, 50), Vector2(17, 17), -80, 170), white, 4])
	ring.append([[Vector2(27, 45), Vector2(33, 54), Vector2(41, 47)], white, 4])
	Doodle.show(game, ring)
