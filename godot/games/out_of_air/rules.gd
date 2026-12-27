extends RefCounted
## Out of Air: lay stones in turn on the points of a 7 by 7 board. Stones of one
## colour joined along the lines are a group, and the free points beside it are
## its air. A group without air is taken off. The first to take enough stones
## wins: one, or three on the last two levels. A stone may not be laid where its own
## group would have no air, unless it takes something, nor straight back where a
## single stone was just taken in the same way. Nobody may pass, so a side with
## no point left to play has lost. Every stone fills a point and the takes are
## few, so no match can go on for ever.
## Points are y * 8 + x. A move is HAND * 64 + point.
## Position: [turn, winner: -1 none, 0, 1, stones of side 0, of side 1, taken by
## side 0, by side 1, point closed for one move or -1, takes needed, moves made,
## reason]

const LEVELS := [
	{"far": 1.0, "blind": 0.7, "nodes": 2200, "spread": 9},
	{"far": 1.0, "blind": 0.37, "nodes": 2200, "spread": 7},
	{"far": 1.45, "blind": 0.21, "nodes": 2200, "spread": 5},
	{"far": 2.45, "blind": 0.13, "nodes": 2200, "spread": 2},
	{"depth": 8, "nodes": 2200, "slip": 0.0, "spread": 1},
]
enum { TAKEN, FULL }
const HAND := 63 * 64
const WIDTH := 12  # quiet points looked at in each position
const ALL := 0x7F | 0x7F << 8 | 0x7F << 16 | 0x7F << 24 | 0x7F << 32 | 0x7F << 40 | 0x7F << 48
const INSIDE := 0x3E << 8 | 0x3E << 16 | 0x3E << 24 | 0x3E << 32 | 0x3E << 40
const HEART := 0x1C << 16 | 0x1C << 24 | 0x1C << 32

## Takes needed when two people play.
var together := 1


func start(kind: int, starter: int) -> PackedInt64Array:
	return PackedInt64Array([starter, -1, 0, 0, 0, 0, -1, [1, 1, 1, 3, 3, together][kind], 0, 0])


func turn(pos: PackedInt64Array) -> int:
	return pos[0] if pos[1] < 0 else -1


static func count(bits: int) -> int:
	var total := 0
	while bits != 0:
		bits &= bits - 1
		total += 1
	return total


## The points beside these, not counting themselves.
static func around(bits: int) -> int:
	return (bits << 1 | bits >> 1 | bits << 8 | bits >> 8) & ALL & ~bits


## The whole group that this stone belongs to.
static func group(stone: int, own: int) -> int:
	var grown := stone
	while true:
		var more := (grown | grown << 1 | grown >> 1 | grown << 8 | grown >> 8) & own
		if more == grown:
			return grown
		grown = more
	return grown


## Every group of these stones: [stones, air, stones, air...].
static func groups(own: int, free: int) -> PackedInt64Array:
	var found := PackedInt64Array()
	var left := own
	while left != 0:
		var one := group(left & -left, own)
		left &= ~one
		found.append(one)
		found.append(around(one) & free)
	return found


## Points where the side to move may lay a stone, as bits.
static func open(pos: PackedInt64Array) -> int:
	var own := pos[2 + pos[0]]
	var foe := pos[3 - pos[0]]
	var free := ALL & ~(own | foe)
	# Air beside the point itself is enough.
	var good := free & (free << 1 | free >> 1 | free << 8 | free >> 8)
	var doubt := free & ~good
	if doubt != 0:
		var mine := groups(own, free)
		for i in range(0, mine.size(), 2):
			var air := mine[i + 1]
			if air & (air - 1):
				good |= air & doubt
		var theirs := groups(foe, free)
		for i in range(0, theirs.size(), 2):
			var air := theirs[i + 1]
			if air & (air - 1) == 0:
				good |= air
	if pos[6] >= 0:
		good &= ~(1 << pos[6])
	return good


static func _spread(bits: int, found: PackedInt32Array) -> void:
	for at in 55:
		if (bits >> at) & 1:
			found.append(HAND + at)


func moves(pos: PackedInt64Array) -> PackedInt32Array:
	var found := PackedInt32Array()
	_spread(open(pos), found)
	return found


## A winning take if there is one, else the answers to a threat that would lose,
## else the liveliest points near the stones. Points that leave the own group
## one breath come only when nothing else is left.
func ideas(pos: PackedInt64Array) -> PackedInt32Array:
	var side := pos[0]
	var own := pos[2 + side]
	var foe := pos[3 - side]
	var free := ALL & ~(own | foe)
	var may := open(pos)
	var found := PackedInt32Array()
	var mine := groups(own, free)
	var theirs := groups(foe, free)
	var take := 0
	for i in range(0, theirs.size(), 2):
		var air := theirs[i + 1]
		if air & (air - 1) == 0 and air & may:
			if pos[4 + side] + count(theirs[i]) >= pos[7]:
				_spread(air, found)
				return found
			take |= air
	var must := 0
	for i in range(0, mine.size(), 2):
		var air := mine[i + 1]
		if air & (air - 1) == 0 and pos[5 - side] + count(mine[i]) >= pos[7]:
			must |= air
	if must & (must - 1):
		# Two such groups: only a take can save the day.
		_spread((take | must) & may, found)
	elif must != 0:
		_spread((take | must) & may, found)
	if not found.is_empty():
		return found
	_spread(take, found)
	var stones := own | foe
	var close := around(stones) | stones
	close = (close | around(close)) & free & may & ~take
	if stones == 0:
		close = HEART
	elif count(stones) < 4:
		close = (close & INSIDE) if close & INSIDE else close
	var hot := PackedInt32Array()
	var calm := PackedInt32Array()
	var poor := PackedInt32Array()
	for at in 55:
		if not (close >> at) & 1:
			continue
		var bit := 1 << at
		var air := around(bit) & free
		var score := 0
		for i in range(0, mine.size(), 2):
			if mine[i + 1] & bit:
				air |= mine[i + 1]
				if count(mine[i + 1]) <= 2:
					score += 2
		air &= ~bit
		if air & (air - 1) == 0:
			poor.append(HAND + at)
			continue
		for i in range(0, theirs.size(), 2):
			if theirs[i + 1] & bit and count(theirs[i + 1]) <= 3:
				score += 2
		if score >= 2:
			hot.append(HAND + at)
		else:
			calm.append(HAND + at)
	found.append_array(hot)
	if found.size() < WIDTH:
		# The middle first.
		for want in [HEART, INSIDE & ~HEART, ALL & ~INSIDE]:
			for move in calm:
				if (want >> (move & 63)) & 1 and found.size() < WIDTH:
					found.append(move)
	if found.is_empty():
		found = poor
	if found.is_empty():
		found = moves(pos)
	return found


func play(pos: PackedInt64Array, move: int) -> PackedInt64Array:
	var next := pos.duplicate()
	var side := pos[0]
	var bit := 1 << (move & 63)
	next[0] = 1 - side
	next[2 + side] |= bit
	next[6] = -1
	next[8] += 1
	var foe := pos[3 - side]
	var free := ALL & ~(next[2 + side] | foe)
	var gone := 0
	var beside := around(bit) & foe
	while beside != 0:
		var one := group(beside & -beside, foe)
		beside &= ~one
		if around(one) & free == 0:
			gone |= one
	if gone != 0:
		next[3 - side] = foe & ~gone
		next[4 + side] += count(gone)
		if next[4 + side] >= pos[7]:
			next[1] = side
			next[9] = TAKEN
			return next
		# One for one: the rival may not take straight back.
		if gone & (gone - 1) == 0 and around(bit) & next[2 + side] == 0 and around(bit) & (free | gone) == gone:
			for at in 55:
				if gone == 1 << at:
					next[6] = at
	if open(next) == 0:
		next[1] = side
		next[9] = FULL
	return next


## A group about to be lost is played out before judging.
func loud(pos: PackedInt64Array) -> bool:
	var own := pos[2 + pos[0]]
	var mine := groups(own, ALL & ~(pos[2] | pos[3]))
	for i in range(1, mine.size(), 2):
		if mine[i] & (mine[i] - 1) == 0:
			return true
	return false


func value(pos: PackedInt64Array) -> int:
	var sure := 600000 - pos[8] * 100
	if pos[1] >= 0:
		return sure if pos[1] == 0 else -sure
	var free := ALL & ~(pos[2] | pos[3])
	var total := 60 * (pos[4] - pos[5])
	for side in 2:
		var way := 1 if side == 0 else -1
		var list := groups(pos[2 + side], free)
		for i in range(0, list.size(), 2):
			var size := count(list[i])
			var air := count(list[i + 1])
			if air == 1:
				if pos[0] != side:
					if pos[5 - side] + size >= pos[7]:
						return -way * (sure - 100)
					total -= way * 60 * size
				else:
					total -= way * (30 + 10 * size)
			elif air == 2:
				total -= way * (12 + size)
			elif air == 3:
				total -= way * 4
			total += way * mini(air, 6)
	total += 2 * (count(pos[2] & HEART) - count(pos[3] & HEART))
	return total


func result(pos: PackedInt64Array) -> int:
	return pos[1]


func why(pos: PackedInt64Array) -> int:
	return pos[9]
