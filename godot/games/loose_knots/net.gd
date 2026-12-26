extends RefCounted
## Makes the nets. A net is first laid out flat, so that no two ropes cross.
## Then some knots change places: moving each of those back once is always a way
## to finish, and that many moves earn three stars.

const FIELD := Vector2(640, 820)
const EDGE := 52.0  # knots keep this far from the rim
const CLEAR := 34.0  # a rope nearer to a strange knot than this touches it


static func size_of(level: int) -> int:
	return mini(20, 4 + int(1.6 * sqrt(level - 1.0)))


static func mixed(level: int) -> int:
	return mini(2 + int((level - 1) * 0.3), int(size_of(level) * 0.8))


## {flat, places, ropes: [a, b] pairs, par}
static func make(level: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var best := {}
	for go in 12:
		rng.seed = level * 100 + go
		var count := size_of(level)
		var flat := _spread(rng, count)
		if flat.size() < count:
			continue
		var ropes := _tie(rng, flat, int(count * rng.randf_range(1.25, 1.75)))
		if ropes.is_empty():
			continue
		var places := flat.duplicate()
		var par := mixed(level)
		var order := range(count)
		for i in range(count - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var kept: int = order[i]
			order[i] = order[j]
			order[j] = kept
		for i in par:
			places[order[i]] = flat[order[(i + 1) % par]]
		best = {"flat": flat, "places": places, "ropes": ropes, "par": par}
		if tangles(places, ropes) >= par:
			break
	return best


static func _spread(rng: RandomNumberGenerator, count: int) -> PackedVector2Array:
	var flat := PackedVector2Array()
	var apart := sqrt(FIELD.x * FIELD.y / count) * 0.72
	for go in 600:
		if flat.size() == count:
			break
		var at := Vector2(rng.randf_range(EDGE, FIELD.x - EDGE), rng.randf_range(EDGE, FIELD.y - EDGE))
		var free := true
		for other in flat:
			if other.distance_to(at) < apart:
				free = false
				break
		if free:
			flat.append(at)
	return flat


## Ropes between neighbours, shortest first, then some are taken away again.
static func _tie(rng: RandomNumberGenerator, flat: PackedVector2Array, wanted: int) -> Array:
	var pairs := []
	for a in flat.size():
		for b in range(a + 1, flat.size()):
			pairs.append([flat[a].distance_squared_to(flat[b]), a, b])
	pairs.sort()
	var ropes := []
	for pair in pairs.slice(0, flat.size() * 5):
		var rope := [pair[1], pair[2]]
		if _fits(flat, ropes, rope):
			ropes.append(rope)
	for go in 80:
		if ropes.size() <= wanted:
			break
		var out := rng.randi_range(0, ropes.size() - 1)
		var rope: Array = ropes[out]
		ropes.remove_at(out)
		if ropes.filter(func(other: Array) -> bool: return rope[0] in other).size() < 2 \
				or ropes.filter(func(other: Array) -> bool: return rope[1] in other).size() < 2 or not whole(flat.size(), ropes):
			ropes.append(rope)
	return ropes if whole(flat.size(), ropes) else []


static func _fits(flat: PackedVector2Array, ropes: Array, rope: Array) -> bool:
	var a := flat[rope[0]]
	var b := flat[rope[1]]
	for other: Array in ropes:
		var shared := -1
		for end: int in rope:
			if end in other:
				shared = end
		if shared >= 0:
			# Two ropes from one knot must not lie almost on each other.
			var one := flat[rope[0] if rope[1] == shared else rope[1]] - flat[shared]
			var two := flat[other[0] if other[1] == shared else other[1]] - flat[shared]
			if absf(one.angle_to(two)) < 0.3:
				return false
		elif Geometry2D.segment_intersects_segment(a, b, flat[other[0]], flat[other[1]]) != null:
			return false
	for i in flat.size():
		if not i in rope and touches(flat[i], a, b, CLEAR + 6.0):
			return false
	return true


static func whole(count: int, ropes: Array) -> bool:
	var seen := {0: true}
	var line := [0]
	while not line.is_empty():
		var at: int = line.pop_back()
		for rope: Array in ropes:
			if at in rope:
				var on: int = rope[0] if rope[1] == at else rope[1]
				if not seen.has(on):
					seen[on] = true
					line.append(on)
	return seen.size() == count


static func touches(knot: Vector2, a: Vector2, b: Vector2, near := CLEAR) -> bool:
	return Geometry2D.get_closest_point_to_segment(knot, a, b).distance_squared_to(knot) < near * near


static func cross(places: PackedVector2Array, one: Array, two: Array) -> bool:
	if one[0] in two or one[1] in two:
		return false
	return Geometry2D.segment_intersects_segment(places[one[0]], places[one[1]], places[two[0]], places[two[1]]) != null


## Crossings, and ropes that run under a strange knot. With `only`, those that
## this knot has a part in. Stops counting at `enough`.
static func tangles(places: PackedVector2Array, ropes: Array, only := -1, enough := 9999) -> int:
	var sum := 0
	for i in ropes.size():
		if sum >= enough:
			break
		var mine: bool = only < 0 or only in ropes[i]
		if mine:
			for j in ropes.size():
				# Two of its own ropes meet in the knot and cannot cross.
				if (only >= 0 or j > i) and j != i and cross(places, ropes[i], ropes[j]):
					sum += 1
			for knot in places.size():
				if not knot in ropes[i] and touches(places[knot], places[ropes[i][0]], places[ropes[i][1]]):
					sum += 1
		elif touches(places[only], places[ropes[i][0]], places[ropes[i][1]]):
			sum += 1
	return sum
