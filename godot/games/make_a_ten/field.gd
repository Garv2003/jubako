extends RefCounted
## The numbers of Make a Ten. A field is cut into boxes first, and each box is
## then filled with numbers that add up to ten, so the whole field can go.

const WIDE := 9
const HIGH := 13
const TEN := 10
## Boxes a field is cut into, and how often each is tried first.
const CUTS := [
	[Vector2i(2, 1), 4], [Vector2i(1, 2), 4], [Vector2i(3, 1), 4], [Vector2i(1, 3), 4],
	[Vector2i(2, 2), 4], [Vector2i(4, 1), 1], [Vector2i(1, 4), 1], [Vector2i(3, 2), 1], [Vector2i(2, 3), 1],
]
const TRIES := 200


## {cells, boxes}: the numbers row by row, and one way to clear them all.
static func make(rng: RandomNumberGenerator) -> Dictionary:
	var boxes: Array[Rect2i] = []
	for i in TRIES:
		boxes = _cut(rng)
		if not boxes.is_empty():
			break
	if boxes.is_empty():  # not seen so far, but a field must always come
		boxes = _plain()
	var cells := PackedInt32Array()
	cells.resize(WIDE * HIGH)
	for box in boxes:
		var parts := _parts(rng, box.get_area())
		for i in parts.size():
			cells[(box.position.y + i / box.size.x) * WIDE + box.position.x + i % box.size.x] = parts[i]
	return {"cells": cells, "boxes": boxes}


## Covers the field from the top, or gives back nothing when one square is left over.
static func _cut(rng: RandomNumberGenerator) -> Array[Rect2i]:
	var used := PackedByteArray()
	used.resize(WIDE * HIGH)
	var boxes: Array[Rect2i] = []
	for i in used.size():
		if used[i]:
			continue
		var at := Vector2i(i % WIDE, i / WIDE)
		var fitting: Array[Vector2i] = []
		for cut: Array in CUTS:
			var size: Vector2i = cut[0]
			if at.x + size.x > WIDE or at.y + size.y > HIGH:
				continue
			var free := true
			for x in size.x:  # below the first row nothing is taken yet, except by taller boxes
				for y in size.y:
					free = free and not used[i + y * WIDE + x]
			if free:
				for again: int in cut[1]:
					fitting.append(size)
		if fitting.is_empty():
			return []
		var size: Vector2i = fitting[rng.randi_range(0, fitting.size() - 1)]
		for x in size.x:
			for y in size.y:
				used[i + y * WIDE + x] = 1
		boxes.append(Rect2i(at, size))
	return boxes


static func _plain() -> Array[Rect2i]:
	var boxes: Array[Rect2i] = []
	for y in HIGH:
		for x in WIDE / 3:
			boxes.append(Rect2i(x * 3, y, 3, 1))
	return boxes


## `count` numbers from 1 to 9 that add up to ten.
static func _parts(rng: RandomNumberGenerator, count: int) -> Array[int]:
	var marks: Array[int] = [0, TEN]
	while marks.size() < count + 1:
		var mark := rng.randi_range(1, TEN - 1)
		if mark not in marks:
			marks.append(mark)
	marks.sort()
	var parts: Array[int] = []
	for i in count:
		parts.append(marks[i + 1] - marks[i])
	return parts


static func total(cells: PackedInt32Array, box: Rect2i) -> int:
	var sum := 0
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			sum += cells[y * WIDE + x]
	return sum


static func count(cells: PackedInt32Array, box: Rect2i) -> int:
	var found := 0
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			found += int(cells[y * WIDE + x] > 0)
	return found


## A box that makes ten, or an empty one if there is none. `small` looks for the
## smallest, else the first will do.
static func find(cells: PackedInt32Array, small := false) -> Rect2i:
	# Sums of everything up and to the left, so that any box takes one step.
	var sums := PackedInt32Array()
	var row := WIDE + 1
	sums.resize(row * (HIGH + 1))
	for y in HIGH:
		for x in WIDE:
			sums[(y + 1) * row + x + 1] = cells[y * WIDE + x] + sums[y * row + x + 1] + sums[(y + 1) * row + x] - sums[y * row + x]
	var best := Rect2i()
	var least := WIDE * HIGH + 1
	for top in HIGH:
		for left in WIDE:
			var high := HIGH
			for right in range(left + 1, row):
				var bottom := top + 1
				while bottom <= high:
					var sum := sums[bottom * row + right] - sums[top * row + right] - sums[bottom * row + left] + sums[top * row + left]
					if sum >= TEN:
						if sum == TEN and (right - left) * (bottom - top) < least:
							best = Rect2i(left, top, right - left, bottom - top)
							if not small:
								return best
							least = best.get_area()
						high = bottom  # a wider box has at least as much
						break
					bottom += 1
	return best
