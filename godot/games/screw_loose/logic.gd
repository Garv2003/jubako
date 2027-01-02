extends RefCounted
## The rules of Screw Loose, and boards that can be solved. The board is 100 by
## 100. A plate with two or more screws stays; with one it hangs from it, its
## weight below; with none it is gone. Plates hide the screws below them.

const SIDE := 100.0
const HEAD := 4.0  # radius of a screw
const HIDDEN := 2.2  # a screw this near to a plate above cannot be reached
const THREE := 3
const NONE := -1

## Outlines and the places for screws.
const SHAPES := [
	[[-21, -6.5, 21, -6.5, 21, 6.5, -21, 6.5], [-14.5, 0, 14.5, 0]],
	[[-14.5, -6.5, 14.5, -6.5, 14.5, 6.5, -14.5, 6.5], [-8, 0, 8, 0]],
	[[-14, -14, 14, -14, 14, 14, -14, 14], [-7.5, -7.5, 7.5, 7.5]],
	[[-14, -14, 14, -14, 14, 14, -14, 14], [-7.5, -7.5, 7.5, -7.5, 7.5, 7.5, -7.5, 7.5]],
	[[-23, -11, 23, -11, 23, 11, -23, 11], [-16.5, -4.5, 16.5, -4.5, 16.5, 4.5, -16.5, 4.5]],
	[[-16, -16, -3, -16, -3, 3, 16, 3, 16, 16, -16, 16], [-9.5, -9.5, -9.5, 9.5, 9.5, 9.5]],
	[[-20, -14, 20, -14, 20, -1, 6.5, -1, 6.5, 16, -6.5, 16, -6.5, -1, -20, -1], [-13.5, -7.5, 13.5, -7.5, 0, 9.5]],
	[[-19, 13, 0, -20, 19, 13], [-9.5, 7, 0, -7.5, 9.5, 7]],
	[[-7, -17, 7, -17, 17, -7, 17, 7, 7, 17, -7, 17, -17, 7, -17, -7], [0, -10, 8.7, 5, -8.7, 5]],
	[[-27, -6.5, 27, -6.5, 27, 6.5, -27, 6.5], [-20.5, 0, 0, 0, 20.5, 0]],
	[[-18, -14, -5, -14, -5, 1, 5, 1, 5, -14, 18, -14, 18, 14, -18, 14], [-11.5, -7.5, 11.5, -7.5, 0, 7.5]],
]


## What a level asks for: [screws, kinds of sign, most spares its answer needs,
## whether plates overlap, spare places].
static func plan(level: int) -> Array:
	match level:
		1:
			return [6, 2, 0, false, 5]
		2:
			return [9, 3, 1, false, 5]
		3:
			return [9, 3, 2, true, 5]
		4:
			return [12, 3, 2, true, 5]
		5:
			return [12, 4, 3, true, 5]
	var ease: bool = level % 5 == 0  # a rest now and then
	var screws := mini(15 + (level - 6) / 4 * 3, 33) - (6 if ease and level > 12 else 0)
	return [screws, 4 if level < 10 else 5 if level < 18 else 6, 3, true, 5 if level < 12 else 4 if level < 26 or ease else 3]


static var _seeds := PackedInt32Array()


## seeds.txt holds one number for each level, chosen by generate.gd: a board that
## is made at the first go and is as hard as it should be. After the last level
## the later half comes back with other signs.
static func make(level: int) -> Dictionary:
	if _seeds.is_empty():
		for word in FileAccess.get_file_as_string("res://games/screw_loose/seeds.txt").replace("\r", "").split(" ", false):
			_seeds.append(int(word))
	var count := _seeds.size()
	if level <= count:
		return build(level, _seeds[level - 1])
	var half := count / 2
	var past := level - count - 1
	return build(count - half + past % half + 1, _seeds[count - half + past % half], 1 + past / half)


static func build(level: int, number: int, again := 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var asked := plan(level)
	var board := _plates(asked, rng, level)
	if board.is_empty():
		return {}
	board.room = asked[4]
	_cover(board)
	if again > 0:
		rng.seed = number + again * 1009
	return board if _signs(board, asked, rng) else {}


static var _outlines: Array = SHAPES.map(func(one: Array) -> PackedVector2Array: return _pairs(one[0]))
static var _screws: Array = SHAPES.map(func(one: Array) -> PackedVector2Array: return _pairs(one[1]))
static var _middles: Array = _outlines.map(func(line: PackedVector2Array) -> Vector2: return _middle(line))


static func outline(shape: int) -> PackedVector2Array:
	return _outlines[shape]


static func _pairs(list: Array) -> PackedVector2Array:
	var found := PackedVector2Array()
	for i in range(0, list.size(), 2):
		found.append(Vector2(list[i], list[i + 1]))
	return found


static func _middle(line: PackedVector2Array) -> Vector2:
	var area := 0.0
	var sum := Vector2.ZERO
	for i in line.size():
		var j := (i + 1) % line.size()
		var part := line[i].cross(line[j])
		area += part
		sum += (line[i] + line[j]) * part
	return sum / (3.0 * area)


## How a plate hangs from one of its screws.
static func hung(shape: int, place: Transform2D, spot: Vector2) -> Transform2D:
	var down: Vector2 = _middles[shape] - spot
	if down.length() < 0.5:
		return place
	var angle := PI / 2.0 - down.angle()
	var turned := Transform2D(angle, Vector2.ZERO)
	return Transform2D(angle, place * spot - turned * spot)


## Distance from a point to an outline, negative inside.
static func far(line: PackedVector2Array, at: Vector2) -> float:
	var least := INF
	for i in line.size():
		least = minf(least, at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, line[i - 1], line[i])))
	return -sqrt(least) if Geometry2D.is_point_in_polygon(at, line) else sqrt(least)


## Lays plates from the back to the front.
static func _plates(asked: Array, rng: RandomNumberGenerator, level: int) -> Dictionary:
	var plates := []  # [shape, place]
	var spots := PackedVector2Array()  # every screw
	var of := PackedInt32Array()  # its plate
	var lines := []
	var tries := 0
	while spots.size() < asked[0]:
		tries += 1
		if tries > 450:
			return {}
		var shape := rng.randi_range(0, mini(level + 4, SHAPES.size() - 1))
		var screws: PackedVector2Array = _screws[shape]
		var left: int = asked[0] - spots.size()
		if screws.size() > left or left - screws.size() == 1:
			continue
		var angle := rng.randi_range(0, 11) * PI / 6.0 if level > 2 else rng.randi_range(0, 3) * PI / 2.0
		var place := Transform2D(angle, Vector2(rng.randf_range(14, SIDE - 14), rng.randf_range(14, SIDE - 16)))
		var line := place * outline(shape)
		if not _inside(line, 1.0):
			continue
		var good := true
		var hides := 0
		for i in spots.size():
			if spots[i].distance_squared_to(place.origin) > 1100.0:
				continue
			var gap := far(line, spots[i])
			if gap < HEAD + 0.6 and (gap > -2.0 or not asked[3]):
				good = false  # half hidden is neither
				break
			hides += int(gap < 0.0)
		if not good or hides > 5:
			continue
		if not asked[3]:
			good = not lines.any(func(other: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(other, line).is_empty())
		elif plates.size() > 1 and hides == 0 and tries % 8 != 0:
			good = false  # mostly those that hide something
		if not good:
			continue
		for spot in screws:  # wherever it may hang, it stays on the board
			if not _inside(hung(shape, place, spot) * outline(shape), -2.0):
				good = false
				break
		if not good:
			continue
		for spot in screws:
			spots.append(place * spot)
			of.append(plates.size())
		plates.append([shape, place])
		lines.append(line)
	return {"plates": plates, "spots": spots, "of": of}


static func _inside(line: PackedVector2Array, edge: float) -> bool:
	for at in line:
		if at.x < edge or at.y < edge or at.x > SIDE - edge or at.y > SIDE - edge:
			return false
	return true


## Which screws each plate hides, for every way it can lie: `hide[plate]` is
## [as built, hanging from its first screw, from its second ...], `own[plate]`
## its screws.
static func _cover(board: Dictionary) -> void:
	var hide := []
	var own := []
	for p: int in board.plates.size():
		var mine := PackedInt32Array()
		for i: int in board.of.size():
			if board.of[i] == p:
				mine.append(i)
		own.append(mine)
		var ways := PackedInt64Array()
		for k in range(-1, mine.size()):
			ways.append(_hides(board, p, pose(board, p, mine[k] if k >= 0 else NONE)))
		hide.append(ways)
	board.hide = hide
	board.own = own


static func _hides(board: Dictionary, p: int, place: Transform2D) -> int:
	var line := place * outline(board.plates[p][0])
	var middle := place * Vector2.ZERO
	var mask := 0
	for i: int in board.of.size():
		if board.of[i] >= p:
			break
		if board.spots[i].distance_squared_to(middle) < 1100.0 and far(line, board.spots[i]) < HIDDEN:
			mask |= 1 << i
	return mask


## How plate `p` lies when only screw `last` holds it, or as built with NONE.
static func pose(board: Dictionary, p: int, last: int) -> Transform2D:
	var shape: int = board.plates[p][0]
	var place: Transform2D = board.plates[p][1]
	return place if last == NONE else hung(shape, place, place.affine_inverse() * board.spots[last])


## The screws that are still in plate `p`.
static func holding(board: Dictionary, out: int, p: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	for i: int in board.own[p]:
		if not out >> i & 1:
			found.append(i)
	return found


## Bits of all screws that a plate hides now.
static func hidden(board: Dictionary, out: int) -> int:
	var mask := 0
	for p: int in board.own.size():
		var left := 0
		var last := 0
		var mine: PackedInt32Array = board.own[p]
		for k in mine.size():
			if not out >> mine[k] & 1:
				left += 1
				last = k
		if left > 0:
			mask |= board.hide[p][last + 1 if left == 1 else 0]
	return mask


static func open_screws(board: Dictionary, out: int) -> PackedInt32Array:
	var mask := hidden(board, out) | out
	var found := PackedInt32Array()
	for i: int in board.of.size():
		if not mask >> i & 1:
			found.append(i)
	return found


## Chooses an order in which all screws come out, then gives them signs, and a
## row of boxes, so that this order needs no more spare places than asked for.
static func _signs(board: Dictionary, asked: Array, rng: RandomNumberGenerator) -> bool:
	var many: int = asked[0]
	var order := PackedInt32Array()
	var out := 0
	while order.size() < many:
		var can := open_screws(board, out)
		if can.is_empty():
			return false
		var next := can[rng.randi_range(0, can.size() - 1)]
		order.append(next)
		out |= 1 << next
	var boxes := PackedInt32Array()
	for i in many / THREE:
		var sign := rng.randi_range(0, asked[1] - 1)
		while i < asked[1] and boxes.has(sign) or i > 0 and boxes[-1] == sign or i > 1 and asked[1] > 2 and boxes[-2] == sign:
			sign = (sign + 1) % asked[1]
			if i >= asked[1] and asked[1] < 3:
				break
		boxes.append(sign)
	var signs := PackedInt32Array()
	signs.resize(many)
	var full := PackedInt32Array()
	full.resize(boxes.size())
	for i in order:
		# Boxes that stand open now, and those to come.
		var now := []
		var later := []
		var waiting := 0
		for b in boxes.size():
			if full[b] < THREE and now.size() < 2:
				now.append(b)
			elif full[b] < THREE:
				if later.size() < 3 and not now.any(func(other: int) -> bool: return boxes[other] == boxes[b]) and not later.any(func(other: int) -> bool: return boxes[other] == boxes[b]):
					later.append(b)
				waiting += full[b]
			elif now.size() == 2:
				waiting += THREE
		var to: int = now[rng.randi_range(0, now.size() - 1)]
		if waiting < asked[2] and not later.is_empty() and rng.randf() < 0.55:
			to = later[rng.randi_range(0, later.size() - 1)]
		full[to] += 1
		signs[i] = boxes[to]
	board.boxes = boxes
	board.signs = signs
	board.answer = order
	var state := start(board)
	for i in order:
		if take(board, state, i).is_empty():
			return false
	return state.out == (1 << many) - 1


# --- Playing ----------------------------------------------------------------------

## `out` has a bit for every screw taken; `open` is [sign, how many] twice;
## `spare` holds signs or NONE; `next` counts boxes that came.
static func start(board: Dictionary) -> Dictionary:
	var spare := PackedInt32Array()
	spare.resize(board.room)
	spare.fill(NONE)
	return {"out": 0, "open": [[board.boxes[0], 0], [board.boxes[1], 0]], "spare": spare, "next": 2}


static func copy(state: Dictionary) -> Dictionary:
	return state.duplicate(true)


## Takes a screw out. Gives back what happened, or [] when there is no room:
## ["box", screw, which, place], ["spare", screw, place], ["close", which],
## ["come", which, sign], ["hop", from, which, place].
static func take(board: Dictionary, state: Dictionary, i: int) -> Array:
	var sign: int = board.signs[i]
	var story := []
	for which in 2:
		if state.open[which][0] == sign and state.open[which][1] < THREE:
			story.append(["box", i, which, state.open[which][1]])
			state.open[which][1] += 1
			break
	if story.is_empty():
		var place: int = state.spare.find(NONE)
		if place < 0:
			return []
		state.spare[place] = sign
		story.append(["spare", i, place])
	state.out |= 1 << i
	var again := true
	while again:
		again = false
		for which in 2:
			if state.open[which][1] < THREE:
				continue
			again = true
			story.append(["close", which])
			state.open[which] = [NONE, 0]
			if state.next < board.boxes.size():
				state.open[which] = [board.boxes[state.next], 0]
				state.next += 1
				story.append(["come", which, state.open[which][0]])
				for place: int in board.room:
					if state.spare[place] == state.open[which][0] and state.open[which][1] < THREE:
						story.append(["hop", place, which, state.open[which][1]])
						state.spare[place] = NONE
						state.open[which][1] += 1
	return story


static func fits(board: Dictionary, state: Dictionary, i: int) -> bool:
	return state.spare.has(NONE) or state.open[0][0] == board.signs[i] or state.open[1][0] == board.signs[i]


## Looks for an order that takes out the rest. It can stop and go on later, so
## that no frame takes long: call ponder() until `done`; `path` is empty if there
## is no way left.
static func thought(board: Dictionary, state: Dictionary) -> Dictionary:
	return {"done": false, "path": PackedInt32Array(), "seen": {state.out: true}, "stack": [[copy(state), _sorted(board, state), 0]]}


static func ponder(board: Dictionary, mind: Dictionary, most := 60) -> void:
	var all: int = (1 << board.of.size()) - 1
	var stack: Array = mind.stack
	while not stack.is_empty() and most > 0:
		var here: Array = stack[-1]
		if here[0].out == all:
			for k in stack.size() - 1:
				mind.path.append(stack[k][1][stack[k][2] - 1])
			mind.done = true
			return
		if here[2] >= here[1].size():
			stack.pop_back()
			continue
		var i: int = here[1][here[2]]
		here[2] += 1
		if mind.seen.has(here[0].out | 1 << i):
			continue
		most -= 1
		var after := copy(here[0])
		take(board, after, i)
		mind.seen[after.out] = true
		stack.append([after, _sorted(board, after), 0])
	mind.done = stack.is_empty()


static func solve(board: Dictionary, state: Dictionary) -> PackedInt32Array:
	var mind := thought(board, state)
	while not mind.done and mind.seen.size() < 20000:
		ponder(board, mind)
	return mind.path


## First what goes straight into a box, then as the board was made.
static func _sorted(board: Dictionary, state: Dictionary) -> Array:
	var ranked := []
	for i in open_screws(board, state.out):
		if fits(board, state, i):
			var straight: bool = state.open[0][0] == board.signs[i] or state.open[1][0] == board.signs[i]
			ranked.append([board.answer.find(i) + (0 if straight else 100), i])
	ranked.sort()
	return ranked.map(func(one: Array) -> int: return one[1])
