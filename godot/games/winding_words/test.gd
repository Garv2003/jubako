extends RefCounted

const Game := preload("res://games/winding_words/winding_words.gd")
const Words := preload("res://shared/dictionary.gd")
const Themes := preload("res://games/word_search/themes.gd")

var longest := 5  # the longest word this player sees
var sees := 1.0  # how often a burning letter is minded
var spots := 9  # words seen before one is taken
var _wait := 0
var _plan: Array = []


## Spells a word every two seconds, letter by letter.
func step(game: Node) -> void:
	_wait += 1
	if _wait == 70:
		_plan = choose(game)
	elif _wait > 70 and _wait % 8 == 0:
		if _plan.is_empty():
			game.send()
			_wait = 0
		else:
			game.add(_plan.pop_front())
	game.advance(1.0 / 60)


## A person spots only a few of the words on the board, and takes the best.
func choose(game: Node) -> Array:
	game.finish_search()
	game.finish_search()
	var minds: bool = game.rng.randf() < sees
	var most := longest - (0 if game.rng.randf() < 0.2 else 1)
	var words: Array = game.words.keys().filter(func(word: String) -> bool: return word.length() <= most)
	if words.is_empty():
		words = game.words.keys()
	var best := []
	var value := -1.0
	for i in spots:
		var word: String = words[game.rng.randi_range(0, words.size() - 1)]
		var good: float = float(word.length()) + (game._fire(game.words[word]) if minds else 0)
		if good > value:
			value = good
			best = game.words[word].duplicate()
	return best


## A whole run without waiting. Returns the number of words.
func race(game: Node, most := 400) -> int:
	while not game.over and game.turns < most:
		for cell in choose(game):
			game.add(cell)
		if not game.send():
			break
	return game.turns


func pose(game: Node) -> void:
	var rows := ["HTRAEB", "OPLAYS", "WINDUT", "ELSGEN", "TARINO", "MOSTED"]
	for y in 6:
		for x in 6:
			game.tiles[Vector2i(x, y)] = {"letter": rows[y][x], "hot": Vector2i(x, y) in [Vector2i(4, 1), Vector2i(1, 4)], "drop": 0.0}
	game._falling = false
	for cell in [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2)]:
		game.add(cell)


func run(t: RefCounted) -> void:
	var all := Words.all()
	for i in all.size():
		var word := all[i]
		if i > 0 and all[i - 1] >= word:
			t.check(false, "%s is in order and comes once" % word)
		if word.length() < 3 or word.length() > 8:
			t.check(false, "%s has a good length" % word)
		if word in Themes.RUDE and not word in ["HOE", "BUTT"]:
			t.check(false, "%s is kind" % word)
	for word: String in Words.easy():
		t.check(Words.knows(word), "%s is accepted too" % word)
	t.check(Words.starts("PLAN") and not Words.starts("QZ") and not Words.knows("PLANF"), "lookups work")
	print("      %d words, %d easy" % [all.size(), Words.easy().size()])
	_check_rules(t)
	_check_runs(t)


func _check_rules(t: RefCounted) -> void:
	var game: Node = t.open("winding_words", 3)
	pose(game)
	game.clear_path()
	t.check(game.add(Vector2i(0, 0)) and not game.add(Vector2i(3, 0)), "only neighbours join up")
	game.add(Vector2i(1, 0))
	game.add(Vector2i(0, 0))
	t.check(game.path.size() == 1, "going back takes a letter off")
	game.clear_path()
	for cell in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]:
		game.add(cell)
	t.check(not game.send() and game.turns == 0 and game.score == 0, "an unknown word costs nothing")
	game.type("W")
	game.type("I")
	game.type("N")
	game.type("D")
	t.check(game.path == [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2)], "a keyboard finds the line")
	t.check(game.send() and game.score == 6 and game.turns == 1, "four letters are worth six")
	t.check(game.tiles.size() == 36, "the board fills up again")
	t.check(game.tiles[Vector2i(4, 2)].hot and game.tiles[Vector2i(1, 5)].hot, "fires eat one row")
	game.hint()
	var word: String = game.hinted
	t.check(word != "" and Vector2i(1, 5) in game._show or not game.tiles[Vector2i(1, 5)].hot, "a hint minds the lowest fire")
	game.path.assign(game._show)
	t.check(game.worth(game.path) == 0, "and earns nothing")
	game.clear_path()
	# Leave the lowest fire alone: the next word ends the run.
	if game.tiles[Vector2i(1, 5)].hot:
		for other: String in game.words:
			if not Vector2i(1, 5) in game.words[other]:
				game.path.assign(game.words[other])
				game.send()
				break
		t.check(game.over and game.hud.is_open(), "a fire left at the bottom ends the run")
	game.free()


func _check_runs(t: RefCounted) -> void:
	var table := {}
	for kind: Array in [["careless", 4, 0.0, 3], ["child", 4, 0.9, 7], ["adult", 6, 0.97, 16]]:
		var counts: Array[int] = []
		var scores: Array[int] = []
		for number in 3:
			var game: Node = t.open("winding_words", number + 1)
			longest = kind[1]
			sees = kind[2]
			spots = kind[3]
			counts.append(race(game, 100))
			scores.append(game.score)
			t.check(game.tiles.size() == 36, "the board stays full")
			game.free()
		counts.sort()
		scores.sort()
		table[kind[0]] = [counts, scores]
		print("      %s: words %s, points %s" % [kind[0], counts, scores])
	longest = 5
	sees = 1.0
	spots = 9
	t.check(table.careless[0][1] < 45, "minding no fire loses")
	t.check(table.child[0][1] >= 20, "a child has time to play")
	t.check(table.adult[1][1] > table.child[1][1] * 1.5, "longer words pay")
