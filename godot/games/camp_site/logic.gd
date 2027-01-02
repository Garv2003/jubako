extends RefCounted
## The rules of Camp Site, a solver that reasons like a person and says why, and
## the maker of camps. Every tree has a tent of its own beside it, tents never
## touch, and each row and column holds as many as its number says.
##
## A camp is written as letters, row by row: "." grass, "t" tree, "A" tent.

enum { OPEN, GRASS, TENT }
enum { TOUCH, FULL, BARE, ALL, TREE, TAKEN, CLOSE, LINE }
## How much each kind of thought counts when camps are put in order.
const WEIGHT := [0, 1, 1, 1, 2, 4, 5, 8]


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


## All eight squares around.
static func around(at: int, side: int) -> Array[int]:
	var found: Array[int] = []
	for y in range(maxi(0, at / side - 1), mini(side, at / side + 2)):
		for x in range(maxi(0, at % side - 1), mini(side, at % side + 2)):
			if y * side + x != at:
				found.append(y * side + x)
	return found


## Squares of a row (0 to side - 1) or a column (from side on).
static func line(which: int, side: int) -> Array[int]:
	var found: Array[int] = []
	for i in side:
		found.append(which * side + i if which < side else i * side + which - side)
	return found


## {side, trees: {square: true}, tents: [squares], counts: for rows, then columns}
static func read(text: String) -> Dictionary:
	var side := int(sqrt(text.length()))
	var trees := {}
	var tents: Array[int] = []
	var counts := PackedInt32Array()
	counts.resize(side * 2)
	for at in text.length():
		if text[at] == "t":
			trees[at] = true
		elif text[at] == "A":
			tents.append(at)
			counts[at / side] += 1
			counts[side + at % side] += 1
	return {"side": side, "trees": trees, "tents": tents, "counts": counts}


## The next certain step when the squares are marked like this. Gives {kind, put,
## cells, why, line, text}: what goes on which squares, and what proves it.
## `line` is the number it follows from, or -1. Empty when nothing is certain.
static func next_step(camp: Dictionary, marks: PackedByteArray) -> Dictionary:
	var side: int = camp.side
	var trees: Dictionary = camp.trees
	var counts: PackedInt32Array = camp.counts
	var open := func(at: int) -> bool: return marks[at] == OPEN and not trees.has(at)
	for at in marks.size():
		if marks[at] == TENT:
			var near := around(at, side).filter(open)
			if not near.is_empty():
				return _step(TOUCH, GRASS, near, [at], "No tent can touch this one")
	var free := []  # open squares of each line
	var need := PackedInt32Array()
	for which in side * 2:
		var cells := line(which, side)
		free.append(cells.filter(open))
		need.append(counts[which] - cells.filter(func(at: int) -> bool: return marks[at] == TENT).size())
	for which in side * 2:
		if need[which] == 0 and not free[which].is_empty():
			return _step(FULL, GRASS, free[which], [], "This %s has all its tents" % _name(which, side), which)
	var bare := range(marks.size()).filter(func(at: int) -> bool:
		return open.call(at) and not beside(at, side).any(func(to: int) -> bool: return trees.has(to)))
	if not bare.is_empty():
		return _step(BARE, GRASS, bare, [], "No tree is beside these squares")
	for which in side * 2:
		if need[which] > 0 and free[which].size() == need[which]:
			return _step(ALL, TENT, free[which], [], "This %s needs every square left" % _name(which, side), which)
	# Which tent belongs to which tree, as far as it is certain.
	var taken := {}
	var owned := {}
	var going := true
	while going:
		going = false
		for at in marks.size():
			if marks[at] == TENT and not owned.has(at):
				var mine := beside(at, side).filter(func(to: int) -> bool: return trees.has(to) and not taken.has(to))
				if mine.size() == 1:
					owned[at] = true
					taken[mine[0]] = true
					going = true
		for tree: int in trees:
			if taken.has(tree):
				continue
			var places := beside(tree, side).filter(func(to: int) -> bool: return open.call(to) or marks[to] == TENT and not owned.has(to))
			if places.size() == 1:
				if marks[places[0]] == OPEN:
					return _step(TREE, TENT, places, [tree], "This tree has one place left")
				owned[places[0]] = true
				taken[tree] = true
				going = true
	for at in marks.size():
		if open.call(at):
			var near := beside(at, side).filter(func(to: int) -> bool: return trees.has(to))
			if near.all(func(to: int) -> bool: return taken.has(to)):
				return _step(TAKEN, GRASS, [at], near, "The tree here has its tent already" if near.size() == 1 else "The trees here have their tents already")
	# A tent here would leave a tree without a place.
	for tree: int in trees:
		if taken.has(tree):
			continue
		var places := beside(tree, side).filter(func(to: int) -> bool: return open.call(to) or marks[to] == TENT and not owned.has(to))
		var gone := range(marks.size()).filter(func(at: int) -> bool:
			return open.call(at) and not at in places and places.all(func(to: int) -> bool: return to in around(at, side)))
		if not gone.is_empty():
			return _step(CLOSE, GRASS, gone, [tree], "A tent here leaves this tree no place")
	# What is the same in every way to fill a line.
	for which in side * 2:
		if need[which] <= 0:
			continue
		var ways := []
		_fill(free[which], 0, need[which], [], side, ways)
		if ways.is_empty():
			continue
		var always: Array = free[which].filter(func(at: int) -> bool: return ways.all(func(way: Array) -> bool: return at in way))
		if not always.is_empty():
			return _step(LINE, TENT, always, [], "This %s only works with a tent here" % _name(which, side), which)
		var never := range(marks.size()).filter(func(at: int) -> bool:
			if not open.call(at):
				return false
			if at in free[which]:
				return not ways.any(func(way: Array) -> bool: return at in way)
			return ways.all(func(way: Array) -> bool: return way.any(func(to: int) -> bool: return to in around(at, side))))
		if not never.is_empty():
			return _step(LINE, GRASS, never, [], "With a tent here this %s cannot be filled" % _name(which, side), which)
	return {}


static func _step(kind: int, put: int, cells: Array, why: Array, text: String, which := -1) -> Dictionary:
	return {"kind": kind, "put": put, "cells": cells, "why": why, "line": which, "text": text}


static func _name(which: int, side: int) -> String:
	return "row" if which < side else "column"


static func _fill(free: Array, from: int, need: int, way: Array, side: int, ways: Array) -> void:
	if need == 0:
		ways.append(way)
		return
	for i in range(from, free.size()):
		if way.is_empty() or not free[i] in around(way[-1], side):
			_fill(free, i + 1, need - 1, way + [free[i]], side, ways)


## Solves by reasoning only. Gives how often each kind was used, or nothing if
## it would take a guess. Every step is certain, so a camp solved like this has
## one answer.
static func rate(camp: Dictionary) -> Array:
	var marks := PackedByteArray()
	marks.resize(camp.side * camp.side)
	var uses := [0, 0, 0, 0, 0, 0, 0, 0]
	var placed := 0
	while placed < camp.tents.size():
		var step := next_step(camp, marks)
		if step.is_empty():
			return []
		uses[step.kind] += 1
		for at: int in step.cells:
			marks[at] = step.put
		if step.put == TENT:
			placed += step.cells.size()
	return uses


static func score(uses: Array) -> int:
	var sum := 0
	for i in uses.size():
		sum += uses[i] * WEIGHT[i]
	return sum


## Any camp with this many tents, or "" when there is no room. Whether it has one
## answer shows only when it is solved.
static func make(side: int, many: int, rng: RandomNumberGenerator) -> String:
	var ground := []
	ground.resize(side * side)
	ground.fill(".")
	var placed := 0
	for go in 200:
		if placed == many:
			break
		var at := rng.randi_range(0, ground.size() - 1)
		if ground[at] != "." or around(at, side).any(func(to: int) -> bool: return ground[to] == "A"):
			continue
		var near := beside(at, side).filter(func(to: int) -> bool: return ground[to] == ".")
		if near.is_empty():
			continue
		ground[at] = "A"
		ground[near[rng.randi_range(0, near.size() - 1)]] = "t"
		placed += 1
	return "".join(ground) if placed == many else ""
