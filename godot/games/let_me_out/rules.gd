extends RefCounted
## Let Me Out: a king and four guards in the middle of a 7 by 7 board against
## eight hunters, who move first. Hunters and guards slide like rooks, the king
## one or two squares. Only the king may stop on the middle square and the four
## corners; others may pass over the empty middle. A piece is caught when the
## rival closes it in on two opposite sides; a corner or the empty middle counts
## as closing one side. Moving in between two enemies is safe. The king helps no
## one to catch. On the middle square he is caught only from all four sides.
## The king wins on a corner. The hunters win by catching him.
## The old rules are not known for certain. With a king who slides any way and
## helps to catch, his side won five matches in six between equals; with these
## it is close to even.
## Squares are y * 8 + x. A move is from * 64 + to.
## Position: [turn, winner: -1 none, 0, 1, 2 draw, side of the hunters, hunters,
## guards, king or -1, moves since a catch, moves made, reason, then a number for
## every position since the last catch]

## The computer has a ladder for each part.
const AS_HUNTERS := [
	{"far": 1.0, "blind": 0.82, "nodes": 2600, "spread": 20},
	{"far": 1.0, "blind": 0.4, "nodes": 2600, "spread": 14},
	{"far": 2.05, "blind": 0.16, "nodes": 2600, "spread": 6},
	{"far": 2.8, "blind": 0.1, "nodes": 2600, "spread": 2},
	{"depth": 6, "nodes": 2600, "slip": 0.0, "spread": 1},
]
const AS_KING := [
	{"far": 1.38, "blind": 0.22, "nodes": 2600, "spread": 10},
	{"far": 1.75, "blind": 0.19, "nodes": 2600, "spread": 8},
	{"far": 2.4, "blind": 0.13, "nodes": 2600, "spread": 4},
	{"far": 3.3, "blind": 0.06, "nodes": 2600, "spread": 1},
	{"depth": 6, "nodes": 2600, "slip": 0.0, "spread": 1},
]
enum { CORNER, CAUGHT, STUCK, AGAIN, QUIET }
const HEAD := 9
const REACH := 2  # how far the king goes in one move
const LIMIT := 60  # moves without a catch, then a draw
const THRONE := 27
const MIDDLE := 1 << 27
const CORNERS := 1 | 1 << 6 | 1 << 48 | 1 << 54
const ALL := 0x7F | 0x7F << 8 | 0x7F << 16 | 0x7F << 24 | 0x7F << 32 | 0x7F << 40 | 0x7F << 48
const STEPS := [1, -1, 8, -8]

static var _rays := []  # square -> four lists of squares, outwards
static var _sides := PackedInt64Array()  # square -> its neighbours as bits
static var _home := []  # square -> bits to cross to each corner on its line

var LEVELS := AS_HUNTERS


func _init() -> void:
	if not _rays.is_empty():
		return
	for square in 56:
		var rays := []
		var sides := 0
		var home := PackedInt64Array()
		if (ALL >> square) & 1:
			for step: int in STEPS:
				var ray := PackedInt32Array()
				var to := square + step
				var path := 0
				while to >= 0 and to < 56 and (ALL >> to) & 1:
					ray.append(to)
					path |= 1 << to
					to += step
				rays.append(ray)
				if not ray.is_empty():
					sides |= 1 << ray[0]
					if ray.size() <= REACH and (CORNERS >> ray[-1]) & 1:
						home.append(path)
		_rays.append(rays)
		_sides.append(sides)
		_home.append(home)


func start(_kind: int, hunters: int) -> PackedInt64Array:
	LEVELS = AS_HUNTERS if hunters == 1 else AS_KING
	var pos := PackedInt64Array([hunters, -1, hunters, 0, 0, THRONE, 0, 0, 0])
	for step: int in STEPS:
		pos[4] |= 1 << (THRONE + step)
		pos[3] |= 1 << (THRONE + step * 2) | 1 << (THRONE + step * 3)
	pos.append(_key(pos))
	return pos


func ladder(pos: PackedInt64Array) -> Array:
	return AS_HUNTERS if pos[0] == pos[2] else AS_KING


func turn(pos: PackedInt64Array) -> int:
	return pos[0] if pos[1] < 0 else -1


static func _key(pos: PackedInt64Array) -> int:
	return (pos[3] * 0x1E3779B97F4A7C15) ^ (pos[4] * 0x42B2AE3D27D4EB4F + 77) ^ ((pos[5] * 2 + pos[0]) * 0x165667B19E3779F9)


func moves(pos: PackedInt64Array) -> PackedInt32Array:
	return _list(pos, 0)


## Moves onto a square in `hot` come first.
func _list(pos: PackedInt64Array, hot: int) -> PackedInt32Array:
	var first := PackedInt32Array()
	var rest := PackedInt32Array()
	var full := pos[3] | pos[4] | 1 << pos[5]
	var hunting := pos[0] == pos[2]
	if not hunting:
		_slide(pos[5], full, 0, hot, first, rest)
	var own := pos[3] if hunting else pos[4]
	for from in 55:
		if (own >> from) & 1:
			_slide(from, full, CORNERS | MIDDLE, hot, first, rest)
	first.append_array(rest)
	return first


func _slide(from: int, full: int, closed: int, hot: int, first: PackedInt32Array, rest: PackedInt32Array) -> void:
	for ray: PackedInt32Array in _rays[from]:
		var far := 0
		for to in ray:
			far += 1
			if (full >> to) & 1 or closed == 0 and far > REACH:
				break
			if (closed >> to) & 1:
				continue
			if (hot >> to) & 1:
				first.append(from * 64 + to)
			else:
				rest.append(from * 64 + to)


## Only the way out if there is one; squares that catch something come first.
func ideas(pos: PackedInt64Array) -> PackedInt32Array:
	var full := pos[3] | pos[4] | 1 << pos[5]
	var hunting := pos[0] == pos[2]
	if not hunting:
		for path in _home[pos[5]]:
			if full & path == 0:
				var out: int = CORNERS & path
				for corner in [0, 6, 48, 54]:
					if out == 1 << corner:
						return PackedInt32Array([pos[5] * 64 + corner])
	var own := pos[3] if hunting else pos[4]
	var foe := pos[4] | 1 << pos[5] if hunting else pos[3]
	var wall := own | CORNERS | (MIDDLE & ~full)
	var hot := ((foe >> 1) & (wall >> 2)) | ((foe << 1) & (wall << 2)) | ((foe >> 8) & (wall >> 16)) | ((foe << 8) & (wall << 16))
	if hunting:
		if pos[5] == THRONE:
			hot |= _sides[THRONE]
		for path in _home[pos[5]]:
			if full & path == 0:
				hot |= path
	return _cut(_list(pos, hot & ALL & ~full), pos, hot, full)


## Leaves out moves that have nothing to do with the king's ways or a catch.
func _cut(all: PackedInt32Array, pos: PackedInt64Array, hot: int, full: int) -> PackedInt32Array:
	var lines := 0
	for ray: PackedInt32Array in _rays[pos[5]]:
		for to in ray:
			lines |= 1 << to
			if (full >> to) & 1:
				break
			for path in _home[to]:
				lines |= path
	var kept := PackedInt32Array()
	for move in all:
		var to := 1 << (move & 63)
		if (hot | lines) & to or (lines >> (move >> 6)) & 1 or move >> 6 == pos[5]:
			kept.append(move)
	return kept if kept.size() > 3 else all


func play(pos: PackedInt64Array, move: int) -> PackedInt64Array:
	var next := pos.duplicate()
	var from := move >> 6
	var to := move & 63
	var hunting := pos[0] == pos[2]
	next[0] = 1 - pos[0]
	next[7] += 1
	if hunting:
		next[3] = (pos[3] & ~(1 << from)) | 1 << to
	elif from == pos[5]:
		next[5] = to
		if (CORNERS >> to) & 1:
			next[1] = pos[0]
			next[8] = CORNER
			return next
	else:
		next[4] = (pos[4] & ~(1 << from)) | 1 << to
	var gone := caught(next, to, hunting)
	if gone != 0:
		next[6] = 0
		next.resize(HEAD)
		if hunting:
			next[4] &= ~gone
			if (gone >> next[5]) & 1:
				next[1] = pos[0]
				next[8] = CAUGHT
				return next
		else:
			next[3] &= ~gone
			if next[3] == 0:
				next[1] = pos[0]
				next[8] = STUCK
				return next
	else:
		next[6] += 1
	var key := _key(next)
	next.append(key)
	if next[6] >= LIMIT:
		next[1] = 2
		next[8] = QUIET
	elif next.size() > HEAD + 7 and next.slice(HEAD).count(key) >= 3:
		next[1] = 2
		next[8] = AGAIN
	elif not can_move(next):
		next[1] = pos[0]
		next[8] = STUCK
	return next


## The pieces taken by the piece that has just come to `to`, as bits.
func caught(pos: PackedInt64Array, to: int, hunting: bool) -> int:
	var king := 1 << pos[5]
	if to == pos[5]:
		return 0
	var own := pos[3] if hunting else pos[4]
	var foe := pos[4] | king if hunting else pos[3]
	var wall := own | CORNERS | (MIDDLE & ~king)
	var gone := 0
	for ray: PackedInt32Array in _rays[to]:
		if ray.size() < 2 or not (foe >> ray[0]) & 1:
			continue
		if hunting and ray[0] == THRONE and pos[5] == THRONE:
			# In the middle the king must be closed in all round.
			if _sides[THRONE] & ~own == 0:
				gone |= king
		elif (wall >> ray[1]) & 1:
			gone |= 1 << ray[0]
	return gone


## Whether the side to move has any move at all.
func can_move(pos: PackedInt64Array) -> bool:
	var full := pos[3] | pos[4] | 1 << pos[5]
	var free := ALL & ~full
	var own := pos[3]
	if pos[0] != pos[2]:
		if _sides[pos[5]] & free:
			return true
		own = pos[4]
	free &= ~CORNERS
	var near := (own << 1 | own >> 1 | own << 8 | own >> 8) & free
	if near & ~MIDDLE:
		return true
	return near != 0 and not moves(pos).is_empty()


func loud(_pos: PackedInt64Array) -> bool:
	return false


static func count(bits: int) -> int:
	var total := 0
	while bits != 0:
		bits &= bits - 1
		total += 1
	return total


## Counted for the king's side, then turned round if that is side 1.
func value(pos: PackedInt64Array) -> int:
	if pos[1] == 2:
		return 0
	if pos[1] >= 0:
		return (600000 - mini(pos[7], 900) * 100) * (1 if pos[1] == 0 else -1)
	var full := pos[3] | pos[4] | 1 << pos[5]
	var kings_turn := pos[0] != pos[2]
	var total := 15 * count(pos[4]) - 9 * count(pos[3])
	var ways := 0
	for path in _home[pos[5]]:
		if full & path == 0:
			ways += 1
	if ways > 0 and kings_turn:
		total = 599000 - mini(pos[7], 900) * 100
		return total if pos[2] == 1 else -total
	if ways > 1:
		total += 400
	elif ways == 1:
		total += 10
	# Where the king could be next, and which of those squares lead out.
	for ray: PackedInt32Array in _rays[pos[5]]:
		var far := 0
		for to in ray:
			far += 1
			if (full >> to) & 1 or far > REACH:
				break
			total += 1
			var out := 0
			for path in _home[to]:
				if full & path == 0:
					out += 1
			if out == 1:
				total += 9
			elif out > 1:
				# From there he has two ways out, and only one can be shut.
				total += 300 if kings_turn else 30
	total -= 5 * count(_sides[pos[5]] & pos[3])
	# Hunters beside the corners shut two ways at once.
	total -= 3 * count(pos[3] & GUARDING)
	return total if pos[2] == 1 else -total


const GUARDING := 1 << 9 | 1 << 13 | 1 << 41 | 1 << 45 | 1 << 1 | 1 << 8 | 1 << 5 | 1 << 14 | 1 << 40 | 1 << 49 | 1 << 46 | 1 << 53


func result(pos: PackedInt64Array) -> int:
	return pos[1]


func why(pos: PackedInt64Array) -> int:
	return pos[8]
