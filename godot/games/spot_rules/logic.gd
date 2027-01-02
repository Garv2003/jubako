extends RefCounted
## Deals and checks the boards. Cells are numbered row by row in a box of `cols`
## by `rows`; `region` says which outlined area a cell belongs to, or -1. Where a
## domino lies is Vector2i(cell of its first half, way to the other one), with -1
## for the tray.

enum { NONE, SUM, ALIKE, DIFFER, MORE, LESS }

const WAYS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
## The box for so many dominoes, from three to twelve.
const BOX := [[3, 3], [4, 3], [4, 4], [4, 4], [5, 4], [5, 5], [5, 5], [6, 5], [6, 5], [6, 6]]
## From which level on there is one domino more than three.
const MORE_FROM := [3, 5, 9, 15, 23, 33, 45, 59, 75]


static func count_for(level: int) -> int:
	var count := 3
	for from: int in MORE_FROM:
		count += int(level >= from)
	# A breather now and then.
	return count - 1 if level > 10 and level % 5 == 0 else count


## {cols, rows, region, rules, tiles, answer} with the level number as the seed.
static func deal(level: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = level * 7919 + 234
	var count := count_for(level)
	var box := Vector2i(BOX[count - 3][0], BOX[count - 3][1])
	var spots := _lay(rng, box, count)
	while spots.is_empty():
		spots = _lay(rng, box, count)
	# Cut off rows and columns that stayed empty.
	var used := Rect2i(_cell(spots[0][0], box.x), Vector2i.ONE)
	for spot: Vector2i in spots:
		used = used.merge(Rect2i(_cell(spot.x, box.x), Vector2i.ONE)).merge(Rect2i(_cell(spot.x, box.x) + WAYS[spot.y], Vector2i.ONE))
	var answer: Array = []
	for spot: Vector2i in spots:
		var at := _cell(spot.x, box.x) - used.position
		answer.append(Vector2i(at.y * used.size.x + at.x, spot.y))
	var board := {"cols": used.size.x, "rows": used.size.y, "answer": answer}
	board.tiles = _spots(rng, board)
	_rules(rng, board, level)
	return board


static func _cell(cell: int, cols: int) -> Vector2i:
	return Vector2i(cell % cols, cell / cols)


## The cell beside another, or -1 past the edge of the box.
static func beside(cell: int, way: int, cols: int, rows: int) -> int:
	var at: Vector2i = _cell(cell, cols) + WAYS[way]
	return at.y * cols + at.x if at.x >= 0 and at.y >= 0 and at.x < cols and at.y < rows else -1


## Dominoes side by side, rather huddled.
static func _lay(rng: RandomNumberGenerator, box: Vector2i, count: int) -> Array:
	var taken := {}
	var spots: Array = []
	for i in count:
		var best := Vector2i(-1, 0)
		var most := 0
		for go in 60:
			var cell := rng.randi() % (box.x * box.y)
			var way := rng.randi() % 4
			var other := beside(cell, way, box.x, box.y)
			if other < 0 or taken.has(cell) or taken.has(other):
				continue
			var touch := 1 if i == 0 else 0
			for each: int in [cell, other]:
				for side in 4:
					touch += int(taken.has(beside(each, side, box.x, box.y)))
			if touch > most:
				most = touch
				best = Vector2i(cell, way)
			if best.x >= 0 and go > 8:
				break
		if best.x < 0:
			return []
		taken[best.x] = true
		taken[beside(best.x, best.y, box.x, box.y)] = true
		spots.append(best)
	return spots


## Which dominoes these are: all different, and often alike where they touch.
static func _spots(rng: RandomNumberGenerator, board: Dictionary) -> Array:
	var left: Array = []
	for a in 7:
		for b in range(a, 7):
			left.append(Vector2i(a, b))
	var values := {}
	var tiles: Array = []
	for spot: Vector2i in board.answer:
		var other := beside(spot.x, spot.y, board.cols, board.rows)
		var best := Vector2i.ZERO
		var most := -1
		for go in rng.randi_range(1, 7):
			var one: Vector2i = left[rng.randi() % left.size()]
			if rng.randf() < 0.5:
				one = Vector2i(one.y, one.x)
			var same := 0
			for side in 4:
				same += int(values.get(beside(spot.x, side, board.cols, board.rows), -1) == one.x)
				same += int(values.get(beside(other, side, board.cols, board.rows), -1) == one.y)
			if same > most:
				most = same
				best = one
		left.erase(best)
		left.erase(Vector2i(best.y, best.x))
		values[spot.x] = best.x
		values[other] = best.y
		tiles.append(best)
	return tiles


## Cuts the board into areas and finds a rule that each of them keeps.
static func _rules(rng: RandomNumberGenerator, board: Dictionary, level: int) -> void:
	var cols: int = board.cols
	var rows: int = board.rows
	var values := values_of(board, board.answer)
	var region := PackedInt32Array()
	region.resize(cols * rows)
	region.fill(-1)
	var rules: Array = []
	var open: Array = range(values.size()).filter(func(cell: int) -> bool: return values[cell] >= 0)
	var near := func(cell: int) -> Array:
		return range(4).map(func(way: int) -> int: return beside(cell, way, cols, rows)).filter(func(other: int) -> bool: return other in open)
	# Neighbours that are alike first.
	for cell: int in open.duplicate():
		if not cell in open or rng.randf() < (0.15 if level < 3 else 0.32):
			continue
		var group: Array = [cell]
		for each: int in group:
			for other: int in near.call(each):
				if values[other] == values[cell] and not other in group and group.size() < 5:
					group.append(other)
		if group.size() > 1:
			for each: int in group:
				region[each] = rules.size()
				open.erase(each)
			rules.append(Vector2i(ALIKE, 0))
	var free := 0
	while not open.is_empty():
		# The loneliest cell first, so that few stay alone.
		var start: int = open[0]
		for cell: int in open:
			if near.call(cell).size() < near.call(start).size():
				start = cell
		var group: Array = [start]
		var size := rng.randi_range(2, 3 if level < 12 else 4)
		while group.size() < size:
			var on: Array = []
			for each: int in group:
				on.append_array(near.call(each).filter(func(other: int) -> bool: return not other in group))
			if on.is_empty():
				break
			group.append(on[rng.randi() % on.size()])
		var sum := 0
		var kinds := {}
		for each: int in group:
			region[each] = rules.size()
			open.erase(each)
			sum += values[each]
			kinds[values[each]] = true
		var rule := Vector2i(SUM, sum)
		var dice := rng.randf()
		if level >= 3 and group.size() >= 3 and kinds.size() == group.size() and dice < 0.75:
			rule = Vector2i(DIFFER, 0)
		elif level >= 5 and dice < 0.4:
			if rng.randf() < 0.5:
				var over := sum - rng.randi_range(1, 2)
				if over >= 1:
					rule = Vector2i(MORE, over)
			else:
				var under := sum + rng.randi_range(1, 2)
				if under <= group.size() * 6 and under > 1:
					rule = Vector2i(LESS, under)
		elif group.size() == 1 and dice > 0.7 and free < 1 + board.tiles.size() / 5:
			rule = Vector2i(NONE, 0)
			free += 1
		rules.append(rule)
	board.region = region
	board.rules = rules


## What lies on each cell, -1 for nothing.
static func values_of(board: Dictionary, spots: Array) -> PackedInt32Array:
	var values := PackedInt32Array()
	values.resize(board.cols * board.rows)
	values.fill(-1)
	for i in spots.size():
		if spots[i].x >= 0:
			values[spots[i].x] = board.tiles[i].x
			values[beside(spots[i].x, spots[i].y, board.cols, board.rows)] = board.tiles[i].y
	return values


## The cells of every area.
static func areas(board: Dictionary) -> Array:
	var found: Array = board.rules.map(func(_rule: Vector2i) -> PackedInt32Array: return PackedInt32Array())
	for cell: int in board.region.size():
		if board.region[cell] >= 0:
			found[board.region[cell]].append(cell)
	return found


## 1 when an area is full and keeps its rule, -1 when it no longer can, else 0.
static func judge(rule: Vector2i, cells: PackedInt32Array, values: PackedInt32Array) -> int:
	var sum := 0
	var open := 0
	var seen := 0  # one bit for each number of spots
	var twice := false
	for cell in cells:
		var value := values[cell]
		if value < 0:
			open += 1
		else:
			sum += value
			twice = twice or seen >> value & 1 == 1
			seen |= 1 << value
	var bad := false
	match rule.x:
		SUM:
			bad = sum > rule.y or sum + open * 6 < rule.y
		ALIKE:
			bad = seen & (seen - 1) != 0
		DIFFER:
			bad = twice
		MORE:
			bad = sum + open * 6 <= rule.y
		LESS:
			bad = sum >= rule.y
	return -1 if bad else 1 if open == 0 else 0


## Fills the rest of the board, trying at most `most` places.
class Search:
	var found: Array = []  # up to `want` answers
	var tries := 0
	var most := 0
	var want := 1

	var _tiles: Array
	var _rules: Array
	var _region: PackedInt32Array
	var _areas: Array
	var _near: Array[PackedInt32Array] = []  # four for each cell
	var _values: PackedInt32Array
	var _spots: Array
	var _judge: Callable

	func run(board: Dictionary, spots: Array, values: PackedInt32Array, near: Array[PackedInt32Array], cells: Array, judge_by: Callable) -> void:
		_tiles = board.tiles
		_rules = board.rules
		_region = board.region
		_areas = cells
		_near = near
		_values = values
		_spots = spots.duplicate()
		_judge = judge_by
		for r in _rules.size():
			if _judge.call(_rules[r], _areas[r], _values) < 0:
				return
		_go()

	func _go() -> void:
		# The cell with the fewest free neighbours has the least choice.
		var best := -1
		var least := 9
		for cell in _values.size():
			if _region[cell] >= 0 and _values[cell] < 0:
				var free := 0
				for other in _near[cell]:
					free += int(other >= 0 and _region[other] >= 0 and _values[other] < 0)
				if free < least:
					least = free
					best = cell
		if best < 0:
			found.append(_spots.duplicate())
			return
		for way in 4:
			var other := _near[best][way]
			if other < 0 or _region[other] < 0 or _values[other] >= 0:
				continue
			for i in _tiles.size():
				if _spots[i].x >= 0:
					continue
				var tile: Vector2i = _tiles[i]
				for turn in 2 if tile.x != tile.y else 1:
					tries += 1
					if tries > most or found.size() >= want:
						return
					_values[best] = tile.y if turn else tile.x
					_values[other] = tile.x if turn else tile.y
					var a := _region[best]
					var b := _region[other]
					if _judge.call(_rules[a], _areas[a], _values) >= 0 and (a == b or _judge.call(_rules[b], _areas[b], _values) >= 0):
						_spots[i] = Vector2i(other, (way + 2) % 4) if turn else Vector2i(best, way)
						_go()
						_spots[i] = Vector2i(-1, 0)
					_values[best] = -1
					_values[other] = -1


static func search(board: Dictionary, spots: Array, most: int, want := 1) -> Search:
	var near: Array[PackedInt32Array] = []
	for cell: int in board.region.size():
		near.append(PackedInt32Array(range(4).map(func(way: int) -> int: return beside(cell, way, board.cols, board.rows))))
	var found := Search.new()
	found.most = most
	found.want = want
	found.run(board, spots, values_of(board, spots), near, areas(board), judge)
	return found
