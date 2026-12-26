extends RefCounted
## Sums with fractions, and the search for a way to the target. A number is a
## Vector2i: x over y, always shortened, y above 0.

enum { PLUS, MINUS, TIMES, OVER }

const NONE := Vector2i(0, 0)


static func fraction(over: int, under: int) -> Vector2i:
	if under == 0:
		return NONE
	if under < 0:
		over = -over
		under = -under
	var a := absi(over)
	var b := under
	while b > 0:
		var rest := a % b
		a = b
		b = rest
	return Vector2i(over / a, under / a) if a > 0 else Vector2i(0, 1)


## NONE when dividing by nothing.
static func reckon(a: Vector2i, b: Vector2i, op: int) -> Vector2i:
	match op:
		PLUS:
			return fraction(a.x * b.y + b.x * a.y, a.y * b.y)
		MINUS:
			return fraction(a.x * b.y - b.x * a.y, a.y * b.y)
		TIMES:
			return fraction(a.x * b.x, a.y * b.y)
	return fraction(a.x * b.y, a.y * b.x)


## The first step of a way to the target with the first `ops` kinds of sums:
## [number, other number, op], as places in `all`. Empty if there is none.
static func step(all: Array, target: int, ops: int) -> Array:
	if all.size() < 2:
		return []
	for i in all.size():
		for k in all.size():
			if i == k:
				continue
			for op in ops:
				if i > k and (op == PLUS or op == TIMES):
					continue
				var made := reckon(all[i], all[k], op)
				if made == NONE:
					continue
				if all.size() == 2:
					if made == Vector2i(target, 1):
						return [i, k, op]
					continue
				if not step(merged(all, i, k, made), target, ops).is_empty():
					return [i, k, op]
	return []


static func merged(all: Array, i: int, k: int, made: Vector2i) -> Array:
	var rest := []
	for n in all.size():
		if n != i and n != k:
			rest.append(all[n])
	rest.append(made)
	return rest


## How many ways there are, and how many of them never need a fraction or a
## number below zero.
static func ways(all: Array, target: int, ops: int, plain := true) -> Vector2i:
	if all.size() == 1:
		return Vector2i(1, int(plain)) if all[0] == Vector2i(target, 1) else Vector2i.ZERO
	var found := Vector2i.ZERO
	for i in all.size():
		for k in all.size():
			if i == k:
				continue
			for op in ops:
				if i > k and (op == PLUS or op == TIMES):
					continue
				var made := reckon(all[i], all[k], op)
				if made != NONE:
					found += ways(merged(all, i, k, made), target, ops, plain and made.y == 1 and made.x >= 0)
	return found
