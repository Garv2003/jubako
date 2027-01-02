extends SceneTree
## Makes the squares and writes them to squares.txt, one a line:
##   godot --headless --path godot -s games/down_the_hole/generate.gd
## It works for 70 seconds and goes on where the file ends, so delete the file
## and run it until it says 120. Of many random squares it keeps the one whose
## answer is as long as the level asks for.

const Logic := preload("res://games/down_the_hole/logic.gd")

const LEVELS := 120

var _rng := RandomNumberGenerator.new()


## [wide, tall, holes, how many of them are long, how many are two by two, walls,
## free slabs, holes to park, rounds]
func _plan(level: int) -> Array:
	match level:
		1:
			return [5, 5, 1, 0, 0, 0, 15, 0, 1]
		2:
			return [5, 5, 2, 0, 0, 0, 12, 0, 1]
		3:
			return [5, 6, 2, 0, 0, 3, 10, 0, 2]
		4:
			return [5, 6, 2, 1, 0, 3, 11, 0, 2]
		5:
			return [6, 6, 3, 1, 0, 3, 11, 0, 3]
	var ease := level % 5 == 0
	var high := 7 if level < 20 else 8
	var holes := mini(3 + level / 9, 6) - int(ease)
	var parks := 0 if level < 8 else 1 if level < 25 or ease else 2 if level < 60 else 3
	return [6 if level < 32 else 7, high, holes, 1 + int(level > 15), int(level % 3 == 0) + int(level > 50 and level % 4 == 0), 3 + level % 4, 11 + holes, parks, mini(3 + level / 20, 5)]


func _init() -> void:
	var words := PackedStringArray()
	var from := Time.get_ticks_msec()
	if FileAccess.file_exists(Logic.PATH):
		words = Logic.list()
	for level in range(words.size() + 1, LEVELS + 1):
		if Time.get_ticks_msec() - from > 70000:
			break
		_rng.seed = level * 77
		var asked := _plan(level)
		var best := ""
		var about := ""
		var least := INF
		var began := Time.get_ticks_msec()
		while (Time.get_ticks_msec() - began < 1800 or best == "") and least > 0.1:
			var board := _random(asked)
			if board.is_empty():
				continue
			var rounds := Logic.rounds(board)
			var mind := Logic.solve(board, Logic.start(board), 60 if best == "" or asked[7] > 1 else 25)
			if mind.parks < 0 or not _useful(board):
				continue
			var off: float = absf(mind.parks - asked[7]) * 3.0 + absf(rounds - asked[8]) * (1.0 if asked[7] == 0 else 0.3)
			if off < least:
				least = off
				best = Logic.write(board)
				about = "%d/%d" % [mind.parks, rounds]
		print(level, ", holes to park and rounds: ", about, " ", best)
		words.append(best)
		FileAccess.open(Logic.PATH, FileAccess.WRITE).store_string("\n".join(words) + "\n")
	print(words.size(), " squares")
	quit()


## No hole starts with nothing at all to do and no wall fills a whole row.
func _useful(board: Dictionary) -> bool:
	return board.holes.all(func(hole: Array) -> bool: return board.crowd.count(hole[0]) >= 3)


func _random(asked: Array) -> Dictionary:
	var wide: int = asked[0]
	var tall: int = asked[1]
	var board := {"wide": wide, "tall": tall, "walls": PackedByteArray(), "crowd": PackedInt32Array(), "holes": []}
	board.walls.resize(wide * tall)
	board.crowd.resize(wide * tall)
	board.crowd.fill(-1)
	var taken := {}
	var signs := range(6)
	for i in range(5, 0, -1):
		var j := _rng.randi_range(0, i)
		var kept: int = signs[i]
		signs[i] = signs[j]
		signs[j] = kept
	for h: int in asked[2]:
		var size := Vector2i.ONE
		if h < asked[4]:
			size = Vector2i(2, 2)
		elif h < asked[4] + asked[3]:
			size = Vector2i(2, 1) if _rng.randf() < 0.5 else Vector2i(1, 2)
		var at := Vector2i(_rng.randi_range(0, wide - size.x), _rng.randi_range(0, tall - size.y))
		for y in size.y:
			for x in size.x:
				if taken.has(at + Vector2i(x, y)):
					return {}
		for y in size.y:
			for x in size.x:
				taken[at + Vector2i(x, y)] = true
		board.holes.append([signs[h], at, size])
	var left := []
	for y in tall:
		for x in wide:
			if not taken.has(Vector2i(x, y)):
				left.append(Vector2i(x, y))
	for i: int in asked[5]:
		var at: Vector2i = left.pop_at(_rng.randi_range(0, left.size() - 1))
		board.walls[at.y * wide + at.x] = 1
	# Crowds grow from a slab each, until only the free ones are left.
	var people := maxi(left.size() - asked[6], 4 * asked[2])
	var edges := []
	for h: int in asked[2]:
		edges.append([left.pop_at(_rng.randi_range(0, left.size() - 1))])
	var placed := 0
	var tries := 0
	while placed < people and tries < 400:
		tries += 1
		var h := _rng.randi_range(0, asked[2] - 1)
		if edges[h].is_empty():
			if left.is_empty():
				break
			edges[h].append(left.pop_at(_rng.randi_range(0, left.size() - 1)))
		var at: Vector2i = edges[h].pop_at(_rng.randi_range(0, edges[h].size() - 1))
		board.crowd[at.y * wide + at.x] = signs[h]
		placed += 1
		for way: Vector2i in Logic.WAYS:
			if left.has(at + way) and _rng.randf() < 0.75:
				left.erase(at + way)
				edges[h].append(at + way)
	return board
