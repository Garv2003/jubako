extends RefCounted
## The rules of Pile of 3 on a heap that lies still: what can be seen from above, and
## an order that clears it. A thing that cannot be seen cannot be tapped. Used for
## hints, for making heaps and for their tests.

const Kinds := preload("res://games/three_of_a_pile/kinds.gd")

const SEATS := 7  # places on the tray
const TILT := -66.0  # how the camera looks down, in degrees
const GRID := 0.2  # a look every so far
const SEEN := 3  # looks that must meet a thing before it counts as seen
const BAKED := 100  # heaps in heaps.gd


## How many things level `level` has, and of how many kinds.
static func plan(level: int) -> Dictionary:
	var threes := 3 if level < 2 else 2 + level if level <= 6 else mini(8 + (level - 6) * 4 / 5, 28)
	if level > 12 and level % 5 == 1:
		threes = maxi(6, threes - 6)  # now and then an easier one
	return {"things": threes * 3, "kinds": mini(mini(2 + level, 5 + level / 3), Kinds.COUNT) if level > 1 else 3}


static func camera() -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(TILT))


## For each look the things it meets, nearest first. `there` tells which still lie.
static func looks(kinds: PackedByteArray, at: Array, there: PackedByteArray) -> Dictionary:
	var found := {}
	add_looks(found, kinds, at, there, 0, kinds.size())
	sort_looks(found)
	return found


static func sort_looks(found: Dictionary) -> void:
	for key: Vector2i in found:
		if found[key].size() > 1:
			found[key].sort()


## The same for some of the things, so that a hint can be spread over many frames.
static func add_looks(found: Dictionary, kinds: PackedByteArray, at: Array, there: PackedByteArray, first: int, last: int) -> void:
	var eye := camera()
	var way := -eye.z
	for i in range(first, last):
		if there[i] != 0:
			continue
		var pose: Transform3D = at[i]
		var flat := Vector2(pose.origin.dot(eye.x), pose.origin.dot(eye.y))
		var far := Kinds.reach(kinds[i])
		var d := way * pose.basis
		for y in range(ceili((flat.y - far) / GRID), floori((flat.y + far) / GRID) + 1):
			for x in range(ceili((flat.x - far) / GRID), floori((flat.x + far) / GRID) + 1):
				if Vector2(x * GRID, y * GRID).distance_squared_to(flat) > far * far:
					continue
				var from := eye.x * (x * GRID) + eye.y * (y * GRID) + eye.z * 20.0
				var t := Kinds.meet(kinds[i], (from - pose.origin) * pose.basis, d)
				if t < INF:
					var key := Vector2i(x, y)
					if found.has(key):
						found[key].append([t, i])
					else:
						found[key] = [[t, i]]


## How many looks meet each thing first.
static func seen(kinds: PackedByteArray, at: Array, there: PackedByteArray) -> PackedInt32Array:
	var counts := PackedInt32Array()
	counts.resize(kinds.size())
	var found := looks(kinds, at, there)
	for key: Vector2i in found:
		counts[found[key][0][1]] += 1
	return counts


## An order that clears the heap with what is on the tray, or [] if none is found.
static func solve(kinds: PackedByteArray, at: Array, there: PackedByteArray, tray: Array, rng: RandomNumberGenerator, tries := 8) -> Array:
	return solve_looks(looks(kinds, at, there), kinds, there, tray, rng, tries)


static func solve_looks(found: Dictionary, kinds: PackedByteArray, there: PackedByteArray, tray: Array, rng: RandomNumberGenerator, tries: int) -> Array:
	var size := kinds.size()
	var under: Array = []  # thing -> the looks that meet it
	for i in size:
		under.append([])
	var piles: Array = []
	for key: Vector2i in found:
		var pile := PackedInt32Array()
		for one: Array in found[key]:
			under[one[1]].append(piles.size())
			pile.append(one[1])
		piles.append(pile)
	for attempt in tries:
		var order := _try(kinds, there.duplicate(), tray, rng, piles, under)
		if not order.is_empty():
			return order
	return []


static func _try(kinds: PackedByteArray, there: PackedByteArray, tray: Array, rng: RandomNumberGenerator, piles: Array, under: Array) -> Array:
	var tops := PackedInt32Array()
	tops.resize(piles.size())
	var counts := PackedInt32Array()
	counts.resize(kinds.size())
	for pile: PackedInt32Array in piles:
		counts[pile[0]] += 1
	var held := PackedInt32Array()
	held.resize(Kinds.COUNT)
	for i: int in tray:
		held[kinds[i]] += 1
	var full := tray.size()
	var left := there.count(0)
	var order: Array = []
	while left > 0:
		var open: Array = []
		open.resize(Kinds.COUNT)
		for i in kinds.size():
			if there[i] == 0 and counts[i] >= SEEN:
				if open[kinds[i]] == null:
					open[kinds[i]] = []
				open[kinds[i]].append(i)
		var best := -1
		var most := -INF
		for kind in Kinds.COUNT:
			if open[kind] == null:
				continue
			var need := 3 - held[kind]
			var worth := rng.randf() * 1.5 + held[kind] * 3.0
			if open[kind].size() >= need and full + need - 1 < SEATS:
				worth += 100.0
			elif full + 1 >= SEATS:
				continue
			if worth > most:
				most = worth
				best = kind
		if best < 0:
			return []
		# Of those, the ones that hide most.
		var need := mini(3 - held[best], open[best].size()) if most >= 100.0 else 1
		var ranked: Array = []
		for i: int in open[best]:
			var hides := 0
			for n: int in under[i]:
				hides += int(tops[n] + 1 < piles[n].size())
			ranked.append([-hides + rng.randf() * 4.0, i])
		ranked.sort()
		for k in need:
			var i: int = ranked[k][1]
			order.append(i)
			there[i] = 2
			left -= 1
			full += 1
			held[best] += 1
			for n: int in under[i]:
				var pile: PackedInt32Array = piles[n]
				var was := tops[n]
				if was < pile.size() and pile[was] == i:
					counts[i] -= 1
					while tops[n] < pile.size() and there[pile[tops[n]]] != 0:
						tops[n] += 1
					if tops[n] < pile.size():
						counts[pile[tops[n]]] += 1
		if held[best] == 3:
			held[best] = 0
			full -= 3
		elif full >= SEATS:
			return []
	return order


## A heap as a line of text: 15 bytes for each thing.
static func pack(kinds: PackedByteArray, at: Array) -> String:
	var bytes := PackedByteArray()
	bytes.resize(kinds.size() * 15)
	for i in kinds.size():
		var pose: Transform3D = at[i]
		var turn := pose.basis.get_rotation_quaternion()
		var four := [turn.x, turn.y, turn.z, turn.w]
		bytes[i * 15] = kinds[i]
		for k in 3:
			bytes.encode_s16(i * 15 + 1 + k * 2, roundi(pose.origin[k] * 2000.0))
		for k in 4:
			bytes.encode_s16(i * 15 + 7 + k * 2, roundi(four[k] * 32000.0))
	return Marshalls.raw_to_base64(bytes)


static func unpack(text: String) -> Dictionary:
	var bytes := Marshalls.base64_to_raw(text)
	var kinds := PackedByteArray()
	var at: Array = []
	for i in bytes.size() / 15:
		kinds.append(bytes[i * 15])
		var place := Vector3()
		for k in 3:
			place[k] = bytes.decode_s16(i * 15 + 1 + k * 2) / 2000.0
		var turn := Vector4()
		for k in 4:
			turn[k] = bytes.decode_s16(i * 15 + 7 + k * 2) / 32000.0
		at.append(Transform3D(Basis(Quaternion(turn.x, turn.y, turn.z, turn.w).normalized()), place))
	return {"kinds": kinds, "at": at}


## After the last baked heap they come again from 41 on, seen from the other side.
static func deal(level: int) -> Dictionary:
	var Heaps: GDScript = load("res://games/three_of_a_pile/heaps.gd")
	var number := level
	var half := false
	if level > BAKED:
		number = 41 + (level - BAKED - 1) % (BAKED - 40)
		half = (level - BAKED - 1) / (BAKED - 40) % 2 == 0
	var heap := unpack(Heaps.ALL[number - 1])
	if half:
		var turn := Basis(Vector3.UP, PI)
		for i in heap.at.size():
			heap.at[i] = Transform3D(turn * heap.at[i].basis, turn * heap.at[i].origin)
	return heap
