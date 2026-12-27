extends RefCounted

const Rules := preload("res://games/corner_hare/rules.gd")
const Mind := preload("res://shared/board_duel.gd").Rival

var _wait := 0
var _mind := Mind.new()


func step(game: Node) -> void:
	_wait += 1
	if _wait >= 45 and game.can_act() and not game.busy():
		_wait = 0
		_mind.begin(game.rules, game.pos, {"depth": 4, "nodes": 700, "slip": 0.0, "spread": 1}, game.rng)
		_mind.run(1000000)
		var move := _mind.choice()
		if move >> 6 == move & 63:
			game.pushed()
		else:
			game.pressed(move >> 6)
			game.choose(move & 63)
	game.advance(1.0 / 60)


## A good moment for the menu picture.
func pose(game: Node) -> void:
	game.pos = _place(8, [2, 4, 6], 0)
	game.begun = true
	game._announce()
	game.pressed(4)


func run(t: RefCounted) -> void:
	_counts(t)
	_ends(t)
	_table(t)


func _place(hare: int, hounds: Array, side: int, still := 0) -> PackedInt64Array:
	var pos := PackedInt64Array([side, -1, 0, hare, 0, still, 9])
	for at in hounds:
		pos[4] |= 1 << at
	return pos


## The same rules from a drawing of the board instead of lists of links.
func _plain(pos: PackedInt64Array) -> Array:
	var rows := [".0.", "123", "456", "789", ".a."]
	var at := {}
	for y in 5:
		for x in 3:
			if rows[y][x] != ".":
				at[Vector2i(x, y)] = rows[y][x].hex_to_int()
	var found := []
	for from: Vector2i in at:
		var hound: bool = (pos[4] >> at[from]) & 1 == 1
		if pos[0] == pos[2] and not hound or pos[0] != pos[2] and at[from] != pos[3]:
			continue
		for way in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0),
				Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var to: Vector2i = from + way
			if not at.has(to) or at[to] == pos[3] or (pos[4] >> at[to]) & 1 or hound and way.y < 0:
				continue
			# Slanting lines meet only in the middle and at the two ends.
			if way.x != 0 and way.y != 0 and not (at[from] in [0, 5, 10] or at[to] in [0, 5, 10]):
				continue
			found.append(at[from] * 64 + at[to])
	if pos[0] == pos[2] and pos[6] > 0:
		found.append(Rules.wait(pos))
	found.sort()
	return found


func _counts(t: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var rules := Rules.new()
	var whys := {}
	for number in 200:
		var pos := rules.start(0, number % 2)
		var count := 0
		while rules.turn(pos) >= 0:
			var list := Array(rules.moves(pos))
			list.sort()
			t.check(list == _plain(pos), "legal steps")
			pos = rules.play(pos, list[rng.randi_range(0, list.size() - 1)])
			count += 1
		t.check(count < 260, "a match ends")
		whys[rules.why(pos)] = true
	t.check(whys.size() >= 2, "matches end in different ways")
	for i in Rules.COUNT:
		var bits := 0
		for to in Rules.LINKS[i]:
			bits |= 1 << to
			t.check(i in Rules.LINKS[to], "lines go both ways")
		t.check(bits == Rules.NEAR[i], "lines as bits")


func _ends(t: RefCounted) -> void:
	var rules := Rules.new()
	var pos := rules.play(_place(10, [7, 8, 6], 0), 6 * 64 + 9)
	t.check(pos[1] == 0 and rules.why(pos) == "caught", "a hare with no step is caught")
	pos = rules.play(_place(5, [2, 4, 6], 1), 5 * 64 + 1)
	t.check(pos[1] == 1 and rules.why(pos) == "past", "level with the last hound is past it")
	pos = rules.play(_place(7, [0, 4, 6], 1), 7 * 64 + 5)
	t.check(pos[1] == -1, "one hound behind still guards")
	pos = rules.play(_place(10, [1, 5, 6], 0, 9), 1 * 64 + 2)
	t.check(pos[1] == 1 and rules.why(pos) == "stalled", "the tenth sideways step loses")
	pos = rules.play(_place(10, [1, 5, 6], 0, 9), 1 * 64 + 4)
	t.check(pos[1] == -1 and pos[5] == 0, "a step up starts the count again")
	pos = rules.play(_place(10, [1, 5, 6], 0, 3), Rules.wait(_place(10, [1, 5, 6], 0)))
	t.check(pos[5] == 4 and pos[0] == 1 and pos[4] == 1 << 1 | 1 << 5 | 1 << 6, "a wait counts as a sideways step")
	t.check(rules.gets_past(_place(5, [2, 4, 6], 1), 1), "sees a gap")
	t.check(not rules.gets_past(_place(10, [7, 5, 9], 1), 1), "and a closed line")


func _table(t: RefCounted) -> void:
	for number in 2:
		var game: Node = t.open("corner_hare", number + 3)
		if number == 1:
			game.pushed()
			t.check(game.pos[2] == 1 and not game.is_human(game.turn()), "swapping gives you the hare")
		for frame in 60 * 240:
			if game.hud.is_open():
				break
			step(game)
		t.check(game.hud.is_open(), "a match against the computer ends")
		var hounds: int = game.pos[2]
		game.restart()
		t.check(game.pos[2] == 1 - hounds, "the parts swap after a match")
		game.free()
	var game: Node = t.open("corner_hare", 2)
	game.select(game.PAIR)
	game.choose(4)
	t.check(game.past.is_empty(), "nothing moves before a piece is picked")
	game.pressed(1)
	game.choose(4)
	t.check(game.past.size() == 1 and game.turn() == 1, "tap a hound, then a point")
	game.choose(7)
	t.check(game.past.size() == 2, "the only piece is in hand already")
	game.pushed()
	t.check(game.past.size() == 3 and game.turn() == 1, "the hounds may wait")
	game.undo()
	game.undo()
	t.check(game.past.size() == 1 and game.turn() == 1, "undo takes moves back")
	game.free()
