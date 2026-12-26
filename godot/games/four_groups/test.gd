extends RefCounted

const Game := preload("res://games/four_groups/four_groups.gd")
const Boards := preload("res://games/four_groups/boards.gd")

var _wait := 0


## Picks a word every half second, the hardest group second.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 30 == 0 and not game.won and not game.lost:
		if game.picked.size() == 4:
			game.send()
		else:
			var group: int = [0, 3, 1, 2].filter(func(one: int) -> bool: return not one in game.found)[0]
			for word: String in game.words:
				if game.home[word] == group and not word in game.picked:
					game.toggle(word)
					break
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(6)
	for word in ["RED", "GREEN", "ORANGE"]:
		game.toggle(word)


func run(t: RefCounted) -> void:
	var members := {}  # title -> every word ever listed under it
	for board: Array in Boards.LIST:
		for group: Array in board[0]:
			for word in group[1].split(" "):
				members.get_or_add(group[0], {})[word] = true
	for n in Boards.LIST.size():
		var board: Array = Boards.LIST[n]
		var fits := {}
		for i in 4:
			var its: PackedStringArray = board[0][i][1].split(" ")
			t.check(its.size() == 4, "table %d has four words in each group" % (n + 1))
			for word in its:
				t.check(not fits.has(word), "%s comes once on table %d" % [word, n + 1])
				t.check(word == word.to_upper() and word.length() >= 2 and word.length() <= 11, "%s fits its tag" % word)
				fits[word] = [i] + board[1].get(word, [])
		for word: String in board[1]:
			t.check(fits.has(word), "%s is on table %d" % [word, n + 1])
		for i in 4:
			for word: String in fits:
				if members[board[0][i][0]].has(word):
					t.check(i in fits[word], "table %d: %s also fits %s" % [n + 1, word, board[0][i][0]])
		t.check(_answers(fits.values(), 0, [4, 4, 4, 4]) == 1, "table %d has one answer" % (n + 1))
	print("      %d tables, %d different groups" % [Boards.LIST.size(), members.size()])
	_check_play(t)


func _answers(fits: Array, at: int, left: Array) -> int:
	if at == fits.size():
		return 1
	var sum := 0
	for group: int in fits[at]:
		if left[group] > 0:
			left[group] -= 1
			sum += _answers(fits, at + 1, left)
			left[group] += 1
	return sum


func _check_play(t: RefCounted) -> void:
	var game: Node = t.open("four_groups")
	game.deal(6)
	for word in ["APPLE", "BANANA", "MANGO", "ORANGE"]:
		game.toggle(word)
	game.toggle("RED")
	t.check(game.picked.size() == 4, "never more than four")
	game.send()
	t.check(game.mistakes == 0 and game.found.is_empty(), "four that fit are no mistake")
	game.toggle("ORANGE")
	game.toggle("RED")
	game.send()
	t.check(game.mistakes == 1 and game.stars() == 2, "a wrong set costs a star")
	game.send()
	t.check(game.mistakes == 1, "but only once")
	game.toggle("RED")
	game.toggle("KIWI")
	game.send()
	t.check(game.found == [2] and game.words.size() == 12, "a right set is taken off")
	game.mix()
	for i in 3:
		game.hint()
	t.check(game._marked.size() == 4 and game.stars() == 1, "three hints show a whole group")
	# Send everything wrong: a friendly end.
	game.deal(1)
	var sets := 0
	for skip in 4:
		game.picked.clear()
		for group in 4:
			game.toggle(game.home.keys()[group * 4 + (skip if group == 0 else 0)])
		game.send()
		sets += 1
	t.check(game.lost and game.stars() == 0, "four mistakes end it")
	for i in 600:
		game.advance(1.0 / 60)
	t.check(game.found.size() == 4 and game.hud.is_open(), "and lay all groups open")
	for number in [104, 150, 500]:
		game.deal(number)
		t.check(game.words.size() == 16, "table %d exists" % number)
	game.free()
	game = t.play("four_groups", 1, 60.0)
	t.check(game.hud.is_open() and game.stars() == 3 and game.bonus, "a clean table earns every star")
	game.free()
