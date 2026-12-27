extends RefCounted

const Doodle := preload("res://tests/doodle.gd")
const Watch := preload("res://tests/watch.gd")
const Game := preload("res://games/real_or_made_up/real_or_made_up.gd")
const Picture := preload("res://games/real_or_made_up/picture.gd")

var bot := new_bot()


## The others guess right a little more often than not.
static func new_bot(eye := 0.6) -> Watch:
	var made := Watch.new()
	var asked := [-1]
	made.think = func(game: Node) -> float:
		return 5.0 if game.phase == Game.Phase.END else 2.0
	made.act = func(game: Node) -> void:
		var pass_: Control = game.pass_round
		if game.phase == Game.Phase.VOTE:
			if asked[0] == game.played:
				pass_.pick(0)
				return
			asked[0] = game.played
			for who: int in game.voters():
				if (made.rng.randf() < eye) == game.real:
					game.toggle(who)
		elif not game.private() and not pass_.choices.is_empty():
			pass_.pick(pass_.choices.size() - 1)
	return made


func step(game: Node) -> void:
	bot.step(game, 1.0 / 60)
	game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	for count in [3, 4, 7, 10]:
		var one := new_bot()
		var game: Node = one.match_of(t, "real_or_made_up", count, count)
		t.check(game.told.all(func(n: int) -> bool: return n == game.laps()), "everybody describes as often")
		print("  real_or_made_up: %2d people %3.0f s, %d hand-overs, points %s" % [count, one.time, one.covers, game.pass_round.points])
		game.free()
	_secret(t)
	t.check(Picture.count() > 5000, "%d pictures" % Picture.count())

	var game: Node = t.open("real_or_made_up", 1)
	var pass_: Control = game.pass_round
	pass_.people = 4
	pass_.start()
	game.starter = 0
	_turn(t, game, true, [1, 2])
	t.check(pass_.points == ([1, 1, 1, 0] as Array[int]), "one fooled by the truth: %s" % [pass_.points])
	t.check(game.chances(0) == 3 and game.chances(1) == 1, "chances")
	_turn(t, game, false, [0, 2, 3])
	t.check(pass_.points == ([1, 4, 1, 0] as Array[int]), "three fooled by a lie: %s" % [pass_.points])
	game._finish()
	t.check(game.hud.is_open(), "it can end early")
	game.free()

	# A new card says nothing about itself.
	game = t.open("real_or_made_up", 2)
	game.pass_round.start()
	var after := {true: [0, 0], false: [0, 0]}
	for time in 4000:
		game.swapped = false
		game.phase = Game.Phase.LOOK
		game._draw_card()
		var first: bool = game.real
		game.real = first
		game.pass_round.covering = false
		game.swapped = false
		game._draw_card()
		after[first][int(game.real)] += 1
	for first: bool in after:
		t.check(absf(float(after[first][1]) / (after[first][0] + after[first][1]) - 0.5) < 0.05, "half are real: %s" % after)
	game.free()


func _turn(t: RefCounted, game: Node, real: bool, up: Array) -> void:
	if not game.pass_round.covering:
		game._begin()
	game.real = real
	game.spec.assign([0, 0, 0, 0, 0, 0] if real else [])
	game.pass_round._open()
	for frame in 60 * 31:
		game.advance(t.DT)
	t.check(game.phase == Game.Phase.GATHER, "thirty seconds, then it is hidden")
	game._count()
	for frame in 60 * 3:
		game.advance(t.DT)
	for who in up:
		game.toggle(who)
	game._flip()
	for frame in 60 * 2:
		game.advance(t.DT)
	t.check(game.phase == Game.Phase.END, "the card turns over")


## The same match with a picture and with an empty card, with and without taking
## another one: the same sounds, times, words and buttons until it is turned.
func _secret(t: RefCounted) -> void:
	for swap in [false, true]:
		var traces := []
		var inside := []
		for real in [true, false]:
			var game: Node = t.open("real_or_made_up", 5)
			var one := new_bot()
			one.people = 5
			game.pass_round.people = 5
			game.pass_round._show_people()
			load("res://shared/sfx.gd").heard = one.hear
			var words := PackedStringArray()
			var last := ""
			while game.phase != Game.Phase.VOTE and one.time < 100.0:
				if game.private() and not (swap and not game.swapped and game.pass_round.covering):
					game.real = real
					game.spec.assign([1, 2, 3, 4, 5, 6] if real else [])
				one.step(game, 1.0 / 30)
				if swap and game.phase == Game.Phase.LOOK and not game.pass_round.covering and game._time > 3.0 and not game.swapped:
					game.pass_round.pick(0)
				game.advance(1.0 / 30)
				# Even the words round the card are the same for the one who looks.
				var now := "%s|%s|%s" % [game.hud.message.text, game.pass_round._line.text, game.pass_round.choices.size()]
				if now != last:
					last = now
					words.append("%d %s" % [one._frame, now])
			load("res://shared/sfx.gd").heard = Callable()
			t.check(one.leaks.is_empty() and one.tight.is_empty(), "covered, and all fits: %s" % [one.tight.keys()])
			traces.append(one.trace)
			inside.append(words)
			game.free()
		t.check(traces[0].size() > 12 and traces[0] == traces[1], "an empty card sounds and lasts like a picture")
		t.check(inside[0].size() > 5 and inside[0] == inside[1], "and asks for the same taps")


func pose(game: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	game.add_child(layer)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.size = game.get_viewport().get_visible_rect().size
	layer.add_child(back)
	var node := Node2D.new()
	load("res://shared/shapes.gd").prepare(node)
	layer.add_child(node)
	var room: Rect2 = game.hud.area()
	var side := minf(room.size.x, room.size.y)
	node.draw.connect(func() -> void:
		node.draw_rect(Rect2(room.get_center() - Vector2(side, side) * 0.48, Vector2(side, side) * 0.96), Doodle.Ui.ACCENT, false, side * 0.03)
		Picture.draw(node, [0, 1, 0, 0, 0, 5], room.get_center(), side * 0.84))
