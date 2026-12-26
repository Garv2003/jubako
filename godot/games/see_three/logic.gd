extends RefCounted
## The rules of the city: in every row and column each height stands once, and
## a number at the edge says how many towers can be seen from there.
##
## Numbers at the edge go round: `side` of them along the back from left to
## right, then the right side from back to front, then the front from left to
## right, then the left side from back to front. 0 means no number.

static var _orders := {}  # side -> all orders of its heights
static var _seen := {}  # side -> {numbers at both ends: places in _orders}


## Towers seen from the start of a row. Empty places hide nothing.
static func seen(row: Array) -> int:
	var top := 0
	var sum := 0
	for tall: int in row:
		if tall > top:
			top = tall
			sum += 1
	return sum


## The squares of a lane as looked along from an edge number.
static func lane(side: int, number: int) -> PackedInt32Array:
	var squares := PackedInt32Array()
	var at := number % side
	for i in side:
		match number / side:
			0: squares.append(i * side + at)
			1: squares.append(at * side + side - 1 - i)
			2: squares.append((side - 1 - i) * side + at)
			3: squares.append(at * side + i)
	return squares


## Lists all orders of a row once, so that no hint has to wait for it.
static func prepare(side: int) -> void:
	if _orders.has(side):
		return
	var orders: Array[PackedInt32Array] = []
	var fit := {}
	_lengthen(side, PackedInt32Array(), 0, orders)
	for i in orders.size():
		var order := orders[i]
		var front := 0
		var back := 0
		var top := 0
		var low := 0
		for k in side:
			if order[k] > top:
				top = order[k]
				front += 1
			if order[side - 1 - k] > low:
				low = order[side - 1 - k]
				back += 1
		for key: int in [0, front * 8, back, front * 8 + back]:
			if fit.has(key):
				fit[key].append(i)
			else:
				fit[key] = [i]
	_orders[side] = orders
	_seen[side] = fit


static func _lengthen(side: int, order: PackedInt32Array, used: int, orders: Array[PackedInt32Array]) -> void:
	if order.size() == side:
		orders.append(order)
		return
	for tall in range(1, side + 1):
		if not used >> tall & 1:
			var longer := order.duplicate()
			longer.append(tall)
			_lengthen(side, longer, used | 1 << tall, orders)


## Every square may hold all heights: one bit for each.
static func start(side: int, placed: PackedInt32Array) -> PackedInt32Array:
	var may := PackedInt32Array()
	for square in side * side:
		may.append(1 << placed[square] - 1 if placed[square] else (1 << side) - 1)
	return may


## Takes out heights that stand in the same row or column already, and keeps a
## height that has only one place left in a row. Returns whether it helped.
static func plain(side: int, may: PackedInt32Array) -> bool:
	var helped := false
	for number in side * 2:
		var squares := lane(side, number)
		for square in squares:
			var bit := may[square]
			if bit & (bit - 1) == 0:
				for other in squares:
					if other != square and may[other] & bit:
						may[other] &= ~bit
						helped = true
		for tall in side:
			var only := -1
			var count := 0
			for square in squares:
				if may[square] >> tall & 1:
					only = square
					count += 1
			if count == 1 and may[only] != 1 << tall:
				may[only] = 1 << tall
				helped = true
	return helped


## Keeps only the heights that fit the numbers at both ends of a lane.
static func look(side: int, clues: PackedInt32Array, may: PackedInt32Array, number: int) -> bool:
	prepare(side)
	var ends := clues[number] * 8 + clues[number + side * 2]
	if ends == 0:
		return false
	var squares := lane(side, number)
	var union := PackedInt32Array()
	union.resize(side)
	for i: int in _seen[side].get(ends, []):
		var order: PackedInt32Array = _orders[side][i]
		var fits := true
		for k in side:
			if not may[squares[k]] >> (order[k] - 1) & 1:
				fits = false
				break
		if fits:
			for k in side:
				union[k] |= 1 << (order[k] - 1)
	var helped := false
	for k in side:
		if may[squares[k]] != union[k]:
			may[squares[k]] = union[k]
			helped = true
	return helped


## Solves by certain thoughts only. Returns [solved, rounds of looking].
static func solve(side: int, clues: PackedInt32Array, placed: PackedInt32Array) -> Array:
	var may := start(side, placed)
	var rounds := 0
	while true:
		while plain(side, may):
			pass
		var open := false
		for bits in may:
			if bits == 0:
				return [false, rounds]
			open = open or bits & (bits - 1) != 0
		if not open:
			return [true, rounds]
		rounds += 1
		var helped := false
		for number in side * 2:
			helped = look(side, clues, may, number) or helped
		if not helped:
			return [false, rounds]
	return []


## The next tower that is certain: {square, tall, lane}, where `lane` is the
## edge number that decided it, or -1 when the towers alone did.
static func next(side: int, clues: PackedInt32Array, placed: PackedInt32Array) -> Dictionary:
	var may := start(side, placed)
	var reason := -1
	for go in 40:
		while plain(side, may):
			pass
		for square in may.size():
			if placed[square] == 0 and may[square] & (may[square] - 1) == 0:
				return {"square": square, "tall": _height(may[square]), "lane": reason}
		var helped := false
		for i in side * 2:
			# On from the last one, so all lanes get their turn.
			var number := (maxi(reason, 0) % (side * 2) + i + go) % (side * 2)
			if look(side, clues, may, number):
				reason = number if clues[number] else number + side * 2
				helped = true
				break
		if not helped:
			break
	return {}


static func _height(bits: int) -> int:
	var tall := 0
	while bits:
		bits >>= 1
		tall += 1
	return tall


## The numbers all round a finished city.
static func views(side: int, city: PackedInt32Array) -> PackedInt32Array:
	var clues := PackedInt32Array()
	for number in side * 4:
		clues.append(seen(Array(lane(side, number)).map(func(square: int) -> int: return city[square])))
	return clues


static func random(rng: RandomNumberGenerator, side: int) -> PackedInt32Array:
	while true:
		var city := PackedInt32Array()
		for y in side:
			for go in 60:
				var row := range(1, side + 1)
				for i in range(side - 1, 0, -1):
					var j := rng.randi_range(0, i)
					var kept: int = row[i]
					row[i] = row[j]
					row[j] = kept
				var fits := true
				for i in y * side:
					fits = fits and city[i] != row[i % side]
				if fits:
					city.append_array(row)
					break
			if city.size() != (y + 1) * side:
				break
		if city.size() == side * side:
			return city
	return PackedInt32Array()
