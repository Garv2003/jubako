extends RefCounted

const Game := preload("res://games/what_changed/what_changed.gd")
const Things := preload("res://games/what_changed/things.gd")

## Things a person keeps in mind, seconds to take one in, seconds to choose, and
## how often a remembered thing is not told apart after all. Estimates.
const SPAN := {"10": 4.6, "20": 6.6, "24": 6.6, "50": 5.6}
const TAKE := {"10": 0.62, "20": 0.42, "24": 0.42, "50": 0.55}
const THINK := {"10": 1.7, "20": 1.2, "24": 1.2, "50": 1.7}
const BLUR := {"10": 0.16, "20": 0.07, "24": 0.07, "50": 0.11}
## How well each kind of change is noticed on a thing that is remembered.
const PLAIN := {Game.Kind.GONE: 1.0, Game.Kind.UPSIDE: 1.0, Game.Kind.MOVED: 0.95, Game.Kind.SECOND: 0.75,
	Game.Kind.OTHER: 0.97, Game.Kind.TRADED: 0.9, Game.Kind.MIRROR: 0.6}

var person: RefCounted
var wild := false  # blinks at once and taps anywhere
var _rng := RandomNumberGenerator.new()
var _wait := 0.0
var _phase := -1
var _known: Array[int] = []


func step(game: Node) -> void:
	game.advance(1.0 / 60)
	if game.over:
		return
	if game.phase != _phase:
		_phase = game.phase
		if _phase == Game.LOOK:
			_study(game)
		elif _phase == Game.ASK:
			_wait = 0.5 if person == null else THINK[person.age] * _rng.randf_range(0.7, 1.5)
	_wait -= 1.0 / 60
	if _wait > 0.0:
		return
	if _phase == Game.LOOK:
		game.blink()
	elif _phase == Game.ASK:
		game.tap(_choose(game))


## Takes in one thing after the other, as many as the mind will hold and mostly
## a few less, because nobody wants to lose the points.
func _study(game: Node) -> void:
	if person == null:
		_wait = 0.6
		return
	if _known.is_empty() and game.level == 1:
		_rng.seed = hash([person.age, game.before, "what_changed"])
	_known.clear()
	var full: Array[int] = []
	for i in game.before.size():
		if not game.before[i].is_empty():
			full.append(i)
	var span := roundi(_rng.randfn(SPAN[person.age], 0.9))
	while not full.is_empty() and _known.size() < span:
		_known.append(full.pop_at(_rng.randi() % full.size()))
	_wait = 0.4 + _known.size() * TAKE[person.age] * _rng.randf_range(0.8, 1.2)


func _choose(game: Node) -> int:
	if wild:
		return _rng.randi() % game.before.size()
	if person == null:
		return game.places[0]
	for place in game.places:
		if place in _known and _rng.randf() < PLAIN[game.kind] and _rng.randf() > BLUR[person.age] and not person.slips():
			return place
	# Something that was never taken in must be the one.
	var rest: Array[int] = []
	for i in game.after.size():
		if not i in _known and not game.after[i].is_empty():
			rest.append(i)
	return rest[_rng.randi() % rest.size()] if not rest.is_empty() else _rng.randi() % game.after.size()


func pose(game: Node) -> void:
	game.level = 6
	game._deal()
	for frame in 40:
		game.advance(1.0 / 60)
	game.blink()
	for frame in 90:
		game.advance(1.0 / 60)
	# The mouse beside its prank.
	game._tapped = game.places[0]
	game._right = true
	game.phase = game.SHOW
	game._time = 1.25


func run(t: RefCounted) -> void:
	for number in 4:
		var good: Node = t.play("what_changed", number, 90.0)
		t.check(not good.over and good.lives == 3 and good.level > 15, "a perfect memory never misses, run %d round %d" % [number, good.level])
		good.free()
	var points := 0
	for number in 8:
		var game: Node = t.open("what_changed", number)
		var bot: RefCounted = get_script().new()
		bot.wild = true
		bot._rng.seed = number
		for frame in 60 * 120:
			bot.step(game)
		t.check(game.over, "tapping anywhere loses, run %d" % number)
		points += game.score
		game.free()
	t.check(points < 8 * 12, "tapping anywhere earns little, %d" % points)

	var game: Node = t.open("what_changed", 3)
	var seen := {}
	var fine := true
	for number in 400:
		game.level = 1 + number % 30
		game._deal()
		seen[game.kind] = true
		var differ: Array[int] = []
		for i in game.before.size():
			if game.before[i] != game.after[i]:
				differ.append(i)
		var want: Array = game.places.duplicate()
		want.sort()
		fine = fine and differ == want and game.said() != ""
		var found := {}
		for thing in game.after:
			if not thing.is_empty():
				fine = fine and not found.has(thing[0])
				found[thing[0]] = true
	t.check(fine, "exactly the changed places are right, and no thing is there twice")
	t.check(seen.size() == Game.ORDER.size(), "every kind of change comes")
	t.check(Things.NAMES.size() == Things.COUNT and Things.NEWS.size() == Things.COUNT, "every thing has its words")

	# The longer the look, the less it is worth, but never nothing.
	game.restart()
	for frame in 20:
		game.advance(t.DT)
	t.check(game.worth == 4, "a short look is worth four")
	for frame in 60 * 30:
		game.advance(t.DT)
	t.check(game.worth == 1 and game.phase == Game.LOOK, "a long look is worth one and is never cut short")
	game.tap(game.places[0])
	t.check(game.score == 0, "no answer before the blink")

	# Fingers and keys.
	game.restart()
	game.refresh()
	game.looked = 1.0
	var field: Rect2 = game.hud.fit(Game.FIELD)
	_touch(game, field.position + Game.BUTTON.get_center() * field.size.x / Game.FIELD.x)
	t.check(game.phase == Game.SHUT, "a finger shuts the eyes")
	_wait_for(game, Game.ASK, t.DT)
	_touch(game, game._middle(game.places[0]))
	t.check(game.score == 4, "a finger answers")
	_wait_for(game, Game.LOOK, t.DT)
	game.looked = 1.0
	_press(game, "ui_accept")
	t.check(game.phase == Game.SHUT, "a key shuts the eyes")
	_wait_for(game, Game.ASK, t.DT)
	var to: int = game.places[0]
	for i in 8:
		if game._grid.cursor.x != to % game.cells.x:
			_press(game, "ui_right")
		elif game._grid.cursor.y != to / game.cells.x:
			_press(game, "ui_down")
	_press(game, "ui_accept")
	t.check(game.score == 8, "keys answer")
	game.free()


func _wait_for(game: Node, phase: int, delta: float) -> void:
	for frame in 600:
		if game.phase == phase:
			break
		game.advance(delta)
	game.refresh()


func _touch(game: Node, at: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = at
	game._grid._unhandled_input(touch)
	game._unhandled_input(touch)


func _press(game: Node, action: String) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	game._grid._unhandled_input(press)
	game._unhandled_input(press)
