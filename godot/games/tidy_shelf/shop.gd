extends RefCounted
## The rules of Tidy Shelf, without anything to see. A shop is a list of shelves.
## Each has rows, the front one first; a row is three things, -1 for a free spot.
## Only the front row can be reached. Three alike in front go, and so does a front
## row with nothing in it while more stand behind.

const FREE := -1
const KINDS := 18
const WIDE := 3


static func plan(level: int) -> Dictionary:
	match level:
		1: return {"shelves": 4, "sets": 3, "kinds": 3, "free": 3, "shut": 0}
		2: return {"shelves": 4, "sets": 3, "kinds": 3, "free": 3, "shut": 0}
		3: return {"shelves": 6, "sets": 5, "kinds": 5, "free": 3, "shut": 0}
		4: return {"shelves": 6, "sets": 7, "kinds": 6, "free": 5, "shut": 0}
		5: return {"shelves": 6, "sets": 9, "kinds": 7, "free": 4, "shut": 0}
	var breath := level % 5 == 0
	var shelves := 8 if level < 14 or breath else 10
	var sets := mini(10 + (level - 6) / 3, 20) - (4 if breath else 0)
	return {"shelves": shelves, "sets": sets, "kinds": mini(KINDS, 8 + level / 3), "free": 5 if breath or level < 9 else 4 if level < 24 else 3,
			"shut": 0 if level < 8 or breath else 1 + int(level > 17 and level % 2 == 0)}


## {shelves, shut, par, answer}: `shut` counts the sets that open each shutter.
static func make(level: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = level * 6007 + 5
	var asked := plan(level)
	while true:
		var shop := _deal(asked, rng)
		var answer := solve(shop, rng, 2)
		if not answer.is_empty():
			shop.answer = answer
			shop.par = answer.size()
			return shop
		if asked.free < 6:
			asked.free += int(rng.randf() < 0.2)  # kinder, if it stays too hard
	return {}


static func _deal(asked: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var things := []
	for i: int in asked.sets:
		for k in 3:
			things.append(i % asked.kinds)
	# A new mix of kinds each time.
	var names := range(KINDS)
	_shuffle(names, rng)
	things = things.map(func(kind: int) -> int: return names[kind])
	_shuffle(things, rng)
	var count: int = asked.shelves
	var spots := []  # of the front row
	for i in count * WIDE:
		spots.append(i)
	_shuffle(spots, rng)
	var front: int = mini(things.size(), count * WIDE - asked.free)
	var shelves := []
	for i in count:
		shelves.append([PackedInt32Array([FREE, FREE, FREE])])
	for i in front:
		shelves[spots[i] / WIDE][0][spots[i] % WIDE] = things.pop_back()
	while not things.is_empty():
		var row := PackedInt32Array([FREE, FREE, FREE])
		var many := mini(things.size(), 3 if rng.randf() < 0.6 else 2)
		var gap := rng.randi_range(0, 2)
		for k in 3:
			if many == 3 or k != gap:
				if not things.is_empty():
					row[k] = things.pop_back()
		# On one of the shelves with the fewest rows.
		var at := rng.randi_range(0, count - 1)
		for i in count:
			var other := (at + i) % count
			if shelves[other].size() < shelves[at].size() and shelves[other][0].count(FREE) < WIDE:
				at = other
		shelves[at].append(row)
	# No set lies ready.
	for rows: Array in shelves:
		for row: PackedInt32Array in rows:
			if row[0] != FREE and row[0] == row[1] and row[1] == row[2]:
				return _deal(asked, rng)
		if rows[0].count(FREE) == WIDE and rows.size() > 1:
			rows.pop_front()
	var shut := PackedInt32Array()
	shut.resize(count)
	for i: int in asked.shut:
		shut[rng.randi_range(0, count / 2 - 1) * 2 + i % 2] = 2 + i * 3
	return {"shelves": shelves, "shut": shut}


static func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var keep: Variant = list[i]
		list[i] = list[j]
		list[j] = keep


# --- Playing --------------------------------------------------------------------

static func copy(shop: Dictionary) -> Dictionary:
	var shelves := []
	for rows: Array in shop.shelves:
		shelves.append(rows.map(func(row: PackedInt32Array) -> PackedInt32Array: return row.duplicate()))
	return {"shelves": shelves, "shut": shop.shut.duplicate()}


static func thing(shop: Dictionary, spot: int) -> int:
	return shop.shelves[spot / WIDE][0][spot % WIDE]


static func can(shop: Dictionary, from: int, to: int) -> bool:
	return from != to and shop.shut[from / WIDE] == 0 and shop.shut[to / WIDE] == 0 and thing(shop, from) != FREE and thing(shop, to) == FREE


## Moves a thing to a free spot. Returns what came of it: {set: kind or -1, on:
## shelf of the set, came: shelves whose next row came forward, opened}.
static func move(shop: Dictionary, from: int, to: int) -> Dictionary:
	var kind := thing(shop, from)
	shop.shelves[from / WIDE][0][from % WIDE] = FREE
	shop.shelves[to / WIDE][0][to % WIDE] = kind
	var done := {"set": -1, "on": to / WIDE, "came": PackedInt32Array(), "opened": PackedInt32Array()}
	if shop.shelves[to / WIDE][0].count(kind) == WIDE:
		done.set = kind
		shop.shelves[to / WIDE][0].fill(FREE)
		for i in shop.shut.size():
			if shop.shut[i] > 0:
				shop.shut[i] -= 1
				if shop.shut[i] == 0:
					done.opened.append(i)
	for shelf: int in [from / WIDE, to / WIDE]:
		var rows: Array = shop.shelves[shelf]
		if rows.size() > 1 and rows[0].count(FREE) == WIDE:
			rows.pop_front()
			done.came.append(shelf)
	return done


static func left(shop: Dictionary) -> int:
	var count := 0
	for rows: Array in shop.shelves:
		for row: PackedInt32Array in rows:
			count += WIDE - row.count(FREE)
	return count


static func free_spots(shop: Dictionary) -> int:
	var count := 0
	for i in shop.shelves.size():
		if shop.shut[i] == 0:
			count += shop.shelves[i][0].count(FREE)
	return count


# --- Solving --------------------------------------------------------------------

## Moves [from, to] that clear the shop: the shortest of some tries, or [].
static func solve(shop: Dictionary, rng: RandomNumberGenerator, tries := 4) -> Array:
	var best := []
	for i in tries:
		var found := _try(copy(shop), rng, 0.0 if i == 0 else 2.5)
		if not found.is_empty() and (best.is_empty() or found.size() < best.size()):
			best = found
	return best


static func _try(shop: Dictionary, rng: RandomNumberGenerator, noise: float) -> Array:
	var moves := []
	var rest := left(shop)
	for round_number in 200:
		if rest == 0:
			return moves
		var places := {}  # kind -> spots in front
		for spot: int in shop.shelves.size() * WIDE:
			if shop.shut[spot / WIDE] == 0:
				var kind := thing(shop, spot)
				if kind != FREE:
					if not places.has(kind):
						places[kind] = []
					places[kind].append(spot)
		var least := INF
		var goal := [-1, -1]
		for kind: int in places:
			if places[kind].size() < 3:
				continue
			for shelf in shop.shelves.size():
				if shop.shut[shelf] > 0:
					continue
				var row: PackedInt32Array = shop.shelves[shelf][0]
				var has := row.count(kind)
				var cost: float = (3 - has) + (3 - has - row.count(FREE)) * 1.5 - 0.3 * shop.shelves[shelf].size() + rng.randf() * noise
				if cost < least:
					least = cost
					goal = [kind, shelf]
		if goal[0] >= 0:
			if not _gather(shop, goal[0], goal[1], moves):
				return []
			rest -= 3
		elif not _dig(shop, moves, rng, noise):
			return []
	return []


## Brings three of a kind together on a shelf.
static func _gather(shop: Dictionary, kind: int, shelf: int, moves: Array) -> bool:
	for step in 14:
		var row: PackedInt32Array = shop.shelves[shelf][0]
		var hole := row.find(FREE)
		var from := -1
		var to := -1
		if hole >= 0:
			to = shelf * WIDE + hole
			var most := -1
			for spot in shop.shelves.size() * WIDE:
				if spot / WIDE != shelf and shop.shut[spot / WIDE] == 0 and thing(shop, spot) == kind:
					# Rather from a shelf that is not emptied by it, so that a hole stays.
					var worth: int = 3 - shop.shelves[spot / WIDE][0].count(FREE)
					if worth > most:
						most = worth
						from = spot
		else:
			for k in WIDE:
				if row[k] != kind:
					from = shelf * WIDE + k
			to = _hole(shop, row[from % WIDE], shelf)
		if from < 0 or to < 0:
			return false
		moves.append([from, to])
		if move(shop, from, to).set == kind:
			return true
	return false


## A free spot on another shelf, best beside its like.
static func _hole(shop: Dictionary, kind: int, but: int) -> int:
	var best := -1
	var most := -1.0
	for shelf in shop.shelves.size():
		if shelf == but or shop.shut[shelf] > 0:
			continue
		var row: PackedInt32Array = shop.shelves[shelf][0]
		var at := row.find(FREE)
		if at >= 0:
			var worth: float = row.count(kind) * 3.0 + (1.0 if row.count(FREE) < WIDE else 0.0)
			if worth > most:
				most = worth
				best = shelf * WIDE + at
	return best


## Clears the front of a shelf to see what stands behind it.
static func _dig(shop: Dictionary, moves: Array, rng: RandomNumberGenerator, noise: float) -> bool:
	var all := free_spots(shop)
	var best := -1
	var least := INF
	for shelf in shop.shelves.size():
		if shop.shut[shelf] > 0 or shop.shelves[shelf].size() < 2:
			continue
		var empty: int = shop.shelves[shelf][0].count(FREE)
		if all - empty < WIDE - empty:
			continue
		var cost: float = WIDE - empty + rng.randf() * noise
		if cost < least:
			least = cost
			best = shelf
	if best < 0:
		return false
	var rows: int = shop.shelves[best].size()
	for k in WIDE:
		if shop.shelves[best][0][k] == FREE:
			continue
		var to := _hole(shop, shop.shelves[best][0][k], best)
		if to < 0:
			return false
		moves.append([best * WIDE + k, to])
		move(shop, best * WIDE + k, to)
		if shop.shelves[best].size() < rows:
			break
	return true
