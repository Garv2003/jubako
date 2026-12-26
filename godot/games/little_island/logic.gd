extends RefCounted
## The land and the points of Little Island. Tiles are numbers: 0 field, 1 mill,
## 2 wood, 3 house, 4 harbour, and -1 for free land. The points of a tile are
## what the island gains by it:
##   a field and a mill side by side 3, two fields 1, a mill by a wood or by
##   another mill -2, a wood 1 for every wood tile it is now joined to, a house
##   2 for each other kind beside it, a harbour 1 for each side at sea.

const NAMES := ["Field", "Mill", "Wood", "House", "Harbour"]
const SEA := 5  # stands for the sea in RULES
const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]
## What is worth something beside each tile, as the panel shows it.
const RULES := [
	[[1, 3], [0, 1], [3, 2]],
	[[0, 3], [3, 2], [1, -2], [2, -2]],
	[[2, 1], [3, 2], [1, -2]],
	[[0, 2], [1, 2], [2, 2], [4, 2]],
	[[5, 1], [3, 2]],
]
const DRY := -3  # a harbour without any sea
const BAG := [9, 3, 8, 8, 4]  # 32 tiles, of which 25 come
const TILES := 25
const LAND := 31

## The land: two rings round the middle, and some of the third.
static func shape(rng: RandomNumberGenerator) -> Array[Vector2i]:
	var land: Array[Vector2i] = []
	var coast: Array[Vector2i] = []
	for q in range(-3, 4):
		for r in range(-3, 4):
			var far := maxi(maxi(absi(q), absi(r)), absi(q + r))
			if far <= 2:
				land.append(Vector2i(q, r))
			elif far == 3:
				coast.append(Vector2i(q, r))
	while land.size() < LAND:
		land.append(coast.pop_at(rng.randi_range(0, coast.size() - 1)))
	return land


## For each piece of land its six neighbours, -1 for the sea.
static func beside(land: Array[Vector2i]) -> Array[PackedInt32Array]:
	var found: Array[PackedInt32Array] = []
	for at in land:
		var six := PackedInt32Array()
		for way in WAYS:
			six.append(land.find(at + way))
		found.append(six)
	return found


static func stack(rng: RandomNumberGenerator) -> PackedInt32Array:
	var bag := []
	for kind in 5:
		for i: int in BAG[kind]:
			bag.append(kind)
	var line := PackedInt32Array()
	while line.size() < TILES:
		line.append(bag.pop_at(rng.randi_range(0, bag.size() - 1)))
	return line


## What the island gains by a tile.
static func gain(tiles: PackedInt32Array, near: Array[PackedInt32Array], at: int, kind: int) -> int:
	var sum := 0
	var sea := 0
	var kinds := 0  # beside a new house, a bit for each
	for other in near[at]:
		if other < 0:
			sea += 1
			continue
		var there := tiles[other]
		if there < 0:
			continue
		if there == 3:
			if kind != 3 and not has_beside(tiles, near, other, kind):
				sum += 2
		elif kind == 3:
			kinds |= 1 << there
		elif kind == 0 or kind == 1:
			if there == 1 - kind:
				sum += 3
			elif there == kind:
				sum += 1 if kind == 0 else -2
			elif kind == 1 and there == 2:
				sum -= 2
		elif kind == 2 and there == 1:
			sum -= 2
	match kind:
		2:
			sum += joined(tiles, near, at)
		3:
			for each: int in [1, 2, 4, 16]:
				sum += 2 if kinds & each else 0
		4:
			sum += sea if sea > 0 else DRY
	return sum


static func has_beside(tiles: PackedInt32Array, near: Array[PackedInt32Array], at: int, kind: int) -> bool:
	for other in near[at]:
		if other >= 0 and tiles[other] == kind:
			return true
	return false


## How many wood tiles a wood here would be joined to.
static func joined(tiles: PackedInt32Array, near: Array[PackedInt32Array], at: int) -> int:
	var line := PackedInt32Array([at])
	var i := 0
	while i < line.size():
		for other in near[line[i]]:
			if other >= 0 and tiles[other] == 2 and not other in line:
				line.append(other)
		i += 1
	return line.size() - 1


## A good place: most points now, together with the tile that comes next. Between
## equals the one that leaves the most free land around.
static func advise(tiles: PackedInt32Array, near: Array[PackedInt32Array], kind: int, next: int) -> int:
	var best := -1
	var top := -INF
	var now := tiles.duplicate()
	for at in tiles.size():
		if tiles[at] >= 0:
			continue
		var worth := float(gain(tiles, near, at, kind))
		if next >= 0:
			now[at] = kind
			var then := -INF
			for to in tiles.size():
				if now[to] < 0:
					then = maxf(then, gain(now, near, to, next))
			now[at] = -1
			worth += then
		worth += promise(tiles, near, at, kind) * 0.35
		if worth > top:
			top = worth
			best = at
	return best


## Whether the free land beside a place suits tiles that go well with this one.
static func promise(tiles: PackedInt32Array, near: Array[PackedInt32Array], at: int, kind: int) -> float:
	var free := 0
	var sea := 0
	for other in near[at]:
		if other < 0:
			sea += 1
		elif tiles[other] < 0:
			free += 1
	match kind:
		0, 2:
			return free * 0.5 - sea * 0.3
		1:
			return free * 2.0 - sea * 2.0
		3:
			return sea * 0.4 + free * 0.2
	return free * 1.0
