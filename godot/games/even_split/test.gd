extends RefCounted

const Game := preload("res://games/even_split/even_split.gd")
const Odd := preload("res://games/even_split/shapes.gd")

## How far off somebody judges a part, in shares of the shape, and seconds spent
## looking. Guesses.
const EYE := {"10": [0.035, 3.0], "20": [0.02, 3.8], "24": [0.02, 3.8], "50": [0.024, 4.6]}

## Set by tests/ages.gd to play with human limits.
var person: RefCounted
var _noise := RandomNumberGenerator.new()
var _wait := 2.0


func step(game: Node) -> void:
	if game.showing <= 0.0:
		_wait -= 1.0 / 60
		if _wait <= 0.0:
			var eye: Array = EYE[person.age] if person else [0.004, 2.5]
			_wait = eye[1] * _noise.randf_range(0.6, 1.4)
			_swipe(game, eye[0])
	game.advance(1.0 / 60)


func _swipe(game: Node, off: float) -> void:
	var wrong := _noise.randfn() * off
	if game.kind == Game.THIRDS:
		# Both cuts in the same direction never cross.
		if game.cuts.is_empty():
			var way := Vector2.from_angle(_noise.randf() * PI)
			var line := Odd.exact(game.shape, way, 1.0 / 3.0 + wrong)
			game.slice(line[0], line[1])
		else:
			var line := Odd.exact(game.shape, game.cuts[0][1] - game.cuts[0][0], 2.0 / 3.0 + wrong)
			game.slice(line[0], line[1])
		return
	var best := []
	var least := 99
	for i in 24:
		var line := Odd.exact(game.shape, Vector2.from_angle(PI * i / 24.0 + 0.1), clampf(0.5 + wrong, 0.1, 0.9))
		var count := 0
		for berry in game.berries:
			count += int((line[1] - line[0]).cross(berry - line[0]) > 0.0)
		var uneven := absi(count * 2 - game.berries.size())
		if uneven < least:
			least = uneven
			best = line
			if uneven == 0:
				break
	game.slice(best[0], best[1])


func pose(game: Node) -> void:
	game.round_number = 6
	game._next()
	var line := Odd.exact(game.shape, Vector2(1, 0.3), 0.5)
	game._cut = line
	game._changed = true


func run(t: RefCounted) -> void:
	var square := PackedVector2Array([Vector2(-100, -100), Vector2(100, -100), Vector2(100, 100), Vector2(-100, 100)])
	t.check(is_equal_approx(Odd.share(square, Vector2(-200, 0), Vector2(200, 0)), 0.5), "half a square is half")
	t.check(absf(absf(Odd.share(square, Vector2(-200, 50), Vector2(200, 50)) - 0.5) - 0.25) < 0.001, "a quarter is a quarter")
	# Every shape is one whole, fits, and can be cut exactly by all its rules.
	var game: Node = t.open("even_split", 1)
	var both := 0
	for number in 60:
		game.rng.seed = number
		game.round_number = number % Game.ROUNDS
		game._next()
		t.check(not Geometry2D.triangulate_polygon(game.shape).is_empty(), "shape %d can be drawn" % number)
		for at: Vector2 in game.shape:
			if at.length() > 335.0:
				t.check(false, "shape %d fits" % number)
				break
		if game.kind == Game.BERRIES:
			both += 1
			var found := false
			for i in 90:
				var line := Odd.exact(game.shape, Vector2.from_angle(PI * i / 90.0), 0.5)
				var count := 0
				for berry in game.berries:
					count += int((line[1] - line[0]).cross(berry - line[0]) > 0.0)
				if count * 2 == game.berries.size():
					found = true
					break
			t.check(found, "shape %d can be cut right by both rules" % number)
	t.check(both >= 15, "most late shapes have berries, %d of 18" % both)

	game.restart()
	t.check(not game.slice(Vector2(-300, 320), Vector2(300, 320)), "a swipe beside the shape does nothing")
	var line := Odd.exact(game.shape, Vector2(1, 0.4), 0.5)
	game.slice(line[0], line[1])
	t.check(game.got == [100] and game.quick, "an exact cut is worth 100, and the star, got %s" % [game.got])
	game.round_number = 3
	game._next()
	t.check(game.kind == Game.THIRDS, "the fourth shape wants thirds")
	line = Odd.exact(game.shape, Vector2.RIGHT, 1.0 / 3.0)
	game.slice(line[0], line[1])
	t.check(game.showing <= 0.0 and game.parts.size() == 2, "one cut is not enough")
	t.check(not game.slice(Vector2(3, -200), Vector2(-3, 200)), "cuts that cross are refused")
	line = Odd.exact(game.shape, Vector2.RIGHT, 2.0 / 3.0)
	game.slice(line[0], line[1])
	t.check(game.points() == 100, "exact thirds are worth 100, got %d" % game.points())
	game.free()
	game = t.play("even_split", 2, 90.0)
	t.check(game.over and game.score > 850, "a good eye scores well, got %d" % game.score)
	game.free()
