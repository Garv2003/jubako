extends RefCounted
## The rules of Ant Line, and levels that can be solved. A row of ants takes as
## many crumbs of its sign as it has ants. Walls stand on three sides, so they
## come in from below and only reach what lies open. Ants that
## find none wait on a leaf and go on by themselves when one comes free. A level
## is made by playing it: that order of rows is its answer.

const Pictures := preload("res://games/ant_line/pictures.gd")

const NONE := -1
const PATH := "res://games/ant_line/seeds.txt"

static var _seeds := PackedInt32Array()


## [picture, nests, leaves, ants in a row, how often a row is too long, how often
## rows needed one after another stand in one nest, whether the ground is full, and of two kinds].
## With the last near 1 the other nests show rows whose time has not come.
static func plan(level: int) -> Array:
	if level <= 5:
		return [level - 1, 3, 4, 9, [0.0, 0.0, 0.3, 0.4, 0.5][level - 1], 0.0, false, false]
	var big := Pictures.LIST.size() - Pictures.SMALL
	var picture := Pictures.SMALL + (level - 6) % big
	var ease: bool = level % 5 == 0  # a rest now and then
	return [picture, 4 if level < 20 else 5, 4 if level < 9 else 3 if level < 27 or ease else 2, 12, 0.5 if ease else 0.7, 0.3 if ease else minf(0.4 + level * 0.01, 0.75), level > 10, level > 15 and level % 3 != 2]


static func make(level: int) -> Dictionary:
	if _seeds.is_empty():
		for word in FileAccess.get_file_as_string(PATH).replace("\r", "").split(" ", false):
			_seeds.append(int(word))
	var count := _seeds.size()
	if level <= count:
		return build(level, _seeds[level - 1])
	# After the last one the later half comes back with other signs and nests.
	var half := count / 2
	var past := level - count - 1
	return _again(build(count - half + past % half + 1, _seeds[count - half + past % half]), 1 + past / half)


## The same picture with every sign changed for another, and the nests moved on.
static func _again(board: Dictionary, look: int) -> Dictionary:
	for at: int in board.cells.size():
		if board.cells[at] != NONE:
			board.cells[at] = (board.cells[at] + look) % 6
	var many: int = board.nests.size()
	var moved := []
	for nest in many:
		moved.append(board.nests[(nest + look / 6) % many].map(func(row: Array) -> Array: return [(row[0] + look) % 6, row[1]]))
	board.nests = moved
	for k: int in board.answer.size():
		board.answer[k] = posmod(board.answer[k] - look / 6, many)
	return board


## {cells, wide, tall, leaves, nests: lists of [sign, ants], answer: nests in the
## order to send them}
static func build(level: int, number: int, asked := plan(level)) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var picture := Pictures.get_picture(asked[0])
	var signs := range(6)
	for i in range(5, 0, -1):
		var j := rng.randi_range(0, i)
		var kept: int = signs[i]
		signs[i] = signs[j]
		signs[j] = kept
	var cells := PackedInt32Array()
	for y: int in picture.tall:
		for x: int in picture.wide:
			var part: int = picture.cells[y * picture.wide + x]
			if part < 0 and asked[6]:
				# Two kinds of ground, in slanting bands.
				part = picture.parts + int(asked[7] and (x + y * 2) / 5 % 2 == 1 and picture.parts < 5)
			cells.append(NONE if part < 0 else signs[part])
	var board := {"cells": cells, "wide": picture.wide, "tall": picture.tall, "leaves": asked[2], "nests": [], "answer": PackedInt32Array()}
	for i: int in asked[1]:
		board.nests.append([])
	var state := start(board)
	var nest := 0
	while state.left > 0:
		var chosen := _row(board, state, asked, rng)
		if chosen.is_empty():
			return {}
		if rng.randf() >= asked[5]:
			nest = (nest + rng.randi_range(1, asked[1] - 1)) % asked[1]
		board.nests[nest].append(chosen)
		board.answer.append(nest)
		if not _march(board, state, chosen[0], chosen[1], []):
			return {}
	return board if state.waiting.is_empty() and not board.nests.has([]) else {}


## The next row of ants: mostly as many as find a crumb, now and then more.
static func _row(board: Dictionary, state: Dictionary, asked: Array, rng: RandomNumberGenerator) -> Array:
	var left := {}
	for sign: int in state.cells:
		if sign != NONE:
			left[sign] = left.get(sign, 0) + 1
	for group: Array in state.waiting:
		left[group[0]] -= group[1]
	var can := []
	for sign: int in left:
		if left[sign] > 0 and not open_crumbs(board, state, sign).is_empty():
			can.append(sign)
	if can.is_empty():
		return []
	can.sort()
	# How many would find a crumb, one after the other.
	var sign: int = can[rng.randi_range(0, can.size() - 1)]
	var found := []
	_gather(board, copy(state), [sign, 999, NONE, 0], found)
	var pick := [sign, found.size()]
	var rest: int = left[pick[0]]
	var room: bool = state.waiting.size() < asked[2]
	var most: int = asked[3]
	var many := mini(pick[1], rng.randi_range(5, most))
	if room and rest > pick[1] and pick[1] < most and rng.randf() < asked[4]:
		many = mini(rest, rng.randi_range(pick[1] + 1, maxi(pick[1] + 4, most)))
		if rest - many < 4 and rest <= most + 4:
			many = rest
	elif rest - many < 3 and rest <= pick[1] and rest <= most + 4:
		many = rest
	return [pick[0], many]


# --- Playing ----------------------------------------------------------------------

## `air` marks empty places joined to the open side below; `sent` counts rows gone from
## each nest; `waiting` holds [sign, ants, leaf, nest].
static func start(board: Dictionary) -> Dictionary:
	var air := PackedByteArray()
	air.resize(board.cells.size())
	var state := {"cells": board.cells.duplicate(), "air": air, "left": 0, "waiting": [], "sent": PackedInt32Array()}
	state.sent.resize(board.nests.size())
	for at: int in board.cells.size():
		state.left += int(board.cells[at] != NONE)
	var wide: int = board.wide
	for at: int in board.cells.size():
		var x := at % wide
		var y := at / wide
		if board.cells[at] == NONE and y == board.tall - 1:
			_breathe(board, state, at)
	return state


static func copy(state: Dictionary) -> Dictionary:
	return {"cells": state.cells.duplicate(), "air": state.air.duplicate(), "left": state.left, "waiting": state.waiting.duplicate(true), "sent": state.sent.duplicate()}


static func beside(board: Dictionary, at: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	var wide: int = board.wide
	var x := at % wide
	if x > 0:
		found.append(at - 1)
	if x < wide - 1:
		found.append(at + 1)
	if at >= wide:
		found.append(at - wide)
	if at + wide < board.cells.size():
		found.append(at + wide)
	return found


## Air gets into an empty place, and on from there.
static func _breathe(board: Dictionary, state: Dictionary, at: int) -> void:
	if state.air[at]:
		return
	state.air[at] = 1
	var open := [at]
	while not open.is_empty():
		for next in beside(board, open.pop_back()):
			if state.cells[next] == NONE and not state.air[next]:
				state.air[next] = 1
				open.append(next)


static func is_open(board: Dictionary, state: Dictionary, at: int) -> bool:
	var wide: int = board.wide
	var x := at % wide
	if at + wide >= state.cells.size():
		return true
	return state.air[at + wide] or x > 0 and state.air[at - 1] or x < wide - 1 and state.air[at + 1] or at >= wide and state.air[at - wide]


## Crumbs of a sign that lie open, the lowest first, as the ants come from there.
static func open_crumbs(board: Dictionary, state: Dictionary, sign: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	var at: int = state.cells.rfind(sign)
	while at >= 0:
		if is_open(board, state, at):
			found.append(at)
		at = state.cells.rfind(sign, at - 1) if at > 0 else -1
	return found


## Lets a row go. `story` gets [crumb, leaf it waited on or NONE, nest] for each crumb in turn.
## False when some ants would have to wait and no leaf is free.
static func _march(board: Dictionary, state: Dictionary, sign: int, many: int, story: Array, nest := 0) -> bool:
	var group := [sign, many, NONE, nest]
	_gather(board, state, group, story)
	if group[1] > 0:
		var taken: Array = state.waiting.map(func(one: Array) -> int: return one[2])
		for leaf: int in board.leaves:
			if not taken.has(leaf):
				group[2] = leaf
				break
		if group[2] == NONE:
			return false
		state.waiting.append(group)
	# Those on the leaves look again whenever something has gone.
	var again := true
	while again:
		again = false
		for one: Array in state.waiting.duplicate():
			if _gather(board, state, one, story):
				again = true
			if one[1] == 0:
				state.waiting.erase(one)
	return true


static func _gather(board: Dictionary, state: Dictionary, group: Array, story: Array) -> bool:
	var any := false
	while group[1] > 0:
		var open := open_crumbs(board, state, group[0])
		if open.is_empty():
			break
		for at in open.slice(0, group[1]):
			state.cells[at] = NONE
			_breathe(board, state, at)
			story.append([at, group[2], group[3]])
			group[1] -= 1
			state.left -= 1
			any = true
	return any


static func front(board: Dictionary, state: Dictionary, nest: int, deep := 0) -> Array:
	var at: int = state.sent[nest] + deep
	return board.nests[nest][at] if at < board.nests[nest].size() else []


## Sends the front row of a nest. Returns the crumbs taken, or null when there
## is no row, or no leaf for those who would have to wait.
static func send(board: Dictionary, state: Dictionary, nest: int) -> Variant:
	var row := front(board, state, nest)
	if row.is_empty():
		return null
	# A full house only matters if somebody is left over.
	var story := []
	if state.waiting.size() >= board.leaves:
		var after := copy(state)
		if not _march(board, after, row[0], row[1], [], nest):
			return null
	_march(board, state, row[0], row[1], story, nest)
	state.sent[nest] += 1
	return story


## Looks for an order that works, a little at a time: see ponder(). `path` holds
## nests, and is empty if there is no way left.
static func thought(board: Dictionary, state: Dictionary) -> Dictionary:
	return {"done": false, "path": PackedInt32Array(), "seen": {}, "stack": [[copy(state), _sorted(board, state), 0]]}


static func ponder(board: Dictionary, mind: Dictionary, most := 6) -> void:
	var stack: Array = mind.stack
	while not stack.is_empty() and most > 0:
		var here: Array = stack[-1]
		if here[0].left == 0:
			for k in stack.size() - 1:
				mind.path.append(stack[k][1][stack[k][2] - 1])
			mind.done = true
			return
		if here[2] >= here[1].size():
			stack.pop_back()
			continue
		var nest: int = here[1][here[2]]
		here[2] += 1
		most -= 1
		var after := copy(here[0])
		if send(board, after, nest) == null:
			continue
		var key := hash([after.sent, after.cells])
		if not mind.seen.has(key):
			mind.seen[key] = true
			stack.append([after, _sorted(board, after), 0])
	mind.done = stack.is_empty()


## The nest whose turn it was when the level was made comes first.
static func _sorted(board: Dictionary, state: Dictionary) -> Array:
	var turn := {}
	var counts := PackedInt32Array()
	counts.resize(board.nests.size())
	for k: int in board.answer.size():
		var nest: int = board.answer[k]
		if counts[nest] == state.sent[nest]:
			turn[nest] = k
		counts[nest] += 1
	var found := turn.keys()
	found.sort_custom(func(a: int, b: int) -> bool: return turn[a] < turn[b])
	return found
