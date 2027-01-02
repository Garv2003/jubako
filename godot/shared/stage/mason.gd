extends RefCounted
## Builds houses and castles out of walls with real measures: one unit is a
## metre, and the UV of a wall is in metres too, so that masonry.gdshader can lay
## stones on it. The alpha of a corner says what it is made of (see the shader),
## its colour how much light reaches it.

const STONE := 1.0
const SLATE := 0.9
const WOOD := 0.8
const LIT := 0.7  # a window with a lamp behind it
const CLOTH := 0.6  # in the colour of the game
const DARK := 0.5  # a hole
const PLASTER := 0.4
const ROCK := 0.3

var tool := SurfaceTool.new()
var rng := RandomNumberGenerator.new()


func _init(number := 1) -> void:
	rng.seed = number
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func mesh() -> ArrayMesh:
	return tool.commit()


func _corner(at: Vector3, out: Vector3, uv: Vector2, shade: float, kind: float) -> void:
	tool.set_color(Color(shade, shade, shade, kind))
	tool.set_normal(out)
	tool.set_uv(uv)
	tool.add_vertex(at)


## Four corners: low left, low right, high left, high right, seen from outside.
func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, kind: float, low := 1.0, high := 1.0, from := Vector2.ZERO) -> void:
	var out := (b - a).cross(c - a).normalized()
	if out == Vector3.ZERO:
		out = (b - a).cross(d - a).normalized()
	var wide := (b - a).length()
	var tall := (c - a).length()
	var uv := [from, from + Vector2(wide, 0), from + Vector2((wide - (d - c).length()) / 2.0, tall), from + Vector2((wide + (d - c).length()) / 2.0, tall)]
	var at := [a, b, c, d]
	for k: int in [0, 2, 1, 1, 2, 3]:
		_corner(at[k], out, uv[k], low if k < 2 else high, kind)


func box(middle: Vector3, size: Vector3, kind := STONE, turn := 0.0, low := 1.0, high := 1.0) -> void:
	var h := size / 2.0
	var round_it := Basis(Vector3.UP, turn)
	var p := func(x: float, y: float, z: float) -> Vector3: return middle + round_it * Vector3(x * h.x, y * h.y, z * h.z)
	var base := Vector2(middle.x + middle.z, middle.y - h.y)
	face(p.call(-1, -1, 1), p.call(1, -1, 1), p.call(-1, 1, 1), p.call(1, 1, 1), kind, low, high, base)
	face(p.call(1, -1, -1), p.call(-1, -1, -1), p.call(1, 1, -1), p.call(-1, 1, -1), kind, low, high, base)
	face(p.call(1, -1, 1), p.call(1, -1, -1), p.call(1, 1, 1), p.call(1, 1, -1), kind, low, high, base)
	face(p.call(-1, -1, -1), p.call(-1, -1, 1), p.call(-1, 1, -1), p.call(-1, 1, 1), kind, low, high, base)
	face(p.call(-1, 1, 1), p.call(1, 1, 1), p.call(-1, 1, -1), p.call(1, 1, -1), kind, high, high)
	face(p.call(-1, -1, -1), p.call(1, -1, -1), p.call(-1, -1, 1), p.call(1, -1, 1), kind, low * 0.5, low * 0.5)


## A round wall from `r0` below to `r1` above.
func drum(low: Vector3, r0: float, r1: float, tall: float, kind := STONE, sides := 16, dim := 1.0, light := 1.0) -> void:
	var slope := (r0 - r1) / maxf(tall, 0.001)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var p := Vector3(sin(a), 0, cos(a))
		var q := Vector3(sin(b), 0, cos(b))
		var at := [low + p * r0, low + q * r0, low + p * r1 + Vector3.UP * tall, low + q * r1 + Vector3.UP * tall]
		for k: int in [0, 2, 1, 1, 2, 3]:
			var out: Vector3 = ((p if k % 2 == 0 else q) + Vector3.UP * slope).normalized()
			_corner(at[k], out, Vector2((i + k % 2) * TAU / sides * maxf(r0, r1), low.y + (tall if k > 1 else 0.0)), light if k > 1 else dim, kind)


func lid(at: Vector3, r: float, kind := STONE, shade := 0.8, sides := 16) -> void:
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		for p: Vector3 in [Vector3.ZERO, Vector3(sin(b), 0, cos(b)) * r, Vector3(sin(a), 0, cos(a)) * r]:
			_corner(at + p, Vector3.UP, Vector2(p.x, p.z), shade, kind)


## A tower: a foot that leans out, a wall, a ring of brackets that carries the
## battlements, and a roof of slates or a broken rim.
func tower(at: Vector3, r: float, tall: float, roof := 1.0, broken := false, lit := 2) -> void:
	drum(at, r * 1.28, r * 1.02, tall * 0.16, STONE, 16, 0.55, 0.9)
	drum(at + Vector3.UP * tall * 0.16, r * 1.02, r, tall * 0.84, STONE, 16, 0.9, 0.95)
	drum(at + Vector3.UP * tall * 0.52, r * 1.06, r * 1.06, 0.16)  # a string course
	for i in lit:
		slit(at + Vector3.UP * tall * (0.36 + 0.34 * i), r * 1.005, -0.35 + 0.6 * i, LIT if i % 2 == 1 or lit == 1 else DARK)
	var top := at + Vector3.UP * tall
	if broken:
		# What is left of the rim, higher on one side, and stones that lean.
		for i in 11:
			var a := TAU * i / 11.0 + 0.2
			var high := maxf(0.15, (0.5 + 0.5 * sin(a * 1.0 + 0.6)) * r * 1.5 * rng.randf_range(0.6, 1.0))
			box(top + Vector3(sin(a) * r * 0.86, high / 2.0 - 0.1, cos(a) * r * 0.86), Vector3(r * 0.52, high, r * 0.28), STONE, a + rng.randf_range(-0.1, 0.1))
		lid(top, r * 0.95, DARK, 0.5)
		return
	# Brackets, with shade between them, carry a wider gallery.
	var many := maxi(8, int(r * 7.0))
	for i in many:
		var a := TAU * i / many
		box(top + Vector3(sin(a) * r * 1.07, -0.05 * r, cos(a) * r * 1.07), Vector3(r * 0.16, r * 0.34, r * 0.30), STONE, a, 0.6, 0.8)
	drum(top + Vector3.UP * r * 0.10, r * 1.20, r * 1.22, r * 0.42, STONE, 20, 0.72, 1.0)
	battlements(top + Vector3.UP * r * 0.52, r * 1.13, r * 0.2, many)
	lid(top + Vector3.UP * r * 0.5, r * 1.1, STONE, 0.6)
	if roof > 0.0:
		spire(top + Vector3.UP * r * 0.5, r * 0.98, r * 2.3 * roof)


func battlements(at: Vector3, r: float, thick: float, many: int) -> void:
	for i in many:
		var a := TAU * (i + 0.5) / many
		box(at + Vector3(sin(a) * r, thick * 0.95, cos(a) * r), Vector3(TAU * r / many * 0.58, thick * 1.9, thick), STONE, a, 0.9, 1.1)


## A cone that flares at the eaves, with a pole and a pennant.
func spire(at: Vector3, r: float, tall: float, flag := true) -> void:
	drum(at, r * 0.86, r * 0.86, r * 0.35, STONE, 14, 0.5, 0.5)
	drum(at + Vector3.UP * r * 0.28, r * 1.16, r * 0.84, tall * 0.16, SLATE, 18, 0.75, 0.9)
	drum(at + Vector3.UP * (r * 0.28 + tall * 0.16), r * 0.84, 0.02, tall * 0.84, SLATE, 18, 0.9, 1.1)
	if flag:
		pennant(at + Vector3.UP * (r * 0.26 + tall), r)


func pennant(at: Vector3, r: float) -> void:
	box(at + Vector3.UP * r * 0.5, Vector3(r * 0.05, r * 1.1, r * 0.05), WOOD)
	for side: float in [-1.0, 1.0]:
		var a := at + Vector3(r * 0.03, r * 0.62, 0.01 * side)
		var b := a + Vector3(r * 1.15, r * 0.10, 0)
		if side > 0.0:
			face(a, b, a + Vector3.UP * r * 0.42, b + Vector3.UP * r * 0.14, CLOTH)
		else:
			face(b, a, b + Vector3.UP * r * 0.14, a + Vector3.UP * r * 0.42, CLOTH)


## A narrow window with a pale frame, on a round wall.
func slit(at: Vector3, r: float, way: float, kind := DARK, size := 1.0) -> void:
	var out := Vector3(sin(way), 0, cos(way))
	box(at + out * r, Vector3(0.52, 1.5, 0.10) * size, STONE, way, 1.25, 1.25)
	box(at + out * (r + 0.05 * size), Vector3(0.26, 1.2, 0.06) * size, kind, way)


## A straight wall between two points, with battlements on a ledge.
func wall(a: Vector3, b: Vector3, tall: float, thick := 1.2, broken := false) -> void:
	var way := atan2(-(b - a).z, (b - a).x)
	var long := a.distance_to(b)
	var middle := (a + b) / 2.0
	box(middle + Vector3.UP * tall / 2.0, Vector3(long, tall, thick), STONE, way, 0.55, 0.95)
	box(middle + Vector3.UP * tall * 0.07, Vector3(long, tall * 0.14, thick * 1.25), STONE, way, 0.5, 0.8)
	box(middle + Vector3.UP * (tall + 0.1), Vector3(long, 0.28, thick * 1.28), STONE, way, 0.7, 1.0)
	var many := maxi(2, int(long / 1.1))
	for i in many:
		if broken and rng.randf() < 0.45:
			continue
		for side: float in [-1.0, 1.0]:
			var at := a.lerp(b, (i + 0.5) / many) + Basis(Vector3.UP, way) * Vector3(0, 0, side * thick * 0.52)
			box(at + Vector3.UP * (tall + 0.24 + 0.42), Vector3(long / many * 0.58, 0.85, 0.26), STONE, way, 0.9, 1.1)


## Two half towers, an arch with a portcullis, and a lit window above it.
func gate(at: Vector3, wide: float, tall: float) -> void:
	box(at + Vector3.UP * tall / 2.0, Vector3(wide * 2.0, tall, 2.4), STONE, 0.0, 0.55, 0.95)
	for side: float in [-1.0, 1.0]:
		tower(at + Vector3(side * wide * 1.05, 0, 0.9), wide * 0.42, tall * 1.10, 0.0, false, 1)
	var z := at + Vector3(0, 0, 1.24)
	box(z + Vector3.UP * wide * 0.5, Vector3(wide * 0.72, wide, 0.06), DARK)
	# The arch: wedge stones round a half circle.
	for i in 9:
		var a := PI * (i + 0.5) / 9.0
		box(z + Vector3(cos(a) * wide * 0.42, wide + sin(a) * wide * 0.42, 0.03), Vector3(wide * 0.17, wide * 0.17, 0.22), STONE, 0.0, 1.15, 1.25)
		if i < 8:
			box(z + Vector3(0, wide + sin(PI * (i + 1) / 18.0) * wide * 0.20, 0.0), Vector3(wide * 0.70 * cos(PI * (i + 0.5) / 18.0), wide * 0.10, 0.06), DARK)
	for i in 4:
		box(z + Vector3((i - 1.5) * wide * 0.17, wide * 0.72, 0.06), Vector3(0.07, wide * 1.2, 0.05), WOOD)
	for i in 4:
		box(z + Vector3(0, wide * (0.28 + i * 0.26), 0.07), Vector3(wide * 0.70, 0.06, 0.05), WOOD)
	for side: float in [-1.0, 1.0]:
		box(z + Vector3(side * wide * 0.28, tall * 0.80, 0.02), Vector3(wide * 0.17, wide * 0.36, 0.08), LIT)
	wall(at + Vector3(-wide * 0.7, tall, 0), at + Vector3(wide * 0.7, tall, 0), 0.1, 2.4)


## A house with a pitched roof, a chimney, a door and lit windows.
func house(at: Vector3, size: Vector3, turn := 0.0, timber := true) -> void:
	var way := Basis(Vector3.UP, turn)
	box(at + Vector3.UP * size.y / 2.0, size, PLASTER, turn, 0.6, 1.0)
	box(at + Vector3.UP * size.y * 0.06, Vector3(size.x * 1.04, size.y * 0.12, size.z * 1.04), STONE, turn, 0.6, 0.8)
	var high := size.x * 0.62
	var over := 1.14
	var p := func(x: float, y: float, z: float) -> Vector3: return at + way * Vector3(x * size.x / 2.0, size.y + y, z * size.z / 2.0)
	for end: float in [-1.0, 1.0]:
		var l: Vector3 = p.call(-end, 0, end)
		var r: Vector3 = p.call(end, 0, end)
		var t: Vector3 = p.call(0, high, end)
		face(l, r, t, t, PLASTER, 1.0, 1.0)
	for side: float in [-1.0, 1.0]:
		var drop := -high * (over - 1.0)
		face(p.call(side * over, drop, side * over), p.call(side * over, drop, -side * over), p.call(0, high + 0.05, side * over), p.call(0, high + 0.05, -side * over), SLATE, 0.8, 1.1)
		face(p.call(side * over, drop - 0.12, -side * over), p.call(side * over, drop - 0.12, side * over), p.call(0, high - 0.08, -side * over), p.call(0, high - 0.08, side * over), DARK)
	box(p.call(0.5, high * 0.75, -0.4), Vector3(0.5, high * 0.9, 0.5), STONE, turn)
	var front := size.z / 2.0 + 0.03
	if timber:
		for x: float in [-0.48, -0.16, 0.16, 0.48]:
			box(at + way * Vector3(x * size.x, size.y * 0.55, front), Vector3(0.12, size.y * 0.9, 0.06), WOOD, turn)
		box(at + way * Vector3(0, size.y * 0.52, front), Vector3(size.x, 0.12, 0.07), WOOD, turn)
	box(at + way * Vector3(-size.x * 0.0, size.y * 0.24, front + 0.02), Vector3(size.x * 0.2, size.y * 0.44, 0.06), WOOD, turn)
	for x: float in [-0.32, 0.32]:
		for y: float in [0.28, 0.74]:
			box(at + way * Vector3(x * size.x, y * size.y, front + 0.02), Vector3(size.x * 0.17, size.y * 0.2, 0.05), LIT if rng.randf() < 0.7 else DARK, turn)


## A square keep with corner turrets.
func keep(at: Vector3, wide: float, tall: float, broken := false) -> void:
	box(at + Vector3.UP * tall / 2.0, Vector3(wide, tall, wide), STONE, 0.0, 0.6, 1.0)
	for x: float in [-1.0, 0.0, 1.0]:  # flat buttresses
		box(at + Vector3(x * wide * 0.46, tall * 0.42, wide * 0.5), Vector3(wide * 0.11, tall * 0.84, 0.5), STONE, 0.0, 0.6, 1.1)
	for y: float in [0.34, 0.62]:
		for x: float in [-0.23, 0.23]:
			slit(at + Vector3(x * wide, tall * y, 0), wide * 0.5, 0.0, LIT if (x > 0.0) == (y > 0.5) else DARK, 1.25)
	if broken:
		for i in 9:
			var high := maxf(0.2, (1.0 - absf(i - 2.0) / 6.0) * wide * 0.32 * rng.randf_range(0.6, 1.1))
			box(at + Vector3((i - 4) * wide / 9.0, tall + high / 2.0, wide * 0.44), Vector3(wide / 9.5, high, wide * 0.12), STONE, rng.randf_range(-0.08, 0.08))
		return
	var h := wide * 0.53
	for turn in 4:
		var way := Basis(Vector3.UP, turn * PI / 2.0)
		wall(at + way * Vector3(-h, tall, h) * Vector3(1, 1, 1), at + way * Vector3(h, tall, h), 0.5, 0.6)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			drum(at + Vector3(x * h, tall * 0.80, z * h), 0.15, wide * 0.15, tall * 0.1, STONE, 10, 0.5, 0.7)
			drum(at + Vector3(x * h, tall * 0.90, z * h), wide * 0.15, wide * 0.15, tall * 0.24, STONE, 10)
			spire(at + Vector3(x * h, tall * 1.14, z * h), wide * 0.15, wide * 0.42, false)


## A whole castle that looks along z: 0 with round towers and tall roofs, 1 with
## a square keep. `hits` breaks it piece by piece, up to 3.
static func castle(which := 0, hits := 0) -> ArrayMesh:
	var it := new(which * 7 + 3)
	if which == 0:
		if hits < 3:
			it.tower(Vector3(0, 0, -3.5), 3.0, 15.0, 0.0 if hits > 1 else 1.15, hits > 1, 2)
			it.tower(Vector3(4.4, 0, -4.5), 1.5, 17.5, 1.3, false, 1)
		it.wall(Vector3(-9.5, 0, 0), Vector3(-3, 0, 1), 5.2, 1.2, hits > 0)
		it.wall(Vector3(3, 0, 1), Vector3(9.5, 0, 0), 5.2, 1.2, hits > 1)
		it.tower(Vector3(-9.5, 0, 0), 2.1, 8.2 if hits < 1 else 5.0, 1.0, hits > 0, 1)
		it.tower(Vector3(9.5, 0, 0), 2.1, 9.4 if hits < 3 else 4.5, 1.0, hits > 2, 1)
	else:
		it.keep(Vector3(1.0, 0, -4.5), 8.0, 13.0 if hits < 3 else 8.0, hits > 1)
		if hits < 2:
			it.pennant(Vector3(1.0, 13.5, -4.5), 3.4)
		it.wall(Vector3(-9.5, 0, 0), Vector3(-3, 0, 1), 5.6, 1.4, hits > 1)
		it.wall(Vector3(3, 0, 1), Vector3(9.5, 0, 0), 5.6, 1.4, hits > 0)
		it.tower(Vector3(-9.5, 0, 0), 2.3, 9.5 if hits < 3 else 5.0, 0.0, hits > 2, 2)
		it.tower(Vector3(9.5, 0, 0), 2.3, 8.0 if hits < 1 else 5.0, 0.0, hits > 0, 1)
	if hits < 3:
		it.gate(Vector3(0, 0, 1.2), 2.6, 6.2)
	else:
		it.wall(Vector3(-3, 0, 1), Vector3(3, 0, 1), 3.0, 1.4, true)
	# Fallen stones.
	for i in hits * 9:
		var size := it.rng.randf_range(0.35, 1.0)
		it.box(Vector3(it.rng.randf_range(-11.5, 11.5), size * 0.35, it.rng.randf_range(2.4, 5.0)), Vector3(size * 1.3, size * 0.8, size), STONE, it.rng.randf() * TAU, 0.6, 1.0)
	return it.mesh()


static func paint(accent: Color, haze := 0.0, mist_top := 0.0) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = preload("res://shared/stage/masonry.gdshader")
	look.set_shader_parameter("soil", preload("res://shared/stage/soil.png"))
	look.set_shader_parameter("accent", accent)
	look.set_shader_parameter("haze", haze)
	look.set_shader_parameter("mist_top", mist_top)
	return look


## A steep rock with a level top at y 0, for a castle to stand on. Ribs and
## gullies run down it.
func crag(r: float, deep: float) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.055
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 4
	var rings := 22
	var sides := 84
	var all := PackedVector3Array()
	for ring in rings + 1:
		var part := float(ring) / rings
		for i in sides:
			var way := TAU * i / sides
			var out := r * (1.0 + 1.15 * pow(part, 1.25))
			var flat := Vector3(sin(way) * out, -deep * pow(part, 0.9), cos(way) * out * 0.8)
			var rib := noise.get_noise_3d(flat.x * 1.5, flat.y * 0.45, flat.z * 1.5)
			flat += Vector3(sin(way), 0.25, cos(way)) * rib * r * 0.42 * minf(1.0, part * 4.0)
			all.append(flat)
	var at := func(ring: int, i: int) -> Vector3: return all[clampi(ring, 0, rings) * sides + posmod(i, sides)]
	for ring in rings:
		for i in sides:
			for k: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var m := ring + k.x
				var n := i + k.y
				var out: Vector3 = (at.call(m + 1, n) - at.call(m - 1, n)).cross(at.call(m, n + 1) - at.call(m, n - 1)).normalized()
				var point: Vector3 = at.call(m, n)
				_corner(point, out, Vector2(float(n) / sides * r * 9.0, point.y), 1.0, ROCK)
	lid(Vector3.ZERO, r * 1.02, ROCK, 1.0, 40)


static func on_crag(which := 0) -> ArrayMesh:
	var it := new(5 + which)
	it.crag(15.0, 26.0)
	it.tool.append_from(castle(which), 0, Transform3D.IDENTITY)
	return it.mesh()


## Houses of a town, in a box from -0.5 to 0.5 that is then stretched: 0 steps
## back twice and ends in a mast, 1 has ledges and a water tank, 2 is two slabs
## of different height, 3 an old one with a pitched roof.
static func block(kind: int) -> ArrayMesh:
	var it := new(kind)
	var part := func(x: float, z: float, wide: float, deep: float, low: float, high: float) -> void:
		it.box(Vector3(x, (low + high) / 2.0 - 0.5, z), Vector3(wide, high - low, deep))
	match kind:
		0:
			part.call(0, 0, 1.0, 1.0, 0.0, 0.58)
			part.call(0, 0, 1.04, 1.04, 0.57, 0.585)
			part.call(0, 0, 0.76, 0.76, 0.58, 0.82)
			part.call(0, 0, 0.80, 0.80, 0.81, 0.825)
			part.call(0, 0, 0.46, 0.46, 0.82, 0.94)
			part.call(0, 0, 0.03, 0.03, 0.94, 1.10)
		1:
			part.call(0, 0, 0.94, 0.94, 0.0, 0.93)
			for y: float in [0.12, 0.90]:
				part.call(0, 0, 1.02, 1.02, y, y + 0.014)
			part.call(0, 0, 0.98, 0.98, 0.93, 0.95)
			part.call(0.2, -0.15, 0.30, 0.30, 0.95, 0.99)
			it.drum(Vector3(-0.22, 0.47, 0.12), 0.15, 0.15, 0.07, STONE, 10)
			it.drum(Vector3(-0.22, 0.54, 0.12), 0.17, 0.0, 0.035, STONE, 10)
		2:
			part.call(-0.24, 0, 0.50, 0.96, 0.0, 1.0)
			part.call(0.26, 0.04, 0.48, 0.84, 0.0, 0.78)
			part.call(0.26, 0.04, 0.50, 0.88, 0.77, 0.785)
			part.call(-0.24, 0, 0.30, 0.50, 1.0, 1.03)
			part.call(0.30, 0.1, 0.16, 0.2, 0.78, 0.82)
			part.call(-0.34, 0.2, 0.02, 0.02, 1.0, 1.12)
		_:
			part.call(0, 0, 0.96, 0.96, 0.0, 0.80)
			part.call(0, 0, 1.03, 1.03, 0.785, 0.80)
			for side: float in [-1.0, 1.0]:
				var l := Vector3(-side * 0.5, 0.30, side * 0.5)
				var r := Vector3(side * 0.5, 0.30, side * 0.5)
				var top := Vector3(0, 0.49, side * 0.5)
				it.face(l, r, top, top, STONE)
				it.face(Vector3(side * 0.5, 0.30, side * 0.5), Vector3(side * 0.5, 0.30, -side * 0.5), Vector3(0, 0.49, side * 0.5), Vector3(0, 0.49, -side * 0.5), STONE)
			part.call(0.25, 0.2, 0.10, 0.10, 0.82, 1.0)
	return it.mesh()
