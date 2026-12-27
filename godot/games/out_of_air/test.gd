extends RefCounted

const Rules := preload("res://games/out_of_air/rules.gd")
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
	game.pos = _place([".......", "..00.0.", ".011...", "..00.1.", "....11.", "..1..0.", "......."], 0)
	game.begun = true
	game._announce()


func run(t: RefCounted) -> void:
	_counts(t)
	_rules(t)
	_ideas(t)
	_table(t)


func _place(rows: Array, side: int, need := 1) -> PackedInt64Array:
	var pos := PackedInt64Array([side, -1, 0, 0, 0, 0, -1, need, 9, 0])
	for y in 7:
		for x in 7:
			if rows[y][x] != ".":
				pos[2 + int(rows[y][x])] |= 1 << (y * 8 + x)
	return pos


## The stones of a group and whether it has air, found one stone at a time.
func _plain_group(grid: Dictionary, from: Vector2i) -> Array:
	var group := [from]
	var air := false
	for at: Vector2i in group:
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var to := at + way
			if not grid.has(to):
				continue
			if grid[to] < 0:
				air = true
			elif grid[to] == grid[from] and to not in group:
				group.append(to)
	return [group, air]


## Lays a stone on a plain table. Returns what was taken, or null if it is not allowed.
func _plain_play(grid: Dictionary, at: Vector2i, side: int) -> Variant:
	grid[at] = side
	var gone := []
	for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if grid.get(at + way, -1) == 1 - side:
			var found := _plain_group(grid, at + way)
			if not found[1]:
				for stone in found[0]:
					if stone not in gone:
						gone.append(stone)
	for stone in gone:
		grid[stone] = -1
	if gone.is_empty() and not _plain_group(grid, at)[1]:
		return null
	return gone


func _grid(pos: PackedInt64Array) -> Dictionary:
	var grid := {}
	for y in 7:
		for x in 7:
			grid[Vector2i(x, y)] = 0 if (pos[2] >> (y * 8 + x)) & 1 else 1 if (pos[3] >> (y * 8 + x)) & 1 else -1
	return grid


func _counts(t: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var rules := Rules.new()
	var whys := {}
	for number in 8:
		var pos := rules.start(3, number % 2)
		pos[7] = 3 if number % 3 else 9
		var seen := {}
		while rules.turn(pos) >= 0:
			var legal := []
			var side := pos[0]
			var grid := _grid(pos)
			for at: Vector2i in grid:
				if grid[at] >= 0:
					continue
				var trial := grid.duplicate()
				if _plain_play(trial, at, side) == null:
					continue
				# Not back to how it was before the rival's move.
				if seen.get(pos[8] - 1, {}) == trial:
					continue
				legal.append(Rules.HAND + at.y * 8 + at.x)
			seen[pos[8]] = grid.duplicate()
			legal.sort()
			var list := Array(rules.moves(pos))
			t.check(list == legal, "legal points")
			var move: int = list[rng.randi_range(0, list.size() - 1)]
			if rng.randf() < 0.4:
				move = rules.ideas(pos)[0]
				t.check(move in list, "ideas are legal")
			var gone: Array = _plain_play(grid, Vector2i(move & 7, (move & 63) >> 3), side)
			var next := rules.play(pos, move)
			t.check(_grid(next) == grid, "the same stones go")
			t.check(next[4 + side] - pos[4 + side] == gone.size(), "and are counted")
			pos = next
		whys[pos[9]] = true
		t.check(pos[8] < 120, "matches end")
	t.check(whys.has(Rules.TAKEN), "matches end with a take")


func _rules(t: RefCounted) -> void:
	var rules := Rules.new()
	var pos := _place(["10.....", "0......", ".......", ".......", ".......", ".......", "......."], 1)
	t.check(rules.play(pos, Rules.HAND + 30)[1] == -1, "nothing is taken from afar")
	pos = _place([".0.....", "0......", ".......", ".......", ".......", ".......", "......."], 1)
	t.check(Rules.HAND not in rules.moves(pos), "no stone where there is no air")
	pos = _place([".01....", "01.....", "1......", ".......", ".......", ".......", "......."], 1, 3)
	t.check(Rules.HAND in rules.moves(pos), "unless it takes something")
	pos = rules.play(pos, Rules.HAND)
	t.check(pos[5] == 2 and pos[1] == -1, "two taken of three")
	# One for one, and not straight back.
	pos = _place([".......", "..01...", ".0.01..", "..01...", ".......", ".......", "......."], 1, 3)
	pos = rules.play(pos, Rules.HAND + 2 * 8 + 2)
	t.check(pos[5] == 1 and pos[6] == 2 * 8 + 3, "a point is closed for one move")
	t.check(Rules.HAND + 19 not in rules.moves(pos), "so nobody takes straight back")
	pos = rules.play(rules.play(pos, Rules.HAND), Rules.HAND + 6)
	t.check(Rules.HAND + 19 in rules.moves(pos), "later it is open again")
	pos = rules.play(_place(["10.....", ".......", ".......", ".......", ".......", ".......", "......."], 0), Rules.HAND + 8)
	t.check(pos[1] == 0 and pos[9] == Rules.TAKEN, "the first take wins")


func _ideas(t: RefCounted) -> void:
	var rules := Rules.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for level in 3:
		var pos := _place([".......", "...0...", "..01...", "...0...", ".......", ".......", "......."], 0)
		_mind.begin(rules, pos, {"depth": 1 + level, "nodes": 900, "slip": 0.0, "spread": 0}, rng)
		_mind.run(1000000)
		t.check(_mind.choice() == Rules.HAND + 20, "takes when it can")
		pos[0] = 1
		_mind.begin(rules, pos, {"depth": 1 + level, "nodes": 900, "slip": 0.0, "spread": 0}, rng)
		_mind.run(1000000)
		t.check(_mind.choice() == Rules.HAND + 20, "runs when it must")


func _table(t: RefCounted) -> void:
	_match_ends(t, "out_of_air")
	var game: Node = t.open("out_of_air", 2)
	game.select(game.PAIR)
	t.check(game.pos[7] == 1, "one take wins at first")
	game.pushed()
	t.check(game.pos[7] == 3, "two people may play to three")
	game.pushed()
	for at in [1, 0, 30]:
		game.choose(at)
	t.check(game.turn() == 1 and 8 in game.dangers(), "marks the last breath")
	game.choose(44)
	t.check(game.victims(Rules.HAND + 8) == PackedInt32Array([0]), "shows what a stone would take")
	game.choose(8)
	t.check(game.over and game.rules.result(game.pos) == 0, "the first take wins")
	game.free()
