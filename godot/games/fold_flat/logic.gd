extends RefCounted
## Paper on a table of 6 by 6 squares, each cut into four triangles by its
## diagonals. Folds go along the edges and diagonals of the squares, so paper
## always covers whole triangles. A sheet is a list of 144 bytes, 1 where there
## is paper: all layers fold together, so where paper lies is all that counts.
##
## Triangles of a square: 0 top, 1 right, 2 bottom, 3 left.

const WIDE := 6
const COUNT := WIDE * WIDE * 4
const SHEET := Rect2i(1, 1, 4, 4)  # the paper before the first fold
const TIPS := [Vector2(0, -2), Vector2(2, 0), Vector2(0, 2), Vector2(-2, 0)]
const CORNERS := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]

## Each crease: {at, way} a point and direction, {to} where each triangle lands
## or -1 off the table, {side} 0 or 1 for each triangle.
static var _creases: Array = []


static func start() -> PackedByteArray:
	var sheet := PackedByteArray()
	sheet.resize(COUNT)
	for i in COUNT:
		sheet[i] = int(SHEET.has_point(Vector2i(i / 4 % WIDE, i / 4 / WIDE)))
	return sheet


## The middle of a triangle in sixths of a square, always whole numbers.
static func _middle(i: int) -> Vector2:
	return Vector2(i / 4 % WIDE, i / 4 / WIDE) * 6.0 + Vector2(3, 3) + TIPS[i % 4]


static func _index(at: Vector2) -> int:
	var cell := Vector2i((at / 6.0).floor())
	if cell.x < 0 or cell.y < 0 or cell.x >= WIDE or cell.y >= WIDE:
		return -1
	return (cell.y * WIDE + cell.x) * 4 + TIPS.find((at - Vector2(cell) * 6.0 - Vector2(3, 3)).round())


static func creases() -> Array:
	if not _creases.is_empty():
		return _creases
	var made := []
	for i in range(1, WIDE):
		made.append([Vector2(i, 0), Vector2(0, 1)])
	for i in range(1, WIDE):
		made.append([Vector2(0, i), Vector2(1, 0)])
	for i in range(1 - WIDE, WIDE):
		made.append([Vector2(maxi(0, i), maxi(0, -i)), Vector2(1, 1)])
	for i in range(1, WIDE * 2):
		made.append([Vector2(mini(i, WIDE), maxi(0, i - WIDE)), Vector2(-1, 1)])
	for line: Array in made:
		var way: Vector2 = line[1].normalized()
		var to := PackedInt32Array()
		var side := PackedByteArray()
		for i in COUNT:
			var off: Vector2 = _middle(i) - line[0] * 6.0
			side.append(int(way.cross(off) > 0.0))
			to.append(_index(line[0] * 6.0 + off - way.orthogonal() * off.dot(way.orthogonal()) * 2.0))
		_creases.append({"at": line[0], "way": line[1], "to": to, "side": side})
	return _creases


## A fold is a crease and the side that is turned over: crease * 2 + side.
## Returns [] when nothing is there to fold, or paper would leave the table.
static func fold(sheet: PackedByteArray, which: int) -> PackedByteArray:
	var crease: Dictionary = creases()[which >> 1]
	var side: PackedByteArray = crease.side
	var to: PackedInt32Array = crease.to
	var moving := which & 1
	var after := PackedByteArray()
	after.resize(COUNT)
	var stay := false
	var go := false
	var i := sheet.find(1)
	while i >= 0:
		if side[i] == moving:
			if to[i] < 0:
				return PackedByteArray()
			after[to[i]] = 1
			go = true
		else:
			after[i] = 1
			stay = true
		i = sheet.find(1, i + 1)
	return after if stay and go else PackedByteArray()


static func folds(sheet: PackedByteArray) -> PackedInt32Array:
	var found := PackedInt32Array()
	for which in creases().size() * 2:
		if not fold(sheet, which).is_empty():
			found.append(which)
	return found


## The first of at most `deep` folds that lead to `goal`, or -1.
static func search(sheet: PackedByteArray, goal: PackedByteArray, deep: int) -> int:
	var line := [[sheet, -1]]
	var seen := {sheet: true}
	for depth in deep:
		var next := []
		for here: Array in line:
			for which in creases().size() * 2:
				var after := fold(here[0], which)
				if after.is_empty() or seen.has(after):
					continue
				var first: int = which if here[1] < 0 else here[1]
				if after == goal:
					return first
				if depth < deep - 1:
					seen[after] = true
					next.append([after, first])
		line = next
	return -1


## The triangle on the far side of an edge: 0 is the outer edge, 1 and 2 the
## ones to the next and the last triangle of the same square. -1 off the table.
static func beside(i: int, edge: int) -> int:
	var q := i % 4
	if edge > 0:
		return i - q + (q + (1 if edge == 1 else 3)) % 4
	var x: int = i / 4 % WIDE + [0, 1, 0, -1][q]
	var y: int = i / 4 / WIDE + [-1, 0, 1, 0][q]
	if x < 0 or y < 0 or x >= WIDE or y >= WIDE:
		return -1
	return (y * WIDE + x) * 4 + (q + 2) % 4


## Corner points of a triangle: the middle of the square comes last. Edge 0 goes
## from the first to the second, edge 1 from the second to the last.
static func points(i: int) -> PackedVector2Array:
	var cell := Vector2(i / 4 % WIDE, i / 4 / WIDE)
	return PackedVector2Array([cell + CORNERS[i % 4], cell + CORNERS[(i + 1) % 4], cell + Vector2(0.5, 0.5)])


static func edge(i: int, which: int) -> Array:
	var at := points(i)
	return [at[0], at[1]] if which == 0 else [at[1], at[2]] if which == 1 else [at[2], at[0]]


## The rim of a shape as closed lines without needless points.
static func rim(sheet: PackedByteArray) -> Array[PackedVector2Array]:
	var on := {}
	for i in COUNT:
		if sheet[i]:
			for which in 3:
				var other := beside(i, which)
				if other < 0 or not sheet[other]:
					var ends := edge(i, which)
					on[ends[0]] = on.get(ends[0], []) + [ends[1]]
	var loops: Array[PackedVector2Array] = []
	while not on.is_empty():
		var first: Vector2 = on.keys()[0]
		var loop := PackedVector2Array([first])
		var at := first
		while true:
			var outs: Array = on[at]
			var next: Vector2 = outs.pop_back()
			if outs.is_empty():
				on.erase(at)
			if loop.size() > 1 and absf((loop[-1] - loop[-2]).cross(next - loop[-1])) < 0.01:
				loop[-1] = next
			else:
				loop.append(next)
			at = next
			if at == first:
				break
		loop.remove_at(loop.size() - 1)
		if loop.size() > 2 and absf((loop[0] - loop[-1]).cross(loop[1] - loop[0])) < 0.01:
			loop.remove_at(0)
		loops.append(loop)
	return loops


## The same shape on a table turned one of eight ways.
static func turned(sheet: PackedByteArray, how: int) -> PackedByteArray:
	var after := PackedByteArray()
	after.resize(COUNT)
	for i in COUNT:
		if sheet[i]:
			var at := _middle(i)
			if how & 1:
				at.x = WIDE * 6 - at.x
			if how & 2:
				at.y = WIDE * 6 - at.y
			after[_index(Vector2(at.y, at.x) if how & 4 else at)] = 1
	return after


static func write(sheet: PackedByteArray) -> String:
	var text := ""
	for i in range(0, COUNT, 4):
		text += "0123456789abcdef"[sheet[i] + sheet[i + 1] * 2 + sheet[i + 2] * 4 + sheet[i + 3] * 8]
	return text


static func read(text: String) -> PackedByteArray:
	var sheet := PackedByteArray()
	for letter in text:
		var bits := letter.hex_to_int()
		for i in 4:
			sheet.append(bits >> i & 1)
	return sheet
