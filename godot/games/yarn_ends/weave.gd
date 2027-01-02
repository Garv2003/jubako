extends RefCounted
## The rules of Yarn Ends, without anything to see. A picture is a list of
## threads, each a path of cells, later ones lying over earlier ones. A thread
## comes free when nothing lies over it.

const WIDE := 12
const HIGH := 11
const KINDS := 6
const PER := 3  # threads on a spool
const MOST := 60  # states looked at for a hint, a few milliseconds

const PICTURES := [
	["Heart", "..XXX..XXX..", ".XXXXXXXXXX.", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XXXXXXXXXXXX", ".XXXXXXXXXX.", ".XXXXXXXXXX.", "..XXXXXXXX..", "...XXXXXX...", "....XXXX....", ".....XX....."],
	["House", ".....XX.....", "....XXXX.XX.", "...XXXXXXXX.", "..XXXXXXXXX.", ".XXXXXXXXXX.", "XXXXXXXXXXXX", ".XXXXXXXXXX.", ".XXXXXXXXXX.", ".XXXXXXXXXX.", ".XXXX..XXXX.", ".XXXX..XXXX."],
	["Mushroom", "....XXXX....", "..XXXXXXXX..", ".XXXXXXXXXX.", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "....XXXX....", "....XXXX....", "....XXXX....", "...XXXXXX...", "...XXXXXX..."],
	["Fish", "............", "....XXXXX...", "X..XXXXXXX..", "XX.XXXXXXXX.", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XX.XXXXXXXX.", "X..XXXXXXX..", "....XXXXX...", ".....XX....."],
	["Tree", ".....XX.....", "....XXXX....", "...XXXXXX...", "..XXXXXXXX..", "...XXXXXX...", "..XXXXXXXX..", ".XXXXXXXXXX.", "..XXXXXXXX..", ".XXXXXXXXXX.", "XXXXXXXXXXXX", ".....XX....."],
	["Mug", "............", "XXXXXXXXX...", "XXXXXXXXX...", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XXXXXXXXX..X", "XXXXXXXXX..X", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XXXXXXXXX...", ".XXXXXXX...."],
	["Cat", "XX........XX", "XXX......XXX", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XXXXXXXXXXXX", ".XXXXXXXXXX.", "..XXXXXXXX..", "...XXXXXX..."],
	["Star", ".....XX.....", ".....XX.....", "....XXXX....", "XXXXXXXXXXXX", ".XXXXXXXXXX.", "..XXXXXXXX..", "..XXXXXXXX..", "..XXXXXXXX..", ".XXXXXXXXXX.", ".XXXX..XXXX.", ".XX......XX."],
	["Apple", "......XX....", ".....XXX....", "..XXXXXXXX..", ".XXXXXXXXXX.", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XXXXXXXXXXXX", ".XXXXXXXXXX.", ".XXXXXXXXXX.", "..XXX..XXX.."],
	["Boat", ".....XX.....", ".....XXX....", "...XXXXXX...", "..XXXXXXXX..", ".XXXXXXXXXX.", ".XXXXXXXXXX.", ".....XX.....", "XXXXXXXXXXXX", "XXXXXXXXXXXX", ".XXXXXXXXXX.", "..XXXXXXXX.."],
	["Butterfly", "XXX......XXX", "XXXXX..XXXXX", "XXXXXXXXXXXX", "XXXXXXXXXXXX", ".XXXXXXXXXX.", "..XXXXXXXX..", ".XXXXXXXXXX.", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XXXX.XX.XXXX", ".XX......XX."],
	["Mitten", "...XXXXX....", "..XXXXXXX...", "..XXXXXXX...", "..XXXXXXX.XX", "..XXXXXXXXXX", "..XXXXXXXXXX", "..XXXXXXXXX.", "..XXXXXXXX..", "..XXXXXXX...", "..XXXXXXX...", "..XXXXXXX..."],
	["Flower", "....XXXX....", "....XXXX....", ".XXXXXXXXXX.", "XXXXXXXXXXXX", "XXXXXXXXXXXX", ".XXXXXXXXXX.", "....XXXX....", ".XX.XXXX.XX.", ".XXXXXXXXXX.", "..XXXXXXXX..", ".....XX....."],
	["Duck", "..XXXX......", ".XXXXXX.....", "XXXXXXX.....", "XXXXXXX....X", "...XXXX...XX", "...XXXXXXXXX", "..XXXXXXXXXX", "..XXXXXXXXXX", "..XXXXXXXXXX", "...XXXXXXXX.", "....XXXXXX.."],
]


## How hard a level is.
static func plan(level: int) -> Dictionary:
	if level <= 5:
		return {"threads": [6, 9, 9, 12, 15][level - 1], "kinds": [2, 2, 3, 3, 4][level - 1], "open": 2, "room": 5, "over": [0, 2, 3, 4, 5][level - 1]}
	var breath := level % 5 == 0  # an easier one now and then
	var threads := mini(33, 15 + (level - 5) / 2 * 3) - (6 if breath else 0)
	return {"threads": threads, "kinds": mini(KINDS, 4 + (level - 4) / 3), "open": 2, "room": (5 if breath else 4) if level < 14 else 4 if breath else 3, "over": threads / 2 + mini(threads / 4, level / 3)}


static func picture(level: int) -> int:
	return (level - 1) % PICTURES.size() if level <= PICTURES.size() else posmod(level * 5 + level / PICTURES.size(), PICTURES.size())


## {paths, kinds, queue, open, room, answer, over}. The same level is always the same.
static func make(level: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = level * 7919 + 13
	var asked := plan(level)
	var mask := PackedByteArray()
	mask.resize(WIDE * HIGH)
	var rows: Array = PICTURES[picture(level)]
	for y in HIGH:
		for x in WIDE:
			mask[y * WIDE + x] = int(rows[y + 1][x] == "X")
	var paths: Array[PackedInt32Array] = []
	var first: int = asked.threads - asked.over
	var best := INF
	var aim := first if level == 1 else first - 2
	for go in 9:
		var tried := _cover(mask, aim, rng)
		if tried.size() > first:
			aim = maxi(aim - 1, 3)  # longer threads, so fewer of them
			continue
		var cost := _bare(mask, tried) + 4.0 * (first - tried.size())
		if cost < best:
			best = cost
			paths = tried
		if best < 8 or go > 3 and best < 20:
			break
	# Whatever the first layer did not reach is made up for above.
	var layer: Dictionary = {}
	var fails := 0
	while paths.size() < asked.threads:
		var path := _walk(mask, layer, rng.randi_range(5, 8 + mini(4, level / 6)), rng)
		if path.size() < 4:
			fails += 1
			if fails % 3 == 0:
				layer = {}  # a new layer on top
			continue
		for cell in path:
			layer[cell] = true
		paths.append(path)
	var made := {"paths": paths, "open": asked.open, "room": asked.room, "over": covers(paths), "deep": clampf(level * 0.06, 0.0, 0.85)}
	_wind(made, asked.kinds, rng)
	return made


static func _bare(mask: PackedByteArray, paths: Array[PackedInt32Array]) -> int:
	var count := mask.count(1)
	for path in paths:
		count -= path.size()
	return count


## Fills the picture with about `want` paths that do not touch the same cell.
static func _cover(mask: PackedByteArray, want: int, rng: RandomNumberGenerator) -> Array[PackedInt32Array]:
	var free := {}
	for i in mask.size():
		if mask[i]:
			free[i] = true
	var long := ceili(float(free.size()) / want)
	var paths: Array[PackedInt32Array] = []
	while not free.is_empty():
		# Begin where there is least room, so that no corner is left over.
		var start := -1
		var least := 9.0
		for cell: int in free:
			var ways := _near(cell, free).size() + rng.randf() * 0.9
			if ways < least:
				least = ways
				start = cell
		var path := PackedInt32Array([start])
		free.erase(start)
		while path.size() < long + 1:
			var best := -1
			least = 99.0
			for cell in _near(path[-1], free):
				var ways := _near(cell, free).size() + rng.randf() * 1.3
				if path.size() > 1 and cell - path[-1] == path[-1] - path[-2]:
					ways -= 0.8  # rather straight on
				if ways < least:
					least = ways
					best = cell
			if best < 0:
				break
			path.append(best)
			free.erase(best)
		if path.size() < 3:
			_join(paths, path)
		else:
			if rng.randi() % 2:
				path.reverse()
			paths.append(path)
	return paths


## A short rest is tied to the end of a neighbour.
static func _join(paths: Array[PackedInt32Array], rest: PackedInt32Array) -> void:
	for i in paths.size():
		for flip_path in 2:
			for flip_rest in 2:
				if _touch(paths[i][-1], rest[0]):
					paths[i].append_array(rest)
					return
				rest.reverse()
			paths[i].reverse()


static func _touch(a: int, b: int) -> bool:
	return absi(a % WIDE - b % WIDE) + absi(a / WIDE - b / WIDE) == 1


static func _near(cell: int, free: Dictionary) -> PackedInt32Array:
	var found := PackedInt32Array()
	if cell % WIDE > 0 and free.has(cell - 1):
		found.append(cell - 1)
	if cell % WIDE < WIDE - 1 and free.has(cell + 1):
		found.append(cell + 1)
	if free.has(cell - WIDE):
		found.append(cell - WIDE)
	if free.has(cell + WIDE):
		found.append(cell + WIDE)
	return found


## A thread that wanders over the picture, mostly straight on.
static func _walk(mask: PackedByteArray, taken: Dictionary, long: int, rng: RandomNumberGenerator) -> PackedInt32Array:
	var free := {}
	for i in mask.size():
		if mask[i] and not taken.has(i):
			free[i] = true
	if free.is_empty():
		return PackedInt32Array()
	var path := PackedInt32Array([free.keys()[rng.randi() % free.size()]])
	free.erase(path[0])
	while path.size() < long:
		var ways := _near(path[-1], free)
		if ways.is_empty():
			break
		var next := ways[rng.randi() % ways.size()]
		if path.size() > 1 and rng.randf() < 0.62 and free.has(path[-1] * 2 - path[-2]) and _touch(path[-1], path[-1] * 2 - path[-2]):
			next = path[-1] * 2 - path[-2]
		# No tight curls: a cell beside an earlier part of it is left out.
		var curls := false
		for i in path.size() - 1:
			curls = curls or _touch(path[i], next)
		if curls:
			break
		path.append(next)
		free.erase(next)
	return path


## For every thread the threads that lie over it.
static func covers(paths: Array[PackedInt32Array]) -> Array[PackedInt32Array]:
	var found: Array[PackedInt32Array] = []
	var on := {}  # cell -> threads there, from below
	for i in paths.size():
		found.append(PackedInt32Array())
		for cell in paths[i]:
			if on.has(cell):
				for below: int in on[cell]:
					if found[below].is_empty() or found[below][-1] != i:
						found[below].append(i)
				on[cell].append(i)
			else:
				on[cell] = [i]
	return found


static func is_free(made: Dictionary, gone: Dictionary, i: int) -> bool:
	if gone.has(i):
		return false
	for j: int in made.over[i]:
		if not gone.has(j):
			return false
	return true


## Chooses an order to pull in first, then kinds and spools for which it works.
static func _wind(made: Dictionary, kinds: int, rng: RandomNumberGenerator) -> void:
	var count: int = made.paths.size()
	var spools := count / PER
	var order := PackedInt32Array()
	var gone := {}
	while order.size() < count:
		var free := []
		for i in count:
			if is_free(made, gone, i):
				free.append(i)
		# Mostly deeper where it has begun, so that one thread hides the next wanted.
		var fresh := free.filter(func(i: int) -> bool: return not order.is_empty() and made.over[i].has(order[-1]))
		if not fresh.is_empty() and rng.randf() < made.deep:
			free = fresh
		var next: int = free[rng.randi() % free.size()]
		gone[next] = true
		order.append(next)
	# Every kind comes at least once as long as there are spools for it.
	var pool := []
	for i in spools:
		pool.append(i % kinds)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var keep: int = pool[i]
		pool[i] = pool[j]
		pool[j] = keep
	var queue := PackedInt32Array()
	var slots := []  # [kind, still missing]
	var waiting := {}  # index in pool -> how many wait for it
	var given := PackedInt32Array()
	given.resize(count)
	var idle := 0
	for thread in order:
		while slots.size() < made.open and not pool.is_empty():
			# One that somebody waits for comes first.
			var pick := 0
			for i in pool.size():
				if waiting.get(pool[i], 0) > waiting.get(pool[pick], 0):
					pick = i
			var kind: int = pool.pop_at(pick)
			var has: int = mini(PER, waiting.get(kind, 0))
			waiting[kind] = waiting.get(kind, 0) - has
			idle -= has
			queue.append(kind)
			if has < PER:
				slots.append([kind, PER - has])
		var aside := []
		if idle < made.room - int(made.deep < 0.5):
			for kind: int in pool:
				if waiting.get(kind, 0) < PER - 1 and not slots.any(func(slot: Array) -> bool: return slot[0] == kind):
					aside.append(kind)
		if not aside.is_empty() and rng.randf() < 0.55 or slots.is_empty():
			var kind: int = aside[rng.randi() % aside.size()]
			waiting[kind] = waiting.get(kind, 0) + 1
			idle += 1
			given[thread] = kind
			continue
		var slot: Array = slots[rng.randi() % slots.size()]
		for other: Array in slots:  # of two alike the fuller one is fed
			if other[0] == slot[0] and other[1] < slot[1]:
				slot = other
		given[thread] = slot[0]
		slot[1] -= 1
		if slot[1] == 0:
			slots.erase(slot)
	while not pool.is_empty():
		queue.append(pool.pop_back())
	made.kinds = given
	made.queue = queue
	made.answer = order


# --- Spools ---------------------------------------------------------------------

## {slots: spool number in each place or -1, got: threads on each spool, next,
## waiting: threads put aside, home: spool of each thread or -1, came: place and
## number of every spool so far}
static func begin(made: Dictionary) -> Dictionary:
	var state := {"gone": {}, "slots": PackedInt32Array(), "got": PackedInt32Array(), "next": 0, "waiting": PackedInt32Array(), "home": {}, "came": PackedInt32Array()}
	state.got.resize(made.queue.size())
	for i in made.open:
		state.slots.append(-1)
	_refill(made, state)
	return state


static func copy(state: Dictionary) -> Dictionary:
	return {"gone": state.gone.duplicate(), "slots": state.slots.duplicate(), "got": state.got.duplicate(), "next": state.next, "waiting": state.waiting.duplicate(), "home": state.home.duplicate(), "came": state.came.duplicate()}


## The open spool that takes this kind, or -1. Of two the fuller one.
static func spool_for(made: Dictionary, state: Dictionary, kind: int) -> int:
	var best := -1
	for spool: int in state.slots:
		if spool >= 0 and made.queue[spool] == kind and (best < 0 or state.got[spool] > state.got[best]):
			best = spool
	return best


static func can_pull(made: Dictionary, state: Dictionary, thread: int) -> bool:
	return is_free(made, state.gone, thread) and (spool_for(made, state, made.kinds[thread]) >= 0 or state.waiting.size() < made.room)


static func pull(made: Dictionary, state: Dictionary, thread: int) -> void:
	state.gone[thread] = true
	var spool := spool_for(made, state, made.kinds[thread])
	if spool < 0:
		state.waiting.append(thread)
		state.home[thread] = -1
		return
	_give(state, spool, thread)
	_refill(made, state)


static func _give(state: Dictionary, spool: int, thread: int) -> void:
	state.got[spool] += 1
	state.home[thread] = spool
	if state.got[spool] == PER:
		state.slots[state.slots.find(spool)] = -1


## New spools come, and take what waits for them.
static func _refill(made: Dictionary, state: Dictionary) -> void:
	var at: int = state.slots.find(-1)
	while at >= 0 and state.next < made.queue.size():
		var spool: int = state.next
		state.next += 1
		state.slots[at] = spool
		state.came.append_array([at, spool])
		for thread: int in state.waiting.duplicate():
			if state.got[spool] < PER and made.kinds[thread] == made.queue[spool]:
				state.waiting.remove_at(state.waiting.find(thread))
				_give(state, spool, thread)
		at = state.slots.find(-1)


## An order that empties the picture from here, or [] if there is none (or it is
## not found in time).
static func solve(made: Dictionary, from: Dictionary) -> PackedInt32Array:
	var seen := {}
	var left := [MOST]
	var found := PackedInt32Array()
	if _search(made, copy(from), seen, left, found):
		return found
	return PackedInt32Array()


static func _search(made: Dictionary, state: Dictionary, seen: Dictionary, left: Array, found: PackedInt32Array) -> bool:
	var start := found.size()
	# A thread for an open spool can never do harm.
	var again := true
	while again:
		again = false
		for i in made.paths.size():
			if is_free(made, state.gone, i) and spool_for(made, state, made.kinds[i]) >= 0:
				pull(made, state, i)
				found.append(i)
				again = true
	if state.gone.size() == made.paths.size():
		return true
	left[0] -= 1
	var key := 0
	for i: int in state.gone:
		key |= 1 << i
	if left[0] > 0 and not seen.has(key) and state.waiting.size() < made.room:
		seen[key] = true
		# First what brings up a wanted kind.
		var ways := []
		for i in made.paths.size():
			if is_free(made, state.gone, i):
				var worth := 0
				for j in made.paths.size():
					if made.over[j].has(i) and not state.gone.has(j):
						worth += 1 + 3 * int(spool_for(made, state, made.kinds[j]) >= 0)
				for other: int in state.waiting:
					worth += int(made.kinds[other] == made.kinds[i])
				ways.append([worth, i])
		ways.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or a[0] == b[0] and a[1] < b[1])
		for way: Array in ways:
			var next := copy(state)
			pull(made, next, way[1])
			found.append(way[1])
			if _search(made, next, seen, left, found):
				return true
			found.resize(found.size() - 1)
	found.resize(start)
	return false


## The same order as in the answer, without what is gone. [] if it does not fit.
static func follow(made: Dictionary, from: Dictionary) -> PackedInt32Array:
	var state := copy(from)
	var found := PackedInt32Array()
	for thread: int in made.answer:
		if state.gone.has(thread):
			continue
		if not can_pull(made, state, thread):
			return PackedInt32Array()
		pull(made, state, thread)
		found.append(thread)
	return found


## What to pull from here on, or [] when nothing works any more.
static func way_out(made: Dictionary, state: Dictionary) -> PackedInt32Array:
	var found := follow(made, state)
	return solve(made, state) if found.is_empty() else found
