extends "res://shared/stage/clay.gd"
## The twelve things of the heap: how each looks, and the simple bodies it is made of
## for falling and for being tapped. Told apart by shape; the colour only helps.

const COUNT := 12
enum {BALL, DIE, CUP, MUSHROOM, SPOOL, STAR, FISH, BELL, BOOT, KEY, APPLE, CRAYON}
const SPHERE := 0  # [SPHERE, middle, turn, radius]
const ROLL := 1  # [ROLL, middle, turn, radius, half height], along y of its turn
const PILL := 2  # the same with round ends; the half height is without them
const BOX := 3  # [BOX, middle, turn, half size]

const WHITE := Color(0.95, 0.95, 0.95)
const PALE := Color(0.72, 0.72, 0.72)
const GREY := Color(0.40, 0.40, 0.40)
const DARK := Color(0.11, 0.11, 0.11)
const BLACK := Color(0.03, 0.03, 0.03)

static var _parts: Array = []


## The bodies of a kind.
static func parts(kind: int) -> Array:
	if _parts.is_empty():
		var flat := Basis.IDENTITY
		var along := Basis(Vector3.BACK, PI / 2.0)  # y goes along x
		var deep := Basis(Vector3.RIGHT, PI / 2.0)
		_parts = [
			[[SPHERE, Vector3.ZERO, flat, 0.72]],
			[[BOX, Vector3.ZERO, flat, Vector3(0.58, 0.58, 0.58)]],
			[[ROLL, Vector3(-0.10, 0, 0), flat, 0.58, 0.55], [BOX, Vector3(0.64, 0, 0), flat, Vector3(0.20, 0.30, 0.09)]],
			[[ROLL, Vector3(0, 0.22, 0), flat, 0.74, 0.20], [SPHERE, Vector3(0, 0.28, 0), flat, 0.50], [ROLL, Vector3(0, -0.34, 0), flat, 0.29, 0.38]],
			[[ROLL, Vector3(0, 0.54, 0), flat, 0.60, 0.13], [ROLL, Vector3(0, -0.54, 0), flat, 0.60, 0.13], [ROLL, Vector3.ZERO, flat, 0.47, 0.5]],
			[[ROLL, Vector3.ZERO, flat, 0.66, 0.20], [BOX, Vector3.ZERO, flat, Vector3(0.24, 0.14, 0.80)]],
			[[PILL, Vector3(-0.18, 0, 0), along, 0.40, 0.36], [BOX, Vector3(0.80, 0, 0), flat, Vector3(0.24, 0.42, 0.08)]],
			[[ROLL, Vector3(0, -0.42, 0), flat, 0.72, 0.16], [ROLL, Vector3(0, 0.10, 0), flat, 0.47, 0.42], [SPHERE, Vector3(0, 0.62, 0), flat, 0.17]],
			[[BOX, Vector3(0.12, -0.44, 0), flat, Vector3(0.72, 0.28, 0.34)], [ROLL, Vector3(-0.28, 0.24, 0), flat, 0.36, 0.48]],
			[[ROLL, Vector3(-0.62, 0, 0), flat, 0.46, 0.12], [BOX, Vector3(0.38, 0, 0), flat, Vector3(0.66, 0.11, 0.12)], [BOX, Vector3(0.74, 0, 0.26), flat, Vector3(0.22, 0.10, 0.22)]],
			[[SPHERE, Vector3.ZERO, flat, 0.66], [BOX, Vector3(0.04, 0.74, 0), flat, Vector3(0.10, 0.16, 0.06)]],
			[[ROLL, Vector3(-0.16, 0, 0), along, 0.25, 0.78], [ROLL, Vector3(0.78, 0, 0), along, 0.14, 0.18]],
		]
		assert(deep != flat)
	return _parts[kind]


## How far a kind reaches from its middle.
static func reach(kind: int) -> float:
	return [0.72, 1.01, 0.92, 0.90, 0.90, 0.84, 1.13, 0.98, 1.06, 1.12, 0.92, 1.00][kind]


## How far along a line a thing is met, or INF. The line is given as seen by the thing.
static func meet(kind: int, from: Vector3, way: Vector3) -> float:
	var near := INF
	for part: Array in parts(kind):
		var o: Vector3 = from - part[1]
		var d := way
		if part[2] != Basis.IDENTITY:
			o = o * part[2]
			d = d * part[2]
		match part[0]:
			SPHERE:
				near = minf(near, _sphere(o, d, part[3]))
			ROLL:
				near = minf(near, _roll(o, d, part[3], part[4], false))
			PILL:
				near = minf(near, _roll(o, d, part[3], part[4], true))
			BOX:
				var half: Vector3 = part[3]
				var first := -INF
				var last := INF
				for k in 3:
					if absf(d[k]) < 1e-6:
						if absf(o[k]) > half[k]:
							first = INF
						continue
					var a := (-half[k] - o[k]) / d[k]
					var b := (half[k] - o[k]) / d[k]
					first = maxf(first, minf(a, b))
					last = minf(last, maxf(a, b))
				if first <= last:
					near = minf(near, first)
	return near


static func _sphere(o: Vector3, d: Vector3, r: float) -> float:
	var b := o.dot(d)
	var c := o.length_squared() - r * r
	var h := b * b - c
	return INF if h < 0.0 else -b - sqrt(h)


static func _roll(o: Vector3, d: Vector3, r: float, half: float, round_ends: bool) -> float:
	var near := INF
	var a := d.x * d.x + d.z * d.z
	if a > 1e-8:
		var b := o.x * d.x + o.z * d.z
		var h := b * b - a * (o.x * o.x + o.z * o.z - r * r)
		if h >= 0.0:
			var t := (-b - sqrt(h)) / a
			if absf(o.y + d.y * t) <= half:
				near = t
	for end: float in [-half, half]:
		if round_ends:
			near = minf(near, _sphere(o - Vector3(0, end, 0), d, r))
		elif absf(d.y) > 1e-6:
			var t := (end - o.y) / d.y
			var x := o.x + d.x * t
			var z := o.z + d.z * t
			if x * x + z * z <= r * r:
				near = minf(near, t)
	return near


# --- Looks ----------------------------------------------------------------------

## A body turned on a lathe: [radius, height] from below to the top.
func turned(line: Array, color: Color, at := Transform3D.IDENTITY, sides := 20) -> void:
	for i in line.size() - 1:
		var a := Vector2(line[i][0], line[i][1])
		var b := Vector2(line[i + 1][0], line[i + 1][1])
		var out := Vector2(b.y - a.y, a.x - b.x).normalized()
		# Soft between parts that bend little, sharp at edges.
		var low := out
		var high := out
		if i > 0:
			var c := Vector2(line[i - 1][0], line[i - 1][1])
			var before := Vector2(a.y - c.y, c.x - a.x).normalized()
			if before.dot(out) > 0.5:
				low = (before + out).normalized()
		if i < line.size() - 2:
			var c := Vector2(line[i + 2][0], line[i + 2][1])
			var after := Vector2(c.y - b.y, b.x - c.x).normalized()
			if after.dot(out) > 0.5:
				high = (after + out).normalized()
		var first := _points.size()
		for k in sides + 1:
			var way := Vector2.from_angle(TAU * k / sides)
			_points.append(at * Vector3(way.x * a.x, a.y, way.y * a.x))
			_normals.append(at.basis * Vector3(way.x * low.x, low.y, way.y * low.x))
			_points.append(at * Vector3(way.x * b.x, b.y, way.y * b.x))
			_normals.append(at.basis * Vector3(way.x * high.x, high.y, way.y * high.x))
			_inks.append(color)
			_inks.append(color)
		for k in sides:
			var n := first + k * 2
			if b.x > 0.0:
				_order.append_array([n, n + 3, n + 1])
			if a.x > 0.0:
				_order.append_array([n, n + 2, n + 3])


func _pip(at: Vector3, out: Vector3, r: float, color: Color) -> void:
	var turn := Basis(Quaternion(Vector3.UP, out)) if out != Vector3.DOWN else Basis(Vector3.RIGHT, PI)
	turned([[r, -0.02], [r * 0.92, 0.012], [0, 0.028 if r > 0.13 else 0.014]], color, Transform3D(turn, at), 10)


static func make(kind: int, accent: Color) -> ArrayMesh:
	var it = new()
	it._make(kind, accent)
	return it.mesh()


func _make(kind: int, accent: Color) -> void:
	var on := Transform3D.IDENTITY
	match kind:
		BALL:  # a beach ball: six pieces
			for k in 6:
				var ink: Color = [WHITE, accent, WHITE, GREY, WHITE, accent][k]
				_wedge(0.72, TAU * k / 6.0, TAU * (k + 1) / 6.0, ink)
			turned([[0.20, 0.698], [0.19, 0.725], [0, 0.735]], WHITE, on, 12)
			turned([[0.20, 0.698], [0.19, 0.725], [0, 0.735]], WHITE, Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO), 12)
		DIE:
			box(Vector3.ZERO, Vector3.ONE * 1.16, 0.15, WHITE)
			var faces := [[Vector3.UP, Vector3.RIGHT, 5], [Vector3.DOWN, Vector3.RIGHT, 2], [Vector3.BACK, Vector3.RIGHT, 3], [Vector3.FORWARD, Vector3.RIGHT, 4], [Vector3.RIGHT, Vector3.UP, 6], [Vector3.LEFT, Vector3.UP, 1]]
			for face: Array in faces:
				var across: Vector3 = face[0].cross(face[1])
				var spots := []
				if face[2] % 2 == 1:
					spots.append(Vector2.ZERO)
				if face[2] > 1:
					spots.append_array([Vector2(-1, -1), Vector2(1, 1)])
				if face[2] > 3:
					spots.append_array([Vector2(-1, 1), Vector2(1, -1)])
				if face[2] == 6:
					spots.append_array([Vector2(0, 1), Vector2(0, -1)])
				for spot: Vector2 in spots:
					_pip(face[0] * 0.578 + (face[1] * spot.x + across * spot.y) * 0.29, face[0], 0.125 if face[2] > 1 else 0.19, BLACK if face[2] > 1 else accent)
		CUP:
			var at := Transform3D(Basis.IDENTITY, Vector3(-0.10, 0, 0))
			turned([[0, -0.55], [0.38, -0.55], [0.46, -0.50], [0.52, -0.22]], WHITE, at)
			turned([[0.525, -0.22], [0.56, 0.12]], DARK, at)
			turned([[0.555, 0.12], [0.58, 0.52], [0.56, 0.56], [0.51, 0.54], [0.49, 0.30]], WHITE, at)
			turned([[0.50, 0.33], [0, 0.33]], Color(0.07, 0.06, 0.06), at)
			var line := PackedVector3Array()
			for i in 7:
				var a := Vector2.from_angle(lerpf(-1.5, 1.5, i / 6.0))
				line.append(Vector3(0.44 + a.x * 0.36, a.y * 0.30, 0))
			_tube(line, 0.075, WHITE)
		MUSHROOM:
			turned([[0, -0.72], [0.24, -0.72], [0.30, -0.64], [0.25, -0.30], [0.22, 0.05]], WHITE, on, 16)
			turned([[0.20, 0.06], [0.68, 0.02]], PALE)
			turned([[0.68, 0.02], [0.74, 0.09], [0.70, 0.30], [0.55, 0.54], [0.32, 0.70], [0, 0.76]], accent)
			for one: Array in [[0.0, 1.55, 0.17], [0.6, 0.70, 0.15], [1.75, 0.62, 0.12], [2.9, 0.75, 0.16], [4.0, 0.55, 0.12], [5.1, 0.72, 0.15]]:
				var up: float = one[1]
				var out := Vector3(cos(one[0]) * cos(up), sin(up), sin(one[0]) * cos(up))
				var spot := Vector3(out.x * 0.73, 0.06 + out.y * 0.70, out.z * 0.73)
				_pip(spot - out * 0.008, out, one[2], WHITE)
		SPOOL:
			for s: float in [-1.0, 1.0]:
				turned([[0, -0.13], [0.55, -0.13], [0.60, -0.07], [0.60, 0.07], [0.55, 0.13], [0, 0.13]], PALE, Transform3D(Basis.IDENTITY, Vector3(0, s * 0.54, 0)), 18)
				turned([[0.16, 0.0], [0, 0.015]], BLACK, Transform3D(Basis.IDENTITY if s > 0 else Basis(Vector3.RIGHT, PI), Vector3(0, s * 0.67, 0)), 12)
			for i in 5:  # thread
				var y := -0.41 + i * 0.164
				turned([[0.42, y], [0.50, y + 0.082], [0.42, y + 0.164]], DARK if i % 2 else GREY, on, 16)
		STAR:
			_star(0.86, 0.43, 0.20, accent)
		FISH:
			var at := Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3.ZERO)
			at.basis = Basis.from_scale(Vector3(1, 1, 0.70)) * at.basis
			turned([[0, -0.97], [0.14, -0.90], [0.33, -0.68], [0.40, -0.48]], WHITE, at, 16)
			turned([[0.405, -0.48], [0.42, -0.28]], DARK, at, 16)
			turned([[0.42, -0.28], [0.39, -0.04]], WHITE, at, 16)
			turned([[0.39, -0.04], [0.32, 0.16]], DARK, at, 16)
			turned([[0.32, 0.16], [0.19, 0.42], [0.12, 0.62]], WHITE, at, 16)
			_fin([Vector2(0.56, 0.0), Vector2(0.62, 0.14), Vector2(1.04, 0.46), Vector2(0.92, 0.0), Vector2(1.04, -0.46), Vector2(0.62, -0.14)], 0.055, accent)
			_fin([Vector2(-0.42, 0.34), Vector2(-0.16, 0.66), Vector2(0.18, 0.58), Vector2(0.12, 0.28)], 0.045, accent)
			for s: float in [-1.0, 1.0]:
				ball(Vector3(-0.68, 0.08, s * 0.205), Vector3(0.085, 0.085, 0.05), BLACK)
				ball(Vector3(-0.70, 0.11, s * 0.255), Vector3(0.03, 0.03, 0.02), WHITE)
		BELL:
			turned([[0.60, -0.52], [0.72, -0.56], [0.72, -0.46], [0.56, -0.24]], GREY)
			turned([[0.565, -0.24], [0.52, -0.12]], accent)
			turned([[0.52, -0.12], [0.46, 0.14], [0.36, 0.38], [0.18, 0.50], [0, 0.53]], GREY)
			turned([[0, -0.44], [0.62, -0.50]], BLACK)
			turned([[0, -0.67], [0.11, -0.64], [0.16, -0.54], [0.11, -0.42]], PALE, on, 12)
			_ring(Vector3(0, 0.64, 0), 0.13, 0.05, GREY)
		BOOT:
			loft([[-0.62, 0.27, -0.62, 0.02], [0.05, 0.31, -0.62, 0.02], [0.40, 0.33, -0.62, -0.10], [0.70, 0.30, -0.62, -0.22], [0.86, 0.16, -0.62, -0.36]], 3.2, DARK)
			turned([[0.33, -0.25], [0.34, 0.30], [0.36, 0.58]], DARK, Transform3D(Basis.IDENTITY, Vector3(-0.28, 0, 0)), 16)
			turned([[0.36, 0.56], [0.41, 0.58], [0.41, 0.72], [0.36, 0.74], [0.30, 0.72], [0.28, 0.55]], WHITE, Transform3D(Basis.IDENTITY, Vector3(-0.28, 0, 0)), 16)
			turned([[0.29, 0.58], [0, 0.56]], BLACK, Transform3D(Basis.IDENTITY, Vector3(-0.28, 0, 0)), 16)
			loft([[-0.66, 0.29, -0.74, -0.60], [0.40, 0.37, -0.74, -0.60], [0.74, 0.33, -0.74, -0.60], [0.90, 0.17, -0.74, -0.60]], 3.0, WHITE)
			for i in 5:  # the tread
				box(Vector3(-0.44 + i * 0.27, -0.735, 0), Vector3(0.11, 0.03, 0.46), 0.0, GREY)
			for i in 3:
				_rod(Vector3(0.075 - i * 0.01, 0.02 + i * 0.17, -0.14), Vector3(0.075 - i * 0.01, 0.06 + i * 0.17, 0.14), 0.035, accent)
		KEY:
			_ring(Vector3(-0.62, 0, 0), 0.34, 0.115, WHITE, true)
			_rod(Vector3(-0.24, 0, 0), Vector3(1.0, 0, 0), 0.105, WHITE)
			turned([[0.16, -0.05], [0.17, 0.0], [0.16, 0.05]], accent, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(-0.12, 0, 0)), 12)
			box(Vector3(0.86, 0, 0.24), Vector3(0.18, 0.17, 0.44), 0.04, WHITE)
			box(Vector3(0.56, 0, 0.19), Vector3(0.17, 0.17, 0.34), 0.04, WHITE)
		APPLE:
			turned([[0, -0.52], [0.16, -0.60], [0.36, -0.58], [0.56, -0.36], [0.68, 0.0], [0.66, 0.28], [0.50, 0.50], [0.28, 0.56], [0.12, 0.48], [0, 0.38]], Color(0.20, 0.20, 0.20))
			_rod(Vector3(0, 0.40, 0), Vector3(0.07, 0.84, 0), 0.045, PALE)
			_leaf(Vector3(0.05, 0.66, 0), accent)
			_pip(Vector3(-0.42, 0.34, 0.33), Vector3(-0.60, 0.62, 0.50).normalized(), 0.11, WHITE)
		CRAYON:
			var at := Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3.ZERO)
			turned([[0, -0.94], [0.20, -0.94], [0.25, -0.88], [0.25, -0.62]], accent, at, 16)
			turned([[0.262, -0.62], [0.262, 0.36]], WHITE, at, 16)
			turned([[0.264, -0.46], [0.266, -0.40]], BLACK, at, 16)
			turned([[0.264, 0.14], [0.266, 0.20]], BLACK, at, 16)
			turned([[0.25, 0.36], [0.25, 0.60], [0.17, 0.64], [0.09, 0.94], [0, 0.97]], accent, at, 16)


func _rod(from: Vector3, to: Vector3, r: float, color: Color) -> void:
	_tube(PackedVector3Array([from, to]), r, color)


## A bent rod with blunt ends.
func _tube(line: PackedVector3Array, r: float, color: Color) -> void:
	const ROUND := 8
	var side := (line[1] - line[0]).cross(Vector3(0.31, 0.2, 0.93)).normalized()
	var first := _points.size()
	var last := line.size() - 1
	var way := Vector3()
	# The first and last rings are small ones just beyond the ends.
	for i in range(-1, line.size() + 1):
		var n := clampi(i, 0, last)
		way = (line[mini(n + 1, last)] - line[maxi(n - 1, 0)]).normalized()
		side = (side - way * side.dot(way)).normalized()
		var over := way.cross(side)
		var end := i < 0 or i > last
		var out := -way if i < 0 else way
		for k in ROUND:
			var round_it := side * cos(TAU * k / ROUND) + over * sin(TAU * k / ROUND)
			_points.append(line[n] + round_it * (r * 0.5 if end else r) + (out * r * 0.45 if end else Vector3.ZERO))
			_normals.append((round_it * 0.5 + out).normalized() if end else round_it)
			_inks.append(color)
	var rings := line.size() + 2
	for i in rings - 1:
		for k in ROUND:
			var a := first + i * ROUND + k
			var b := first + i * ROUND + (k + 1) % ROUND
			_order.append_array([a, a + ROUND, b, b, a + ROUND, b + ROUND])
	for k in range(1, ROUND - 1):
		_order.append_array([first, first + k, first + k + 1])
		var top := first + (rings - 1) * ROUND
		_order.append_array([top, top + k + 1, top + k])


## A flat piece standing up along x, thick in z.
func _fin(shape: Array, thick: float, color: Color) -> void:
	var middle := Vector2()
	for point: Vector2 in shape:
		middle += point / shape.size()
	for i in shape.size():
		var a: Vector2 = shape[i]
		var b: Vector2 = shape[(i + 1) % shape.size()]
		for z: float in [-thick, thick]:
			_flat(Vector3(middle.x, middle.y, z), Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(0, 0, z), color)
		var out := Vector3(a.x + b.x - middle.x * 2.0, a.y + b.y - middle.y * 2.0, 0)
		_flat(Vector3(a.x, a.y, -thick), Vector3(b.x, b.y, -thick), Vector3(b.x, b.y, thick), out, color)
		_flat(Vector3(a.x, a.y, -thick), Vector3(b.x, b.y, thick), Vector3(a.x, a.y, thick), out, color)


## A flat triangle that looks roughly along `out`.
func _flat(a: Vector3, b: Vector3, c: Vector3, out: Vector3, color: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	var first := _points.size()
	for point: Vector3 in [a, b, c]:
		_points.append(point)
		_normals.append(n if n.dot(out) > 0.0 else -n)
		_inks.append(color)
	_order.append_array([first, first + 2, first + 1] if n.dot(out) > 0.0 else [first, first + 1, first + 2])


## A piece of a ball between two angles.
func _wedge(r: float, from: float, to: float, color: Color) -> void:
	const DOWN := 9
	const ALONG := 3
	var first := _points.size()
	for i in DOWN + 1:
		var up := PI * (i / float(DOWN) - 0.5)
		for k in ALONG + 1:
			var a := lerpf(from, to, k / float(ALONG))
			var out := Vector3(cos(a) * cos(up), sin(up), sin(a) * cos(up))
			_points.append(out * r)
			_normals.append(out)
			_inks.append(color)
	for i in DOWN:
		for k in ALONG:
			var n := first + i * (ALONG + 1) + k
			_order.append_array([n, n + ALONG + 2, n + ALONG + 1, n, n + 1, n + ALONG + 2])


## A star with a ridge to each point, the same from both sides.
func _star(out: float, deep: float, high: float, color: Color) -> void:
	for side: float in [1.0, -1.0]:
		for i in 10:
			var a := Vector2.from_angle(TAU * i / 10.0 - PI / 2.0) * (deep if i % 2 else out)
			var b := Vector2.from_angle(TAU * (i + 1) / 10.0 - PI / 2.0) * (out if i % 2 else deep)
			var tip := Vector3(0, high * 1.55 * side, 0)
			var p := Vector3(a.x, high * 0.35 * side, a.y)
			var q := Vector3(b.x, high * 0.35 * side, b.y)
			_face(tip, p, q, color)
			if side > 0.0:
				var down := Vector3(0, high * 0.7, 0)
				_face(p, p - down, q, color * 0.8)
				_face(q, p - down, q - down, color * 0.8)


## One flat triangle that looks away from the middle.
func _face(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var out := (b - a).cross(c - a).normalized()
	if out.dot(a + b + c) < 0.0:
		out = -out
	else:
		var keep := b
		b = c
		c = keep
	var first := _points.size()
	for point: Vector3 in [a, b, c]:
		_points.append(point)
		_normals.append(out)
		_inks.append(Color(color, 1.0))
	_order.append_array([first, first + 1, first + 2])


func _leaf(at: Vector3, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var a := at
		var tip := at + Vector3(0.50, 0.16, 0)
		var mid := at + Vector3(0.26, 0.15, 0)
		var edge := at + Vector3(0.24, 0.05, side * 0.16)
		for up: float in [1.0, -1.0]:
			for three: Array in [[a, mid, edge], [mid, tip, edge]]:
				var out: Vector3 = (three[1] - three[0]).cross(three[2] - three[0]).normalized()
				if signf(out.y) != up:
					out = -out
				var clock: bool = (three[1] - three[0]).cross(three[2] - three[0]).dot(out) < 0.0
				var first := _points.size()
				for point: Vector3 in three:
					_points.append(point)
					_normals.append(out)
					_inks.append(color)
				_order.append_array([first, first + 1, first + 2] if clock else [first, first + 2, first + 1])


func _ring(at: Vector3, r: float, thick: float, color: Color, flat := false) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = r - thick
	torus.outer_radius = r + thick
	torus.rings = 16
	torus.ring_segments = 7
	add(torus, Transform3D(Basis.IDENTITY if flat else Basis(Vector3.RIGHT, PI / 2.0), at), color)
