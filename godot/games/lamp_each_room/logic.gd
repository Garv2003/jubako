extends RefCounted
## The rules of Lamp in Each Room, a solver that reasons like a person and says
## why, and the maker of houses. A lamp shines along its row and column until a
## wall. Every free square is lit, no lamp shines on another, and a number on a
## wall counts the lamps beside it.
##
## A house is written as letters, row by row: "." floor, "o" floor where a lamp
## belongs, "#" wall, "0" to "4" wall with a number.

enum { OPEN, DOT, LAMP }
enum { DONE, NEED, ONLY, SHORT, DARK }
## How much each kind of thought counts when houses are put in order.
const WEIGHT := [1, 1, 2, 4, 6]


## Left, right, up and down.
static func beside(at: int, side: int) -> Array[int]:
	var found: Array[int] = []
	if at % side > 0:
		found.append(at - 1)
	if at % side < side - 1:
		found.append(at + 1)
	if at >= side:
		found.append(at - side)
	if at < side * (side - 1):
		found.append(at + side)
	return found


## {side, walls: {square: number or -1}, lamps: [squares], sees: for each square
## those its light would reach}
static func read(text: String) -> Dictionary:
	var side := int(sqrt(text.length()))
	var walls := {}
	var lamps: Array[int] = []
	for at in text.length():
		if text[at] == "o":
			lamps.append(at)
		elif text[at] != ".":
			walls[at] = -1 if text[at] == "#" else int(text[at])
	var sees := []
	for at in text.length():
		var found: Array[int] = []
		if not walls.has(at):
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var to := Vector2i(at % side, at / side) + way
				while Rect2i(0, 0, side, side).has_point(to) and not walls.has(to.y * side + to.x):
					found.append(to.y * side + to.x)
					to += way
		sees.append(found)
	return {"side": side, "walls": walls, "lamps": lamps, "sees": sees}


## 1 for every square that is lit, and for the lamps themselves.
static func lit(house: Dictionary, marks: PackedByteArray) -> PackedByteArray:
	var found := PackedByteArray()
	found.resize(marks.size())
	for at in marks.size():
		if marks[at] == LAMP:
			found[at] = 1
			for to: int in house.sees[at]:
				found[to] = 1
	return found


## The next certain step when the squares are marked like this. Gives {kind, put,
## cells, why, text}: what goes on which squares, and what proves it. Empty when
## nothing is certain.
static func next_step(house: Dictionary, marks: PackedByteArray) -> Dictionary:
	var side: int = house.side
	var walls: Dictionary = house.walls
	var sees: Array = house.sees
	var bright := lit(house, marks)
	var can := PackedByteArray()  # squares where a lamp may still go
	can.resize(marks.size())
	for at in marks.size():
		can[at] = int(marks[at] == OPEN and not bright[at] and not walls.has(at))
	var missing := {}  # wall -> lamps it still needs
	var places := {}  # wall -> squares for them
	for wall: int in walls:
		if walls[wall] < 0:
			continue
		var near := beside(wall, side)
		var free := near.filter(func(at: int) -> bool: return can[at] == 1)
		missing[wall] = walls[wall] - near.filter(func(at: int) -> bool: return marks[at] == LAMP).size()
		places[wall] = free
		if free.is_empty():
			continue
		if missing[wall] == 0:
			return _step(DONE, DOT, free, [wall], "No lamp goes beside a zero" if walls[wall] == 0 else "This number has all its lamps")
		if missing[wall] == free.size():
			return _step(NEED, LAMP, free, [wall], "This number needs every place left")
	var sources := {}  # dark square -> places that can light it
	for at in marks.size():
		if bright[at] or walls.has(at):
			continue
		var from: Array = sees[at].filter(func(to: int) -> bool: return can[to] == 1)
		if can[at]:
			from.append(at)
		sources[at] = from
		if from.size() == 1:
			return _step(ONLY, LAMP, from, [at], "Only a lamp here can light this square" if from[0] != at else "Nothing else can light this square")
	# A lamp here would leave a number short, or too full.
	for wall: int in missing:
		if missing[wall] <= 0:
			continue
		for at in marks.size():
			if can[at] and not at in places[wall]:
				var left: Array = places[wall].filter(func(to: int) -> bool: return not to in sees[at])
				if left.size() < missing[wall]:
					return _step(SHORT, DOT, [at], [wall], "A lamp here leaves this number short")
	for dark: int in sources:
		var from: Array = sources[dark]
		for at: int in sees[from[0]] + beside(from[0], side) if not from.is_empty() else []:
			if can[at] and not at in from and from.all(func(to: int) -> bool: return to in sees[at] or _filled(at, to, missing, side)):
				return _step(DARK, DOT, [at], [dark], "A lamp here leaves this square dark")
	return {}


## Whether a lamp on `at` completes a number that `to` also stands beside.
static func _filled(at: int, to: int, missing: Dictionary, side: int) -> bool:
	return beside(at, side).any(func(wall: int) -> bool: return missing.get(wall, 0) == 1 and wall in beside(to, side))


static func _step(kind: int, put: int, cells: Array, why: Array, text: String) -> Dictionary:
	return {"kind": kind, "put": put, "cells": cells, "why": why, "text": text}


## Solves by reasoning only. Gives how often each kind was used, or nothing if
## it would take a guess. Every step is certain, so a house solved like this has
## one answer.
static func rate(house: Dictionary) -> Array:
	var marks := PackedByteArray()
	marks.resize(house.side * house.side)
	var uses := [0, 0, 0, 0, 0]
	var placed := 0
	while placed < house.lamps.size():
		var step := next_step(house, marks)
		if step.is_empty():
			return []
		uses[step.kind] += 1
		for at: int in step.cells:
			marks[at] = step.put
		if step.put == LAMP:
			placed += step.cells.size()
	return uses


static func score(uses: Array) -> int:
	var sum := 0
	for i in uses.size():
		sum += uses[i] * WEIGHT[i]
	return sum


## A house that can be reasoned out, or "". Walls lie the same when the house is
## turned upside down. Lamps go wherever it is still dark, and then numbers are
## wiped off as long as it can still be solved; `keep` of ten stay anyway.
static func make(side: int, many: int, keep: int, rng: RandomNumberGenerator) -> String:
	var text := ".".repeat(side * side)
	while text.count("#") < many:
		var at := rng.randi_range(0, text.length() - 1)
		text[at] = "#"
		text[text.length() - 1 - at] = "#"
	var house := read(text)
	var marks := PackedByteArray()
	marks.resize(text.length())
	var dark := range(text.length()).filter(func(at: int) -> bool: return not house.walls.has(at))
	# No square stands alone between walls.
	if dark.any(func(at: int) -> bool: return house.sees[at].is_empty()):
		return ""
	while not dark.is_empty():
		marks[dark[rng.randi_range(0, dark.size() - 1)]] = LAMP
		var bright := lit(house, marks)
		dark = dark.filter(func(at: int) -> bool: return not bright[at])
	for at in text.length():
		if marks[at] == LAMP:
			text[at] = "o"
		elif text[at] == "#":
			text[at] = str(beside(at, side).filter(func(to: int) -> bool: return marks[to] == LAMP).size())
	if rate(read(text)).is_empty():
		return ""
	var walls: Array = house.walls.keys()
	while not walls.is_empty():
		var at: int = walls.pop_at(rng.randi_range(0, walls.size() - 1))
		if rng.randi_range(0, 9) < keep:
			continue
		var was := text[at]
		text[at] = "#"
		if rate(read(text)).is_empty():
			text[at] = was
	return text
