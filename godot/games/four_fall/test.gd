extends RefCounted

const Rules := preload("res://games/four_fall/rules.gd")
const Duel := preload("res://shared/board_duel.gd")
const Save := preload("res://shared/save.gd")
const Mind := preload("res://shared/board_duel.gd").Rival

var _wait := 0
var _mind := Mind.new()


func step(game: Node) -> void:
	_wait += 1
	if _wait >= 45 and game.can_act() and not game.busy():
		_wait = 0
		_mind.begin(game.rules, game.pos, {"depth": 3, "nodes": 1500, "slip": 0.0, "spread": 3}, game.rng)
		_mind.run(1000000)
		game.choose(_mind.choice())
	game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	_rules(t)
	_pushes(t)
	_tactics(t)
	_table(t)
	_levels(t)
	_old_results(t)


## Is there a line of four? Counted square by square.
func _slow_four(bits: int) -> bool:
	for x in 7:
		for y in 6:
			for way in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
				var run := 0
				for i in 4:
					var at: Vector2i = Vector2i(x, y) + way * i
					if Rect2i(0, 0, 7, 6).has_point(at) and (bits >> (at.x * 7 + at.y)) & 1:
						run += 1
				if run == 4:
					return true
	return false


## The same move on a plain list of columns.
func _slow_play(columns: Array, side: int, move: int) -> void:
	if move < 7:
		columns[move].append(side)
	else:
		columns[move - 7].pop_front()


func _bits(columns: Array, side: int) -> int:
	var bits := 0
	for x in 7:
		for y in columns[x].size():
			if columns[x][y] == side:
				bits |= 1 << (x * 7 + y)
	return bits


func _rules(t: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var rules := Rules.new()
	for number in 60:
		var pos := rules.start(0, number % 2)
		var columns := [[], [], [], [], [], [], []]
		while rules.turn(pos) >= 0:
			var side := rules.turn(pos)
			var legal := []
			for x in 7:
				if columns[x].size() < 6:
					legal.append(x)
				if not columns[x].is_empty() and columns[x][0] == side:
					legal.append(x + 7)
			var list := Array(rules.moves(pos))
			list.sort()
			legal.sort()
			t.check(list == legal, "legal drops and pushes")
			var move: int = legal[rng.randi_range(0, legal.size() - 1)]
			pos = rules.play(pos, move)
			_slow_play(columns, side, move)
			t.check(pos[0] == _bits(columns, 0) and pos[1] == _bits(columns, 1), "discs land and fall")
			var mine := _slow_four(pos[side])
			var theirs := _slow_four(pos[1 - side])
			if mine or theirs:
				t.check(pos[4] == (side if mine else 1 - side), "a line ends the match")
				t.check(_slow_four(Rules.line(pos[pos[4]])), "the line can be shown")
			elif pos[4] >= 0:
				t.check(pos[4] == 2, "no line means a draw")


## Columns written from the bottom up: "0110" is a stack of four.
func _stack(rows: Array, side: int) -> PackedInt64Array:
	var columns := []
	for text in rows:
		var column := []
		for letter in text:
			column.append(int(letter))
		columns.append(column)
	return PackedInt64Array([_bits(columns, 0), _bits(columns, 1), side, 20, -1])


func _pushes(t: RefCounted) -> void:
	var rules := Rules.new()
	# Pushing the 0 out of the third column drops a 0 into the row.
	var pos := _stack(["0", "0", "10", "0", "", "", ""], 1)
	t.check(rules.play(pos, 9)[4] == 0, "pushing can hand the other side a line")
	pos = _stack(["01", "01", "01", "01", "", "", ""], 1)
	pos = _stack(["10", "110", "110", "010", "00", "", ""], 0)
	t.check(rules.play(pos, 11)[4] == -1, "an ordinary push goes on")
	# One push that makes a line for both goes to the one who pushed.
	pos = _stack(["100", "010", "010", "010", "", "", ""], 1)
	t.check(rules.play(pos, 7)[4] == 0, "a line of the other side counts")
	pos = _stack(["101", "10", "10", "10", "1", "", ""], 1)
	pos = _stack(["1", "1", "1", "01", "", "", ""], 0)
	t.check(rules.play(pos, 10)[4] == 1, "a push that lines up only theirs loses")
	pos = _stack(["10", "10", "10", "010", "", "", ""], 0)
	t.check(rules.play(pos, 10)[4] == 0, "a push that lines up both wins for the pusher")
	# A full board where the next side owns nothing at the bottom is a draw.
	pos = _stack(["010101", "010101", "001010", "010101", "010101", "001010", "01010"], 1)
	if not Rules.four(pos[0]) and not Rules.four(pos[1]):
		var full := rules.play(pos, 6)
		t.check(full[4] >= 0 or not rules.moves(full).is_empty(), "a full board never sticks")
	pos = _stack(["0", "1", "", "", "", "", ""], 0)
	pos[3] = Rules.LIMIT - 1
	t.check(rules.play(pos, 3)[4] == 2, "very long matches are drawn")


## Medium and hard take every win in one and block every threat they can.
func _tactics(t: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var rules := Rules.new()
	var careful := {"depth": 3, "nodes": 4000, "slip": 0.0, "spread": 4}
	var wins := 0
	var blocks := 0
	for number in 30:
		var pos := rules.start(0, 0)
		while rules.turn(pos) >= 0:
			var side := rules.turn(pos)
			var list := rules.moves(pos)
			var winning := false
			var safe := 0
			for move in list:
				var next := rules.play(pos, move)
				winning = winning or next[4] == side
				if next[4] < 0:
					var hit := false
					for reply in rules.moves(next):
						hit = hit or rules.play(next, reply)[4] == 1 - side
					safe += int(not hit)
			if winning or (safe > 0 and safe < list.size()):
				_mind.begin(rules, pos, careful, rng)
				_mind.run(10000000)
				var next := rules.play(pos, _mind.choice())
				if winning:
					wins += 1
					t.check(next[4] == side, "takes a win in one")
				else:
					blocks += 1
					for reply in rules.moves(next):
						t.check(rules.play(next, reply)[4] != 1 - side, "blocks a threat")
			pos = rules.play(pos, list[rng.randi_range(0, list.size() - 1)])
	t.check(wins > 20 and blocks > 20, "wins and threats came up, %d and %d" % [wins, blocks])


func _table(t: RefCounted) -> void:
	var game: Node = t.play("four_fall", 3, 200.0)
	t.check(game.hud.is_open(), "a match against the computer ends")
	game.free()
	game = t.open("four_fall", 2)
	game.select(game.PAIR)
	for move in [3, 0, 3, 0, 3, 0]:
		game.choose(move)
	game.choose(8)
	t.check(game.turn() == 0 and game.past.size() == 6, "only your own disc can be pushed out")
	game.choose(3)
	t.check(game.over and game.rules.result(game.pos) == 0, "four in a column wins")
	for frame in 200:
		game.advance(t.DT)
	t.check(game.hud.is_open() and game.wins == [1, 0], "the match ends and is counted")
	game.restart()
	t.check(game.turn() == 1, "the other side starts the next one")
	game.free()


## What every board game shares: how a level looks ahead and overlooks moves.
func _levels(t: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var deep := 0
	for turn in 1000:
		var depth: int = Mind.sized({"far": 2.3, "nodes": 9}, rng).depth
		t.check(depth in [2, 3], "looks two or three moves ahead")
		deep += int(depth == 3)
	t.check(deep > 250 and deep < 350, "three in three turns of ten, %d of 1000" % deep)
	var seen := 0
	for turn in 1000:
		var some := Mind.noticed(PackedInt32Array([1, 2]), PackedInt32Array([1, 2, 3, 4]), 0.5, rng)
		t.check(not some.is_empty(), "always has a move")
		seen += int(some.has(1))
	t.check(seen > 580 and seen < 700, "looks again if it saw nothing, so sees a move 5 times in 8, saw it %d of 1000 times" % seen)
	t.check(Mind.noticed(PackedInt32Array([7]), PackedInt32Array([7]), 1.0, rng) == PackedInt32Array([7]), "plays the only move, noticed or not")
	for id: String in Duel.HAD_THREE:
		var rules: RefCounted = load("res://games/%s/rules.gd" % id).new()
		for starter in 2:
			rules.start(0, starter)
			t.check(rules.LEVELS.size() == Duel.TOP + 1, "%s has five levels" % id)
			t.check(rules.start(Duel.PAIR, starter).size() > 0, "%s can be dealt for two" % id)


## Easy, Medium and Hard became five levels. Whoever had beaten Hard has beaten
## all five, everyone keeps at least what they had, and it happens only once.
func _old_results(t: RefCounted) -> void:
	var file := ConfigFile.new()
	file.set_value("best", "chess", 3)
	file.set_value("best", "four_fall", 1)
	file.set_value("best", "flip_side", 2)
	file.set_value("best", "stack", 3)
	file.set_value("other", "kept", true)
	file.save(Save.path)
	var game: Node = t.open("four_fall", 1)
	t.check(Save.best("chess") == 5, "Hard is the best level still")
	t.check(Save.best("four_fall") == 2 and Save.best("flip_side") == 2, "nobody loses a level")
	t.check(Save.best("stack") == 3 and Save.best("seedlings") == 0, "other games are left alone")
	t.check(game.strength == 2, "the next level is offered")
	game.free()
	game = t.open("chess", 1)
	t.check(game.strength == Duel.TOP and Save.best("chess") == 5, "a second time changes nothing")
	t.check(game.hud.title.text.ends_with("level 5 of 5"), "and the best rival waits")
	game.free()
	file = ConfigFile.new()
	file.load(Save.path)
	t.check(file.get_value("other", "kept", false), "the rest of the file stays")

	# Somebody new who beats level 1 and then 3 is not taken for an old player.
	DirAccess.remove_absolute(Save.path)
	game = t.open("four_fall", 1)
	t.check(not FileAccess.file_exists(Save.path), "looking at a game stores nothing")
	for level in [0, 2]:
		game.select(level)
		game.pos[4] = 0
		game._finish()
		game.hud._close_panel(false)
	game.free()
	t.open("four_fall", 1).free()
	t.check(Save.best("four_fall") == 3, "level 3 stays level 3")
	DirAccess.remove_absolute(Save.path)
