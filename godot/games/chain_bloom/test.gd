extends RefCounted

const Game := preload("res://games/chain_bloom/chain_bloom.gd")

## How long somebody looks for a better crowd, how many spots are weighed up,
## and how roughly. Guesses.
const LOOK := {"10": [2.0, 4, 0.5], "20": [4.5, 9, 0.2], "24": [4.5, 9, 0.2], "50": [5.0, 7, 0.3]}

## Set by tests/ages.gd to play with human limits.
var person: RefCounted
var _noise := RandomNumberGenerator.new()
var _time := 0.0
var _best := 0.0
var _at := Vector2.INF


## Taps the best crowd it has seen lately.
func step(game: Node) -> void:
	if game.phase == Game.WAIT:
		_time += 1.0 / 60
		var look: Array = LOOK[person.age] if person else [6.0, 14, 0.0]
		if fmod(_time, 0.25) < 1.0 / 60:
			var spot := _crowd(game, look[1], look[2])
			# Pickier at first, content with less as time goes by.
			if _time > 0.8 and spot[0] >= _best * (1.12 - 0.35 * _time / look[0]):
				_at = spot[1]
			_best = maxf(_best * 0.99, spot[0])
		if _at != Vector2.INF:
			if person:
				_at += Vector2(_noise.randfn(), _noise.randfn()) * person.limits.track * 70.0
			game.tap(_at)
			_at = Vector2.INF
			_time = 0.0
			_best = 0.0
	game.advance(1.0 / 60)


func _crowd(game: Node, tries: int, rough: float) -> Array:
	var best := [0.0, Vector2.INF]
	for i in tries:
		if game.seeds.is_empty():
			break
		var one: int = _noise.randi_range(0, game.seeds.size() - 1)
		var at: Vector2 = game.seeds[one] + game.ways[one] * 0.5
		var worth := 0.0
		for k: int in game.seeds.size():
			var far: float = (game.seeds[k] + game.ways[k] * 0.6).distance_to(at) / game.wide
			if far < 2.6:
				worth += (1.0 if far < 1.1 else 0.6 if far < 1.8 else 0.3) * (1.5 if game.big[k] else 1.0)
		worth *= 1.0 + _noise.randfn() * rough
		if worth > best[0]:
			best = [worth, at]
	return best


func pose(game: Node) -> void:
	game._deal(9)
	for frame in 60 * 12:
		if game.phase == Game.OPEN and game.blooms.size() >= 7:
			break
		step(game)


func run(t: RefCounted) -> void:
	# Every round can be reached: some tap within the first ten seconds does it.
	for number in [1, 3, 6, 12, 20, 40]:
		var game: Node = t.open("chain_bloom", number)
		game._deal(number)
		var most := 0
		for i in 60:
			var one: int = i * 7 % game.seeds.size()
			var later := i % 12 * 0.8
			most = maxi(most, Game.outcome(game.seeds, game.ways, game.big, game.wide, game.seeds[one] + game.ways[one] * later, later))
			if most >= game.target:
				break
		t.check(most >= game.target, "round %d can be reached: %d of %d" % [number, most, game.target])
		game.free()
	var game: Node = t.open("chain_bloom", 3)
	game.tap(Vector2(300, 400))
	game.tap(Vector2(100, 100))
	t.check(game.blooms.size() == 1, "one tap a round")
	var left: int = game.seeds.size()
	for frame in 60 * 30:
		if game.phase != Game.OPEN:
			break
		game.advance(t.DT)
	t.check(game.count + game.seeds.size() == left, "no seed is lost")
	t.check(game.phase == Game.REVIEW, "the round ends when the last bloom has faded")
	game.free()

	var good := 0
	for number in 2:
		game = t.play("chain_bloom", number, 45.0)
		good = maxi(good, game.round_number)
		game.free()
	t.check(good >= 4, "the bot gets to round 4, got %d" % good)
	var ended := 0
	for number in 2:
		game = t.open("chain_bloom", number)
		for frame in 60 * 150:
			if game.phase == Game.WAIT:
				game.tap(Vector2(20, 20))
			game.advance(t.DT)
			if game.over:
				break
		ended += int(game.over)
		game.free()
	t.check(ended == 2, "tapping into a corner loses")
