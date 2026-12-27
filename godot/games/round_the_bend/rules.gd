extends RefCounted
## Round the Bend: twelve pieces each on a 6 by 6 board with a loop at every
## corner, a small one for the second lines and a big one for the third lines.
## Step to any free neighbour, also slantwise. To take a piece, run along a line,
## round one loop or more, and land on it; every point on the way must be free,
## though a piece may cross the point it started from. The outer lines have no
## loops. Taking is never a must. The match ends when one side is gone, when a
## position comes up a third time or after 60 moves without a take, and then the
## side with more pieces has won.
## Points are y * 6 + x. A move is from * 64 + to.
## Position: [turn, winner: -1 none, 0, 1, 2 draw, points of side 0, of side 1,
## moves since a take, moves made, reason, then a number for every position since
## the last take]

const LEVELS := [
	{"far": 1.0, "blind": 0.41, "nodes": 2200, "spread": 10},
	{"far": 1.03, "blind": 0.25, "nodes": 2200, "spread": 9},
	{"far": 1.62, "blind": 0.2, "nodes": 2200, "spread": 7, "sway": 0.6},
	{"far": 2.6, "blind": 0.12, "nodes": 2200, "spread": 3, "sway": 1.0},
	{"depth": 6, "nodes": 2200, "slip": 0.0, "spread": 1},
]
enum { GONE, STUCK, AGAIN, QUIET }
const HEAD := 7
const LIMIT := 60
const SIZE := 6
const ALL := (1 << 36) - 1

static var near := PackedInt64Array()  # point -> its neighbours as bits
static var steps := []  # point -> neighbours
## point -> runs. A run is the points met one after another, and how many of
## them come before the first loop.
static var runs := []
static var _starts := []
## point -> how well it is placed: lines with loops that go through it
static var _good := PackedInt32Array()


func _init() -> void:
	if not runs.is_empty():
		return
	var found := []
	for at in SIZE * SIZE:
		var around := PackedInt32Array()
		var bits := 0
		for y in range(-1, 2):
			for x in range(-1, 2):
				var to := Vector2i(at % SIZE + x, at / SIZE + y)
				if (x != 0 or y != 0) and Rect2i(0, 0, SIZE, SIZE).has_point(to):
					around.append(to.y * SIZE + to.x)
					bits |= 1 << (to.y * SIZE + to.x)
		steps.append(around)
		near.append(bits)
		found.append([])
		_starts.append(PackedInt32Array())
		_good.append(int(at % SIZE not in [0, 5]) + int(at / SIZE not in [0, 5]))
	for ring in 2:
		var track := circuit(ring + 1)
		for i in 24:
			for way in [1, -1]:
				var run := PackedInt32Array()
				var before := -1
				for j in range(1, 25):
					var here := posmod(i + way * j, 24)
					# A loop lies between two lines of six points.
					var last := posmod(i + way * (j - 1), 24)
					if before < 0 and here / 6 != last / 6:
						before = j - 1
					run.append(track[here])
				found[track[i]].append(run)
				_starts[track[i]].append(before)
	runs = found


## The 24 points of one track in order: line `at` left to right, down its mirror
## line and so on, with a loop after every sixth.
static func circuit(at: int) -> PackedInt32Array:
	var far := 5 - at
	var track := PackedInt32Array()
	for i in 6:
		track.append(at * 6 + i)
	for i in 6:
		track.append(i * 6 + far)
	for i in 6:
		track.append(far * 6 + 5 - i)
	for i in 6:
		track.append((5 - i) * 6 + at)
	return track


func start(_kind: int, starter: int) -> PackedInt64Array:
	var pos := PackedInt64Array([starter, -1, 0xFFF << 24, 0xFFF, 0, 0, 0])
	pos.append(_key(pos))
	return pos


func turn(pos: PackedInt64Array) -> int:
	return pos[0] if pos[1] < 0 else -1


static func _key(pos: PackedInt64Array) -> int:
	return (pos[2] * 0x1E3779B97F4A7C15) ^ ((pos[3] * 2 + pos[0]) * 0x42B2AE3D27D4EB4F + 77)


static func count(bits: int) -> int:
	var total := 0
	while bits != 0:
		bits &= bits - 1
		total += 1
	return total


## Every piece that the one on `from` can take, as bits.
static func reach(from: int, own: int, foe: int) -> int:
	var got := 0
	var full := (own | foe) & ~(1 << from)
	var list: Array = runs[from]
	for i in list.size():
		var run: PackedInt32Array = list[i]
		var bend := _starts[from][i] as int
		var at := 0
		for to in run:
			if (full >> to) & 1:
				if at >= bend and (foe >> to) & 1:
					got |= 1 << to
				break
			at += 1
	return got


## Takes first.
func moves(pos: PackedInt64Array) -> PackedInt32Array:
	var own := pos[2 + pos[0]]
	var foe := pos[3 - pos[0]]
	var free := ALL & ~(own | foe)
	var found := PackedInt32Array()
	for from in 36:
		if (own >> from) & 1 and _good[from] > 0:
			var got := reach(from, own, foe)
			if got != 0:
				for to in 36:
					if (got >> to) & 1:
						found.append(from * 64 + to)
	for from in 36:
		if (own >> from) & 1 and near[from] & free:
			for to: int in steps[from]:
				if (free >> to) & 1:
					found.append(from * 64 + to)
	return found


func ideas(pos: PackedInt64Array) -> PackedInt32Array:
	return moves(pos)


func play(pos: PackedInt64Array, move: int) -> PackedInt64Array:
	var next := pos.duplicate()
	var side := pos[0]
	var to := 1 << (move & 63)
	next[2 + side] = (pos[2 + side] & ~(1 << (move >> 6))) | to
	next[0] = 1 - side
	next[4] += 1
	next[5] += 1
	if pos[3 - side] & to:
		next[3 - side] = pos[3 - side] & ~to
		next[4] = 0
		next.resize(HEAD)
		if next[3 - side] == 0:
			next[1] = side
			next[6] = GONE
			return next
	var key := _key(next)
	next.append(key)
	if next[4] >= LIMIT:
		_count_up(next, QUIET)
	elif next.size() > HEAD + 7 and next.slice(HEAD).count(key) >= 3:
		_count_up(next, AGAIN)
	elif not _can_step(next):
		_count_up(next, STUCK)
	return next


func _can_step(pos: PackedInt64Array) -> bool:
	var own := pos[2 + pos[0]]
	var free := ALL & ~(pos[2] | pos[3])
	for from in 36:
		if (own >> from) & 1 and near[from] & free:
			return true
	return not moves(pos).is_empty()


func _count_up(pos: PackedInt64Array, reason: int) -> void:
	var more := count(pos[2]) - count(pos[3])
	pos[1] = 0 if more > 0 else 1 if more < 0 else 2
	pos[6] = reason


func loud(_pos: PackedInt64Array) -> bool:
	return false


func value(pos: PackedInt64Array) -> int:
	if pos[1] >= 0:
		return 0 if pos[1] == 2 else (600000 - mini(pos[5], 900) * 100) * (1 if pos[1] == 0 else -1)
	var total := 0
	var mover := pos[0]
	var hit := [0, 0]
	for side in 2:
		var own := pos[2 + side]
		var foe := pos[3 - side]
		var good := 0
		var got := 0
		for from in 36:
			if (own >> from) & 1:
				good += 20 + _good[from]
				if _good[from] > 0:
					got |= reach(from, own, foe)
		hit[side] = count(got)
		good += mini(hit[side], 4) * 2
		total += good if side == 0 else -good
	# The side to move can take one now.
	if hit[mover] > 0:
		total += 9 if mover == 0 else -9
	return total


func result(pos: PackedInt64Array) -> int:
	return pos[1]


func why(pos: PackedInt64Array) -> int:
	return pos[6]
