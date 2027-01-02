extends RefCounted
## Clay for the computer: shapes that melt into each other, made into one skin.
## Each layer (shirt, hair, head) is filled into a grid of distances, and the
## skin is drawn where the distance is zero (surface nets). Used by tools/people.gd.

class Layer:
	var ink := Color.WHITE
	var cell := 0.016
	var fold := Callable()  # (point) -> how far the skin moves out
	var only: Array = []  # names of bones it follows, all if empty
	var zoom := 1.0
	var move := Vector3.ZERO
	var shapes := []  # [kind, a, b, ra, rb, blend, cuts]

	## A limb: round, `ra` thick at `a` and `rb` at `b`.
	func limb(a: Vector3, b: Vector3, ra: float, rb: float, blend := 0.02) -> Layer:
		shapes.append([0, a * zoom + move, b * zoom + move, ra * zoom, rb * zoom, blend * zoom, false])
		return self

	func egg(at: Vector3, half: Vector3, blend := 0.02) -> Layer:
		shapes.append([1, at * zoom + move, half * zoom, 0.0, 0.0, blend * zoom, false])
		return self

	func block(at: Vector3, half: Vector3, edge := 0.02, blend := 0.02) -> Layer:
		shapes.append([2, at * zoom + move, half * zoom, edge * zoom, 0.0, blend * zoom, false])
		return self

	## Makes the last shape take away instead of add.
	func cut() -> Layer:
		shapes[-1][6] = true
		return self

	## The same again on the other side.
	func both() -> Layer:
		var other: Array = shapes[-1].duplicate()
		other[1] = other[1] * Vector3(-1, 1, 1)
		if other[0] == 0:
			other[2] = other[2] * Vector3(-1, 1, 1)
		shapes.append(other)
		return self

	static func away(one: Array, p: Vector3) -> float:
		match one[0]:
			0:
				var along: Vector3 = one[2] - one[1]
				var t := clampf((p - one[1]).dot(along) / maxf(along.length_squared(), 1e-9), 0.0, 1.0)
				return p.distance_to(one[1] + along * t) - lerpf(one[3], one[4], t)
			1:
				var half: Vector3 = one[2]
				var q: Vector3 = p - one[1]
				var k0 := (q / half).length()
				var k1 := (q / (half * half)).length()
				return k0 * (k0 - 1.0) / k1 if k1 > 1e-6 else -minf(half.x, minf(half.y, half.z))
		var out: Vector3 = (p - one[1]).abs() - one[2] + Vector3.ONE * one[3]
		return out.max(Vector3.ZERO).length() + minf(maxf(out.x, maxf(out.y, out.z)), 0.0) - one[3]

	## After Inigo Quilez, https://iquilezles.org/articles/smin
	static func melt(a: float, b: float, k: float) -> float:
		k = maxf(k, 1e-4) * 4.0
		var h := maxf(k - absf(a - b), 0.0) / k
		return minf(a, b) - h * h * k * 0.25

	func at(p: Vector3) -> float:
		var d := 9.0
		for one: Array in shapes:
			d = -melt(-d, away(one, p), one[5]) if one[6] else melt(d, away(one, p), one[5])
		return d - out(p)

	func out(p: Vector3) -> float:
		return fold.call((p - move) / zoom) * zoom if fold.is_valid() else 0.0

	func box() -> AABB:
		var all := AABB()
		var first := true
		for one: Array in shapes:
			if one[6]:
				continue
			var half: Vector3 = one[2] if one[0] != 0 else Vector3.ONE * one[3]
			var part := AABB(one[1] - half, half * 2.0)
			if one[0] == 0:
				part = part.merge(AABB(one[2] - Vector3.ONE * one[4], Vector3.ONE * one[4] * 2.0))
			all = part if first else all.merge(part)
			first = false
		return all.grow(cell * 2.5 + 0.015)


var want := 16000  # triangles at the end
var slack := 0.02  # how far the skin may move for that
var layers: Array[Layer] = []
## What is added next is made this much larger, then moved. Heads use it.
var zoom := 1.0
var move := Vector3.ZERO
var bones := {}  # name -> [from, to, how thick], the first point is the joint
var points := PackedVector3Array()
var normals := PackedVector3Array()
var inks := PackedColorArray()
var order := PackedInt32Array()
var joints := PackedInt32Array()
var pulls := PackedFloat32Array()
var places := PackedVector2Array()  # where a corner is at rest, for bands on a shirt


func layer(ink: Color, cell := 0.016, only := [], fold := Callable()) -> Layer:
	var made := Layer.new()
	made.ink = ink
	made.cell = cell * zoom
	made.zoom = zoom
	made.move = move
	made.only = only
	made.fold = fold
	layers.append(made)
	return made


## Where the skin of these layers is, coming from `from` along `way`.
func touch(from: Vector3, way: Vector3, of: Array) -> Vector3:
	var p := from
	for i in 60:
		var d := 9.0
		for one: Layer in of:
			d = minf(d, one.at(p * zoom + move) / zoom)
		if d < 0.0006:
			break
		p += way * maxf(d * 0.7, 0.0005)
	return p


func all_at(p: Vector3) -> float:
	var d := 9.0
	for one in layers:
		if one.get_meta("box").has_point(p):
			d = minf(d, one.at(p))
	return d


func make() -> ArrayMesh:
	for one in layers:
		one.set_meta("box", one.box().grow(0.06))
	for one in layers:
		_skin(one)
	_shade()
	_thin()
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_NORMAL] = normals
	for p in points:
		places.append(Vector2(p.x, p.y))
	parts[Mesh.ARRAY_TEX_UV] = places
	parts[Mesh.ARRAY_COLOR] = inks
	parts[Mesh.ARRAY_INDEX] = order
	if not bones.is_empty():
		parts[Mesh.ARRAY_BONES] = joints
		parts[Mesh.ARRAY_WEIGHTS] = pulls
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return mesh


## Fewer triangles where the skin is nearly flat, then only the corners in use.
func _thin() -> void:
	if want * 3 >= order.size():
		return
	var tool := SurfaceTool.new()
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_NORMAL] = normals
	parts[Mesh.ARRAY_INDEX] = order
	tool.create_from_arrays(parts)
	var less := tool.generate_lod(slack, want * 3)
	if less.is_empty():
		return
	var place := {}
	var old := [points, normals, inks, joints, pulls]
	points = PackedVector3Array()
	normals = PackedVector3Array()
	inks = PackedColorArray()
	joints = PackedInt32Array()
	pulls = PackedFloat32Array()
	order = PackedInt32Array()
	for i in less:
		if not place.has(i):
			place[i] = points.size()
			points.append(old[0][i])
			normals.append(old[1][i])
			inks.append(old[2][i])
			for k in 4:
				joints.append(old[3][i * 4 + k])
				pulls.append(old[4][i * 4 + k])
		order.append(place[i])


func _skin(one: Layer) -> void:
	var box := one.box()
	var n := Vector3i((box.size / one.cell).ceil()) + Vector3i.ONE
	var far := PackedFloat32Array()
	far.resize(n.x * n.y * n.z)
	far.fill(9.0)
	# Each shape only touches the cells near it.
	for shape: Array in one.shapes:
		var half: Vector3 = shape[2] if shape[0] != 0 else Vector3.ONE * shape[3]
		var near := AABB(shape[1] - half, half * 2.0)
		if shape[0] == 0:
			near = near.merge(AABB(shape[2] - Vector3.ONE * shape[4], Vector3.ONE * shape[4] * 2.0))
		near = near.grow(shape[5] * 4.0 + one.cell * 3.0 + 0.02)
		var low := Vector3i(((near.position - box.position) / one.cell).floor()).clamp(Vector3i.ZERO, n - Vector3i.ONE)
		var high := Vector3i(((near.end - box.position) / one.cell).ceil()).clamp(Vector3i.ZERO, n - Vector3i.ONE)
		for z in range(low.z, high.z + 1):
			for y in range(low.y, high.y + 1):
				for x in range(low.x, high.x + 1):
					var i := x + n.x * (y + n.y * z)
					var d := Layer.away(shape, box.position + Vector3(x, y, z) * one.cell)
					far[i] = -Layer.melt(-far[i], d, shape[5]) if shape[6] else Layer.melt(far[i], d, shape[5])
	if one.fold.is_valid():
		for z in n.z:
			for y in n.y:
				for x in n.x:
					var i := x + n.x * (y + n.y * z)
					if absf(far[i]) < 0.06:
						far[i] -= one.out(box.position + Vector3(x, y, z) * one.cell)
	var own := {}
	const EDGES := [[0, 1], [0, 2], [0, 4], [1, 3], [1, 5], [2, 3], [2, 6], [3, 7], [4, 5], [4, 6], [5, 7], [6, 7]]
	for z in n.z - 1:
		for y in n.y - 1:
			for x in n.x - 1:
				var i := x + n.x * (y + n.y * z)
				var v := [far[i], far[i + 1], far[i + n.x], far[i + n.x + 1], 0.0, 0.0, 0.0, 0.0]
				var up := i + n.x * n.y
				v[4] = far[up]
				v[5] = far[up + 1]
				v[6] = far[up + n.x]
				v[7] = far[up + n.x + 1]
				var inside := 0
				for k in 8:
					inside += int(v[k] < 0.0)
				if inside == 0 or inside == 8:
					continue
				var sum := Vector3.ZERO
				var count := 0
				for edge: Array in EDGES:
					var a: float = v[edge[0]]
					var b: float = v[edge[1]]
					if (a < 0.0) != (b < 0.0):
						var t := a / (a - b)
						sum += Vector3(edge[0] & 1, edge[0] >> 1 & 1, edge[0] >> 2).lerp(Vector3(edge[1] & 1, edge[1] >> 1 & 1, edge[1] >> 2), t)
						count += 1
				var p := box.position + (Vector3(x, y, z) + sum / count) * one.cell
				own[i] = points.size()
				_point(p, _slope(one, p), one.ink, one.only)
	var steps := [1, n.x, n.x * n.y]
	for z in range(1, n.z - 1):
		for y in range(1, n.y - 1):
			for x in range(1, n.x - 1):
				var i := x + n.x * (y + n.y * z)
				for axis in 3:
					if (far[i] < 0.0) == (far[i + steps[axis]] < 0.0):
						continue
					var u: int = steps[(axis + 1) % 3]
					var w: int = steps[(axis + 2) % 3]
					var q := [own.get(i - u - w, -1), own.get(i - w, -1), own.get(i, -1), own.get(i - u, -1)]
					if q.has(-1):
						continue
					if far[i] < 0.0:
						q.reverse()
					order.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])


static func _slope(one: Layer, p: Vector3) -> Vector3:
	const E := 0.004
	return Vector3(one.at(p + Vector3(E, 0, 0)) - one.at(p - Vector3(E, 0, 0)), one.at(p + Vector3(0, E, 0)) - one.at(p - Vector3(0, E, 0)),
			one.at(p + Vector3(0, 0, E)) - one.at(p - Vector3(0, 0, E))).normalized()


func _point(p: Vector3, n: Vector3, ink: Color, only: Array) -> void:
	points.append(p)
	normals.append(n)
	inks.append(ink)
	# The four nearest bones pull, near ones far more.
	var found := []
	var number := 0
	for name: String in bones:
		var bone: Array = bones[name]
		if (only.is_empty() or name in only) and not (name.ends_with("L") and p.x > 0.02 or name.ends_with("R") and p.x < -0.02):
			var along: Vector3 = bone[1] - bone[0]
			var t := clampf((p - bone[0]).dot(along) / maxf(along.length_squared(), 1e-9), 0.0, 1.0)
			var d := maxf(0.0, p.distance_to(bone[0] + along * t) - bone[2]) + 0.012
			found.append([1.0 / pow(d, 4.0), number])
		number += 1
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var sum := 0.0
	for k in mini(4, found.size()):
		sum += found[k][0]
	for k in 4:
		joints.append(found[k][1] if k < found.size() else 0)
		pulls.append(found[k][0] / sum if k < found.size() else 0.0)


## Adds something made of hard shapes, such as an eye or a lace.
func stick(clay: RefCounted, only: Array) -> void:
	var first := points.size()
	for i in clay._points.size():
		_point(clay._points[i] * zoom + move, clay._normals[i], clay._inks[i], only)
	for i: int in clay._order:
		order.append(first + i)


## Darker where little light gets in: under the chin, in folds, between the legs.
func _shade() -> void:
	for i in points.size():
		var open := 0.0
		for step: float in [0.02, 0.05, 0.10]:
			open += clampf(all_at(points[i] + normals[i] * step) / step, 0.0, 1.0) / 3.0
		var tone := 0.42 + 0.58 * open
		inks[i] = Color(inks[i].r * tone, inks[i].g * tone, inks[i].b * tone, inks[i].a)
