extends RefCounted
## Puzzles for Weigh Up. A scale is [left, right, number on the left, number on
## the right], with left and right counting each shape. The scales of a puzzle
## are as many independent facts as there are shapes, so one answer is certain.

const MOST := 12  # the heaviest a shape can be
## Coins, weighings that are enough, and whether we know that it is heavier (1),
## lighter (-1) or only different (0).
const COINS := [[3, 1, 1], [4, 2, 1], [6, 2, -1], [8, 2, 1], [9, 2, -1], [10, 3, 1], [12, 3, -1],
	[3, 2, 0], [4, 2, 0], [6, 3, 0], [8, 3, 0], [12, 3, 0], [12, 3, 1], [9, 3, 0], [11, 3, -1], [10, 3, 0], [12, 3, 0]]


static func is_coins(level: int) -> bool:
	return level >= 10 and level % 5 == 0


static func coins(level: int) -> Array:
	var at := (level - 10) / 5
	return COINS[at if at < COINS.size() else 5 + (at - COINS.size()) % (COINS.size() - 5)]


static func make(level: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8800 + level
	var count := 2 if level <= 5 else 3 if level <= 28 else 3 + level % 2
	var top := 5 if level <= 3 else 9 if level <= 24 else MOST
	for go in 500:
		var weights: Array[int] = []
		for i in count:
			weights.append(rng.randi_range(1, top))
		if level > 2 and weights.max() == weights.min():
			continue
		var scales := []
		for i in count:
			var scale := _chain(rng, weights, i, level) if level <= 24 else _knot(rng, weights, level)
			if scale.is_empty() or scale in scales:
				break
			scales.append(scale)
		if scales.size() < count or rank(scales, count) < count:
			continue
		if level > 24 and scales.filter(func(scale: Array) -> bool: return kinds(scale) == 1).size() > (1 if level < 40 else 0):
			continue
		if level > 4:
			for i in range(count - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var kept: Array = scales[i]
				scales[i] = scales[j]
				scales[j] = kept
		var signs := range(6)
		for i in range(5, 0, -1):
			var j := rng.randi_range(0, i)
			var kept: int = signs[i]
			signs[i] = signs[j]
			signs[j] = kept
		return {"weights": weights, "scales": scales, "signs": signs.slice(0, count), "tries": go}
	return {}


## How many different shapes are on a scale.
static func kinds(scale: Array) -> int:
	return range(scale[0].size()).filter(func(i: int) -> bool: return scale[0][i] + scale[1][i] > 0).size()


## A scale that brings in one new shape, next to those already worked out.
static func _chain(rng: RandomNumberGenerator, weights: Array[int], new: int, level: int) -> Array:
	for go in 60:
		var left := _none(weights.size())
		var right := _none(weights.size())
		left[new] = rng.randi_range(1, 1 if level < 3 else 2 if level < 12 else 3)
		if new > 0:
			for i in rng.randi_range(1, 2 if level < 8 else 3):
				right[rng.randi_range(0, new - 1)] += 1
			if level >= 12 and rng.randf() < 0.4:
				var other := rng.randi_range(0, new - 1)
				if right[other] == 0:
					left[other] += 1
		var scale := _level_out(left, right, weights, 1.0 if new == 0 or level > 5 else 0.5, rng)
		if not scale.is_empty():
			return scale
	return []


## A scale with several shapes, none of which can be read off at once.
static func _knot(rng: RandomNumberGenerator, weights: Array[int], _level: int) -> Array:
	for go in 60:
		var left := _none(weights.size())
		var right := _none(weights.size())
		for i in rng.randi_range(1, 3):
			left[rng.randi_range(0, weights.size() - 1)] += 1
		for i in rng.randi_range(0, 3):
			var other := rng.randi_range(0, weights.size() - 1)
			if left[other] == 0:
				right[other] += 1
		var scale := _level_out(left, right, weights, 1.0, rng)
		if not scale.is_empty() and kinds(scale) >= mini(2, go / 10 + 1):
			return scale
	return []


## Puts a number on the lighter side. Empty when that does not make a good scale.
static func _level_out(left: Array, right: Array, weights: Array[int], number_ok: float, rng: RandomNumberGenerator) -> Array:
	var off := weigh(left, weights) - weigh(right, weights)
	if off != 0 and rng.randf() > number_ok:
		return []
	var scale := [left, right, maxi(0, -off), maxi(0, off)]
	for side in 2:
		var things: int = scale[side].reduce(func(sum: int, one: int) -> int: return sum + one, 0) + int(scale[side + 2] > 0)
		if things < 1 or things > 4:
			return []
	return scale if maxi(scale[2], scale[3]) <= 30 else []


static func _none(count: int) -> Array:
	var made := []
	for i in count:
		made.append(0)
	return made


static func weigh(side: Array, weights: Array[int]) -> int:
	var sum := 0
	for i in side.size():
		sum += side[i] * weights[i]
	return sum


## Above 0 when the left side goes down.
static func tilt(scale: Array, weights: Array[int]) -> int:
	return weigh(scale[0], weights) + scale[2] - weigh(scale[1], weights) - scale[3]


## Independent facts among the scales, by elimination.
static func rank(scales: Array, count: int) -> int:
	var rows := scales.map(func(scale: Array) -> Array:
		return range(count).map(func(i: int) -> float: return float(scale[0][i] - scale[1][i])))
	var done := 0
	for column in count:
		var pivot := -1
		for row in range(done, rows.size()):
			if absf(rows[row][column]) > 0.0001:
				pivot = row
				break
		if pivot < 0:
			continue
		var kept: Array = rows[pivot]
		rows[pivot] = rows[done]
		rows[done] = kept
		for row in range(done + 1, rows.size()):
			var by: float = rows[row][column] / kept[column]
			for i in count:
				rows[row][i] -= by * kept[i]
		done += 1
	return done


# --- The false coin -------------------------------------------------------------
# What may still be true is a list of [coin, heavier 1 or lighter -1].

static func doubts(count: int, way: int) -> Array:
	var all := []
	for coin in count:
		for one in [1, -1]:
			if way in [0, one]:
				all.append([coin, one])
	return all


## Splits the doubts by what the scales would do: [left down, right down, level].
static func split(all: Array, left: Array, right: Array) -> Array:
	var parts := [[], [], []]
	for doubt: Array in all:
		var side := 1 if doubt[0] in left else -1 if doubt[0] in right else 0
		parts[2 if side == 0 else 0 if side * doubt[1] > 0 else 1].append(doubt)
	return parts


static func suspects(all: Array) -> Array:
	var found := []
	for doubt: Array in all:
		if not doubt[0] in found:
			found.append(doubt[0])
	return found


## A weighing that leaves the fewest doubts at worst: [left, right].
static func best(all: Array, count: int) -> Array:
	# Coins of one kind can stand in for each other: unknown, heavy, light, good.
	var groups := [[], [], [], []]
	for coin in count:
		var heavy := [coin, 1] in all
		var light := [coin, -1] in all
		groups[0 if heavy and light else 1 if heavy else 2 if light else 3].append(coin)
	var u: int = groups[0].size()
	var h: int = groups[1].size()
	var l: int = groups[2].size()
	var good: int = groups[3].size()
	var chosen := []
	var least := 9999
	for ul in mini(u, 6) + 1:
		for ur in mini(u - ul, ul) + 1:
			for hl in mini(h, 6 - ul) + 1:
				for hr in mini(h - hl, 6 - ur) + 1:
					for ll in mini(l, 6 - ul - hl) + 1:
						for lr in mini(l - ll, 6 - ur - hr) + 1:
							var off := ul + hl + ll - ur - hr - lr
							if absi(off) > good or ul + hl + ll + ur + hr + lr == 0:
								continue
							var a := ul + ur + hl + lr
							var b := ul + ur + hr + ll
							var c := 2 * (u - ul - ur) + h - hl - hr + l - ll - lr
							var worth := maxi(maxi(a, b), c) * 100 + ul + ur + hl + hr + ll + lr + absi(off)
							if worth < least:
								least = worth
								chosen = [ul, ur, hl, hr, ll, lr, off]
	var left: Array = groups[0].slice(0, chosen[0]) + groups[1].slice(0, chosen[2]) + groups[2].slice(0, chosen[4])
	var right: Array = groups[0].slice(chosen[0], chosen[0] + chosen[1]) + groups[1].slice(chosen[2], chosen[2] + chosen[3]) + groups[2].slice(chosen[4], chosen[4] + chosen[5])
	if chosen[6] < 0:
		left += groups[3].slice(0, -chosen[6])
	else:
		right += groups[3].slice(0, chosen[6])
	return [left, right]
