extends RefCounted

const Game := preload("res://games/thick_of_it/thick_of_it.gd")

## Set by tests/ages.gd to play with human limits; null sees every seed coming.
var person: RefCounted
var dare := 340.0  # how near the bud it likes to be
var _way := Vector2.ZERO
var _wait := 0
var _blind := 0
var _noise := RandomNumberGenerator.new()


func step(game: Node) -> void:
	_wait -= 1
	_blind -= 1
	if _wait <= 0:
		_wait = 3 if person == null else int(person.limits.track * 40)
		if person:
			dare = {"10": 380.0, "20": 265.0, "24": 265.0, "50": 350.0}[person.age]
		if person and _blind < -60 and person.slips():
			_blind = 25  # looks at the score for a moment
		_way = _plan(game, 420.0 if person == null else 300.0)
	var move := _way
	if person:
		move = person.steer(_way / 300.0 if _blind <= 0 else Vector2.ZERO) * 300.0
	game.advance(1.0 / 60, move / 60.0)


## The best of 17 ways to go on for the next second.
func _plan(game: Node, speed: float) -> Vector2:
	var near: Array[int] = []
	for i: int in game.count:
		if game.seeds[i].distance_to(game.pos) < (320.0 if person == null else 210.0):
			near.append(i)
	if person:
		# People follow only a few seeds at a time, and judge them roughly.
		near.sort_custom(func(a: int, b: int) -> bool: return game.seeds[a].distance_squared_to(game.pos) < game.seeds[b].distance_squared_to(game.pos))
		near.resize(mini(near.size(), {"10": 5, "20": 9, "24": 9, "50": 7}[person.age]))
	var goal: Vector2 = game.bud + Vector2(0, dare)
	if game.voices.any(func(voice: Dictionary) -> bool: return voice.kind == Game.CURTAIN):
		for voice in game.voices:
			if voice.kind == Game.CURTAIN and game.rest <= 0.0:
				goal = Vector2(voice.spot, game.bud.y + dare + 60.0)
	goal = goal.clamp(Vector2(60, Game.TOP), Vector2(600, 900))
	var best := Vector2.ZERO
	var least := INF
	for k in 17:
		var way := Vector2.ZERO if k == 0 else Vector2.from_angle((k - 1) % 8 * PI / 4.0) * speed * (1.0 if k > 8 else 0.4)
		var cost := 0.0
		var end: Vector2 = (game.pos + way * 0.5).clamp(Vector2(26, Game.TOP), Vector2(634, 934))
		cost += end.distance_to(goal) * 0.012 + (0.15 if k > 0 else 0.0)
		for i in near:
			var from: Vector2 = game.seeds[i]
			var by: Vector2 = game.ways[i] * (_noise.randfn(1.0, person.limits.shake) if person else 1.0) * (Game.breath(game.ages[i] + 0.3) if game.ages[i] >= 0.0 else 1.0)
			for part in [0.1, 0.22, 0.36, 0.52, 0.72, 0.95]:
				var here: Vector2 = (game.pos + way * minf(part, 0.6)).clamp(Vector2(26, Game.TOP), Vector2(634, 934))
				var far := here.distance_to(from + by * part)
				if far < 24.0:
					cost += 60.0 * (1.2 - part)
				elif far < 58.0:
					cost += (58.0 - far) * 0.12 * (1.1 - part)
		if cost < least:
			least = cost
			best = way
	return best


func pose(game: Node) -> void:
	game.wave = 6
	game.start_patterns([Game.PETALS])
	for frame in 60 * 7:
		step(game)
		game.light = game.need * 0.6
	game.hud.message.text = "640"


## The proof that there is always a way through: every pattern alone, and every
## pair the game deals, is played for a while without being hit.
func unhurt(t: RefCounted, wave: int, kinds: Array, seconds: float, number: int) -> int:
	var game: Node = t.open("thick_of_it", number)
	game.wave = wave
	if not kinds.is_empty():
		game.start_patterns(kinds)
	else:
		game.wave = wave - 1
		game._next_wave()
	var hits := 0
	var most := 0
	for frame in int(seconds * 60):
		game.light = 0.0
		step(game)
		most = maxi(most, game.count)
		if game.safe > Game.CALM - 0.01:
			hits += 1
			game.hearts = 2
			game.shield = true
	t.check(most <= Game.MOST, "at most %d seeds" % Game.MOST)
	game.free()
	return hits


func run(t: RefCounted) -> void:
	_news(t)
	for kind in 8:
		var hits := unhurt(t, 12, [kind], 9.0, kind)
		t.check(hits == 0, "pattern %d has a way through, %d hits" % [kind, hits])
	var game: Node = t.open("thick_of_it", 4)
	for frame in 60 * 60:
		game.pos = Vector2(330, 500)
		game.advance(t.DT, Vector2.ZERO)
	t.check(game.over, "sitting still in the middle loses")
	game.free()

	game = t.open("thick_of_it", 2)
	game.pos = Vector2(330, 900)
	t.check(game.zone() == 1, "far away counts once")
	game.pos = game.bud + Vector2(0, 150)
	t.check(game.zone() == 5, "right under the bud counts five times")
	game._struck()
	t.check(not game.shield and game.hearts == 2, "the shield takes the first hit")
	game.safe = 0.0
	game._struck()
	game._struck()
	t.check(game.over, "two hits without a shield end it")
	game.free()
	game = t.play("thick_of_it", 3, 40.0)
	t.check(game.wave >= 3 and not game.over, "the bot gets to wave 3, got %d" % game.wave)
	game.free()


## Gems, treats and other extras.
func _news(t: RefCounted) -> void:
	var game: Node = t.open("thick_of_it", 8)
	var dealt := {}
	var last := -1
	for i in Game.ORDER.size() * 3:
		game.voices.assign([{"kind": last}])
		var kind: int = game._deal()
		t.check(kind != last, "no pattern twice running")
		dealt[kind] = true
		last = kind
	t.check(dealt.size() == Game.ORDER.size(), "every pattern gets its turn")
	game.voices.clear()
	game.count = 0
	game._sow(game.pos + Vector2(25, 0), Vector2.ZERO)
	var light: float = game.light
	game._fly(t.DT)
	t.check(game.light > light, "a near miss gives light")
	light = game.light
	game._fly(t.DT)
	t.check(game.light == light, "once for every seed")
	game.wave = Game.GIFT
	game._bloom()
	t.check(game.drops.size() > 10, "light rains after every third bloom")
	game.drops[0] = game.pos
	var points: float = game._points
	game._gather(t.DT)
	t.check(game._points > points, "and pays when caught")
	game.restart()
	t.check(game.rest <= 0.0 and game.drops.is_empty() and game.wave == 1, "a new run has no leftovers")
	game.free()
	# Random pairs must leave a way through as well.
	var hits := 0
	for number in 8:
		hits += unhurt(t, 9, [], 8.0, 40 + number)
	t.check(hits <= 1, "dealt pairs leave a way through, %d hits" % hits)


## For the menu picture.
func hero(game: Node) -> Vector2:
	return game.to_screen(game.pos)
