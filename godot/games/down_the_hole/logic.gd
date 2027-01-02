extends RefCounted
## The rules of Down a Hole. Holes slide over a square of paving. People stand on
## it, one on each slab, and fall into a hole of their own sign. A hole cannot
## cross walls, other holes or people of another sign, and closes when all of its
## people are in. Every slide can be taken back by sliding, so nobody gets stuck.

const NONE := -1
const GONE := Vector2i(-1, -1)
const PATH := "res://games/down_the_hole/squares.txt"
const WAYS := [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT]

static var _list := PackedStringArray()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string(PATH).replace("\r", "").split("\n", false)
	return _list


## The square of a level. After the last one the later half comes back mirrored
## and with other signs.
static func make(level: int) -> Dictionary:
	var count := list().size()
	if level <= count:
		return read(list()[level - 1])
	var half := count / 2
	var past := level - count - 1
	var look := 1 + past / half
	return read(list()[count - half + past % half], look % 4, look)


## A line is "5x6 rows holes": a dot is free, # a wall, letters are people, and
## each hole is written as sign, column, row, width, height. `flip` mirrors.
## Returns {wide, tall, walls, crowd, holes: [sign, place, size]}.
static func read(line: String, flip := 0, look := 0) -> Dictionary:
	var parts := line.split(" ")
	var size := parts[0].split("x")
	var wide := int(size[0])
	var tall := int(size[1])
	var board := {"wide": wide, "tall": tall, "walls": PackedByteArray(), "crowd": PackedInt32Array(), "holes": []}
	for y in tall:
		for x in wide:
			var letter := parts[1][(tall - 1 - y if flip & 2 else y) * wide + (wide - 1 - x if flip & 1 else x)]
			board.walls.append(int(letter == "#"))
			var sign := "abcdef".find(letter)
			board.crowd.append(NONE if sign < 0 else (sign + look) % 6)
	for text in parts.slice(2):
		var big := Vector2i(int(text[3]), int(text[4]))
		var at := Vector2i(int(text[1]), int(text[2]))
		if flip & 1:
			at.x = wide - at.x - big.x
		if flip & 2:
			at.y = tall - at.y - big.y
		board.holes.append([("abcdef".find(text[0]) + look) % 6, at, big])
	return board


static func write(board: Dictionary) -> String:
	var text := "%dx%d " % [board.wide, board.tall]
	for at: int in board.crowd.size():
		text += "#" if board.walls[at] else "." if board.crowd[at] == NONE else "abcdef"[board.crowd[at]]
	for hole: Array in board.holes:
		text += " %s%d%d%d%d" % ["abcdef"[hole[0]], hole[1].x, hole[1].y, hole[2].x, hole[2].y]
	return text


# --- Playing ----------------------------------------------------------------------

## {crowd, at: the place of each hole or GONE, left: how many people it still wants}
static func start(board: Dictionary) -> Dictionary:
	var state := {"crowd": board.crowd.duplicate(), "at": [], "left": PackedInt32Array()}
	for hole: Array in board.holes:
		state.at.append(hole[1])
		state.left.append(board.crowd.count(hole[0]))
	return state


static func copy(state: Dictionary) -> Dictionary:
	return {"crowd": state.crowd.duplicate(), "at": state.at.duplicate(), "left": state.left.duplicate()}


static func solved(state: Dictionary) -> bool:
	return state.at.count(GONE) == state.at.size()


## What stops hole `h` from lying at `to`: NONE for nothing, 0 a wall or the
## edge, 1 another hole, 2 somebody else's people.
static func stopped(board: Dictionary, state: Dictionary, h: int, to: Vector2i) -> int:
	var hole: Array = board.holes[h]
	var size: Vector2i = hole[2]
	if to.x < 0 or to.y < 0 or to.x + size.x > board.wide or to.y + size.y > board.tall:
		return 0
	for other: int in state.at.size():
		if other != h and state.at[other] != GONE and Rect2i(to, size).intersects(Rect2i(state.at[other], board.holes[other][2])):
			return 1
	for y in size.y:
		for x in size.x:
			var at: int = (to.y + y) * board.wide + to.x + x
			if board.walls[at]:
				return 0
			if state.crowd[at] != NONE and state.crowd[at] != hole[0]:
				return 2
	return NONE


## Every place hole `h` can slide to, each with the place before it.
static func reach(board: Dictionary, state: Dictionary, h: int) -> Dictionary:
	var from := {state.at[h]: GONE}
	var open := [state.at[h]]
	var next := 0
	while next < open.size():
		var here: Vector2i = open[next]
		next += 1
		for way: Vector2i in WAYS:
			var to := here + way
			if not from.has(to) and stopped(board, state, h, to) == NONE:
				from[to] = here
				open.append(to)
	return from


## The places on the way to `to`, without the first.
static func path(from: Dictionary, to: Vector2i) -> Array:
	var found := []
	while from[to] != GONE:
		found.push_front(to)
		to = from[to]
	return found


## Lays hole `h` at a place beside it. Returns the slabs whose people fell in.
## A hole that is full is gone after this.
static func slide(board: Dictionary, state: Dictionary, h: int, to: Vector2i) -> PackedInt32Array:
	var fell := PackedInt32Array()
	var size: Vector2i = board.holes[h][2]
	state.at[h] = to
	for y in size.y:
		for x in size.x:
			var at: int = (to.y + y) * board.wide + to.x + x
			if state.crowd[at] != NONE:
				state.crowd[at] = NONE
				state.left[h] -= 1
				fell.append(at)
	if state.left[h] == 0:
		state.at[h] = GONE
	return fell


# --- Looking for a way --------------------------------------------------------------
# Here a set of slabs is one number with a bit for each slab, which makes the search
# some fifty times faster. A hole lies at the slab of its upper left corner.

## [walls, slabs not in the first column, not in the last, all slabs]
static func _masks(board: Dictionary) -> Array:
	var walls := 0
	var first := 0
	var last := 0
	var many: int = board.wide * board.tall
	for at in many:
		walls |= int(board.walls[at]) << at
		if at % board.wide > 0:
			first |= 1 << at
		if at % board.wide < board.wide - 1:
			last |= 1 << at
	return [walls, first, last, (1 << many) - 1]


## [people of each hole as sets, slab of each hole or NONE]
static func _bits(board: Dictionary, state: Dictionary) -> Array:
	var crowds := PackedInt64Array()
	var places := PackedInt32Array()
	for h: int in state.at.size():
		var mask := 0
		for at: int in state.crowd.size():
			if state.crowd[at] == board.holes[h][0]:
				mask |= 1 << at
		crowds.append(mask)
		places.append(NONE if state.at[h] == GONE else state.at[h].y * board.wide + state.at[h].x)
	return [crowds, places]


## All slabs under a hole that may lie at any slab of `places`.
static func _under(places: int, size: Vector2i, wide: int) -> int:
	if size.x == 2:
		places |= places << 1
	if size.y == 2:
		places |= places << wide
	return places


## Every slab where hole `h` can come to lie.
static func _flood(board: Dictionary, masks: Array, now: Array, h: int) -> int:
	var wide: int = board.wide
	var size: Vector2i = board.holes[h][2]
	var full: int = masks[0]
	for other: int in now[1].size():
		if other != h:
			full |= now[0][other]
			if now[1][other] != NONE:
				full |= _under(1 << now[1][other], board.holes[other][2], wide)
	var can: int = masks[3] & ~full
	if size.x == 2:
		can &= (can >> 1) & masks[2]
	if size.y == 2:
		can &= can >> wide
	var found: int = 1 << now[1][h]
	while true:
		var more: int = (found | (found << 1 & masks[1]) | (found >> 1 & masks[2]) | found << wide | found >> wide) & can
		if more == found:
			return found
		found = more
	return found


## Lets every hole swallow all it can reach and come back to where it was, which
## never does harm. Returns how many rounds that took.
static func _gather(board: Dictionary, masks: Array, now: Array) -> int:
	var rounds := 0
	var again := true
	while again:
		again = false
		for h: int in now[1].size():
			if now[1][h] == NONE:
				continue
			var mine: int = now[0][h]
			# Each crowd that goes may open the way to the next.
			var left := mine & ~_under(_flood(board, masks, now, h), board.holes[h][2], board.wide)
			if left != mine:
				again = true
				now[0][h] = left
				if left == 0:
					now[1][h] = NONE
		rounds += int(again)
	return rounds


static func rounds(board: Dictionary) -> int:
	return _gather(board, _masks(board), _bits(board, start(board)))


## A search for the fewest holes that have to be parked out of the way. It can
## stop and go on: call ponder() until `done`. `first` is [hole, place] to park
## first, or [] when none has to; `parks` is how many, or -1 for no way.
static func thought(board: Dictionary, state: Dictionary) -> Dictionary:
	var begin := _bits(board, state)
	var masks := _masks(board)
	_gather(board, masks, begin)
	return {"done": begin[1].count(NONE) == begin[1].size(), "parks": 0, "first": [], "masks": masks, "seen": {hash(begin): true}, "open": [[begin, [], 0]], "next": 0}


static func ponder(board: Dictionary, mind: Dictionary, most := 1, limit := 1500) -> void:
	while not mind.done and most > 0:
		if mind.next >= mind.open.size() or mind.next >= limit:
			mind.done = true
			mind.parks = -1
			return
		var here: Array = mind.open[mind.next]
		mind.open[mind.next] = []
		mind.next += 1
		most -= 1
		for h: int in here[0][1].size():
			if here[0][1][h] == NONE:
				continue
			var can: int = _flood(board, mind.masks, here[0], h) & ~(1 << here[0][1][h])
			for at: int in board.crowd.size():
				if not can >> at & 1:
					continue
				var after := [here[0][0].duplicate(), here[0][1].duplicate()]
				after[1][h] = at
				if mind.seen.has(hash(after)):
					continue
				mind.seen[hash(after)] = true
				var first: Array = [h, Vector2i(at % board.wide, at / board.wide)] if here[1].is_empty() else here[1]
				if _gather(board, mind.masks, after) > 0:
					mind.seen[hash(after)] = true
				if after[1].count(NONE) == after[1].size():
					mind.done = true
					mind.first = first
					mind.parks = here[2] + 1
					return
				mind.open.append([after, first, here[2] + 1])


static func solve(board: Dictionary, state: Dictionary, limit := 1500) -> Dictionary:
	var mind := thought(board, state)
	while not mind.done:
		ponder(board, mind, 50, limit)
	return mind
