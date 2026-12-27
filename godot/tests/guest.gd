extends "res://tests/watch.gd"
## Plays the six "Talk, act, shout" games in the tests: a person at the table who
## seldom uses the way out, and helpers for the checks.

const Save := preload("res://shared/save.gd")

## Buttons a match does not need. Pressed now and then, or never.
const SIDEWAYS := ["End here", "Undo", "Other opposites", "Other topic", "Give me another", "More words",
	"Take the last pin back", "Take one back", "Change it", "One was wrong", "One more", "One less"]

var odd := 0.12  # how often one of those is pressed


## As in watch.gd, in steps of a tenth of a second: these matches are long.
func match_of(t: RefCounted, id: String, count: int, number: int, secrets := Callable(), meddle := Callable()) -> Node:
	const PACE := 0.1
	var game: Node = t.open(id, number)
	people = count
	game.pass_round.people = count
	game.pass_round._show_people()
	rng.seed = number
	Sfx.heard = hear
	while not game.hud.is_open() and not _met and time < 1500.0:
		step(game, PACE, secrets.call(game) if secrets.is_valid() else [])
		game.advance(PACE)
		if meddle.is_valid():
			meddle.call(game)
	Sfx.heard = Callable()
	t.check(game.hud.is_open() or _met, "a match with %d people ends" % count)
	t.check(game.pass_round.people == count, "%d people play" % count)
	t.check(leaks.is_empty(), "no secret on a cover: %s" % [leaks.slice(0, 3)])
	t.check(tight.is_empty(), "all text fits: %s" % [tight.keys().slice(0, 5)])
	return game


## The names of the buttons on show.
static func named(game: Node) -> Array:
	return game.pass_round.choices.map(func(item: Array) -> String: return str(item[0]))


func press_any(game: Node) -> void:
	var good := []
	var side := []
	var names := named(game)
	for i in names.size():
		if names[i] == "End here":
			continue
		var aside: bool = names[i] in SIDEWAYS or names[i].begins_with("Does not") or names[i].begins_with("It was")
		(side if aside else good).append(i)
	var list := side if not side.is_empty() and rng.randf() < odd else good
	if not list.is_empty():
		game.pass_round.pick(list[rng.randi_range(0, list.size() - 1)])


## Presses the button whose text begins like this.
static func press(t: RefCounted, game: Node, text: String) -> void:
	game.pass_round._age = 1.0
	var names := named(game)
	for i in names.size():
		if names[i].begins_with(text):
			game.pass_round.pick(i)
			return
	t.check(false, "a button '%s' among %s" % [text, names])


## A match of this many people that has just begun, with the first cover open.
static func begun(t: RefCounted, id: String, count: int, number := 1) -> Node:
	fresh()
	var game: Node = t.open(id, number)
	game.pass_round.people = count
	game.pass_round.start()
	if game.pass_round.covering:
		game.pass_round._open()
	return game


## Decks as on a new phone, so twin matches are dealt alike. Never the real file.
static func fresh() -> void:
	assert(Save.path != "user://scores.cfg")
	if Save.path == "user://scores.cfg":
		return
	var file := ConfigFile.new()
	file.load(Save.path)
	if file.has_section("decks"):
		file.erase_section("decks")
		file.save(Save.path)


static func wait(t: RefCounted, game: Node, seconds: float) -> void:
	for frame in int(seconds / t.DT):
		game.advance(t.DT)


## Whole matches; prints how long they take with people of flesh and blood.
static func matches(t: RefCounted, id: String, make: Callable, counts: Array, secrets: Callable) -> void:
	for count: int in counts:
		fresh()
		var one: RefCounted = make.call()
		one.match_of(t, id, count, count, secrets).free()
		t.check(one.time > 200.0 and one.time < 1000.0, "%d people play %d s" % [count, one.time])
		print("  %s: %2d people %4.1f min, %d hand-overs" % [id, count, one.time / 60.0, one.covers])


## Matches alike but for a secret, changed by `change.call(game, i)`: those who
## may not look see and hear the same until the line that holds `until`.
static func secret(t: RefCounted, id: String, count: int, make: Callable, until: String, change: Callable) -> void:
	var traces: Array = []
	for i in 3:
		fresh()
		var one: RefCounted = make.call()
		one.odd = 0.0
		one.stop = until
		one.match_of(t, id, count, 11, Callable(), change.bind(i)).free()
		traces.append(one.trace)
	for other in [1, 2]:
		var gap := same(traces[0], traces[other], until)
		t.check(gap == "", "nothing gives the secret away: %s" % gap)


static func unlike(t: RefCounted, list: Array, least: int, what: String) -> void:
	var all := {}
	for one: Variant in list:
		all[str(one).to_lower()] = true
	t.check(all.size() == list.size() and list.size() >= least, "%d different %s" % [all.size(), what])
