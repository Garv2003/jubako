extends RefCounted
## One dark room: cells with thin walls between them, more than one way round,
## and sleepers that never lie on the only way to the door.

const WAYS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var size := Vector2i(4, 5)
var start := Vector2i.ZERO
var door := Vector2i.ZERO
var gem := Vector2i(-1, -1)
var homes: Array[Vector2i] = []
var ways := PackedByteArray()  # per cell, a bit for each open way
var ends := PackedVector2Array()  # two ends for each wall, in cells

var _wall := {}  # cell * 4 + way -> number of the wall


static func size_of(room: int) -> Vector2i:
	return Vector2i(mini(4 + room / 3, 8), mini(5 + room * 2 / 5, 11))


static func sleepers(room: int) -> int:
	return 0 if room < 2 else mini(1 + (room - 2) / 2, 8)


func _init(room: int, rng: RandomNumberGenerator, from_top: bool, column: float) -> void:
	size = size_of(room)
	ways.resize(size.x * size.y)
	start = Vector2i(clampi(int(column * size.x), 0, size.x - 1), 0 if from_top else size.y - 1)
	_carve(rng)
	_open(rng)
	_place(rng, room)
	_build()


func index(cell: Vector2i) -> int:
	return cell.y * size.x + cell.x


func inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


func is_open(cell: Vector2i, way: int) -> bool:
	return ways[cell.y * size.x + cell.x] >> way & 1 == 1


func wall_at(cell: Vector2i, way: int) -> int:
	return _wall.get(index(cell) * 4 + way, -1)


## Steps from every cell to `goal`, 999 where there is no way. `shut` holds
## cells nobody may enter.
func steps_to(goal: Vector2i, shut: Array[Vector2i] = []) -> PackedInt32Array:
	var far := PackedInt32Array()
	far.resize(ways.size())
	far.fill(999)
	for cell in shut:
		far[index(cell)] = -1
	var first := index(goal)
	far[first] = 0
	var off := PackedInt32Array([1, size.x, -1, -size.x])
	var queue := PackedInt32Array([first])
	var at := 0
	while at < queue.size():
		var here := queue[at]
		at += 1
		var open := ways[here]
		var next := far[here] + 1
		for way in 4:
			if open >> way & 1:
				var to := here + off[way]
				if far[to] == 999:
					far[to] = next
					queue.append(to)
	for cell in shut:
		far[index(cell)] = 999
	return far


func _link(cell: Vector2i, way: int) -> void:
	ways[index(cell)] |= 1 << way
	ways[index(cell + WAYS[way])] |= 1 << (way + 2) % 4


func _carve(rng: RandomNumberGenerator) -> void:
	var seen := {start: true}
	var path: Array[Vector2i] = [start]
	while not path.is_empty():
		var here: Vector2i = path[-1]
		var free := range(4).filter(func(way: int) -> bool: return inside(here + WAYS[way]) and not seen.has(here + WAYS[way]))
		if free.is_empty():
			path.pop_back()
			continue
		var way: int = free[rng.randi_range(0, free.size() - 1)]
		_link(here, way)
		seen[here + WAYS[way]] = true
		path.append(here + WAYS[way])


## Dead ends get a second way out, most of them, and so do some other cells.
func _open(rng: RandomNumberGenerator) -> void:
	for y in size.y:
		for x in size.x:
			var cell := Vector2i(x, y)
			var many := 0
			for way in 4:
				many += int(is_open(cell, way))
			if many == 1 and rng.randf() < 0.75 or rng.randf() < 0.08:
				var shut := range(4).filter(func(way: int) -> bool: return inside(cell + WAYS[way]) and not is_open(cell, way))
				if not shut.is_empty():
					_link(cell, shut[rng.randi_range(0, shut.size() - 1)])


func _place(rng: RandomNumberGenerator, room: int) -> void:
	var far := steps_to(start)
	# The door is on the far side, in one of the cells that take longest.
	var row := size.y - 1 if start.y == 0 else 0
	door = Vector2i(0, row)
	for x in size.x:
		if far[row * size.x + x] + rng.randf() > far[index(door)]:
			door = Vector2i(x, row)
	var cells: Array[Vector2i] = []
	for i in ways.size():
		var cell := Vector2i(i % size.x, i / size.x)
		if cell != door and far[i] >= 3:
			cells.append(cell)
	for i in range(cells.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var kept := cells[i]
		cells[i] = cells[other]
		cells[other] = kept
	if room >= 3:
		gem = cells.pop_back()
	for cell in cells.slice(0, sleepers(room) * 3):
		if homes.size() >= sleepers(room):
			break
		homes.append(cell)
		var free := steps_to(door, homes)
		if free[index(start)] == 999 or gem.x >= 0 and free[index(gem)] == 999:
			homes.pop_back()


func _build() -> void:
	for y in size.y:
		for x in size.x:
			for way in 4:
				var cell := Vector2i(x, y)
				if is_open(cell, way) or _wall.has(index(cell) * 4 + way):
					continue
				var number := ends.size() / 2
				_wall[index(cell) * 4 + way] = number
				var beside: Vector2i = cell + WAYS[way]
				if inside(beside):
					_wall[index(beside) * 4 + (way + 2) % 4] = number
				var middle := Vector2(cell) + Vector2(0.5, 0.5) + Vector2(WAYS[way]) * 0.5
				var along := Vector2(WAYS[way]).orthogonal() * 0.5
				ends.append(middle - along)
				ends.append(middle + along)
