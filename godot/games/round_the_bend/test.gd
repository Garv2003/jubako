extends RefCounted

const Rules := preload("res://games/round_the_bend/rules.gd")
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
	var pos: PackedInt64Array = _place(["1.1.11", "..1..1", ".1....", "......", ".0..0.", "00.0.0"], 0)
	game.pos = pos
	game.begun = true
	game._announce()
	for from in game._legal:
		if game.owner_at(game._legal[from][0]) >= 0:
			game.pressed(from)
			break


func run(t: RefCounted) -> void:
	_counts(t)
	_rules(t)
	_table(t)


func _place(rows: Array, side: int) -> PackedInt64Array:
	var pos := PackedInt64Array([side, -1, 0, 0, 0, 0, 0])
	for y in 6:
		for x in 6:
			if rows[y][x] != ".":
				pos[2 + int(rows[y][x])] |= 1 << (y * 6 + x)
	return pos


## Runs a piece square by square. A loop leads from the end of a line to the
## line as far from the same corner, and on into the board.
func _plain_takes(pos: PackedInt64Array, from: Vector2i) -> Array:
	var own := pos[2 + pos[0]]
	var foe := pos[3 - pos[0]]
	var found := []
	for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var at := from
		var go := way
		var loops := 0
		for i in 60:
			var to := at + go
			if not Rect2i(0, 0, 6, 6).has_point(to):
				var line := at.y if go.x != 0 else at.x
				if line in [0, 5]:
					break
				# Which corner is nearer decides where the loop comes back in.
				var low := line < 3
				var deep := line if low else 5 - line
				var past_end := (go.x + go.y) > 0
				if go.x != 0:
					to = Vector2i(5 - deep if past_end else deep, 0 if low else 5)
					go = Vector2i(0, 1 if low else -1)
				else:
					to = Vector2i(0 if low else 5, 5 - deep if past_end else deep)
					go = Vector2i(1 if low else -1, 0)
				loops += 1
			at = to
			var bit := 1 << (at.y * 6 + at.x)
			if at == from:
				if go == way:
					break
				continue
			if own & bit:
				break
			if foe & bit:
				if loops > 0:
					var move := (from.y * 6 + from.x) * 64 + at.y * 6 + at.x
					if move not in found:
						found.append(move)
				break
	return found


func _counts(t: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var rules := Rules.new()
	var takes := 0
	for number in 5:
		var pos := rules.start(0, number % 2)
		while rules.turn(pos) >= 0:
			var legal := []
			for y in 6:
				for x in 6:
					if not (pos[2 + pos[0]] >> (y * 6 + x)) & 1:
						continue
					legal.append_array(_plain_takes(pos, Vector2i(x, y)))
					for i in 9:
						var to := Vector2i(x + i % 3 - 1, y + i / 3 - 1)
						if Rect2i(0, 0, 6, 6).has_point(to) and not (pos[2] | pos[3]) >> (to.y * 6 + to.x) & 1:
							legal.append((y * 6 + x) * 64 + to.y * 6 + to.x)
			legal.sort()
			var list := Array(rules.moves(pos))
			list.sort()
			t.check(list == legal, "legal steps and takes")
			var all := rules.moves(pos)
			var move: int = all[0] if rng.randf() < 0.3 else all[rng.randi_range(0, all.size() - 1)]
			var before := Rules.count(pos[2] | pos[3])
			pos = rules.play(pos, move)
			takes += before - Rules.count(pos[2] | pos[3])
		t.check(pos[5] < 1400, "matches end")
	t.check(takes > 25, "takes came up, %d" % takes)


func _rules(t: RefCounted) -> void:
	var rules := Rules.new()
	t.check(rules.moves(rules.start(0, 0)).size() == 16, "sixteen first steps")
	# Up the second line, round the small loop and along the second row.
	var pos := _place(["......", "...1..", "......", "......", ".0....", "......"], 0)
	t.check((1 * 6 + 3) in _taken_from(rules, pos, 25), "round a small loop")
	pos = _place(["......", "...1..", "......", ".1....", "000...", ".0...."], 0)
	t.check(19 not in _taken_from(rules, pos, 25), "never straight ahead without a loop")
	pos = _place(["0....1", "......", "......", "......", "......", "......"], 0)
	t.check(_taken_from(rules, pos, 0).is_empty(), "the outer lines have no loop")
	pos = _place([".1....", ".1...1", "......", ".0....", "000...", ".0...."], 0)
	t.check(_taken_from(rules, pos, 25).is_empty(), "own pieces stand in the way")
	# A lone piece may cross its own starting point.
	pos = _place(["......", ".0....", ".1....", "......", "......", "......"], 0)
	t.check(13 in _taken_from(rules, pos, 7), "over the point it started from")
	pos = rules.play(_place(["......", "...1..", "......", "......", ".0....", "......"], 0), 25 * 64 + 9)
	t.check(pos[1] == 0 and pos[6] == Rules.GONE, "taking the last one wins")
	pos = _place(["......", "......", "..0...", "......", "......", "1....."], 0)
	pos[2] |= 1
	pos[4] = Rules.LIMIT - 1
	pos = rules.play(pos, 0 * 64 + 1)
	t.check(pos[1] == 0 and pos[6] == Rules.QUIET, "after a quiet stretch the most pieces win")
	pos = _place(["0.....", "......", "......", "......", "......", "1....."], 0)
	var ways := [0 * 64 + 1, 30 * 64 + 31, 1 * 64 + 0, 31 * 64 + 30]
	var count := 0
	while pos[1] < 0 and count < 40:
		pos = rules.play(pos, ways[count % 4])
		count += 1
	t.check(pos[1] == 2 and pos[6] == Rules.AGAIN, "one each, and the same again, is a draw")


func _taken_from(rules: Rules, pos: PackedInt64Array, from: int) -> Array:
	var found := []
	for move in rules.moves(pos):
		if move >> 6 == from and (pos[3 - pos[0]] >> (move & 63)) & 1:
			found.append(move & 63)
	return found


func _table(t: RefCounted) -> void:
	_match_ends(t, "round_the_bend")
	var game: Node = t.open("round_the_bend", 2)
	game.select(game.PAIR)
	game.pos = _place(["......", "...1..", "......", "......", ".0....", ".....1"], 0)
	game._announce()
	var line: PackedVector2Array = game.route(game.pos, 25 * 64 + 9)
	t.check(line[0] == game.spots[25] and line[-1] == game.spots[9], "the way drawn joins the two pieces")
	for i in range(1, line.size()):
		t.check(line[i].distance_to(line[i - 1]) < 1.01, "without a gap")
	game.pressed(25)
	game.choose(9)
	t.check(game.plate_score(1) == 1 and game.turn() == 1, "a tap takes the piece")
	game.free()
