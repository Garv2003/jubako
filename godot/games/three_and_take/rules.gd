extends RefCounted
## Three and Take: nine pieces each on 24 points. Lay them in turn, then slide
## one step along a line. Every new row of three lifts one rival piece off, but
## not out of a row while another can be taken. Two rows made at once lift one.
## A side with three pieces left may jump to any free point. A side with two
## pieces, or no move, has lost.
## A move is from * 64 + to, with HAND as `from` to lay and TAKE to lift.
## Position: [turn, winner: -1 none, 0, 1, 2 draw, points of side 0, of side 1,
## still in hand 0, 1, a piece must be lifted, slides since the last take, moves
## made, reason, then a number for every position since the last lay or take]

const LEVELS := [
	{"far": 1.0, "blind": 0.32, "nodes": 3000, "spread": 6},
	{"far": 1.45, "blind": 0.21, "nodes": 3000, "spread": 5, "sway": 0.4},
	{"far": 2.0, "blind": 0.17, "nodes": 3000, "spread": 3, "sway": 1.0},
	{"far": 2.75, "blind": 0.1, "nodes": 3000, "spread": 1, "sway": 1.1},
	{"depth": 8, "nodes": 3000, "slip": 0.0, "spread": 0},
]
enum { FEW, STUCK, AGAIN, QUIET }
const HAND := 63
const TAKE := 62
const HEAD := 10
const LIMIT := 50  # slides without a take, then a draw
## Three squares, each clockwise from its top left corner, outside first.
const LINES := [
	[0, 1, 2], [2, 3, 4], [4, 5, 6], [6, 7, 0],
	[8, 9, 10], [10, 11, 12], [12, 13, 14], [14, 15, 8],
	[16, 17, 18], [18, 19, 20], [20, 21, 22], [22, 23, 16],
	[1, 9, 17], [3, 11, 19], [5, 13, 21], [7, 15, 23],
]
const COUNT := 24
const ALL := (1 << 24) - 1

static var links := []  # point -> points one step away
static var near := PackedInt64Array()  # the same as bits
static var _rows := PackedInt64Array()  # every line as bits
static var _of := []  # point -> the other two points of each of its lines, as bits


func _init() -> void:
	if not links.is_empty():
		return
	var steps := []
	for i in COUNT:
		steps.append(PackedInt32Array())
		near.append(0)
		_of.append(PackedInt64Array())
	for line: Array in LINES:
		var bits: int = 1 << line[0] | 1 << line[1] | 1 << line[2]
		_rows.append(bits)
		for i in 3:
			_of[line[i]].append(bits & ~(1 << line[i]))
		for pair in [[0, 1], [1, 0], [1, 2], [2, 1]]:
			steps[line[pair[0]]].append(line[pair[1]])
			near[line[pair[0]]] |= 1 << line[pair[1]]
	links = steps


func start(_kind: int, starter: int) -> PackedInt64Array:
	return PackedInt64Array([starter, -1, 0, 0, 9, 9, 0, 0, 0, 0])


func turn(pos: PackedInt64Array) -> int:
	return pos[0] if pos[1] < 0 else -1


static func count(bits: int) -> int:
	var total := 0
	while bits != 0:
		bits &= bits - 1
		total += 1
	return total


## Whether these points hold a full row through `at`, which need not be set.
static func rows(points: int, at: int) -> bool:
	for pair in _of[at]:
		if points & pair == pair:
			return true
	return false


static func flies(pos: PackedInt64Array, side: int) -> bool:
	return pos[4 + side] == 0 and count(pos[2 + side]) == 3


func moves(pos: PackedInt64Array) -> PackedInt32Array:
	return _list(pos, 0)


## Moves onto the points in `hot` come first.
func _list(pos: PackedInt64Array, hot: int) -> PackedInt32Array:
	var side := pos[0]
	var own := pos[2 + side]
	var foe := pos[3 - side]
	var found := PackedInt32Array()
	if pos[6] == 1:
		for at in COUNT:
			if (foe >> at) & 1 and not rows(foe, at):
				found.append(TAKE * 64 + at)
		if found.is_empty():
			for at in COUNT:
				if (foe >> at) & 1:
					found.append(TAKE * 64 + at)
		return found
	var free := ALL & ~(own | foe)
	var rest := PackedInt32Array()
	if pos[4 + side] > 0:
		for at in COUNT:
			if (free >> at) & 1:
				if (hot >> at) & 1:
					found.append(HAND * 64 + at)
				else:
					rest.append(HAND * 64 + at)
		found.append_array(rest)
		return found
	var jump := count(own) == 3
	for from in COUNT:
		if not (own >> from) & 1:
			continue
		if jump:
			for to in COUNT:
				if (free >> to) & 1:
					if (hot >> to) & 1:
						found.append(from * 64 + to)
					else:
						rest.append(from * 64 + to)
		elif near[from] & free:
			for to in links[from]:
				if (free >> to) & 1:
					if (hot >> to) & 1:
						found.append(from * 64 + to)
					else:
						rest.append(from * 64 + to)
	found.append_array(rest)
	return found


## Free points that complete a row of three for these.
static func wanted(own: int, full: int) -> int:
	var found := 0
	for row in _rows:
		var gap := row & ~own
		if gap & (gap - 1) == 0:
			found |= gap
	return found & ~full


func ideas(pos: PackedInt64Array) -> PackedInt32Array:
	var full := pos[2] | pos[3]
	return _list(pos, wanted(pos[2], full) | wanted(pos[3], full))


static func _key(pos: PackedInt64Array) -> int:
	return pos[2] | pos[3] << 24 | pos[0] << 48 | 1 << 50


func play(pos: PackedInt64Array, move: int) -> PackedInt64Array:
	var next := pos.duplicate()
	var side := pos[0]
	var from := move >> 6
	var to := move & 63
	next[8] += 1
	if from == TAKE:
		next[3 - side] &= ~(1 << to)
		next[6] = 0
		next[7] = 0
		next[0] = 1 - side
		next.resize(HEAD)
		if count(next[3 - side]) + next[5 - side] < 3:
			next[1] = side
			next[9] = FEW
			return next
	else:
		if from == HAND:
			next[4 + side] -= 1
			next.resize(HEAD)
		else:
			next[2 + side] &= ~(1 << from)
			next[7] += 1
		var made := rows(next[2 + side], to)
		next[2 + side] |= 1 << to
		if made:
			next[6] = 1
			return next
		next[0] = 1 - side
	var key := _key(next)
	next.append(key)
	if not _can_move(next):
		next[1] = side
		next[9] = STUCK
	elif next[7] >= LIMIT:
		next[1] = 2
		next[9] = QUIET
	elif next.size() > HEAD + 7 and next.slice(HEAD).count(key) >= 3:
		next[1] = 2
		next[9] = AGAIN
	return next


func _can_move(pos: PackedInt64Array) -> bool:
	var side := pos[0]
	if pos[4 + side] > 0:
		return true
	var own := pos[2 + side]
	var free := ALL & ~(pos[2] | pos[3])
	if count(own) == 3:
		return free != 0
	for from in COUNT:
		if (own >> from) & 1 and near[from] & free:
			return true
	return false


func loud(pos: PackedInt64Array) -> bool:
	return pos[6] == 1


func value(pos: PackedInt64Array) -> int:
	if pos[1] >= 0:
		return 0 if pos[1] == 2 else (600000 - pos[8] * 100) * (1 if pos[1] == 0 else -1)
	var a := pos[2]
	var b := pos[3]
	var full := a | b
	var total := 30 * (count(a) + pos[4] - count(b) - pos[5])
	for row in _rows:
		var x := row & a
		var y := row & b
		if y == 0 and x != 0:
			if x == row:
				total += 9
			elif x & (x - 1):
				total += 5
		elif x == 0 and y != 0:
			if y == row:
				total -= 9
			elif y & (y - 1):
				total -= 5
	# Room to move, which decides more matches than anything once all are laid.
	var free := ALL & ~full
	var room := 0
	for at in COUNT:
		if (a >> at) & 1:
			room += count(near[at] & free) if near[at] & free else -1
		elif (b >> at) & 1:
			room -= count(near[at] & free) if near[at] & free else -1
	total += room
	# The side to move can close a row at once.
	var own := pos[2 + pos[0]]
	if pos[6] == 1:
		total += 28 if pos[0] == 0 else -28
	elif pos[4 + pos[0]] > 0 and wanted(own, full):
		total += 16 if pos[0] == 0 else -16
	return total


func result(pos: PackedInt64Array) -> int:
	return pos[1]


func why(pos: PackedInt64Array) -> int:
	return pos[9]
