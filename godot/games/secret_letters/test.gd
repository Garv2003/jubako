extends RefCounted

const Game := preload("res://games/secret_letters/secret_letters.gd")
const Glyphs := preload("res://games/secret_letters/glyphs.gd")
const Proverbs := preload("res://games/secret_letters/proverbs.gd")

var _wait := 0


## Reads a shape a second.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 60 == 0 and not game.won:
		game.guess(game.pick)
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(1)
	game.known.clear()
	for letter in ["H", "E", "T"]:
		game.known[letter] = true
	game._go_on()
	game._update()


func run(t: RefCounted) -> void:
	var seen := {}
	var font := ThemeDB.fallback_font
	for one: Array in Proverbs.LIST:
		t.check(not seen.has(one[0]), "%s comes once" % one[0])
		seen[one[0]] = true
		var letters := {}
		for letter: String in one[0].to_upper():
			t.check(letter in "ABCDEFGHIJKLMNOPQRSTUVWXYZ ',", "%s has plain letters" % one[0])
			if letter >= "A" and letter <= "Z":
				letters[letter] = true
		t.check(letters.size() <= Glyphs.COUNT and letters.size() >= 6, "%s has shapes enough" % one[0])
		t.check(not "  " in one[0] and one[0] == one[0].strip_edges(), "%s has no loose spaces" % one[0])
		t.check(font.get_string_size(one[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x < 700.0, "%s fits a line" % one[1])
	t.check(Proverbs.LIST.size() >= 200, "at least 200 sayings")
	print("      %d sayings" % Proverbs.LIST.size())
	var game: Node = t.open("secret_letters")
	var least := 99.0
	for number in range(1, Proverbs.LIST.size() + 60):
		game.deal(number)
		game.refresh()
		least = minf(least, game._side)
		var left: int = game._order.size() - game.known.size()
		t.check(left >= 2, "level %d leaves something to do" % number)
		t.check(left == number + 1 or number > 5, "level %d is a gentle start" % number)
		var read := ""
		for cell: Array in game._cells:
			read += game.text[cell[0]]
		t.check(read == game.text.replace(" ", ""), "level %d is drawn whole" % number)
		var used := {}
		for letter: String in game.shapes:
			used[game.shapes[letter]] = true
		t.check(used.size() == game.shapes.size(), "no shape twice in level %d" % number)
	print("      smallest cell %d" % least)
	t.check(least >= 40.0, "shapes stay large enough")
	game.deal(4)
	var pick: String = game.pick
	var bad := "QXZJ".replace(pick, "")
	game.guess(bad[0])
	t.check(game.wrong == 1 and game.stars() == 3, "the first slip is free")
	game.guess(bad[0])
	t.check(game.wrong == 1, "the same slip never counts twice")
	game.guess(game.known.keys()[0])
	t.check(game.wrong == 1, "nor does a letter that is taken")
	game.guess(bad[1])
	t.check(game.stars() == 2, "the second costs a star")
	game.show_clue()
	t.check(game.stars() == 2, "the meaning is free")
	for i in 26:
		game.hint()
	t.check(game.stars() == 1, "hints solve it for one star")
	game.free()
	game = t.play("secret_letters", 1, 60.0)
	t.check(game.hud.is_open() and game.stars() == 3, "a clean reading earns three stars")
	game.free()
