extends RefCounted

const Rules := preload("res://games/let_me_out/rules.gd")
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
	game.pos = _place(["h....h.", "...h...", ".g.....", "h..k.gh", ".......", "..hg.h.", "......."], 0, 1)
	game.begun = true
	game._announce()
	game.pressed(27)


func run(t: RefCounted) -> void:
	_counts(t)
	_catches(t)
	_ends(t)
	_table(t)


## h hunter, g guard, k king.
func _place(rows: Array, side: int, hunters: int) -> PackedInt64Array:
	var pos := PackedInt64Array([side, -1, hunters, 0, 0, -1, 0, 0, 0])
	for y in 7:
		for x in 7:
			match rows[y][x]:
				"h":
					pos[3] |= 1 << (y * 8 + x)
				"g":
					pos[4] |= 1 << (y * 8 + x)
				"k":
					pos[5] = y * 8 + x
	return pos


func _go(x: int, y: int, to_x: int, to_y: int) -> int:
	return (y * 8 + x) * 64 + to_y * 8 + to_x


## The board as a plain table, to check the bits against.
func _grid(pos: PackedInt64Array) -> Dictionary:
	var grid := {}
	for y in 7:
		for x in 7:
			var at := y * 8 + x
			grid[Vector2i(x, y)] = "h" if (pos[3] >> at) & 1 else "g" if (pos[4] >> at) & 1 else "k" if pos[5] == at else "."
	return grid


func _special(at: Vector2i) -> bool:
	return at == Vector2i(3, 3) or at.x in [0, 6] and at.y in [0, 6]


func _plain_moves(grid: Dictionary, hunting: bool) -> Array:
	var found := []
	for from: Vector2i in grid:
		if grid[from] == "." or (grid[from] == "h") != hunting:
			continue
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var to := from + way
			while grid.get(to, "x") == "." and (grid[from] != "k" or (to - from).length() < 2.5):
				if grid[from] == "k" or not _special(to):
					found.append(_go(from.x, from.y, to.x, to.y))
				to += way
	found.sort()
	return found


func _plain_play(grid: Dictionary, move: int) -> void:
	var from := Vector2i(move >> 6 & 7, move >> 9)
	var to := Vector2i(move & 7, (move & 63) >> 3)
	var who: String = grid[from]
	grid[from] = "."
	grid[to] = who
	var gone := []
	if who == "k":
		return
	for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var near: String = grid.get(to + way, "x")
		if near in ["x", "."] or (near == "h") == (who == "h"):
			continue
		var middle := Vector2i(3, 3)
		if near == "k" and to + way == middle:
			var shut := true
			for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var at := to + way + side
				shut = shut and grid[at] == "h"
			if shut:
				gone.append(to + way)
			continue
		var beyond := to + way * 2
		var other: String = grid.get(beyond, "x")
		if other == "x":
			continue
		if other == who or other == "." and _special(beyond):
			gone.append(to + way)
	for at in gone:
		grid[at] = "."


func _counts(t: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var rules := Rules.new()
	var most := 0
	for number in 25:
		var pos := rules.start(0, number % 2)
		t.check(rules.moves(pos).size() == 40, "forty ways to begin")
		while rules.turn(pos) >= 0:
			var grid := _grid(pos)
			var list := Array(rules.moves(pos))
			list.sort()
			t.check(list == _plain_moves(grid, pos[0] == pos[2]), "legal moves")
			var move: int = list[rng.randi_range(0, list.size() - 1)]
			pos = rules.play(pos, move)
			_plain_play(grid, move)
			var now := _grid(pos)
			if pos[8] == Rules.CAUGHT and pos[1] >= 0:
				t.check("k" not in grid.values(), "the king is caught by hand too")
			else:
				t.check(now == grid, "pieces are caught the same way")
		most = maxi(most, pos[7])
	t.check(most < 700, "matches end")


func _catches(t: RefCounted) -> void:
	var rules := Rules.new()
	var pos := _place([".......", ".......", "h.g.h..", ".......", "......k", ".......", "......."], 0, 0)
	t.check(rules.play(pos, _go(0, 2, 1, 2))[4] == 1 << 18, "one hunter beside it is not enough")
	pos = _place([".......", ".......", ".hg.h..", ".......", "......k", ".......", "......."], 0, 0)
	t.check(rules.play(pos, _go(4, 2, 3, 2))[4] == 0, "a guard between two hunters is caught")
	pos = _place([".......", ".......", ".h.h...", "..g....", "......k", ".......", "......."], 1, 0)
	t.check(rules.play(pos, _go(2, 3, 2, 2))[4] == 1 << 18, "moving in between is safe")
	pos = _place([".g.h...", ".......", ".......", ".......", "......k", ".......", "......."], 0, 0)
	t.check(rules.play(pos, _go(3, 0, 2, 0))[4] == 0, "a corner helps to catch")
	pos = _place([".......", ".......", ".......", ".g.....", "..h....", ".......", "k......"], 0, 0)
	t.check(rules.play(pos, _go(2, 4, 2, 3))[4] != 0, "a free point behind does not")
	pos = _place([".......", ".......", "...g...", "k......", ".......", ".......", "..h...."], 0, 0)
	pos = _place([".......", "..h....", "...g...", "k......", ".......", ".......", "......."], 0, 0)
	t.check(rules.play(pos, _go(2, 1, 3, 1))[4] == 0, "the empty middle helps to catch")
	pos = _place([".......", "..h....", "...g...", "...k...", ".......", ".......", "......."], 0, 0)
	t.check(rules.play(pos, _go(2, 1, 3, 1))[4] != 0, "the middle with the king in it does not")
	pos = _place([".......", ".......", "...h...", "..hk...", "...h.h.", ".......", "......."], 0, 0)
	t.check(rules.play(pos, _go(5, 4, 5, 3))[1] == -1, "three hunters do not catch the king in the middle")
	t.check(rules.play(pos, _go(5, 4, 4, 4))[1] == -1, "nor a slanting one")
	pos = _place([".......", ".......", "...h...", "..hk..h", "...h...", ".......", "......."], 0, 0)
	pos = rules.play(pos, _go(6, 3, 4, 3))
	t.check(pos[1] == 0 and pos[8] == Rules.CAUGHT, "four do")
	pos = rules.play(_place([".k.....", ".......", ".......", ".......", "..h....", ".......", "......."], 0, 0), _go(2, 4, 2, 0))
	t.check(pos[1] == 0, "the king can be caught against a corner")
	pos = rules.play(_place([".......", ".......", "...k...", "......h", ".......", ".......", "...h..."], 0, 0), _go(6, 3, 6, 2))
	t.check(pos[1] == -1, "a hunter far off does nothing")
	pos = rules.play(_place([".......", ".h.....", "...k...", ".......", ".......", ".......", "......."], 0, 0), _go(1, 1, 3, 1))
	t.check(pos[1] == 0, "the empty middle helps to catch the king")
	pos = rules.play(_place([".......", ".......", ".gh.k..", ".......", ".......", ".......", "......."], 1, 0), _go(4, 2, 3, 2))
	t.check(pos[3] != 0 and pos[1] == -1, "the king does not help to catch")
	pos = rules.play(_place([".......", ".h.....", ".......", ".......", ".k...h.", ".h.....", "g......"], 0, 0), _go(1, 1, 1, 3))
	t.check(pos[1] == 0, "elsewhere two hunters catch the king")


func _ends(t: RefCounted) -> void:
	var rules := Rules.new()
	var pos := rules.play(_place(["..k....", ".......", ".......", ".......", "..h....", ".......", "......."], 1, 0), _go(2, 0, 0, 0))
	t.check(pos[1] == 1 and pos[8] == Rules.CORNER, "a corner frees the king")
	pos = _place([".......", ".......", ".....h.", ".k.....", ".......", ".......", "......."], 0, 0)
	var ways := [_go(5, 2, 5, 1), _go(1, 3, 1, 2), _go(5, 1, 5, 2), _go(1, 2, 1, 3)]
	var count := 0
	while pos[1] < 0 and count < 40:
		pos = rules.play(pos, ways[count % 4])
		count += 1
	t.check(pos[1] == 2 and pos[8] == Rules.AGAIN, "a third time the same is a draw")
	pos = _place([".......", ".......", ".....h.", ".k.....", ".......", ".......", "......."], 0, 0)
	pos[6] = Rules.LIMIT - 1
	t.check(rules.play(pos, ways[0])[8] == Rules.QUIET, "a long quiet stretch is a draw")


func _table(t: RefCounted) -> void:
	_match_ends(t, "let_me_out")
	var game: Node = t.open("let_me_out", 2)
	game.pushed()
	t.check(game.pos[2] == 1 and game.turn() == 1, "swapping gives you the king, and the hunters begin")
	game.select(game.PAIR)
	game.choose(8)
	t.check(game.past.is_empty(), "nothing moves before a piece is picked")
	game.pressed(3)
	game.choose(0)
	t.check(game.past.is_empty(), "hunters may not stop on a corner")
	game.choose(1)
	t.check(game.past.size() == 1, "tap a piece, then a square")
	game.undo()
	t.check(game.past.is_empty() and game.turn() == 0, "undo takes it back")
	game.free()
