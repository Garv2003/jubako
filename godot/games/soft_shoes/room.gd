extends RefCounted
## One room by night: hedges, three cakes, a door, and guards who do the same
## round again and again. plan() finds a silent way that nobody sees, which is
## how every room in rooms.txt was tested.

const SIZE := Vector2i(11, 16)
const SIDE := 60.0
const ROUND := 16.0  # seconds, the same for all guards
const BEAT := 0.5  # a silent step to the next square
const BEATS := 32
const RANGE := 232.0
const HALF := 0.5  # half the angle of a view
const WAYS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const TURN := 0.6  # seconds to turn round
## What may lie on a square: a bush nobody can look into, a rug on which running
## is silent, and a board that creaks even under a soft step.
enum { BARE, BUSH, RUG, CREAK }

var walls := PackedByteArray()
var marks := PackedByteArray()
var cakes: Array[Vector2i] = []
var start := Vector2i.ZERO
var door := Vector2i.ZERO
## [square, other square, offset], or [square, first way, second way, offset] for
## one who stands and looks two ways, or [square, way] for one who sleeps until a
## noise.
var guards: Array = []
## Found by plan(): how much timing the way asks for.
var risk := 0.0

var _flip := 0
var _spin := 1.0  # a mirrored guard turns the other way round


## `flip`: 1 left and right, 2 top and bottom.
func _init(text := "", flip := 0) -> void:
	_flip = flip
	_spin = -1.0 if flip == 1 or flip == 2 else 1.0
	walls.resize(SIZE.x * SIZE.y)
	marks.resize(SIZE.x * SIZE.y)
	if text == "":
		return
	var parts := text.split("|")
	for i in SIZE.x * SIZE.y:
		var at := _flipped(Vector2i(i % SIZE.x, i / SIZE.x), flip)
		match parts[0][i]:
			"#":
				walls[at.y * SIZE.x + at.x] = 1
			"h", "r", "k":
				marks[at.y * SIZE.x + at.x] = {"h": BUSH, "r": RUG, "k": CREAK}[parts[0][i]]
			"c":
				cakes.append(at)
			"S":
				start = at
			"D":
				door = at
	for part in parts[1].split(";", false):
		var n := part.split(",")
		var from := _flipped(Vector2i(int(n[0]), int(n[1])), flip)
		if n[2] == "z":
			guards.append([from, _mirrored(int(n[3]))])
		elif n[2] == "x":
			guards.append([from, _mirrored(int(n[3])), _mirrored(int(n[4])), int(n[5])])
		else:
			guards.append([from, _flipped(Vector2i(int(n[2]), int(n[3])), flip), int(n[4])])


static func _flipped(at: Vector2i, flip: int) -> Vector2i:
	return Vector2i(SIZE.x - 1 - at.x if flip & 1 else at.x, SIZE.y - 1 - at.y if flip & 2 else at.y)


func _mirrored(way: int) -> int:
	return (way + 2) % 4 if _flip & 1 and way % 2 == 0 or _flip & 2 and way % 2 == 1 else way


## A look part of the way from one direction to another.
func _swing(from: int, to: int, part: float) -> float:
	var first := _mirrored(from) * PI / 2.0
	return from * PI / 2.0 + _spin * (lerp_angle(first, _mirrored(to) * PI / 2.0, part) - first)


func text() -> String:
	var line := ""
	for i in walls.size():
		var at := Vector2i(i % SIZE.x, i / SIZE.x)
		line += "#" if walls[i] else "c" if at in cakes else "S" if at == start else "D" if at == door else ".hrk"[marks[i]]
	var all := guards.map(func(one: Array) -> String:
		if one.size() == 2:
			return "%d,%d,z,%d" % [one[0].x, one[0].y, one[1]]
		if one.size() == 4:
			return "%d,%d,x,%d,%d,%d" % [one[0].x, one[0].y, one[1], one[2], one[3]]
		return "%d,%d,%d,%d,%d" % [one[0].x, one[0].y, one[1].x, one[1].y, one[2]])
	return line + "|" + ";".join(all)


func is_wall(cell: Vector2i) -> bool:
	return cell.x < 0 or cell.y < 0 or cell.x >= SIZE.x or cell.y >= SIZE.y or walls[cell.y * SIZE.x + cell.x] == 1


## What lies on the square under a point.
func mark_at(at: Vector2) -> int:
	var cell := Vector2i(at / SIDE)
	return marks[clampi(cell.y, 0, SIZE.y - 1) * SIZE.x + clampi(cell.x, 0, SIZE.x - 1)]


func sleeps(guard: int) -> bool:
	return guards[guard].size() == 2


static func middle(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * SIDE


## Where a guard is after so many seconds of its round (x, y) and where it looks
## (z, an angle).
func where(guard: int, seconds: float) -> Vector3:
	var one: Array = guards[guard]
	var from := middle(one[0])
	if one.size() == 2:
		return Vector3(from.x, from.y, one[1] * PI / 2.0)
	if one.size() == 4:
		var at := fposmod(seconds + one[3] * BEAT, ROUND)
		var half := ROUND / 2.0
		if at < half:
			return Vector3(from.x, from.y, _swing(one[2], one[1], clampf(at / TURN, 0.0, 1.0)))
		return Vector3(from.x, from.y, _swing(one[1], one[2], clampf((at - half) / TURN, 0.0, 1.0)))
	var to := middle(one[1])
	var walk := from.distance_to(to) / SIDE  # one square a second
	var wait := ROUND / 2.0 - walk
	var at := fposmod(seconds + one[2] * BEAT, ROUND)
	var back := at >= ROUND / 2.0
	if back:
		at -= ROUND / 2.0
		var other := from
		from = to
		to = other
	var ahead := (to - from).angle()
	var here := from.lerp(to, minf(1.0, at / walk))
	# It turns round at the end of its wait.
	var turned := clampf((at - walk - wait + TURN) / TURN, 0.0, 1.0)
	return Vector3(here.x, here.y, ahead + PI * turned * _spin)


## How far one can see from a point, up to `most`.
func ray(from: Vector2, way: Vector2, most: float) -> float:
	var cell := Vector2i(from / SIDE)
	var step := Vector2i(1 if way.x > 0.0 else -1, 1 if way.y > 0.0 else -1)
	var each := Vector2(SIDE / maxf(absf(way.x), 0.00001), SIDE / maxf(absf(way.y), 0.00001))
	var next := Vector2(
		((cell.x + (1 if way.x > 0.0 else 0)) * SIDE - from.x) * step.x * each.x / SIDE,
		((cell.y + (1 if way.y > 0.0 else 0)) * SIDE - from.y) * step.y * each.y / SIDE)
	while true:
		var far := minf(next.x, next.y)
		if far >= most:
			return most
		if next.x < next.y:
			cell.x += step.x
			next.x += each.x
		else:
			cell.y += step.y
			next.y += each.y
		if is_wall(cell):
			return far
	return most


## Can a guard who stands at `view` see this point? `more` widens the view.
func sees(view: Vector3, at: Vector2, more := 0.0) -> bool:
	var by := at - Vector2(view.x, view.y)
	var far := by.length()
	if far > RANGE + more * 60.0:
		return false
	if far < 1.0:
		return true
	if absf(angle_difference(by.angle(), view.z)) > HALF + more:
		return false
	return ray(Vector2(view.x, view.y), by / far, far) >= far - 0.5


# --- The test of a room -----------------------------------------------------------

## For every beat of the round, the squares this guard can look at or walks on.
## Nobody looks into a bush, and a sleeper is only to be kept away from.
func looks(guard: int) -> Array[PackedByteArray]:
	var all: Array[PackedByteArray] = []
	for beat in BEATS:
		all.append(all[0] if sleeps(guard) and beat > 0 else look(guard, beat))
	return all


## One beat of it, so that a game can spread the work over many frames.
func look(guard: int, beat: int) -> PackedByteArray:
	var asleep := sleeps(guard)
	var row := PackedByteArray()
	row.resize(walls.size())
	for part: float in [0.0, 0.25, 0.5]:
		var view := where(guard, beat * BEAT + part)
		var from := Vector2(view.x, view.y)
		var cell := Vector2i(from / SIDE)
		for y in range(maxi(0, cell.y - 4), mini(SIZE.y, cell.y + 5)):
			for x in range(maxi(0, cell.x - 4), mini(SIZE.x, cell.x + 5)):
				var i := y * SIZE.x + x
				if row[i] or walls[i]:
					continue
				var at := middle(Vector2i(x, y))
				if at.distance_to(from) < 70.0:
					row[i] = 1
				elif asleep or marks[i] == BUSH:
					continue
				elif sees(view, at, 0.12) or sees(view, at + Vector2(16, 0), 0.05) or sees(view, at - Vector2(16, 0), 0.05) or sees(view, at + Vector2(0, 16), 0.05) or sees(view, at - Vector2(0, 16), 0.05):
					row[i] = 1
	return row


## The same for all guards together. `later` moves each guard's round on by so
## many beats.
func watched(each: Array, later := PackedInt32Array()) -> Array[PackedByteArray]:
	var all: Array[PackedByteArray] = []
	for beat in BEATS:
		var row := PackedByteArray()
		row.resize(walls.size())
		for guard in each.size():
			var one: PackedByteArray = each[guard][(beat + (later[guard] if later else 0)) % BEATS]
			for i in row.size():
				if one[i]:
					row[i] = 1
		all.append(row)
	return all


## Where to go next from everywhere and at every beat, to leave unseen with any
## one cake. The square to step on, or -1, by square + many * (beat + BEATS *
## (1 with a cake)).
func guide(row: Array[PackedByteArray], got: Array[bool]) -> PackedInt32Array:
	var many := walls.size()
	var next := PackedInt32Array()
	next.resize(many * BEATS * 2)
	next.fill(-1)
	var ends := door.y * SIZE.x + door.x
	var cake := PackedByteArray()
	cake.resize(many)
	for i in cakes.size():
		if not got[i]:
			cake[cakes[i].y * SIZE.x + cakes[i].x] = 1
	var queue := PackedInt32Array()
	for beat in BEATS:
		next[ends + many * (beat + BEATS)] = ends
		queue.append(ends + many * (beat + BEATS))
	var off := PackedInt32Array([0, 1, SIZE.x, -1, -SIZE.x])
	var at := 0
	while at < queue.size():
		var state := queue[at]
		at += 1
		var cell := state % many
		var beat := state / many % BEATS
		var have := state / many / BEATS
		var before := (beat + BEATS - 1) % BEATS
		if row[beat][cell] or row[before][cell]:
			continue
		var x := cell % SIZE.x
		for k in 5:
			if k == 1 and x == SIZE.x - 1 or k == 3 and x == 0:
				continue
			var from := cell + off[k]
			if from < 0 or from >= many or walls[from] or marks[from] == CREAK or from == ends:
				continue
			for had in have + 1:
				if have == 0 and cake[cell] or had < have and not cake[cell]:
					continue
				var old := from + many * (before + BEATS * had)
				if next[old] < 0:
					next[old] = cell
					queue.append(old)
	return next


## The quickest silent way for somebody nobody sees: the square at every beat,
## from the start by way of all cakes in `want` (a bit for each) to the door.
## Empty if there is none.
func plan(want := 7) -> Array[Vector2i]:
	var rows := watched(range(guards.size()).map(looks))
	var many := walls.size()
	var first := start.y * SIZE.x + start.x
	# Whoever stands at the start may look on for as long as they like.
	for row in rows:
		if row[first]:
			return []
	var ends := door.y * SIZE.x + door.x
	var bit := PackedByteArray()
	bit.resize(many)
	for i in cakes.size():
		bit[cakes[i].y * SIZE.x + cakes[i].x] = 1 << i & want
	# A state is square + many * (beat + BEATS * cakes taken).
	var came := PackedInt32Array()
	came.resize(many * BEATS * 8)
	came.fill(-1)
	var queue := PackedInt32Array([first])
	came[first] = first
	var off := PackedInt32Array([0, 1, SIZE.x, -1, -SIZE.x])
	var at := 0
	while at < queue.size():
		var state := queue[at]
		at += 1
		var cell := state % many
		var beat := state / many % BEATS
		var have := state / many / BEATS
		if cell == ends and have == want:
			var way: Array[Vector2i] = []
			while true:
				way.push_front(Vector2i(state % many % SIZE.x, state % many / SIZE.x))
				if came[state] == state:
					_measure(way, rows)
					return way
				state = came[state]
		var now := rows[beat]
		var later := (beat + 1) % BEATS
		var after := rows[later]
		var x := cell % SIZE.x
		for k in 5:
			if k == 1 and x == SIZE.x - 1 or k == 3 and x == 0:
				continue
			var to := cell + off[k]
			if to < 0 or to >= many or walls[to] or marks[to] == CREAK or now[to] or after[to]:
				continue
			# The door ends the room, so it comes last.
			if to == ends and (have | bit[to]) != want:
				continue
			var next := to + many * (later + BEATS * (have | bit[to]))
			if came[next] < 0:
				came[next] = state
				queue.append(next)
	return []


func _measure(way: Array[Vector2i], rows: Array[PackedByteArray]) -> void:
	risk = way.size() / 12.0
	var seen := {}
	for cell in way:
		if not seen.has(cell):
			seen[cell] = true
			var share := 0.0
			for row in rows:
				share += float(row[cell.y * SIZE.x + cell.x]) / BEATS
			# The longest time in a row that nobody looks here.
			var free := 0
			var most := 0
			for i in BEATS * 2:
				free = 0 if rows[i % BEATS][cell.y * SIZE.x + cell.x] else free + 1
				most = maxi(most, free)
			risk += share * share * 4.0 + (4.0 / most if most < BEATS else 0.0)
