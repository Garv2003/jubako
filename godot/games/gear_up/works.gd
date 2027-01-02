extends RefCounted
## The rules of cogs, and how a board of them is made. Lengths are in modules:
## the pitch radius of a cog is half its number of teeth.
##
## A board is built backwards: a train of cogs is laid from the motor to the
## bell, its cogs go to the tray, and only then come pegs that lead nowhere.

enum { PEG, MOTOR, BELL, BLOCKED }
const TEETH := [10, 18, 26]
const RADIUS := [5.0, 9.0, 13.0]
const MOTOR_SIZE := 1
const BELL_SIZE := 2
const WIDE := 92.0
const HIGH := 90.0
const EDGE := 1.5  # room a cog needs beside its pitch radius, for its teeth
const TOUCH := 0.05  # two cogs this near to the right distance mesh
const CLEAR := 1.9  # least gap of cogs that do not, so that everybody sees it
const ROUNDS := 400
## For each of the first boxes the try that works, found by generate.gd, so that
## a slow phone does not have to look for it.
const LIST := "res://games/gear_up/tries.txt"

static var _known := PackedInt32Array()


## {first, second, loose, blocked, spare}: cogs to the first bell, more cogs to a
## second one (-1 for one bell), pegs too many, blocked ones, cogs too many.
static func plan(level: int) -> Dictionary:
	match level:
		1:
			return {"first": 1, "second": -1, "loose": 0, "blocked": 0, "spare": 0}
		2:
			return {"first": 2, "second": -1, "loose": 0, "blocked": 0, "spare": 0}
		3:
			return {"first": 2, "second": -1, "loose": 1, "blocked": 0, "spare": 0}
		4, 5:
			return {"first": 3, "second": -1, "loose": 1, "blocked": 0, "spare": 0}
		6, 7:
			return {"first": 3, "second": -1, "loose": 2, "blocked": 1, "spare": 0}
		8, 9:
			return {"first": 3, "second": -1, "loose": 2, "blocked": 1, "spare": 1}
		10:
			return {"first": 2, "second": 0, "loose": 1, "blocked": 0, "spare": 0}
		11, 12:
			return {"first": 2, "second": 1, "loose": 2, "blocked": 0, "spare": 0}
	# Every fifth board lets people breathe.
	var hard := clampi(1 + (level - 13) / 7, 1, 4) - int(level % 5 == 0)
	if level % 2 == 0:
		return {"first": 2 + int(hard > 1), "second": 1 + int(hard > 2), "loose": 2 + int(hard > 1), "blocked": hard % 2, "spare": int(hard > 0)}
	return {"first": 4 + int(hard > 2), "second": -1, "loose": 2 + hard / 2, "blocked": 1, "spare": int(hard > 0) + int(hard > 3)}


## {at, kind, want, answer, tray, motor}. `want` is the way a bell has to turn
## and `answer` the size on each peg, or -1. Ways are 1 for clockwise, or -1.
static func make(level: int) -> Dictionary:
	if _known.is_empty():
		for part in FileAccess.get_file_as_string(LIST).split(" ", false):
			_known.append(int(part))
	var count := _known.size()
	if level <= count:
		return search(level, _known[level - 1])[0]
	# After the list its harder half comes back, mirrored in three ways by turns.
	var half := count / 2
	var past := level - 1 - count
	var number := count - half + past % half
	var made: Dictionary = search(number + 1, _known[number])[0]
	var how := 1 + past / half % 3
	for i in made.at.size():
		var place: Vector2 = made.at[i]
		made.at[i] = Vector2(WIDE - place.x if how & 1 else place.x, HIGH - place.y if how & 2 else place.y)
		if how < 3:  # seen in one mirror, clockwise is the other way
			made.want[i] = -made.want[i]
	if how < 3:
		made.motor = -made.motor
	return made


## Tries one board after another from number `first`, and gives back [board, number].
static func search(level: int, first: int) -> Array:
	var rng := RandomNumberGenerator.new()
	var asked := plan(level)
	for i in ROUNDS:
		rng.seed = level * 1000 + i
		# A plan that does not fit on the board loses its extras bit by bit.
		if i % 20 == 19:
			if asked.loose > 1:
				asked.loose -= 1
			elif asked.second > 0:
				asked.second -= 1
			else:
				asked.first = maxi(1, asked.first - 1)
		if i < first:
			continue
		var made := _try(rng, asked)
		if not made.is_empty():
			return [made, i]
	return [_plain(), ROUNDS - 1]


## In the rare case that nothing fitted.
static func _plain() -> Dictionary:
	return {"at": PackedVector2Array([Vector2(28, 45), Vector2(28 + 18, 45), Vector2(28 + 18 + 22, 45)]), "kind": PackedInt32Array([MOTOR, PEG, BELL]),
		"want": PackedInt32Array([0, 0, 1]), "answer": PackedInt32Array([-1, 1, -1]), "tray": PackedInt32Array([0, 1, 0]), "motor": 1}


static func _try(rng: RandomNumberGenerator, asked: Dictionary) -> Dictionary:
	var at := PackedVector2Array()
	var kind := PackedInt32Array()
	var answer := PackedInt32Array()
	var wide := PackedFloat64Array()  # pitch radius in the answer
	var edge: float = RADIUS[MOTOR_SIZE] + 3.0
	at.append(Vector2(rng.randf_range(edge, WIDE - edge), rng.randf_range(edge, HIGH - edge)))
	kind.append(MOTOR)
	answer.append(-1)
	wide.append(RADIUS[MOTOR_SIZE])
	if not _branch(rng, at, kind, answer, wide, 0, asked.first):
		return {}
	if asked.second >= 0 and not _branch(rng, at, kind, answer, wide, asked.first, asked.second):
		return {}
	var train := at.size()
	for i: int in asked.loose + asked.blocked:
		if not _mislead(rng, at, kind, train, BLOCKED if i < asked.blocked else PEG):
			return {}
		answer.append(-1)
		wide.append(0.0)
	var tray := PackedInt32Array([0, 0, 0])
	for size in answer:
		if size >= 0:
			tray[size] += 1
	for i: int in asked.spare:
		tray[rng.randi_range(0, 2)] += 1
	var motor := 1 if rng.randf() < 0.5 else -1
	var made := {"at": at, "kind": kind, "want": PackedInt32Array(), "answer": answer, "tray": tray, "motor": motor}
	var ways: PackedInt32Array = run(made, answer).ways
	for i in at.size():
		made.want.append(ways[i] if kind[i] == BELL else 0)
	return made


## Adds some cogs and a bell. They start at one of the first places, up to
## `most`, or at the motor when that is 0. What went wrong is taken off and tried
## again, which is far quicker than a new board.
static func _branch(rng: RandomNumberGenerator, at: PackedVector2Array, kind: PackedInt32Array, answer: PackedInt32Array, wide: PackedFloat64Array, most: int, cogs: int) -> bool:
	var before := at.size()
	for again in 8:
		var last := rng.randi_range(1, most) if most > 0 else 0
		var fine := true
		for i in cogs:
			fine = fine and _grow(rng, at, kind, answer, wide, last, PEG)
			last = at.size() - 1
		if fine and _grow(rng, at, kind, answer, wide, last, BELL):
			return true
		for list: Variant in [at, kind, answer, wide]:
			list.resize(before)
	return false


## Adds the next cog of the train, which touches `last` and no other.
static func _grow(rng: RandomNumberGenerator, at: PackedVector2Array, kind: PackedInt32Array, answer: PackedInt32Array, wide: PackedFloat64Array, last: int, what: int) -> bool:
	for again in 14:
		var size := BELL_SIZE
		if what == PEG:
			size = [0, 0, 1, 1, 1, 2][rng.randi_range(0, 5)]
		var r: float = RADIUS[size]
		var place := at[last] + Vector2.from_angle(rng.randf() * TAU) * (wide[last] + r)
		if not _inside(place, r + 1.6) or not _clean(at, kind, place, what):
			continue
		var free := true
		for i in at.size():
			if i != last and at[i].distance_to(place) < wide[i] + r + CLEAR:
				free = false
				break
		if free:
			at.append(place)
			kind.append(what)
			answer.append(size if what == PEG else -1)
			wide.append(r)
			return true
	return false


## Adds a peg that looks useful: some cog on it touches one or two of the train.
static func _mislead(rng: RandomNumberGenerator, at: PackedVector2Array, kind: PackedInt32Array, train: int, what: int) -> bool:
	for again in 40:
		var one := rng.randi_range(0, train - 1)
		var r: float = RADIUS[rng.randi_range(0, 2)]
		var far: float = _size_of(rng, kind[one]) + r
		var place := at[one] + Vector2.from_angle(rng.randf() * TAU) * far
		if again < 28:
			var two := rng.randi_range(0, train - 1)
			var gap := at[two] - at[one]
			var long := gap.length()
			var other: float = _size_of(rng, kind[two]) + r
			if two == one or long > far + other or long < absf(far - other):
				continue
			var along := (far * far - other * other + long * long) / (2.0 * long)
			var side := sqrt(maxf(0.0, far * far - along * along)) * (1.0 if rng.randf() < 0.5 else -1.0)
			place = at[one] + gap / long * along + gap.orthogonal() / long * side
		if _inside(place, 7.0) and _clean(at, kind, place, what):
			at.append(place)
			kind.append(what)
			return true
	return false


static func _size_of(rng: RandomNumberGenerator, kind: int) -> float:
	return RADIUS[MOTOR_SIZE] if kind == MOTOR else RADIUS[BELL_SIZE] if kind == BELL else RADIUS[rng.randi_range(0, 2)]


static func _inside(place: Vector2, r: float) -> bool:
	return place.x >= r and place.y >= r and place.x <= WIDE - r and place.y <= HIGH - r


## Whatever cogs are put on them, two pegs must mesh exactly, be clearly apart
## or be clearly too near. All sums of two radii are 4 apart, from 10 to 26.
static func _clean(at: PackedVector2Array, kind: PackedInt32Array, place: Vector2, what: int) -> bool:
	for i in at.size():
		var far := at[i].distance_to(place)
		var least: float = _least(kind[i]) + _least(what)
		var most: float = _most(kind[i]) + _most(what)
		if far > most + CLEAR:
			continue
		if far < least - 0.01:
			return false
		var over := fposmod(far - least + 0.01, 4.0) - 0.01
		if over > 0.01 and (over < CLEAR or over > 3.0):
			return false
	return true


static func _least(kind: int) -> float:
	return RADIUS[MOTOR_SIZE] if kind == MOTOR else RADIUS[BELL_SIZE] if kind == BELL else RADIUS[0]


static func _most(kind: int) -> float:
	return RADIUS[MOTOR_SIZE] if kind == MOTOR else RADIUS[BELL_SIZE]


## The cog on place `i`, or -1.
static func size_at(board: Dictionary, on: PackedInt32Array, i: int) -> int:
	match board.kind[i]:
		MOTOR:
			return MOTOR_SIZE
		BELL:
			return BELL_SIZE
		BLOCKED:
			return -1
	return on[i]


## "" when a cog can go on a peg, or the reason why not.
static func refusal(board: Dictionary, on: PackedInt32Array, peg: int, size: int) -> String:
	if board.kind[peg] != PEG:
		return "Nothing fits there"
	var place: Vector2 = board.at[peg]
	if not _inside(place, RADIUS[size] + EDGE):
		return "Too big for the edge"
	for i in board.at.size():
		var other := size_at(board, on, i)
		if i != peg and other >= 0 and place.distance_to(board.at[i]) < RADIUS[size] + RADIUS[other] - TOUCH:
			return "Too big to fit there"
	return ""


## What the motor turns: {ways, from, order, jams}. `ways` is 1, -1 or 0 for
## each place, `from` the cog each one meets first, `order` the cogs so that every one comes after that
## one, and `jams` the pairs that push each other the wrong way.
static func run(board: Dictionary, on: PackedInt32Array) -> Dictionary:
	var at: PackedVector2Array = board.at
	var count := at.size()
	var sizes := PackedInt32Array()
	for i in count:
		sizes.append(size_at(board, on, i))
	var ways := PackedInt32Array()
	ways.resize(count)
	var from := PackedInt32Array()
	from.resize(count)
	from.fill(-1)
	var seen := PackedByteArray()
	seen.resize(count)
	var order := PackedInt32Array()
	var jams: Array[Vector2i] = []
	for start in count:  # place 0 is the motor; the rest stands still but meshes too
		if seen[start] or sizes[start] < 0:
			continue
		seen[start] = 1
		order.append(start)
		if start == 0:
			ways[0] = board.motor
		var next := order.size() - 1
		while next < order.size():
			var i := order[next]
			next += 1
			for j in count:
				if j == i or sizes[j] < 0 or absf(at[i].distance_to(at[j]) - RADIUS[sizes[i]] - RADIUS[sizes[j]]) > TOUCH:
					continue
				if not seen[j]:
					seen[j] = 1
					from[j] = i
					ways[j] = -ways[i]
					order.append(j)
				elif ways[i] != 0 and ways[j] == ways[i] and i < j:
					jams.append(Vector2i(i, j))
	return {"ways": ways, "from": from, "order": order, "jams": jams}


static func solved(board: Dictionary, train: Dictionary) -> bool:
	if not train.jams.is_empty():
		return false
	for i in board.at.size():
		if board.want[i] != 0 and train.ways[i] != board.want[i]:
			return false
	return true


## How far cog `j` must be turned so that its teeth sit in the gaps of cog `i`:
## the right one of many equal ones is the nearest to how it stands now.
static func meshed(from: Vector2, to: Vector2, teeth: int, turn: float, other: int, now: float) -> float:
	var way := (to - from).angle()
	var share := (way - turn) * teeth / TAU
	var step := TAU / other
	var right := way + PI - (0.5 - share) * step
	return right + roundf((now - right) / step) * step
