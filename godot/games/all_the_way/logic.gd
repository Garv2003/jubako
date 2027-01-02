extends RefCounted
## Makes and checks the boards: one path over every cell, from 1 to the last
## number, through the numbers in order. A board is a line of text:
##   side  first cell  steps of the path (URDL)  where on the path the numbers are  walls
## such as "4 0 RRRD... 0,5,15 3-7,8-9" ("-" for no walls).

const LETTERS := "URDL"


## {side, path, numbers, walls}: `numbers` has one place for each cell, 0 for
## none, and `walls` holds pairs of cells, the lower one first.
static func read(text: String) -> Dictionary:
	var bits := text.split(" ")
	var side := int(bits[0])
	var path: Array[int] = [int(bits[1])]
	for letter in bits[2]:
		path.append(path[-1] + [-side, 1, side, -1][LETTERS.find(letter)])
	var numbers := PackedInt32Array()
	numbers.resize(side * side)
	var count := 0
	for at in bits[3].split(","):
		count += 1
		numbers[path[int(at)]] = count
	var walls: Array[Vector2i] = []
	if bits[4] != "-":
		for pair in bits[4].split(","):
			walls.append(Vector2i(int(pair.get_slice("-", 0)), int(pair.get_slice("-", 1))))
	return {"side": side, "path": path, "numbers": numbers, "walls": walls}


static func write(board: Dictionary) -> String:
	var side: int = board.side
	var path: Array[int] = board.path
	var steps := ""
	var places := PackedStringArray()
	for i in path.size():
		if i > 0:
			steps += LETTERS[[-side, 1, side, -1].find(path[i] - path[i - 1])]
		if board.numbers[path[i]] > 0:
			places.append(str(i))
	var walls := PackedStringArray()
	for wall: Vector2i in board.walls:
		walls.append("%d-%d" % [wall.x, wall.y])
	return "%d %d %s %s %s" % [side, path[0], steps, ",".join(places), ",".join(walls) if walls.size() else "-"]


static func pair(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


## The cells each cell leads to.
static func links(side: int, walls: Array) -> Array[PackedInt32Array]:
	var found: Array[PackedInt32Array] = []
	for cell in side * side:
		var near := PackedInt32Array()
		if cell >= side and not Vector2i(cell - side, cell) in walls:
			near.append(cell - side)
		if cell % side < side - 1 and not Vector2i(cell, cell + 1) in walls:
			near.append(cell + 1)
		if cell < side * side - side and not Vector2i(cell, cell + side) in walls:
			near.append(cell + side)
		if cell % side > 0 and not Vector2i(cell - 1, cell) in walls:
			near.append(cell - 1)
		found.append(near)
	return found


## Whether `path` keeps all rules and fills the board.
static func solved(numbers: PackedInt32Array, near: Array[PackedInt32Array], path: Array) -> bool:
	var seen := {}
	var next := 1
	for i in path.size():
		var cell: int = path[i]
		if seen.has(cell) or i > 0 and not cell in near[path[i - 1]]:
			return false
		seen[cell] = true
		if numbers[cell] > 0:
			if numbers[cell] != next:
				return false
			next += 1
		elif i == 0 or i == path.size() - 1:
			return false
	return path.size() == numbers.size()


## Looks for paths until it has two, or has made `most` steps.
class Search:
	var paths: Array = []
	var steps := 0
	var most := 0

	var _numbers: PackedInt32Array
	var _near: Array[PackedInt32Array]
	var _last := 0
	var _count := 0
	var _side := 0
	var _used := PackedByteArray()
	var _path: Array[int] = []
	var _right := 0  # cells open to the right, as bits
	var _down := 0
	var _left := 0
	var _up := 0
	var _low := 0
	var _free := 0

	func run(side: int, numbers: PackedInt32Array, near: Array[PackedInt32Array], limit: int) -> void:
		most = limit
		_side = side
		_numbers = numbers
		_near = near
		_count = numbers.size()
		_used.resize(_count)
		for cell in _count:
			_last = maxi(_last, numbers[cell])
			_free |= 1 << cell
			for other in near[cell]:
				if other == cell + 1:
					_right |= 1 << cell
				elif other == cell - 1:
					_left |= 1 << cell
				elif other > cell:
					_down |= 1 << cell
				else:
					_up |= 1 << cell
		_low = (1 << (_count - side)) - 1
		_go(numbers.find(1), 2)

	## True when the whole search was made.
	func whole() -> bool:
		return steps <= most

	func _go(cell: int, next: int) -> void:
		steps += 1
		if steps > most or paths.size() > 1:
			return
		_used[cell] = 1
		_free ^= 1 << cell
		_path.append(cell)
		if _path.size() == _count:
			paths.append(_path.duplicate())
		elif _open(cell):
			for to in _near[cell]:
				if _used[to]:
					continue
				var number := _numbers[to]
				if number == 0:
					_go(to, next)
				elif number == next and (number < _last or _path.size() == _count - 1):
					_go(to, next + 1)
		_path.pop_back()
		_free ^= 1 << cell
		_used[cell] = 0

	## No cell may be cut off, and only the last may have a single way in.
	func _open(head: int) -> bool:
		if _path.size() > 1:
			for cell in _near[_path[-2]]:
				if _used[cell] == 0 and _numbers[cell] != _last:
					var ways := 0
					for other in _near[cell]:
						if _used[other] == 0 or other == head:
							ways += 1
					if ways < 2:
						return false
		var flood := 1 << head
		var all := _free | flood
		while true:
			var more := flood | (flood & _right) << 1 | (flood & _left) >> 1 | (flood & _down) << _side | ((flood & _up) >> _side) & _low
			more &= all
			if more == flood:
				break
			flood = more
		return flood == all


static func search(board: Dictionary, most := 20000) -> Search:
	var found := Search.new()
	found.run(board.side, board.numbers, links(board.side, board.walls), most)
	return found


## A random path over every cell.
static func walk(rng: RandomNumberGenerator, side: int) -> Array[int]:
	var path: Array[int] = []
	for y in side:
		for x in side:
			path.append(y * side + (x if y % 2 == 0 else side - 1 - x))
	var near := links(side, [])
	for i in side * side * 6:
		if rng.randf() < 0.5:
			path.reverse()
		var at := path.find(near[path[-1]][rng.randi() % near[path[-1]].size()])
		if at < path.size() - 2:
			var tail := path.slice(at + 1)
			tail.reverse()
			path = path.slice(0, at + 1)
			path.append_array(tail)
	return path


## A board with one answer, about `many` numbers and `fences` walls. {} when it
## did not work out.
static func make(rng: RandomNumberGenerator, side: int, many: int, fences: int, most := 20000) -> Dictionary:
	var path := walk(rng, side)
	var count := side * side
	var loose: Array[Vector2i] = []  # where a wall may stand
	var near := links(side, [])
	for cell in count:
		for other in near[cell]:
			if other > cell and absi(path.find(cell) - path.find(other)) > 1:
				loose.append(Vector2i(cell, other))
	var places := {0: true, count - 1: true}
	for i in range(1, many - 1):
		places[clampi(roundi((i + rng.randf_range(-0.35, 0.35)) * (count - 1.0) / (many - 1.0)), 2, count - 3)] = true
	var walls: Array[Vector2i] = []
	for i in fences:
		walls.append(loose.pop_at(rng.randi() % loose.size()))
	var board := {}
	for go in 40:
		board = _board(side, path, places, walls)
		var found := search(board, most)
		if not found.whole() and found.paths.size() < 2:
			return {}
		if found.paths.size() == 1:
			break
		if go == 39 or places.size() > many + 3 or walls.size() > fences + 3:
			return {}
		# Something that only the other answer breaks.
		var other: Array = found.paths[0] if found.paths[0] != path else found.paths[1]
		var breaks := loose.filter(func(wall: Vector2i) -> bool: return absi(other.find(wall.x) - other.find(wall.y)) == 1)
		if fences > 0 and breaks.size() and rng.randf() < 0.6:
			var wall: Vector2i = breaks[rng.randi() % breaks.size()]
			walls.append(wall)
			loose.erase(wall)
		else:
			var from := 0
			while path[from] == other[from]:
				from += 1
			places[clampi(from + rng.randi_range(0, 2), 2, count - 3)] = true
	# What is not needed goes.
	var spare := places.keys().filter(func(at: int) -> bool: return at > 0 and at < count - 1)
	for i in range(spare.size() - 1, -1, -1):
		if places.size() <= many:
			break
		var at: int = spare.pop_at(rng.randi() % spare.size())
		places.erase(at)
		var less := _board(side, path, places, walls)
		var found := search(less, most)
		if found.whole() and found.paths.size() == 1:
			board = less
		else:
			places[at] = true
	return board


static func _board(side: int, path: Array[int], places: Dictionary, walls: Array[Vector2i]) -> Dictionary:
	var numbers := PackedInt32Array()
	numbers.resize(side * side)
	var at := places.keys()
	at.sort()
	for i in at.size():
		numbers[path[at[i]]] = i + 1
	return {"side": side, "path": path, "numbers": numbers, "walls": walls.duplicate()}
