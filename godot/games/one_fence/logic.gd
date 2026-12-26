extends RefCounted
## The rules of the fence, and the thoughts that solve a meadow. Every thought
## is certain, so a meadow that they finish has only one answer.
##
## Places for a fence are numbered: first the level ones, row by row, then the
## upright ones. A "node" is a field with its four sides or a post with the two
## to four places round it; fields come first.

enum { OPEN, FENCE, GAP }
enum { FULL, NEEDS, STOPS, MEETS, GOES, RING, TRY }  # kinds of thoughts

static var _grids := {}


## What touches what in a meadow of `wide` by `wide` fields.
static func grid(wide: int) -> Dictionary:
	if _grids.has(wide):
		return _grids[wide]
	var level := wide * (wide + 1)
	var sides: Array[PackedInt32Array] = []
	for y in wide:
		for x in wide:
			sides.append(PackedInt32Array([y * wide + x, y * wide + wide + x, level + y * (wide + 1) + x, level + y * (wide + 1) + x + 1]))
	for y in wide + 1:
		for x in wide + 1:
			var round := PackedInt32Array()
			if x > 0:
				round.append(y * wide + x - 1)
			if x < wide:
				round.append(y * wide + x)
			if y > 0:
				round.append(level + (y - 1) * (wide + 1) + x)
			if y < wide:
				round.append(level + y * (wide + 1) + x)
			sides.append(round)
	var nodes: Array[PackedInt32Array] = []
	nodes.resize(level * 2)
	for node in sides.size():
		for edge in sides[node]:
			nodes[edge].append(node)
	_grids[wide] = {"wide": wide, "edges": level * 2, "sides": sides, "nodes": nodes}
	return _grids[wide]


## The two posts at the ends of a place.
static func posts(at: Dictionary, edge: int) -> PackedInt32Array:
	return at.nodes[edge].slice(-2)


## The fence round the inside fields.
static func fence(at: Dictionary, inside: String) -> PackedByteArray:
	var state := PackedByteArray()
	state.resize(at.edges)
	for field in inside.length():
		if inside[field] == "1":
			for edge in at.sides[field]:
				state[edge] ^= 1
	return state


static func count(at: Dictionary, state: PackedByteArray, node: int) -> int:
	var sum := 0
	for edge in at.sides[node]:
		if state[edge] == FENCE:
			sum += 1
	return sum


## Follows a fence from `post` without turning back over `edge`. Returns the
## post where it stops and how many pieces it went, or -1 for a ring.
static func follow(at: Dictionary, state: PackedByteArray, post: int, edge: int) -> Vector2i:
	var start := edge
	var length := 0
	while true:
		var on := -1
		for other in at.sides[post]:
			if other != edge and state[other] == FENCE:
				on = other
				break
		if on < 0:
			return Vector2i(post, length)
		if on == start or length > state.size():
			return Vector2i(-1, length + 1)
		length += 1
		var ends := posts(at, on)
		post = ends[0] if ends[1] == post else ends[1]
		edge = on
	return Vector2i.ZERO


## One ring, and every number right.
static func solved(at: Dictionary, clues: PackedInt32Array, state: PackedByteArray) -> bool:
	var first := state.find(FENCE)
	if first < 0:
		return false
	for field in clues.size():
		if clues[field] >= 0 and count(at, state, field) != clues[field]:
			return false
	for post in range(clues.size(), at.sides.size()):
		if not count(at, state, post) in [0, 2]:
			return false
	var way := follow(at, state, posts(at, first)[0], first)
	return way.x < 0 and way.y == state.count(FENCE)


## Fills in all that follows at once from the nodes in `line`. False when
## something cannot be.
static func settle(at: Dictionary, clues: PackedInt32Array, state: PackedByteArray, line: Array) -> bool:
	var fields := clues.size()
	while not line.is_empty():
		var node: int = line.pop_back()
		if node < fields and clues[node] < 0:
			continue
		var sides: PackedInt32Array = at.sides[node]
		var on := 0
		var open := 0
		for edge in sides:
			if state[edge] == FENCE:
				on += 1
			elif state[edge] == OPEN:
				open += 1
		var put := OPEN
		if node < fields:
			var want := clues[node]
			if on > want or on + open < want:
				return false
			if open > 0:
				put = GAP if on == want else FENCE if on + open == want else OPEN
		else:
			if on > 2 or (on == 1 and open == 0):
				return false
			if open > 0:
				put = GAP if on == 2 or (on == 0 and open == 1) else FENCE if on == 1 and open == 1 else OPEN
		if put == OPEN:
			continue
		for edge in sides:
			if state[edge] == OPEN:
				state[edge] = put
				line.append_array(at.nodes[edge])
				if put == FENCE and follow(at, state, posts(at, edge)[0], edge).x < 0 and not solved(at, clues, state):
					return false
	return true


## An open place whose fence would close a ring too soon, or -1.
static func early_ring(at: Dictionary, clues: PackedInt32Array, state: PackedByteArray) -> int:
	for edge in state.size():
		if state[edge] == OPEN:
			var ends := posts(at, edge)
			if count(at, state, ends[0]) == 1 and count(at, state, ends[1]) == 1 and follow(at, state, ends[0], edge).x == ends[1]:
				state[edge] = FENCE
				var done := solved(at, clues, state)
				state[edge] = OPEN
				if not done:
					return edge
	return -1


## An open place where one of the two choices soon goes wrong: [edge, what it
## must be], or [].
static func trial(at: Dictionary, clues: PackedInt32Array, state: PackedByteArray) -> Array:
	# Next to what is known first: that is where people look too.
	for turn in 2:
		for edge in state.size():
			if state[edge] != OPEN:
				continue
			var beside := false
			for post in posts(at, edge):
				beside = beside or count(at, state, post) > 0
			if beside == (turn == 1):
				continue
			for put: int in [FENCE, GAP]:
				var other := state.duplicate()
				other[edge] = put
				if not settle(at, clues, other, Array(at.nodes[edge])):
					return [edge, FENCE + GAP - put]
	return []


## Solves as far as certain thoughts go. Returns [solved, rings, trials].
static func solve(at: Dictionary, clues: PackedInt32Array, trials: int) -> Array:
	var state := PackedByteArray()
	state.resize(at.edges)
	var rings := 0
	var used := 0
	var line := range(at.sides.size())
	while true:
		if not settle(at, clues, state, line):
			return [false, rings, used]
		if solved(at, clues, state):
			return [true, rings, used]
		var edge := early_ring(at, clues, state)
		var put := GAP
		if edge >= 0:
			rings += 1
		elif used < trials:
			var found := trial(at, clues, state)
			if found.is_empty():
				return [false, rings, used]
			used += 1
			edge = found[0]
			put = found[1]
		else:
			return [false, rings, used]
		state[edge] = put
		line = Array(at.nodes[edge])
	return []


## The next certain step for a player: what to put where, and why.
static func next(at: Dictionary, clues: PackedInt32Array, state: PackedByteArray) -> Dictionary:
	var fields := clues.size()
	var later := {}
	for node in at.sides.size():
		var open := []
		for edge in at.sides[node]:
			if state[edge] == OPEN:
				open.append(edge)
		if open.is_empty():
			continue
		var on := count(at, state, node)
		if node < fields:
			if clues[node] >= 0 and on + open.size() == clues[node]:
				return {"kind": NEEDS, "edges": open, "put": FENCE, "node": node}
			if on == clues[node] and later.is_empty():
				later = {"kind": FULL, "edges": open, "put": GAP, "node": node}
		elif on == 1 and open.size() == 1:
			return {"kind": GOES, "edges": open, "put": FENCE, "node": node}
		elif later.is_empty() or later.kind != FULL:
			if on == 2:
				later = {"kind": MEETS, "edges": open, "put": GAP, "node": node}
			elif on == 0 and open.size() == 1:
				later = {"kind": STOPS, "edges": open, "put": GAP, "node": node}
	if not later.is_empty():
		return later
	var edge := early_ring(at, clues, state)
	if edge >= 0:
		return {"kind": RING, "edges": [edge], "put": GAP, "node": -1}
	var found := trial(at, clues, state)
	if found.is_empty():
		return {}
	return {"kind": TRY, "edges": [found[0]], "put": found[1], "node": -1}


## A lump of fields in one piece, without holes and never touching itself at a
## corner, so its rim is one ring.
static func lump(rng: RandomNumberGenerator, wide: int, size: int) -> String:
	const ROUND := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0)]
	var inside := {Vector2i(rng.randi_range(0, wide - 1), rng.randi_range(0, wide - 1)): true}
	for go in 900:
		if inside.size() >= size:
			break
		var at := Vector2i(rng.randi_range(0, wide - 1), rng.randi_range(0, wide - 1))
		if inside.has(at):
			continue
		var turns := 0
		var beside := 0
		for i in 8:
			if inside.has(at + ROUND[i]):
				if i % 2:
					beside += 1
				if not inside.has(at + ROUND[posmod(i - 1, 8)]):
					turns += 1
		if turns == 1 and beside >= 1 and (beside == 1 or rng.randf() < 0.25):
			inside[at] = true
	var text := ""
	for i in wide * wide:
		text += "1" if inside.has(Vector2i(i % wide, i / wide)) else "0"
	return text
