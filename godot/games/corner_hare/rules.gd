extends RefCounted
## Corner the Hare: three hounds against one hare on eleven points. The hounds
## move first and never back; the hare goes anywhere. The hounds win when the
## hare cannot move. The hare wins when no hound is left behind it, or when the
## hounds only step sideways ten times in a row.
## House rule: the hounds may also wait, which counts as a sideways step. Without
## it careful hounds win every time and ordinary ones hardly ever; with it people
## of equal strength win about as often on either side.
## A move is from * 64 + to; to wait, the first hound goes nowhere.
## Position: [turn, winner: -1 none, 0, 1, side of the hounds, hare, hounds as
## bits, sideways moves in a row, moves made]

## One slip loses a match for the hounds while the hare can often mend its own,
## so the computer has a ladder for each part.
const AS_HOUNDS := [
	{"far": 1.0, "blind": 0.44, "nodes": 3000, "spread": 2},
	{"far": 1.0, "blind": 0.3, "nodes": 3000, "spread": 1},
	{"far": 1.45, "blind": 0.21, "nodes": 3000, "spread": 1},
	{"far": 1.95, "blind": 0.17, "nodes": 3000, "spread": 1},
	{"depth": 12, "nodes": 3000, "slip": 0.02, "spread": 0},
]
const AS_HARE := [
	{"style": 0, "eye": 0.2, "shy": 0.9},
	{"style": 0, "eye": 0.5, "shy": 0.6},
	{"far": 1.67, "blind": 0.19, "nodes": 3000, "spread": 1},
	{"far": 2.5, "blind": 0.12, "nodes": 3000, "spread": 0},
	{"depth": 12, "nodes": 3000, "slip": 0.0, "spread": 0},
]
const STALL := 10
const COUNT := 11
## Which row a point is in, from the hounds' end, and which of the three lanes.
const ROW := [0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 4]
const LANE := [1, 0, 1, 2, 0, 1, 2, 0, 1, 2, 1]
const UP_TO := [1, 15, 127, 1023, 2047]  # all points up to the end of a row
const NEAR := [14, 53, 43, 101, 162, 990, 552, 1328, 1696, 1376, 896]  # LINKS as bits
const LINKS := [
	[1, 2, 3], [0, 2, 4, 5], [0, 1, 3, 5], [0, 2, 5, 6], [1, 5, 7], [1, 2, 3, 4, 6, 7, 8, 9],
	[3, 5, 9], [4, 5, 8, 10], [5, 7, 9, 10], [5, 6, 8, 10], [7, 8, 9],
]


## For the computer, which is side 1 in the match dealt last.
var LEVELS := AS_HOUNDS


## The ladder for whoever is to move, for matches of computer against computer.
func ladder(pos: PackedInt64Array) -> Array:
	return AS_HOUNDS if pos[0] == pos[2] else AS_HARE


func start(_kind: int, hounds: int) -> PackedInt64Array:
	LEVELS = AS_HOUNDS if hounds == 1 else AS_HARE
	return PackedInt64Array([hounds, -1, hounds, 10, 1 << 0 | 1 << 1 | 1 << 3, 0, 0])


func turn(pos: PackedInt64Array) -> int:
	return pos[0] if pos[1] < 0 else -1


func moves(pos: PackedInt64Array) -> PackedInt32Array:
	var found := PackedInt32Array()
	var hare := pos[3]
	var hounds := pos[4]
	if pos[0] == pos[2]:
		for from in COUNT:
			if (hounds >> from) & 1:
				for to: int in LINKS[from]:
					if ROW[to] >= ROW[from] and to != hare and not (hounds >> to) & 1:
						found.append(from * 64 + to)
		if pos[6] > 0:
			found.append(wait(pos))
	else:
		for to: int in LINKS[hare]:
			if not (hounds >> to) & 1:
				found.append(hare * 64 + to)
	return found


static func wait(pos: PackedInt64Array) -> int:
	for from in COUNT:
		if (pos[4] >> from) & 1:
			return from * 65
	return -1


func ideas(pos: PackedInt64Array) -> PackedInt32Array:
	return moves(pos)


func play(pos: PackedInt64Array, move: int) -> PackedInt64Array:
	var next := pos.duplicate()
	var from := move >> 6
	var to := move & 63
	var hound := pos[2]
	next[0] = 1 - pos[0]
	next[6] += 1
	if pos[0] == hound:
		next[4] = (pos[4] & ~(1 << from)) | 1 << to
		next[5] = pos[5] + 1 if ROW[from] == ROW[to] else 0
	else:
		next[3] = to
	if past(next):
		next[1] = 1 - hound
	elif next[5] >= STALL and next[0] != hound:
		# Catching the hare with the tenth step still counts.
		next[1] = hound if moves(next).is_empty() else 1 - hound
	elif moves(next).is_empty():
		next[1] = 1 - next[0]
	return next


## No hound is left in a row behind the hare, and none can go back.
static func past(pos: PackedInt64Array) -> bool:
	for i in COUNT:
		if ROW[i] >= ROW[pos[3]]:
			return true
		if (pos[4] >> i) & 1:
			return false
	return true


## A shy hare: it often keeps away from the hounds, up into the corner where
## they want it, and does not always see a gap. `eye` is how often it does.
func quick(pos: PackedInt64Array, level: Dictionary, rng: RandomNumberGenerator) -> int:
	var all := moves(pos)
	if rng.randf() < level.eye:
		var best := -1
		var most := -9000000
		for move in all:
			var next := play(pos, move)
			var good := value(next) * (1 if pos[0] == 0 else -1)
			if next[1] == pos[0] or good > most:
				most = good
				best = move
		return best
	if rng.randf() < level.shy:
		all = PackedInt32Array(Array(all).filter(func(move: int) -> bool: return ROW[move & 63] >= ROW[pos[3]]))
		if all.is_empty():
			all = moves(pos)
	return all[rng.randi_range(0, all.size() - 1)]


## Whether the hare, to move, can get past in this many of its own steps
## whatever the hounds do.
func gets_past(pos: PackedInt64Array, steps: int) -> bool:
	for move in moves(pos):
		var next := play(pos, move)
		if next[1] >= 0:
			if next[1] != pos[2]:
				return true
			continue
		if steps <= 1:
			continue
		var held := false
		for answer in moves(next):
			var after := play(next, answer)
			if after[1] == pos[2] or (after[1] < 0 and not gets_past(after, steps - 1)):
				held = true
				break
		if not held:
			return true
	return false


func loud(_pos: PackedInt64Array) -> bool:
	return false


func value(pos: PackedInt64Array) -> int:
	if pos[1] >= 0:
		return (600000 - pos[6] * 100) * (1 if pos[1] == 0 else -1)
	var hounds := pos[4]
	var total := 0
	# How soon the hare would be past if the hounds stood still.
	var seen := 1 << pos[3]
	var edge := seen
	for step in range(1, 7):
		var next := 0
		for i in COUNT:
			if (edge >> i) & 1:
				next |= NEAR[i]
		edge = next & ~hounds & ~seen
		if step == 1:
			for i in COUNT:
				total += (edge >> i) & 1
			total *= 2
		if edge == 0:
			break
		seen |= edge
		if _behind(edge, hounds):
			total += 24 - step * 4
			break
	for i in COUNT:
		if (hounds >> i) & 1:
			total += 3 if ROW[i] >= ROW[pos[3]] else 0
	total += pos[5] / 2
	return -total if pos[2] == 0 else total


## Whether one of these points is level with the last hound or behind it.
static func _behind(points: int, hounds: int) -> bool:
	for i in COUNT:
		if (hounds >> i) & 1:
			return points & (UP_TO[ROW[i]]) != 0
	return true


func result(pos: PackedInt64Array) -> int:
	return pos[1]


## How it ended: "caught", "past" or "stalled".
func why(pos: PackedInt64Array) -> String:
	if pos[1] == pos[2]:
		return "caught"
	return "past" if past(pos) else "stalled"
