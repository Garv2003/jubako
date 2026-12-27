extends RefCounted

const Rules := preload("res://games/three_and_take/rules.gd")
const Mind := preload("res://shared/board_duel.gd").Rival

var _wait := 0
var _mind := Mind.new()


func step(game: Node) -> void:
	_wait += 1
	if _wait >= 45 and game.can_act() and not game.busy():
		_wait = 0
		_mind.begin(game.rules, game.pos, {"depth": 2, "nodes": 300, "slip": 0.0, "spread": 1}, game.rng)
		_mind.run(1000000)
		var move := _mind.choice()
		if move >> 6 < game.spots.size():
			game.pressed(move >> 6)
		game.choose(move & 63)
	game.advance(1.0 / 60)


func _match_ends(t: RefCounted, id: String) -> void:
	var game: Node = t.play(id, 3, 400.0)
	t.check(game.hud.is_open(), "a match against the computer ends")
	t.check(game.score_line() != "", "and says why")
	game.free()


## A good moment for the menu picture.
func pose(game: Node) -> void:
	game.pos = PackedInt64Array([0, -1, _bits([0, 1, 2, 13, 11, 20, 7]), _bits([4, 5, 9, 17, 22, 15]), 0, 0, 0, 0, 20, 0])
	game.begun = true
	game._announce()
	game.pressed(13)


func run(t: RefCounted) -> void:
	_counts(t)
	_rules(t)
	_table(t)


func _bits(points: Array) -> int:
	var bits := 0
	for at in points:
		bits |= 1 << at
	return bits


func _spots() -> Array:
	var spots := []
	for far in [3, 2, 1]:
		for at in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0)]:
			spots.append(at * far)
	return spots


## Rows and steps worked out from where the points lie, not from the lists.
func _plain_rows(spots: Array) -> Array:
	var rows := []
	for a in 24:
		for b in range(a + 1, 24):
			for c in range(b + 1, 24):
				var p := [spots[a], spots[b], spots[c]]
				for axis in 2:
					var other := 1 - axis
					if p[0][axis] != p[1][axis] or p[1][axis] != p[2][axis]:
						continue
					var along := [p[0][other], p[1][other], p[2][other]]
					along.sort()
					# On the cross lines the empty middle parts two rows.
					if p[0][axis] == 0 and along[0] < 0 and along[2] > 0:
						continue
					rows.append(1 << a | 1 << b | 1 << c)
	return rows


func _plain_steps(spots: Array, from: int) -> Array:
	var found := []
	for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		for far in range(1, 4):
			var at: Vector2i = spots[from] + way * far
			if at in spots:
				# Points of two squares are joined only half way along a side.
				var square := maxi(absi(spots[from].x), absi(spots[from].y))
				if maxi(absi(at.x), absi(at.y)) == square or at.x == 0 or at.y == 0:
					found.append(spots.find(at))
				break
			if at == Vector2i.ZERO:
				break
	return found


func _counts(t: RefCounted) -> void:
	var rules := Rules.new()
	var spots := _spots()
	var rows := _plain_rows(spots)
	t.check(rows.size() == 16, "sixteen rows, found %d" % rows.size())
	var steps := []
	var links := 0
	for i in 24:
		steps.append(_plain_steps(spots, i))
		links += steps[i].size()
		var list := Array(Rules.links[i])
		list.sort()
		steps[i].sort()
		t.check(list == steps[i], "lines from point %d" % i)
	t.check(links == 64, "thirty-two lines")
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var whys := {}
	for number in 40:
		var pos := rules.start(0, number % 2)
		while rules.turn(pos) >= 0:
			var side := pos[0]
			var own := pos[2 + side]
			var foe := pos[3 - side]
			var legal := []
			if pos[6] == 1:
				var loose := []
				for at in 24:
					if (foe >> at) & 1:
						legal.append(Rules.TAKE * 64 + at)
						if not rows.any(func(row: int) -> bool: return row & foe == row and (row >> at) & 1):
							loose.append(Rules.TAKE * 64 + at)
				if not loose.is_empty():
					legal = loose
			else:
				for to in 24:
					if (own | foe) >> to & 1:
						continue
					if pos[4 + side] > 0:
						legal.append(Rules.HAND * 64 + to)
						continue
					for from in 24:
						if (own >> from) & 1 and (Rules.count(own) == 3 or to in steps[from]):
							legal.append(from * 64 + to)
			legal.sort()
			var list := Array(rules.moves(pos))
			list.sort()
			t.check(list == legal, "legal moves")
			# Rows come up often enough when a random player likes them.
			var move: int = rules.ideas(pos)[0] if rng.randf() < 0.3 else list[rng.randi_range(0, list.size() - 1)]
			var next := rules.play(pos, move)
			if move >> 6 != Rules.TAKE:
				var now := next[2 + side]
				var made := rows.any(func(row: int) -> bool: return row & now == row and (row >> (move & 63)) & 1)
				t.check(made == (next[6] == 1), "a new row lifts a piece")
				t.check(made == (next[0] == side), "and keeps the turn")
			pos = next
		whys[pos[9]] = true
		t.check(pos[8] < 900, "matches end")
	t.check(whys.has(Rules.FEW), "some end with two pieces")


func _rules(t: RefCounted) -> void:
	var rules := Rules.new()
	var pos := PackedInt64Array([0, -1, _bits([0, 1, 3, 20]), _bits([8, 9, 10, 5]), 0, 0, 0, 0, 0, 0])
	pos = rules.play(pos, 3 * 64 + 2)
	t.check(pos[6] == 1 and pos[0] == 0, "a row of three")
	t.check(Array(rules.moves(pos)) == [Rules.TAKE * 64 + 5], "not out of a row while another is free")
	var after := rules.play(pos, Rules.TAKE * 64 + 5)
	t.check(after[0] == 1 and after[1] == -1 and Rules.flies(after, 1), "three pieces may fly")
	t.check(rules.moves(after).size() == 3 * 17, "to every free point")
	pos[3] = _bits([8, 9, 10])
	t.check(rules.moves(pos).size() == 3, "out of a row if there is nothing else")
	pos = rules.play(pos, Rules.TAKE * 64 + 8)
	t.check(pos[1] == 0 and pos[9] == Rules.FEW, "two pieces lose")
	# Three pieces with more in hand do not fly, and two on the board are fine then.
	pos = PackedInt64Array([1, -1, _bits([0, 1, 2]), _bits([8, 9]), 6, 6, 0, 0, 9, 0])
	t.check(not Rules.flies(pos, 0) and rules.moves(pos)[0] >> 6 == Rules.HAND, "laying goes on")
	# Shut in: side 1 on four corners, all neighbours taken.
	pos = PackedInt64Array([0, -1, _bits([1, 7, 3, 14, 18]), _bits([0, 2, 8, 9]), 0, 0, 0, 0, 0, 0])
	pos[2] = _bits([1, 7, 3, 15, 10, 18])
	pos = rules.play(pos, 18 * 64 + 17)
	t.check(pos[1] == 0 and pos[9] == Rules.STUCK, "a side with no move loses")
	pos = PackedInt64Array([0, -1, _bits([0, 10, 12, 22]), _bits([4, 14, 16, 19]), 0, 0, 0, 0, 0, 0])
	var ways := [0 * 64 + 1, 4 * 64 + 5, 1 * 64 + 0, 5 * 64 + 4]
	var count := 0
	while pos[1] < 0 and count < 40:
		pos = rules.play(pos, ways[count % 4])
		count += 1
	t.check(pos[1] == 2 and pos[9] == Rules.AGAIN, "a third time the same is a draw")


func _table(t: RefCounted) -> void:
	_match_ends(t, "three_and_take")
	var game: Node = t.open("three_and_take", 2)
	game.select(game.PAIR)
	for at in [0, 8, 1, 9]:
		game.choose(at)
	t.check(10 in game.dangers() and 2 not in game.dangers(), "warns of the row they can make")
	game.choose(2)
	t.check(game.turn() == 0 and game.pos[6] == 1, "a row keeps the turn")
	game.choose(5)
	t.check(game.turn() == 0, "an empty point cannot be taken")
	game.choose(9)
	t.check(game.turn() == 1 and game.plate_score(1) == 8, "a tap takes the piece")
	game.undo()
	t.check(game.pos[6] == 1, "undo brings it back")
	game.free()
