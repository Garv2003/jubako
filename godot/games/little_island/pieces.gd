extends RefCounted
## The small models of Little Island. Each is one mesh with its greys painted
## into it, so a tile costs a single draw call. A hexagon has a radius of 1.
## Every kind has a ground of its own tone, so it is told at a glance even when
## the models are small: a field is bright and striped, a wood black, a village
## pale, a mill a white tower, a harbour reaches into the water.

const TOP := 0.24  # height of the land
const HUB := Vector3(0, TOP + 1.16, 0.42)  # where the sails of a mill turn
const LAMP := Vector3(0.42, TOP + 1.0, -0.2)  # the light of a harbour

static var _made := {}


static func paint() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return material


## The same without light, for water and foam.
static func flat() -> StandardMaterial3D:
	var material := paint()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


## Names: land, shore, sea, field, mill, sails, wood, house, harbour, glow, lamp,
## mark, boat, gull, puff, wave.
static func mesh(what: String) -> ArrayMesh:
	if not _made.has(what):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		match what:
			"land":
				_prism(tool, Vector3(0, -0.4, 0), 1.0, 0.95, 0.36 + TOP, 6, 0.42, PI / 6.0)
				_prism(tool, Vector3(0, TOP - 0.04, 0), 0.95, 0.88, 0.04, 6, 0.38, PI / 6.0)
			"shore":
				# Two slopes that the sea cuts off: where it stands decides how
				# wide the shallows and the foam are.
				_prism(tool, Vector3(0, -0.5, 0), 1.55, 1.0, 0.32, 6, 0.3, PI / 6.0)
				_prism(tool, Vector3(0, -0.4, 0), 1.3, 1.0, 0.26, 6, 0.62, PI / 6.0)
			"sea":
				_sea(tool)
			"field":
				_field(tool)
			"mill":
				_mill(tool)
			"sails":
				_sails(tool)
			"wood":
				_wood(tool)
			"house":
				_house(tool)
			"harbour":
				_harbour(tool)
			"glow":
				_glow(tool)
			"lamp":
				_prism(tool, Vector3(0, -0.09, 0), 0.13, 0.13, 0.18, 8, 1.0)
			"mark":
				_ring(tool)
			"boat":
				_boat(tool)
			"gull":
				for side: float in [-1.0, 1.0]:
					var wing := [Vector3(0, 0, -0.07), Vector3(side * 0.2, 0.1, -0.02), Vector3(side * 0.4, 0.05, 0.1), Vector3(0, 0, 0.09)]
					_face(tool, wing, 1.0)
					wing.reverse()
					_face(tool, wing, 1.0)
			"puff":
				_prism(tool, Vector3(0, 0, 0), 0.06, 0.1, 0.07, 6, 0.85)
				_prism(tool, Vector3(0, 0.07, 0), 0.1, 0.04, 0.07, 6, 0.85)
			"wave":
				_wave(tool)
		_made[what] = tool.commit()
	return _made[what]


static func _face(tool: SurfaceTool, points: Array, tone: float) -> void:
	var out: Vector3 = (points[2] - points[0]).cross(points[1] - points[0]).normalized()
	for i in range(1, points.size() - 1):
		for point: Vector3 in [points[0], points[i], points[i + 1]]:
			tool.set_color(Color(tone, tone, tone))
			tool.set_normal(out)
			tool.add_vertex(point)


## An upright body with `sides`, wider below than above, or the other way.
static func _prism(tool: SurfaceTool, at: Vector3, low: float, high: float, tall: float, sides: int, tone: float, turn := 0.0) -> void:
	var a := []
	var b := []
	for i in sides:
		var way := Vector3(cos(turn + TAU * i / sides), 0, sin(turn + TAU * i / sides))
		a.append(at + way * low)
		b.append(at + way * high + Vector3.UP * tall)
	for i in sides:
		var k := (i + 1) % sides
		if high > 0.001:
			_face(tool, [a[k], b[k], b[i], a[i]], tone)
		else:
			_face(tool, [a[k], b[i], a[i]], tone)
	if high > 0.001:
		_face(tool, b, tone)


static func _box(tool: SurfaceTool, at: Vector3, size: Vector3, tone: float, turn := 0.0) -> void:
	var x := Vector3(size.x / 2.0, 0, 0).rotated(Vector3.UP, turn)
	var z := Vector3(0, 0, size.z / 2.0).rotated(Vector3.UP, turn)
	var y := Vector3(0, size.y, 0)
	var ring := [at - x - z, at + x - z, at + x + z, at - x + z]
	for i in 4:
		var k := (i + 1) % 4
		_face(tool, [ring[k], ring[k] + y, ring[i] + y, ring[i]], tone)
	_face(tool, [ring[0] + y, ring[1] + y, ring[2] + y, ring[3] + y], tone)


## The top of a tile in the tone of its kind.
static func _ground(tool: SurfaceTool, tone: float) -> void:
	_prism(tool, Vector3(0, TOP - 0.01, 0), 0.9, 0.86, 0.04, 6, tone, PI / 6.0)


## Round, paler near the island, and black at the rim.
static func _sea(tool: SurfaceTool) -> void:
	var rings := [[0.0, 0.16], [4.8, 0.16], [6.2, 0.1], [7.6, 0.0]]
	for i in 48:
		var a := Vector3(cos(TAU * i / 48.0), 0, sin(TAU * i / 48.0))
		var b := Vector3(cos(TAU * (i + 1) / 48.0), 0, sin(TAU * (i + 1) / 48.0))
		for k in 3:
			for corner: Array in [[a, k], [a, k + 1], [b, k + 1], [a, k], [b, k + 1], [b, k]]:
				var tone: float = rings[corner[1]][1]
				tool.set_color(Color(tone, tone, tone))
				tool.set_normal(Vector3.UP)
				tool.add_vertex(corner[0] * rings[corner[1]][0])


## Where the two houses of a village stand: place, size, turn.
const HOMES := [[Vector3(-0.24, TOP, -0.16), Vector3(0.62, 0.46, 0.7), 0.3], [Vector3(0.44, TOP, 0.3), Vector3(0.42, 0.32, 0.5), -0.6]]


## A house with a pointed roof and a door.
static func _cottage(tool: SurfaceTool, at: Vector3, size: Vector3, turn: float) -> void:
	_box(tool, at, size, 1.0, turn)
	var x := Vector3(size.x / 2.0 + 0.07, 0, 0).rotated(Vector3.UP, turn)
	var z := Vector3(0, 0, size.z / 2.0 + 0.06).rotated(Vector3.UP, turn)
	var y := Vector3(0, size.y - 0.04, 0)
	var ridge := Vector3(0, size.y + size.x * 0.6, 0)
	_face(tool, [at - x - z + y, at - z + ridge, at + z + ridge, at - x + z + y], 0.13)
	_face(tool, [at + x + z + y, at + z + ridge, at - z + ridge, at + x - z + y], 0.13)
	_face(tool, [at - x + z + y, at + z + ridge, at + x + z + y], 1.0)
	_face(tool, [at + x - z + y, at - z + ridge, at - x - z + y], 1.0)
	for panel in _panes(at, size, turn):
		_box(tool, panel[0], panel[1], 0.04, turn)


## Door and windows: dark in the model, and lit by "glow" laid over them.
static func _panes(at: Vector3, size: Vector3, turn: float) -> Array:
	var found := []
	for end: float in [-1.0, 1.0]:
		for side: float in [-0.25, 0.25]:
			found.append([at + Vector3(side * size.x, size.y * 0.3, end * (size.z / 2.0 + 0.005)).rotated(Vector3.UP, turn), Vector3(size.x * 0.28, size.y * 0.5, 0.02)])
		found.append([at + Vector3(end * (size.x / 2.0 + 0.005), size.y * 0.25, 0).rotated(Vector3.UP, turn), Vector3(0.02, size.y * 0.45, size.z * 0.42)])
	return found


static func _house(tool: SurfaceTool) -> void:
	_ground(tool, 0.5)
	for home: Array in HOMES:
		_cottage(tool, home[0], home[1], home[2])
	_box(tool, HOMES[0][0] + Vector3(0.17, 0.56, -0.12), Vector3(0.13, 0.32, 0.13), 0.9, 0.3)


static func _glow(tool: SurfaceTool) -> void:
	for home: Array in HOMES:
		for pane: Array in _panes(home[0], home[1], home[2]):
			var size: Vector3 = pane[1] * 1.12 + Vector3(0.02, 0, 0.02)
			_box(tool, pane[0] - Vector3(0, pane[1].y * 0.06, 0), size, 1.0, home[2])


## Ripe rows with dark earth between them.
static func _field(tool: SurfaceTool) -> void:
	_ground(tool, 0.3)
	for i in 5:
		var z := (i - 2) * 0.3
		var wide: float = [0.86, 1.2, 1.42, 1.2, 0.86][i]
		_box(tool, Vector3(0, TOP + 0.03, z), Vector3(wide, 0.12, 0.17), 1.0)


## Black ground, dark firs with white tops.
static func _wood(tool: SurfaceTool) -> void:
	_ground(tool, 0.05)
	for tree: Array in [[Vector3(-0.44, 0, -0.32), 1.15], [Vector3(0.28, 0, -0.44), 1.35], [Vector3(0.55, 0, 0.16), 1.0], [Vector3(-0.06, 0, 0.1), 1.55], [Vector3(-0.52, 0, 0.36), 1.0], [Vector3(0.18, 0, 0.58), 0.95]]:
		var at: Vector3 = tree[0] + Vector3(0, TOP, 0)
		var size: float = tree[1]
		_prism(tool, at, 0.05, 0.05, 0.14, 4, 0.3)
		_prism(tool, at + Vector3(0, 0.08, 0), 0.27 * size, 0.0, 0.5 * size, 7, 0.2)
		_prism(tool, at + Vector3(0, 0.08 + 0.26 * size, 0), 0.21 * size, 0.0, 0.42 * size, 7, 0.34)
		_prism(tool, at + Vector3(0, 0.08 + 0.45 * size, 0), 0.115 * size, 0.0, 0.25 * size, 7, 1.0)


static func _mill(tool: SurfaceTool) -> void:
	_ground(tool, 0.3)
	_prism(tool, Vector3(0, TOP, 0), 0.66, 0.5, 0.13, 10, 0.62)
	_prism(tool, Vector3(0, TOP + 0.13, 0), 0.38, 0.25, 0.95, 8, 1.0, PI / 8.0)
	_prism(tool, Vector3(0, TOP + 1.08, 0), 0.33, 0.0, 0.32, 8, 0.12, PI / 8.0)
	_box(tool, Vector3(0, TOP + 0.13, 0.34), Vector3(0.18, 0.28, 0.05), 0.04)


## Turns round its own middle.
static func _sails(tool: SurfaceTool) -> void:
	for i in 4:
		var turn := Basis(Vector3.BACK, TAU * i / 4.0 + 0.45)
		var edge := [Vector3(-0.05, 0, 0), Vector3(-0.05, 0.89, 0), Vector3(0.3, 0.89, 0), Vector3(0.3, 0.17, 0), Vector3(0.05, 0.1, 0)]
		var sail := [Vector3(0.02, 0.22, 0.012), Vector3(0.02, 0.84, 0.012), Vector3(0.25, 0.84, 0.012), Vector3(0.25, 0.22, 0.012)]
		for part: Array in [[edge, 0.03], [sail, 1.0]]:
			var points: Array = part[0].map(func(point: Vector3) -> Vector3: return turn * point)
			_face(tool, points, part[1])
			if part[1] < 0.5:
				points.reverse()
				_face(tool, points, 0.6)


static func _harbour(tool: SurfaceTool) -> void:
	_ground(tool, 0.62)
	# The jetty points to the front; the tile is turned towards the sea.
	for i in 6:
		_box(tool, Vector3(-0.2, TOP - 0.02, 0.2 + i * 0.24), Vector3(0.46, 0.08, 0.19), 0.95)
	for z: float in [0.86, 1.4]:
		for x: float in [-0.44, 0.04]:
			_box(tool, Vector3(x, -0.3, z), Vector3(0.09, 0.74, 0.09), 0.6)
	_box(tool, Vector3(-0.4, TOP, -0.3), Vector3(0.52, 0.34, 0.46), 0.95)
	_prism(tool, Vector3(-0.4, TOP + 0.34, -0.3), 0.48, 0.0, 0.26, 4, 0.13, PI / 4.0)
	# A light house in black and white.
	var at := Vector3(LAMP.x, TOP, LAMP.z)
	for i in 4:
		_prism(tool, at + Vector3(0, i * 0.22, 0), 0.26 - i * 0.03, 0.23 - i * 0.03, 0.22, 8, 0.08 if i % 2 else 1.0)
	_prism(tool, at + Vector3(0, 0.88, 0), 0.2, 0.2, 0.04, 8, 1.0)
	_prism(tool, at + Vector3(0, 0.92, 0), 0.1, 0.1, 0.18, 8, 0.7)
	_prism(tool, at + Vector3(0, 1.1, 0), 0.19, 0.0, 0.2, 8, 0.12)


static func _boat(tool: SurfaceTool) -> void:
	var rim := [Vector3(0, 0.16, 0.46), Vector3(0.17, 0.14, 0.05), Vector3(0.13, 0.14, -0.34), Vector3(-0.13, 0.14, -0.34), Vector3(-0.17, 0.14, 0.05)]
	for i in 5:
		var k := (i + 1) % 5
		_face(tool, [rim[i], rim[k], rim[k] * Vector3(0.6, -0.4, 0.8), rim[i] * Vector3(0.6, -0.4, 0.8)], 0.55)
	rim.reverse()
	_face(tool, rim, 0.75)
	for sail: Array in [[Vector3(0, 0.22, 0.02), Vector3(0, 1.0, -0.02), Vector3(0.05, 0.22, -0.42)], [Vector3(0, 0.22, 0.06), Vector3(0, 0.86, 0.0), Vector3(-0.03, 0.22, 0.4)]]:
		_face(tool, sail, 1.0)
		sail.reverse()
		_face(tool, sail, 1.0)


## A short bow of light on the water.
static func _wave(tool: SurfaceTool) -> void:
	for i in 4:
		var a := (i - 2) * 0.13
		var b := (i - 1) * 0.13
		var bow := func(x: float) -> float: return x * x * 1.1
		var thick := func(x: float) -> float: return 0.045 * (1.0 - absf(x) * 3.4)
		_face(tool, [Vector3(a, 0, bow.call(a) - thick.call(a)), Vector3(b, 0, bow.call(b) - thick.call(b)), Vector3(b, 0, bow.call(b) + thick.call(b)), Vector3(a, 0, bow.call(a) + thick.call(a))], 0.85)


## A flat ring that marks a place, in one tone: the paint decides.
static func _ring(tool: SurfaceTool) -> void:
	for i in 6:
		var a := Vector3(cos(PI / 6.0 + TAU * i / 6.0), 0, sin(PI / 6.0 + TAU * i / 6.0))
		var b := Vector3(cos(PI / 6.0 + TAU * (i + 1) / 6.0), 0, sin(PI / 6.0 + TAU * (i + 1) / 6.0))
		_face(tool, [a * 0.92, b * 0.92, b * 0.74, a * 0.74], 1.0)
		_face(tool, [a * 0.74, b * 0.74, b * 0.92, a * 0.92], 1.0)
