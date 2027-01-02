extends RefCounted
## The rules of Hex Heaps. A board is 19 heaps in a hexagon; a heap is a list of
## signs from the bottom up. Like tops that touch flow together, and ten or more
## alike on top of a heap go.

const AROUND := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]
const TEN := 10
const FLOW := 0
const GO := 1

static var cells: Array[Vector2i] = _cells()
static var near: Array[PackedInt32Array] = _near()


## From the far edge to the near one, so a heap is drawn over what is behind it.
static func _cells() -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for q in range(-2, 3):
		for r in range(maxi(-2, -q - 2), mini(2, -q + 2) + 1):
			found.append(Vector2i(q, r))
	found.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y * 2 + a.x < b.y * 2 + b.x or a.y * 2 + a.x == b.y * 2 + b.x and a.x < b.x)
	return found


static func _near() -> Array[PackedInt32Array]:
	var found: Array[PackedInt32Array] = []
	for cell in cells:
		var list := PackedInt32Array()
		for way: Vector2i in AROUND:
			if cells.has(cell + way):
				list.append(cells.find(cell + way))
		found.append(list)
	return found


static func bare() -> Array:
	return cells.map(func(_cell: Vector2i) -> PackedInt32Array: return PackedInt32Array())


static func top(heap: PackedInt32Array) -> int:
	return -1 if heap.is_empty() else heap[-1]


## How many alike lie on top.
static func run(heap: PackedInt32Array) -> int:
	var many := 0
	while many < heap.size() and heap[-1 - many] == heap[-1]:
		many += 1
	return many


## Lets everything flow after the heap at `start` changed. Changes `heaps`, and
## returns what happened: [FLOW, from, to, how many, sign] and [GO, where, how
## many, sign]. Each flow joins two runs, so it always ends.
static func settle(heaps: Array, start: int) -> Array:
	var story := []
	var active := [start]
	while not active.is_empty():
		var at: int = active.pop_front()
		var sign := top(heaps[at])
		if sign < 0:
			continue
		var like := Array(near[at]).filter(func(other: int) -> bool: return top(heaps[other]) == sign)
		if like.is_empty():
			var many := run(heaps[at])
			if many >= TEN:
				heaps[at] = heaps[at].slice(0, -many)
				story.append([GO, at, many, sign])
				active.push_front(at)
			continue
		# A heap of one sign only collects, so that mixed ones come down.
		var to := at
		if run(heaps[at]) < heaps[at].size():
			var most := 0
			for other: int in like:
				if run(heaps[other]) == heaps[other].size() and heaps[other].size() > most:
					most = heaps[other].size()
					to = other
		for from: int in like if to == at else [at]:
			var many := run(heaps[from])
			heaps[from] = heaps[from].slice(0, -many)
			for i in many:
				heaps[to].append(sign)
			story.append([FLOW, from, to, many, sign])
			active.append(from)
		active.push_front(to)
	return story


## What a laying is worth to somebody who thinks one step ahead.
static func worth(heaps: Array, heap: PackedInt32Array, at: int) -> float:
	var after := heaps.map(func(one: PackedInt32Array) -> PackedInt32Array: return one.duplicate())
	after[at] = heap.duplicate()
	var story := settle(after, at)
	var value := 0.0
	var combo := 0
	for event: Array in story:
		if event[0] == GO:
			combo += 1
			value += event[2] * combo * 0.6
	for i in after.size():
		if after[i].is_empty():
			value += 4.0
		else:
			var runs := 1
			for k in range(1, after[i].size()):
				runs += int(after[i][k] != after[i][k - 1])
			value -= runs * 1.5
			value += run(after[i]) * 0.3
	return value


## The best [heap, place], or [] when nothing can be laid.
static func best(heaps: Array, offer: Array) -> Array:
	var found := []
	var most := -INF
	for which in offer.size():
		if offer[which].is_empty():
			continue
		for at in heaps.size():
			if heaps[at].is_empty():
				var value := worth(heaps, offer[which], at)
				if value > most:
					most = value
					found = [which, at]
	return found


static func full(heaps: Array) -> bool:
	return heaps.all(func(heap: PackedInt32Array) -> bool: return not heap.is_empty())


static func kinds(score: int) -> int:
	return 3 if score < 50 else 4 if score < 180 else 5 if score < 450 else 6


## Three new heaps. One of them always fits something that lies there.
static func deal(heaps: Array, score: int, rng: RandomNumberGenerator) -> Array:
	var many := kinds(score)
	var offer := []
	var tops := []
	for at in heaps.size():
		if not heaps[at].is_empty() and Array(near[at]).any(func(other: int) -> bool: return heaps[other].is_empty()):
			tops.append(top(heaps[at]))
	for which in 3:
		var heap := PackedInt32Array()
		var runs := 1 + int(rng.randf() < 0.62) + int(score >= 50 and rng.randf() < minf(0.25 + score / 2500.0, 0.85))
		for k in runs:
			var sign := rng.randi_range(0, many - 1)
			if not heap.is_empty() and sign == heap[-1]:
				sign = (sign + 1) % many
			if which == 0 and k == runs - 1 and not tops.is_empty():
				sign = tops[rng.randi_range(0, tops.size() - 1)]
			for i in rng.randi_range(1, 2) + int(rng.randf() < 0.5) + int(runs == 1):
				heap.append(sign)
		offer.append(heap)
	# Not always the left one.
	var first: PackedInt32Array = offer[0]
	var place := rng.randi_range(0, 2)
	offer[0] = offer[place]
	offer[place] = first
	return offer
