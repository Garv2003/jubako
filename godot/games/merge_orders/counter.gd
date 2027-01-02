extends RefCounted
## The rules of Merge Orders on a plain state, for the game, its hints and its tests.
## A thing is a number: chain * STEPS + step. Two alike make the next step, and two
## of the last step are sold together. There are 28 kinds and 30 places, so on a full
## counter two are always alike: nobody gets stuck.

const WIDE := 6
const HIGH := 5
const STEPS := 7
const CHAINS := 4
const FREE := -1
const PEOPLE := 6
const SEATS := 3
const PAIR_OF_LAST := 150  # points for two of the last step
const THIRD := 4  # orders served until the third chain comes
const FOURTH := 10


## What a guest pays for one thing. A step more takes twice the work.
static func worth(kind: int) -> int:
	return [2, 5, 10, 20, 40, 80, 160][kind % STEPS]


static func fresh(rng: RandomNumberGenerator) -> Dictionary:
	var state := {"cells": PackedInt32Array(), "guests": [], "served": 0, "score": 0, "last": []}
	state.cells.resize(WIDE * HIGH)
	state.cells.fill(FREE)
	for seat in SEATS:
		state.guests.append({})
		state.guests[seat] = guest(state, rng)
	# Four things to begin with: two pairs.
	for at: Array in [[8, 0], [15, 0], [9, STEPS], [19, STEPS]]:
		state.cells[at[0]] = at[1]
	return state


static func open_chains(served: int) -> int:
	return 2 if served < THIRD else 3 if served < FOURTH else CHAINS


## The next guest: nobody who is here, and nothing that another one wants.
static func guest(state: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var here: Array = state.last.duplicate()
	var wanted: Array = []
	for other: Dictionary in state.guests:
		if not other.is_empty():
			here.append(other.who)
			wanted.append_array(other.wants)
	var free: Array = range(PEOPLE).filter(func(n: int) -> bool: return not here.has(n))
	var who: int = free[rng.randi_range(0, free.size() - 1)]
	var served: int = state.served
	var high := mini(2 + served / 6, STEPS - 1)
	var low := clampi(high - 3, 1, 3)
	var wants: Array = []
	for i in (2 if served >= 3 and rng.randf() < 0.45 else 1):
		for attempt in 20:
			var step := rng.randi_range(low, high if i == 0 else maxi(low, high - 1))
			var kind := rng.randi_range(0, open_chains(served) - 1) * STEPS + step
			if not wanted.has(kind):
				wanted.append(kind)
				wants.append(kind)
				break
	if wants.is_empty():
		wants.append(low)
	return {"who": who, "wants": wants, "got": wants.map(func(_kind: int) -> bool: return false)}


## A new thing out of the crate. It is more often of a chain that somebody wants.
static func draw(state: Dictionary, rng: RandomNumberGenerator) -> int:
	var served: int = state.served
	var chain := rng.randi_range(0, open_chains(served) - 1)
	if rng.randf() < 0.7:
		var wanted: Array = []
		for one: Dictionary in state.guests:
			for i in one.wants.size():
				if not one.got[i] and not state.cells.has(one.wants[i]):
					wanted.append(one.wants[i] / STEPS)
		if not wanted.is_empty():
			chain = wanted[rng.randi_range(0, wanted.size() - 1)]
	var step := 0
	if served >= 22:
		step = rng.randi_range(1, 2)
	elif served >= 12:
		step = rng.randi_range(0, 1)
	elif served >= 5:
		step = int(rng.randf() < 0.25)
	return chain * STEPS + step


## The free place nearest to the crate, which stands below on the left.
static func place(cells: PackedInt32Array) -> int:
	for y in range(HIGH - 1, -1, -1):
		for x in WIDE:
			if cells[y * WIDE + x] == FREE:
				return y * WIDE + x
	return FREE


## [from, to] of two alike that are best joined, or []. Things a guest waits for are
## kept if that can be.
static func pair(state: Dictionary) -> Array:
	var wanted: Array = []
	for one: Dictionary in state.guests:
		for i in one.wants.size():
			if not one.got[i]:
				wanted.append(one.wants[i])
	var cells: PackedInt32Array = state.cells
	var best: Array = []
	var most := -99
	for a in cells.size():
		if cells[a] == FREE:
			continue
		var b := cells.find(cells[a], a + 1)
		if b < 0:
			continue
		var good := -(cells[a] % STEPS)
		for kind: int in wanted:
			if kind / STEPS == cells[a] / STEPS and kind > cells[a]:
				good += 20
		if wanted.has(cells[a]) and cells.count(cells[a]) < 3:
			good -= 40
		if good > most:
			most = good
			best = [a, b]
	return best


static func ready(state: Dictionary, seat: int) -> bool:
	var one: Dictionary = state.guests[seat]
	for i in one.wants.size():
		if not one.got[i] and not state.cells.has(one.wants[i]):
			return false
	return true
