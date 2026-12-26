extends RefCounted
## One tray: cells filled from the top, pairs that fall, groups of three or more
## alike that go, and the junk that is on its way. No drawing and no input.

const COLS := 6
const ROWS := 9  # the first two lie above the rim
const RIM := 2
const JUNK := 9
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var cells := PackedInt32Array()  # 0 is empty, 1 and up are signs, JUNK is junk
var lift := PackedFloat32Array()  # cells still to fall, for the eye
var pair := [1, 2]
var next := [1, 2]
var col := 2
var row := 1
var turn := 0  # where the second one sits: SIDES
var waiting := 0  # junk to come
var going := PackedInt32Array()  # cells about to go


func _init() -> void:
	clear()


func clear() -> void:
	cells.resize(COLS * ROWS)
	cells.fill(0)
	lift.resize(COLS * ROWS)
	lift.fill(0.0)
	waiting = 0
	going.clear()


func is_free(x: int, y: int) -> bool:
	return x >= 0 and x < COLS and y < ROWS and (y < 0 or cells[y * COLS + x] == 0)


func fits(x: int, y: int, way: int) -> bool:
	return is_free(x, y) and is_free(x + SIDES[way].x, y + SIDES[way].y)


## Puts the pair in above the rim. False when there is no room at all.
func enter(kinds: Array) -> bool:
	pair = kinds
	turn = 0
	row = 1
	for x: int in [2, 3, 1, 4, 0, 5]:
		if fits(x, 1, 0):
			col = x
			return true
	return false


func shift(by: int) -> bool:
	if not fits(col + by, row, turn):
		return false
	col += by
	return true


## A quarter turn, pushed off a wall or the pile if it must be.
func spin() -> bool:
	for tries in [1, 2]:
		var way: int = (turn + tries) % 4
		for by: Vector2i in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
			if row + by.y >= 0 and fits(col + by.x, row + by.y, way):
				col += by.x
				row += by.y
				turn = way
				return true
	return false


func sink() -> bool:
	if not fits(col, row + 1, turn):
		return false
	row += 1
	return true


## The pair becomes part of the pile.
func lock() -> void:
	for i in 2:
		var x := col + (SIDES[turn].x if i == 1 else 0)
		var y := maxi(0, row + (SIDES[turn].y if i == 1 else 0))
		if cells[y * COLS + x] == 0:
			cells[y * COLS + x] = pair[i]
	fall()


## Everything drops as far as it can.
func fall() -> void:
	for x in COLS:
		var to := ROWS - 1
		for y in range(ROWS - 1, -1, -1):
			var here := y * COLS + x
			if cells[here] == 0:
				continue
			if to != y:
				cells[to * COLS + x] = cells[here]
				lift[to * COLS + x] = lift[here] + to - y
				cells[here] = 0
				lift[here] = 0.0
			to -= 1


## Finds what goes now: groups of three, and junk beside them. Returns how many
## signs, without the junk.
func find() -> int:
	going.clear()
	var seen := PackedByteArray()
	seen.resize(COLS * ROWS)
	var signs := 0
	for start in COLS * ROWS:
		var kind := cells[start]
		if kind == 0 or kind == JUNK or seen[start] == 1:
			continue
		var group := PackedInt32Array([start])
		seen[start] = 1
		var i := 0
		while i < group.size():
			var here := group[i]
			i += 1
			for other in _beside(here):
				if seen[other] == 0 and cells[other] == kind:
					seen[other] = 1
					group.append(other)
		if group.size() >= 3:
			signs += group.size()
			going.append_array(group)
	for i in signs:
		for other in _beside(going[i]):
			if cells[other] == JUNK and not going.has(other):
				going.append(other)
	return signs


static func _beside(here: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	var x := here % COLS
	if x > 0:
		found.append(here - 1)
	if x < COLS - 1:
		found.append(here + 1)
	if here >= COLS:
		found.append(here - COLS)
	if here < COLS * (ROWS - 1):
		found.append(here + COLS)
	return found


func remove() -> void:
	for here in going:
		cells[here] = 0
		lift[here] = 0.0
	going.clear()
	fall()


## Letters sent for one step of a chain.
static func worth(signs: int, step: int) -> int:
	return maxi(1, signs - 2) + (step - 1) * 2


## Junk from above, one to a column. Returns how many fell.
func take_junk(rng: RandomNumberGenerator) -> int:
	var order := range(COLS)
	for i in COLS:
		var j := rng.randi_range(i, COLS - 1)
		var kept: int = order[i]
		order[i] = order[j]
		order[j] = kept
	var count := 0
	for x: int in order:
		if waiting > 0 and cells[RIM * COLS + x] == 0:
			cells[x] = JUNK
			waiting -= 1
			count += 1
	fall()
	return count


func spills() -> bool:
	for i in RIM * COLS:
		if cells[i] != 0:
			return true
	return false


## Rows filled, counted from the bottom.
func high(x: int) -> int:
	for y in ROWS:
		if cells[y * COLS + x] != 0:
			return ROWS - y
	return 0


## The best place for this pair, as [col, turn]. `wrong` blurs the judgement;
## `greed` is how much a chain is worth against a low pile.
func best(rng: RandomNumberGenerator, wrong: float, greed: float) -> Array:
	var found := [col, 0]
	var most := -INF
	var kept := cells.duplicate()
	var way := lift.duplicate()
	var here := [col, row, turn]
	for x in COLS:
		for t in 4:
			if t >= 2 and pair[0] == pair[1] or not fits(x, 1, t):
				continue
			col = x
			row = 1
			turn = t
			while sink():
				pass
			lock()
			var value := 0.0
			var step := 0
			while true:
				var signs := find()
				if signs == 0:
					break
				step += 1
				value += worth(signs, step) * greed + going.size() * 0.5
				remove()
			var top := 0
			for c in COLS:
				var tall := high(c)
				top = maxi(top, tall)
				value -= tall * tall * 0.09
			value -= 60.0 if spills() else 0.0
			value -= maxi(0, top - 5) * 3.0
			# Two alike side by side are worth keeping.
			for i in COLS * ROWS:
				if cells[i] in [0, JUNK]:
					continue
				if i % COLS < COLS - 1 and cells[i + 1] == cells[i]:
					value += 0.9
				if i + COLS < cells.size() and cells[i + COLS] == cells[i]:
					value += 0.9
			value += rng.randfn() * wrong
			if value > most:
				most = value
				found = [x, t]
			cells = kept.duplicate()
	lift = way
	going.clear()
	col = here[0]
	row = here[1]
	turn = here[2]
	return found
