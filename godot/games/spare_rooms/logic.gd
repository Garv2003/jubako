extends RefCounted
## The rules of Spare Rooms, and a search that looks for a way to win.
##
## A state is [columns, rooms, homes]: cards from bottom to top, four cards or
## -1, and how many cards of each suit are home. It is never changed, a move
## makes a new one. A move is (from, count, to): columns are 0 to 7, the rooms
## 10 to 13, and as targets also ROOM, any free one, and HOME.
##
## Same rules, order of moves and guess as in generate.mjs.

const Cards := preload("res://shared/cards.gd")

const FIRST := 10
const ROOM := 20
const HOME := 21
const NOTHING := Vector3i(-1, 0, 0)

## The search: goes on where the guess is lowest.
var way: Array[Vector3i] = []  # found, from the start to where the rest plays itself
var over := false
var looked := 0

var _heap: Array[Vector2] = []  # guess, place in the list
var _states: Array = []
var _from: Array[Vector2i] = []  # (state before, steps so far)
var _moves: Array[Vector3i] = []
var _known := {}


static func fits(card: int, below: int) -> bool:
	return Cards.rank(below) == Cards.rank(card) + 1 and Cards.is_red(below) != Cards.is_red(card)


## Cards at the top of a column that can go together.
static func run_of(column: PackedInt32Array) -> int:
	var count := mini(1, column.size())
	while count < column.size() and fits(column[-count], column[-count - 1]):
		count += 1
	return count


static func free_rooms(state: Array) -> int:
	return state[1].count(-1)


static func blanks(state: Array) -> int:
	var count := 0
	for column: PackedInt32Array in state[0]:
		count += int(column.is_empty())
	return count


## Cards go one by one over free rooms and empty columns, so that many at once.
static func at_once(state: Array, to_blank: bool) -> int:
	return (free_rooms(state) + 1) << (blanks(state) - int(to_blank))


static func top_of(state: Array, from: int) -> int:
	if from >= FIRST:
		return state[1][from - FIRST]
	return state[0][from][-1] if not state[0][from].is_empty() else -1


static func is_homely(state: Array, card: int) -> bool:
	return state[2][card / 13] == card % 13


## Nothing left could want to lie on this card.
static func is_safe(state: Array, card: int) -> bool:
	var rank := card % 13
	var other := 0 if Cards.is_red(card) else 1
	return rank <= 1 or state[2][other] >= rank and state[2][other + 2] >= rank


static func can_move(state: Array, from: int, count: int, to: int) -> bool:
	if from < 0 or count < 1 or from == to:
		return false
	var top := top_of(state, from)
	if top < 0:
		return false
	if to == HOME:
		return count == 1 and is_homely(state, top)
	if to == ROOM:
		return count == 1 and from < FIRST and free_rooms(state) > 0
	if to >= FIRST:
		return count == 1 and state[1][to - FIRST] < 0
	if to >= state[0].size():
		return false
	var card := top
	if from < FIRST:
		if count > run_of(state[0][from]):
			return false
		card = state[0][from][-count]
	elif count > 1:
		return false
	var target: PackedInt32Array = state[0][to]
	return count <= at_once(state, target.is_empty()) and (target.is_empty() or fits(card, target[-1]))


static func play(state: Array, move: Vector3i) -> Array:
	var columns: Array = state[0].duplicate()
	var rooms: PackedInt32Array = state[1]
	var homes: PackedInt32Array = state[2]
	var cards: PackedInt32Array
	if move.x >= FIRST:
		cards = PackedInt32Array([rooms[move.x - FIRST]])
		rooms = rooms.duplicate()
		rooms[move.x - FIRST] = -1
	else:
		var column: PackedInt32Array = columns[move.x]
		cards = column.slice(column.size() - move.y)
		columns[move.x] = column.slice(0, column.size() - move.y)
	if move.z == HOME:
		homes = homes.duplicate()
		homes[cards[0] / 13] += 1
	elif move.z >= FIRST:
		rooms = rooms.duplicate()
		rooms[rooms.find(-1) if move.z == ROOM else move.z - FIRST] = cards[0]
	else:
		columns[move.z] = columns[move.z] + cards
	return [columns, rooms, homes]


## Cards that lie on a smaller one, and so have to move at least once more.
static func blocked(column: PackedInt32Array) -> int:
	var low := 99
	var count := 0
	for card in column:
		var rank := card % 13
		if rank > low:
			count += 1
		else:
			low = rank
	return count


## Nothing can go wrong any more: the rest plays itself.
static func is_settled(state: Array) -> bool:
	for column: PackedInt32Array in state[0]:
		if blocked(column) > 0:
			return false
	return true


static func key(state: Array) -> String:
	var parts := PackedStringArray()
	for column: PackedInt32Array in state[0]:
		parts.append(str(column))
	parts.sort()
	var rooms: PackedInt32Array = state[1].duplicate()
	rooms.sort()
	return "".join(parts) + str(rooms)


static func options(state: Array) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var columns: Array = state[0]
	var sources: Array[Vector3i] = []  # from, top card, run
	for i in columns.size():
		if not columns[i].is_empty():
			sources.append(Vector3i(i, columns[i][-1], run_of(columns[i])))
	for i in 4:
		if state[1][i] >= 0:
			sources.append(Vector3i(FIRST + i, state[1][i], 1))
	for from in sources:
		if is_homely(state, from.y):
			if is_safe(state, from.y):
				return [Vector3i(from.x, 1, HOME)]
			out.append(Vector3i(from.x, 1, HOME))
	var free := free_rooms(state)
	var many := at_once(state, false)
	for from in sources:
		var used := false
		for to in columns.size():
			if to == from.x:
				continue
			var target: PackedInt32Array = columns[to]
			if not target.is_empty():
				var count := target[-1] % 13 - from.y % 13
				if count < 1 or count > from.z or count > many:
					continue
				if (Cards.is_red(target[-1]) == Cards.is_red(from.y)) == (count % 2 == 0):
					out.append(Vector3i(from.x, count, to))
			elif not used:
				used = true
				for count in range(1, mini(from.z, many >> 1) + 1):
					if from.x >= FIRST or count < columns[from.x].size():
						out.append(Vector3i(from.x, count, to))
		if free > 0 and from.x < FIRST:
			out.append(Vector3i(from.x, 1, ROOM))
	return out


## Lower is nearer to the end.
static func guess(state: Array) -> float:
	var sum := 0.0
	for column: PackedInt32Array in state[0]:
		sum += blocked(column) * 2.0 if not column.is_empty() else -1.5
	sum += (4 - free_rooms(state)) * 1.2
	for suit in 4:
		var done: int = state[2][suit]
		sum -= done * 0.7
		if done > 12:
			continue
		for column: PackedInt32Array in state[0]:
			var at := column.find(suit * 13 + done)
			if at >= 0:
				sum += (column.size() - 1 - at) * 0.8
				break
	return sum


# --- The search ---

func begin(state: Array) -> void:
	_states = [state]
	_from = [Vector2i(-1, 0)]
	_moves = [NOTHING]
	_known = {key(state): true}
	_heap = [Vector2(0, 0)]


## Works for about so many millionths of a second. `over` tells when it is done;
## `way` stays empty if it gave up, which proves nothing.
func think(time: int, most := 6000) -> void:
	var until := Time.get_ticks_usec() + time
	while not over and Time.get_ticks_usec() < until:
		if _heap.is_empty() or looked >= most:
			over = true
			return
		looked += 1
		var at := int(_pop().y)
		var state: Array = _states[at]
		if is_settled(state):
			while at > 0:
				way.push_front(_moves[at])
				at = _from[at].x
			over = true
			return
		for move in options(state):
			var next := play(state, move)
			var name := key(next)
			if _known.has(name):
				continue
			_known[name] = true
			_states.append(next)
			_moves.append(move)
			_from.append(Vector2i(at, _from[at].y + 1))
			_push(Vector2(_from[-1].y * 0.2 + guess(next), _states.size() - 1))
		_states[at] = null


func _push(entry: Vector2) -> void:
	var i := _heap.size()
	_heap.append(entry)
	while i > 0:
		var up := (i - 1) >> 1
		if _heap[up].x <= entry.x:
			break
		_heap[i] = _heap[up]
		i = up
	_heap[i] = entry


func _pop() -> Vector2:
	var top := _heap[0]
	var last: Vector2 = _heap.pop_back()
	var size := _heap.size()
	var i := 0
	while i * 2 + 1 < size:
		var next := i * 2 + 1
		if next + 1 < size and _heap[next + 1].x < _heap[next].x:
			next += 1
		if _heap[next].x >= last.x:
			break
		_heap[i] = _heap[next]
		i = next
	if size > 0:
		_heap[i] = last
	return top
