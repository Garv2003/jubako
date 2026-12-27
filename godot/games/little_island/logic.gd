extends RefCounted
## The land and the points of Little Island. Tiles are numbers: 0 field, 1 mill,
## 2 wood, 3 house, 4 harbour, and -1 for free land. The points of a tile are
## what the island gains by it:
##   a field and a mill side by side 3, two fields 1, a mill by a wood or by
##   another mill -2, a wood 1 for every wood tile it is now joined to, a harbour
##   1 for each side at sea, and a house by how many other kinds are beside it:
##   1, 2, 10 or, with all four, 25. That is where looking ahead pays.

const NAMES := ["Field", "Mill", "Wood", "House", "Harbour"]
const SEA := 5  # stands for the sea in RULES
const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]
## What is worth something beside each tile, as the panel shows it.
const RULES := [
	[[1, 3], [0, 1], [3, 0]],
	[[0, 3], [3, 0], [1, -2], [2, -2]],
	[[2, 1], [3, 0], [1, -2]],
	[[0, 0], [1, 0], [2, 0], [4, 0]],
	[[5, 1], [3, 0]],
]
const COUNT := [0, 1, 1, 2, 1, 2, 2, 3, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 2, 3, 2, 3, 3, 4]  # bits in kinds_at()
const HOUSE := [0, 1, 2, 10, 25]  # by the number of other kinds beside it
const HAPPY := 3  # kinds from which a house is happy: lights and smoke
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
			if kind != 3:
				var now := kinds_at(tiles, near, other)
				if not now & 1 << kind:
					sum += HOUSE[COUNT[now] + 1] - HOUSE[COUNT[now]]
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
			sum += HOUSE[COUNT[kinds]]
		4:
			sum += sea if sea > 0 else DRY
	return sum


## The kinds beside a place, a bit for each, houses left out.
static func kinds_at(tiles: PackedInt32Array, near: Array[PackedInt32Array], at: int) -> int:
	var kinds := 0
	for other in near[at]:
		if other >= 0 and tiles[other] >= 0:
			kinds |= 1 << tiles[other]
	return kinds & 23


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


## A good place: points now, what the houses, mills and shores around may still
## bring, and the same for the tile that comes next.
static func advise(tiles: PackedInt32Array, near: Array[PackedInt32Array], kind: int, next: int) -> int:
	var now := tiles.duplicate()
	var left := clampf((tiles.count(-1) - (LAND - TILES) - 2) / 23.0, 0.0, 1.0)
	var good := []
	var hopes := _hopes(now, near)
	for at in tiles.size():
		if tiles[at] < 0:
			good.append([-_worth(now, near, at, kind, left, hopes), at])
	good.sort()
	if next < 0:
		return good[0][1]
	var best := -1
	var top := -INF
	for one: Array in good.slice(0, 6):
		now[one[1]] = kind
		hopes = _hopes(now, near)
		var then := -INF
		for to in tiles.size():
			if now[to] < 0:
				then = maxf(then, _worth(now, near, to, next, left, hopes))
		now[one[1]] = -1
		if then - one[0] > top:
			top = then - one[0]
			best = one[1]
	return best


static func _hopes(tiles: PackedInt32Array, near: Array[PackedInt32Array]) -> PackedFloat32Array:
	var all := PackedFloat32Array()
	for at in tiles.size():
		all.append(_hope(tiles, near, at))
	return all


## Points now and what changes in the hopes of the places around.
static func _worth(tiles: PackedInt32Array, near: Array[PackedInt32Array], at: int, kind: int, left: float, hopes: PackedFloat32Array) -> float:
	var sum := float(gain(tiles, near, at, kind))
	if left <= 0.0:
		return sum
	tiles[at] = kind
	var change := _hope(tiles, near, at) - hopes[at]
	for other in near[at]:
		if other >= 0:
			change += _hope(tiles, near, other) - hopes[other]
	tiles[at] = -1
	return sum + change * left


## What a place may still bring. The weights were found by trying: see test.gd.
static func _hope(tiles: PackedInt32Array, near: Array[PackedInt32Array], at: int) -> float:
	var free := 0
	var sea := 0
	for other in near[at]:
		if other < 0:
			sea += 1
		elif tiles[other] < 0:
			free += 1
	match tiles[at]:
		3:
			var have: int = COUNT[kinds_at(tiles, near, at)]
			var sum := 0.0
			var chance := 1.0
			for i in range(1, mini(free, 4 - have) + 1):
				chance *= 0.78 * minf(1.0, (free - i + 1) / 1.7)
				sum += chance * (HOUSE[have + i] - HOUSE[have + i - 1])
			return sum
		1:
			return free * 2.4
		2:
			return 0.5 if free else 0.0
		-1:
			return HOUSE[COUNT[kinds_at(tiles, near, at)]] * 0.41 + maxi(sea - 2, 0) * 0.39
	return 0.0
