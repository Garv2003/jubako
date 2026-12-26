extends RefCounted
## A house of corridors: which cells are joined, the way the cat takes, and one
## mesh that holds its walls, floor and pictures. Ways are 0 to 3 for north,
## east, south and west; north is -z.

const WAYS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const SIDE := 2.0  # of a cell
const HIGH := 2.3
const PICTURES := 8

var size := Vector2i(5, 5)
var links := {}  # cell -> bits of the ways that are open
var route: Array[Vector2i] = []  # from the door to the far lamp
var forks: Array[int] = []  # places on the route with a choice
var near := 0  # place on the route of the near lamp
var pictures := {}  # cell -> [way of the wall, picture]


## `count` forks on the way in. Always finds one, if need be with one less.
func _init(rng: RandomNumberGenerator, count: int, shown: float) -> void:
	var side := clampi(4 + count / 2, 5, 8)
	size = Vector2i(side, side)
	for go in 24:
		_grow(rng)
		if _choose(rng, count if go < 16 else maxi(2, count - go / 6)):
			break
	var middle := forks[(forks.size() - 1) / 2]
	near = middle + 1
	var order := range(PICTURES)
	for i in range(PICTURES - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept: int = order[i]
		order[i] = order[j]
		order[j] = kept
	for i in forks.size():
		if i < PICTURES and rng.randf() < shown:
			var at: Vector2i = route[forks[i]]
			# On the wall straight ahead when there is one, else on any other.
			var ahead := way_between(route[forks[i] - 1], at)
			for turn: int in [0, 1, 3]:
				var way: int = (ahead + turn) % 4
				if not is_open(at, way):
					pictures[at] = [way, order[i]]
					break


func is_open(cell: Vector2i, way: int) -> bool:
	return links[cell] & (1 << way) != 0


func ways(cell: Vector2i) -> Array[int]:
	var found: Array[int] = []
	for way in 4:
		if is_open(cell, way):
			found.append(way)
	return found


static func way_between(from: Vector2i, to: Vector2i) -> int:
	return WAYS.find(to - from)


static func centre(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * SIDE, 0, cell.y * SIDE)


static func forward(way: int) -> Vector3:
	return Vector3(WAYS[way].x, 0, WAYS[way].y)


## Grows a tree from a random cell. Going on from the newest cell makes long
## corridors, going on from any cell makes forks; it does both.
func _grow(rng: RandomNumberGenerator) -> void:
	links.clear()
	var active: Array[Vector2i] = [Vector2i(rng.randi_range(0, size.x - 1), rng.randi_range(0, size.y - 1))]
	links[active[0]] = 0
	while not active.is_empty():
		var i := active.size() - 1 if rng.randf() < 0.62 else rng.randi_range(0, active.size() - 1)
		var from := active[i]
		var free: Array[int] = []
		for way in 4:
			var to: Vector2i = from + WAYS[way]
			if Rect2i(Vector2i.ZERO, size).has_point(to) and not links.has(to):
				free.append(way)
		if free.is_empty():
			active.remove_at(i)
			continue
		var way := free[rng.randi_range(0, free.size() - 1)]
		var to: Vector2i = from + WAYS[way]
		links[from] |= 1 << way
		links[to] = 1 << (way + 2) % 4
		active.append(to)


## Looks for two dead ends with the wanted number of forks between them and the
## shortest walk.
func _choose(rng: RandomNumberGenerator, count: int) -> bool:
	var ends: Array[Vector2i] = []
	var fork := {}
	for cell: Vector2i in links:
		var open: int = links[cell]
		var exits := (open & 1) + (open >> 1 & 1) + (open >> 2 & 1) + (open >> 3)
		fork[cell] = int(exits > 2)
		if exits == 1:
			ends.append(cell)
	var best := 999
	var from := Vector2i.ZERO
	var to := Vector2i.ZERO
	for go in mini(4, ends.size()):
		var start := ends[rng.randi_range(0, ends.size() - 1)]
		var before := steps_from(start)
		var far := {start: 0}
		var split := {start: 0}
		# Cells come in the order they are reached.
		for cell: Vector2i in before:
			if cell != start:
				far[cell] = far[before[cell]] + 1
				split[cell] = split[before[cell]] + fork[cell]
		for end in ends:
			if split[end] == count and far[end] < best and far[end] >= count + 2:
				best = far[end]
				from = start
				to = end
	if best == 999:
		return false
	route = _walk(steps_from(from), to)
	forks.clear()
	for i in route.size():
		if fork[route[i]]:
			forks.append(i)
	return true


## For every cell the one before it on the way from `from`.
func steps_from(from: Vector2i) -> Dictionary:
	var before := {from: from}
	var queue: Array[Vector2i] = [from]
	var next := 0
	while next < queue.size():
		var at := queue[next]
		next += 1
		var open: int = links[at]
		for way in 4:
			if open & (1 << way):
				var to: Vector2i = at + WAYS[way]
				if not before.has(to):
					before[to] = at
					queue.append(to)
	return before


static func _walk(before: Dictionary, to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = [to]
	while before[path[-1]] != path[-1]:
		path.append(before[path[-1]])
	path.reverse()
	return path


## Triangles with a colour each, on any plane.
class Sheet:
	var points := PackedVector3Array()
	var inks := PackedColorArray()
	var origin := Vector3.ZERO
	var right := Vector3.RIGHT
	var up := Vector3.UP

	func lay(at: Vector3, to_right: Vector3, to_up := Vector3.UP) -> void:
		origin = at
		right = to_right
		up = to_up

	func at(x: float, y: float) -> Vector3:
		return origin + right * x + up * y

	func tri(a: Vector2, b: Vector2, c: Vector2, ink: Color) -> void:
		for point: Vector2 in [a, b, c]:
			points.append(at(point.x, point.y))
			inks.append(ink)

	func box(x: float, y: float, w: float, h: float, ink: Color) -> void:
		tri(Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), ink)
		tri(Vector2(x, y), Vector2(x + w, y + h), Vector2(x, y + h), ink)

	func disc(x: float, y: float, rx: float, ry: float, ink: Color) -> void:
		var count := 16
		for i in count:
			var a := Vector2.from_angle(TAU * i / count) * Vector2(rx, ry)
			var b := Vector2.from_angle(TAU * (i + 1) / count) * Vector2(rx, ry)
			tri(Vector2(x, y), Vector2(x, y) + a, Vector2(x, y) + b, ink)

	## Each layer lies a little nearer to the eye than the one before.
	func lift(by := 0.006) -> void:
		origin += right.cross(up) * by

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_COLOR] = inks
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return made


func build(accent: Color) -> ArrayMesh:
	var sheet := Sheet.new()
	var half := SIDE / 2.0
	for cell: Vector2i in links:
		var at := centre(cell)
		sheet.lay(at + Vector3(0, 0, 0), Vector3.RIGHT, Vector3.FORWARD)
		sheet.box(-half, -half, SIDE, SIDE, Color(0.2, 0.2, 0.2))
		sheet.lift()
		# A rug of boards, so that every step can be seen going by.
		for i in 4:
			sheet.box(-half, -half + i * SIDE / 4.0, SIDE, 0.03, Color(0.34, 0.34, 0.34))
		sheet.lay(at + Vector3(0, HIGH, 0), Vector3.RIGHT, Vector3.FORWARD)
		sheet.box(-half, -half, SIDE, SIDE, Color(0.1, 0.1, 0.1))
		for way in 4:
			if not is_open(cell, way):
				_wall(sheet, at, way)
	for cell: Vector2i in pictures:
		_picture(sheet, centre(cell), pictures[cell][0], pictures[cell][1])
	_door(sheet, accent)
	return sheet.mesh()


func _face(sheet: Sheet, at: Vector3, way: int, off := 0.0) -> void:
	var out := forward(way)
	sheet.lay(at + out * (SIDE / 2.0 - off), out.cross(Vector3.UP))


func _wall(sheet: Sheet, at: Vector3, way: int) -> void:
	var half := SIDE / 2.0
	var ink := Color(0.78, 0.78, 0.78) if way % 2 == 0 else Color(0.58, 0.58, 0.58)
	_face(sheet, at, way)
	sheet.box(-half, 0, SIDE, HIGH, ink)
	sheet.lift()
	# Skirting, a rail, and wallpaper stripes below it.
	for i in 5:
		sheet.box(-half + 0.14 + i * 0.4, 0.2, 0.12, 0.56, ink.darkened(0.14))
	sheet.box(-half, 0, SIDE, 0.18, Color(0.95, 0.95, 0.95))
	sheet.box(-half, 0.76, SIDE, 0.06, Color(0.95, 0.95, 0.95))
	sheet.box(-half, HIGH - 0.1, SIDE, 0.1, Color(0.95, 0.95, 0.95))
	sheet.lift()
	for x: float in [-half, half - 0.025]:
		sheet.box(x, 0, 0.025, HIGH, Color(0.12, 0.12, 0.12))


func _door(sheet: Sheet, accent: Color) -> void:
	var way := (way_between(route[0], route[1]) + 2) % 4
	_face(sheet, centre(route[0]), way, 0.03)
	sheet.box(-0.62, 0, 1.24, 1.98, Color.BLACK)
	sheet.lift()
	sheet.box(-0.52, 0, 1.04, 1.88, accent)
	sheet.lift()
	for x: float in [-0.4, 0.06]:
		sheet.box(x, 0.2, 0.34, 0.6, accent.darkened(0.35))
		sheet.box(x, 1.05, 0.34, 0.6, Color.WHITE)
	sheet.disc(0.42, 0.92, 0.05, 0.05, Color.BLACK)


## Framed pictures, told apart by their outline.
func _picture(sheet: Sheet, at: Vector3, way: int, which: int) -> void:
	_face(sheet, at, way, 0.03)
	sheet.origin += Vector3.UP * 1.42
	sheet.box(-0.5, -0.46, 1.0, 0.92, Color.BLACK)
	sheet.lift()
	sheet.box(-0.45, -0.41, 0.9, 0.82, Color.WHITE)
	sheet.lift()
	sheet.box(-0.38, -0.34, 0.76, 0.68, Color.BLACK)
	sheet.lift()
	var w := Color.WHITE
	var k := Color.BLACK
	match which:
		0:  # cat
			sheet.disc(0, -0.05, 0.22, 0.2, w)
			sheet.tri(Vector2(-0.22, 0.24), Vector2(-0.2, 0), Vector2(-0.03, 0.12), w)
			sheet.tri(Vector2(0.22, 0.24), Vector2(0.2, 0), Vector2(0.03, 0.12), w)
			sheet.lift()
			sheet.disc(-0.09, -0.02, 0.035, 0.045, k)
			sheet.disc(0.09, -0.02, 0.035, 0.045, k)
			sheet.tri(Vector2(-0.03, -0.1), Vector2(0.03, -0.1), Vector2(0, -0.14), k)
		1:  # fish
			sheet.disc(-0.05, 0, 0.22, 0.15, w)
			sheet.tri(Vector2(0.1, 0), Vector2(0.3, 0.16), Vector2(0.3, -0.16), w)
			sheet.lift()
			sheet.disc(-0.15, 0.04, 0.03, 0.03, k)
		2:  # house
			sheet.box(-0.18, -0.26, 0.36, 0.28, w)
			sheet.tri(Vector2(-0.27, 0.02), Vector2(0.27, 0.02), Vector2(0, 0.27), w)
			sheet.lift()
			sheet.box(-0.05, -0.26, 0.1, 0.18, k)
		3:  # tree
			sheet.box(-0.04, -0.28, 0.08, 0.2, w)
			for i in 3:
				sheet.tri(Vector2(-0.24 + i * 0.05, -0.13 + i * 0.13), Vector2(0.24 - i * 0.05, -0.13 + i * 0.13), Vector2(0, 0.08 + i * 0.11), w)
		4:  # moon
			sheet.disc(0, 0, 0.25, 0.25, w)
			sheet.lift()
			sheet.disc(0.11, 0.06, 0.21, 0.21, k)
		5:  # flower
			sheet.box(-0.02, -0.3, 0.04, 0.3, w)
			for i in 5:
				var off := Vector2.from_angle(TAU * i / 5.0 + PI / 2.0) * 0.12
				sheet.disc(off.x, 0.09 + off.y, 0.08, 0.08, w)
			sheet.lift()
			sheet.disc(0, 0.09, 0.06, 0.06, k)
		6:  # boat
			sheet.tri(Vector2(-0.28, -0.08), Vector2(0.28, -0.08), Vector2(0.17, -0.24), w)
			sheet.tri(Vector2(-0.28, -0.08), Vector2(0.17, -0.24), Vector2(-0.17, -0.24), w)
			sheet.tri(Vector2(0.02, -0.04), Vector2(0.02, 0.28), Vector2(0.24, -0.04), w)
			sheet.tri(Vector2(-0.03, -0.04), Vector2(-0.03, 0.22), Vector2(-0.2, -0.04), w)
		7:  # a round face
			sheet.disc(0, 0, 0.26, 0.26, w)
			sheet.lift()
			sheet.disc(-0.09, 0.06, 0.04, 0.05, k)
			sheet.disc(0.09, 0.06, 0.04, 0.05, k)
			sheet.disc(0, -0.06, 0.12, 0.1, k)
			sheet.lift()
			sheet.box(-0.13, -0.05, 0.26, 0.1, w)


## Pictures that stand in the corridor and turn to the eye.
static func cat_side() -> ArrayMesh:
	var sheet := Sheet.new()
	var w := Color.WHITE
	var k := Color.BLACK
	# A black edge keeps it clear of the walls.
	for layer in 2:
		var ink: Color = [k, w][layer]
		var more: float = [0.035, 0.0][layer]
		sheet.disc(0.05, 0.3, 0.27 + more, 0.16 + more, ink)
		sheet.disc(-0.24, 0.5, 0.16 + more, 0.15 + more, ink)
		sheet.tri(Vector2(-0.39 - more, 0.74 + more), Vector2(-0.38 - more, 0.52), Vector2(-0.23, 0.6), ink)
		sheet.tri(Vector2(-0.1 + more, 0.74 + more), Vector2(-0.25, 0.6), Vector2(-0.1 + more, 0.52), ink)
		for x: float in [-0.16, -0.05, 0.12, 0.23]:
			sheet.box(x - more, 0, 0.065 + more * 2.0, 0.3, ink)
		for i in 8:
			sheet.disc(0.29 + sin(i * 0.45) * 0.09, 0.34 + i * 0.055, 0.04 + more, 0.05 + more, ink)
		sheet.lift(0.02)
	sheet.disc(-0.32, 0.52, 0.024, 0.032, k)
	sheet.disc(-0.21, 0.52, 0.024, 0.032, k)
	sheet.tri(Vector2(-0.3, 0.46), Vector2(-0.24, 0.46), Vector2(-0.27, 0.43), k)
	return sheet.mesh()


static func cat_back() -> ArrayMesh:
	var sheet := Sheet.new()
	var w := Color.WHITE
	var k := Color.BLACK
	for layer in 2:
		var ink: Color = [k, w][layer]
		var more: float = [0.035, 0.0][layer]
		sheet.disc(0, 0.22, 0.19 + more, 0.22 + more, ink)
		sheet.disc(0, 0.5, 0.16 + more, 0.15 + more, ink)
		sheet.tri(Vector2(-0.16 - more, 0.74 + more), Vector2(-0.16 - more, 0.52), Vector2(-0.02, 0.61), ink)
		sheet.tri(Vector2(0.16 + more, 0.74 + more), Vector2(0.02, 0.61), Vector2(0.16 + more, 0.52), ink)
		sheet.lift(0.02)
	for i in 8:
		sheet.disc(sin(i * 0.8) * 0.06, 0.06 + i * 0.05, 0.035, 0.04, Color(0.6, 0.6, 0.6))
	return sheet.mesh()


## A lantern with one flame, or a stand with three.
static func lantern(flames: int, accent: Color) -> ArrayMesh:
	var sheet := Sheet.new()
	var w := Color.WHITE
	var k := Color.BLACK
	if flames == 1:
		sheet.box(-0.21, 0, 0.42, 0.62, k)
		sheet.disc(0, 0.68, 0.12, 0.12, k)
		sheet.lift(0.02)
		sheet.disc(0, 0.68, 0.09, 0.09, w)
		sheet.box(-0.18, 0.02, 0.36, 0.09, w)
		sheet.box(-0.18, 0.52, 0.36, 0.08, w)
		for x: float in [-0.17, 0.13]:
			sheet.box(x, 0.1, 0.04, 0.44, w)
		sheet.lift(0.02)
		sheet.disc(0, 0.68, 0.05, 0.05, k)
		_flame(sheet, 0, 0.28, 1.0, accent)
		return sheet.mesh()
	sheet.box(-0.04, 0.0, 0.08, 0.6, w)
	sheet.box(-0.18, 0, 0.36, 0.07, w)
	sheet.box(-0.34, 0.36, 0.68, 0.06, w)
	for x: float in [-0.31, 0.0, 0.31]:
		sheet.box(x - 0.045, 0.4, 0.09, 0.26, w)
		_flame(sheet, x, 0.76, 0.9, accent)
	return sheet.mesh()


static func _flame(sheet: Sheet, x: float, y: float, size: float, accent: Color) -> void:
	sheet.disc(x, y, 0.085 * size, 0.1 * size, accent)
	sheet.tri(Vector2(x - 0.08 * size, y + 0.03 * size), Vector2(x + 0.08 * size, y + 0.03 * size), Vector2(x, y + 0.23 * size), accent)


## An arrow in chalk on the floor, pointing north.
static func chalk(accent: Color) -> ArrayMesh:
	var sheet := Sheet.new()
	for layer in 2:
		var ink: Color = [Color.BLACK, accent][layer]
		var more: float = [0.06, 0.0][layer]
		sheet.lay(Vector3(0, 0.015 + layer * 0.01, 0), Vector3.RIGHT, Vector3.FORWARD)
		sheet.box(-0.11 - more, -0.55 - more, 0.22 + more * 2.0, 0.7 + more * 2.0, ink)
		sheet.tri(Vector2(-0.36 - more * 1.8, 0.1 - more), Vector2(0.36 + more * 1.8, 0.1 - more), Vector2(0, 0.62 + more * 1.6), ink)
	return sheet.mesh()
