extends RefCounted
## Makes and checks the gardens. A garden is a string of letters, one for each
## square, that says which vine grows there. No vine lies beside itself, so its
## two ends are the squares with only one neighbour of the same letter.

const WAYS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]


## The vines as lists of squares, from end to end.
static func vines(text: String) -> Array:
	var side := int(sqrt(text.length()))
	var found := []
	for k in 26:
		var first := -1
		for cell in text.length():
			if text.unicode_at(cell) == 97 + k and _same(text, side, cell).size() == 1:
				first = cell
				break
		if first < 0:
			break
		var line: Array[int] = [first]
		while true:
			var on := _same(text, side, line[-1]).filter(func(cell: int) -> bool: return not cell in line)
			if on.is_empty():
				break
			line.append(on[0])
		found.append(line)
	return found


static func _same(text: String, side: int, cell: int) -> Array:
	return near(cell, side).filter(func(other: int) -> bool: return text[other] == text[cell])


static func near(cell: int, side: int) -> Array[int]:
	var found: Array[int] = []
	if cell >= side:
		found.append(cell - side)
	if cell % side < side - 1:
		found.append(cell + 1)
	if cell < side * side - side:
		found.append(cell + side)
	if cell % side > 0:
		found.append(cell - 1)
	return found


## In how many ways the board can be filled, counted square by square. Kept is
## only what crosses the edge between done and not done: five bits for each
## column, and for the square to the right. 0 is nothing, 1 to 15 a vine that
## comes from one of its flowers, 16 and up a loose piece whose other end is at
## that place of the edge.
static func ways(side: int, ends: Array) -> int:
	var sign := PackedInt32Array()
	sign.resize(side * side)
	for k in ends.size():
		sign[ends[k][0]] = k + 1
		sign[ends[k][1]] = k + 1
	var states := {0: 1}
	for cell in side * side:
		var x := cell % side
		var here := sign[cell]
		var right := x < side - 1
		var below := cell < side * side - side
		var next := {}
		for state: int in states:
			var many: int = states[state]
			var a := state >> (x * 5) & 31  # from above
			var b := state >> (side * 5) & 31  # from the left
			var rest := state & ~(31 << (x * 5)) & ~(31 << (side * 5))
			if here > 0:
				if a and b:
					continue
				var had := a | b
				if had >= 16:
					# The other end of the loose piece now comes from this flower.
					next[_put(rest, had - 16, here)] = next.get(_put(rest, had - 16, here), 0) + many
				elif had == here:
					next[rest] = next.get(rest, 0) + many
				elif had == 0:
					if below:
						var down: int = rest | here << (x * 5)
						next[down] = next.get(down, 0) + many
					if right:
						var on: int = rest | here << (side * 5)
						next[on] = next.get(on, 0) + many
			elif a and b:
				var to: int = rest
				if a < 16 and b < 16:
					if a != b:
						continue
				elif a < 16:
					to = _put(rest, b - 16, a)
				elif b < 16:
					to = _put(rest, a - 16, b)
				elif a - 16 == side:
					continue  # a ring
				else:
					to = _put(_put(rest, a - 16, b), b - 16, a)
				next[to] = next.get(to, 0) + many
			elif a or b:
				var had := a | b
				for place in ([x] if below else []) + ([side] if right else []):
					var to: int = rest | had << (place * 5)
					if had >= 16:
						to = _put(to, had - 16, 16 + place)
					next[to] = next.get(to, 0) + many
			elif below and right:
				var to: int = rest | (16 + side) << (x * 5) | (16 + x) << (side * 5)
				next[to] = next.get(to, 0) + many
		states = next
	return states.get(0, 0)


static func _put(state: int, place: int, value: int) -> int:
	return state & ~(31 << (place * 5)) | value << (place * 5)


## A walk over every square, shuffled, then cut wherever it would lie beside
## itself, and by chance a little earlier. "" when a piece came out too short.
static func make(rng: RandomNumberGenerator, side: int, longest: int) -> String:
	var walk: Array[int] = []
	for y in side:
		for x in side:
			walk.append(y * side + (x if y % 2 == 0 else side - 1 - x))
	for i in side * side * 5:
		if rng.randf() < 0.5:
			walk.reverse()
		var near_end := near(walk[-1], side)
		var at := walk.find(near_end[rng.randi() % near_end.size()])
		if at < walk.size() - 2:
			var tail := walk.slice(at + 1)
			tail.reverse()
			walk = walk.slice(0, at + 1)
			walk.append_array(tail)
	var letters := []
	letters.resize(side * side)
	letters.fill(-1)
	var piece := 0
	var length := 0
	var most := rng.randi_range(3, longest)
	for i in walk.size():
		var beside := 0
		for other in near(walk[i], side):
			if letters[other] == piece:
				beside += 1
		if beside > 1 or length >= most:
			if length < 3:
				return ""
			piece += 1
			length = 0
			most = rng.randi_range(3, longest)
		letters[walk[i]] = piece
		length += 1
	if length < 3:
		return ""
	return "".join(letters.map(func(k: int) -> String: return char(97 + k)))


## Squares walked beyond the straight way between the flowers.
static func detour(text: String) -> int:
	var side := int(sqrt(text.length()))
	var sum := 0
	for line in vines(text):
		var a: int = line[0]
		var b: int = line[-1]
		sum += line.size() - 1 - absi(a % side - b % side) - absi(a / side - b / side)
	return sum
