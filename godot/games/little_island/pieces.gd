extends RefCounted
## The small models of Little Island. Each is one mesh with its greys painted
## into it, so a tile costs a single draw call. A hexagon has a radius of 1.

const TOP := 0.24  # height of the land

static var _made := {}


static func paint() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return material


## Names: land, field, mill, sails, wood, house, harbour, mark.
static func mesh(what: String) -> ArrayMesh:
	if not _made.has(what):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		match what:
			"land":
				_prism(tool, Vector3(0, -0.3, 0), 0.97, 0.9, 0.3 + TOP, 6, 0.3, PI / 6.0)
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
			"mark":
				_ring(tool)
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


## A house with a pointed roof, a door and windows.
static func _cottage(tool: SurfaceTool, at: Vector3, size: Vector3, turn: float) -> void:
	_box(tool, at, size, 1.0, turn)
	var x := Vector3(size.x / 2.0 + 0.05, 0, 0).rotated(Vector3.UP, turn)
	var z := Vector3(0, 0, size.z / 2.0 + 0.05).rotated(Vector3.UP, turn)
	var y := Vector3(0, size.y - 0.02, 0)
	var ridge := Vector3(0, size.y + size.x * 0.55, 0)
	_face(tool, [at - x - z + y, at - z + ridge, at + z + ridge, at - x + z + y], 0.42)
	_face(tool, [at + x + z + y, at + z + ridge, at - z + ridge, at + x - z + y], 0.42)
	_face(tool, [at - x + z + y, at + z + ridge, at + x + z + y], 1.0)
	_face(tool, [at + x - z + y, at - z + ridge, at - x - z + y], 1.0)
	var front := at + Vector3(0, 0, size.z / 2.0 + 0.012).rotated(Vector3.UP, turn)
	_box(tool, front, Vector3(size.x * 0.24, size.y * 0.62, 0.02), 0.05, turn)
	for side: float in [-1.0, 1.0]:
		var wall := at + Vector3(side * (size.x / 2.0 + 0.012), size.y * 0.35, 0).rotated(Vector3.UP, turn)
		_box(tool, wall, Vector3(0.02, size.y * 0.35, size.z * 0.3), 0.05, turn)


static func _house(tool: SurfaceTool) -> void:
	_cottage(tool, Vector3(-0.32, TOP, -0.12), Vector3(0.46, 0.4, 0.58), 0.3)
	_cottage(tool, Vector3(0.36, TOP, 0.2), Vector3(0.38, 0.3, 0.46), -0.7)
	_box(tool, Vector3(-0.22, TOP + 0.5, -0.24), Vector3(0.09, 0.24, 0.09), 0.7)


static func _field(tool: SurfaceTool) -> void:
	_prism(tool, Vector3(0, TOP, 0), 0.84, 0.82, 0.03, 6, 0.2, PI / 6.0)
	for i in 5:
		var z := (i - 2) * 0.27
		var wide := minf(1.32, (0.88 - absf(z)) * 3.2)
		_box(tool, Vector3(0, TOP + 0.03, z), Vector3(wide, 0.09, 0.13), 0.92 if i % 2 == 0 else 0.72)


static func _wood(tool: SurfaceTool) -> void:
	for tree: Array in [[Vector3(-0.38, 0, -0.3), 1.0], [Vector3(0.3, 0, -0.38), 1.2], [Vector3(0.48, 0, 0.22), 0.85], [Vector3(-0.08, 0, 0.12), 1.25], [Vector3(-0.5, 0, 0.32), 0.9], [Vector3(0.16, 0, 0.55), 0.8]]:
		var at: Vector3 = tree[0] + Vector3(0, TOP, 0)
		var size: float = tree[1]
		_prism(tool, at, 0.05, 0.05, 0.14, 4, 0.3)
		_prism(tool, at + Vector3(0, 0.1, 0), 0.27 * size, 0.0, 0.42 * size, 7, 0.55)
		_prism(tool, at + Vector3(0, 0.1 + 0.24 * size, 0), 0.2 * size, 0.0, 0.38 * size, 7, 0.72)


static func _mill(tool: SurfaceTool) -> void:
	_prism(tool, Vector3(0, TOP, 0), 0.62, 0.58, 0.05, 8, 0.6)
	_prism(tool, Vector3(0, TOP + 0.05, 0), 0.36, 0.24, 0.85, 8, 1.0, PI / 8.0)
	_prism(tool, Vector3(0, TOP + 0.9, 0), 0.29, 0.0, 0.26, 8, 0.4, PI / 8.0)
	_box(tool, Vector3(0, TOP + 0.05, 0.345), Vector3(0.16, 0.26, 0.03), 0.05)


## Turns round its own middle.
static func _sails(tool: SurfaceTool) -> void:
	for i in 4:
		var turn := Basis(Vector3.BACK, TAU * i / 4.0 + 0.3)
		var mast := [Vector3(-0.025, 0, 0), Vector3(-0.025, 0.72, 0), Vector3(0.025, 0.72, 0), Vector3(0.025, 0, 0)]
		var sail := [Vector3(0.025, 0.16, 0.01), Vector3(0.025, 0.7, 0.01), Vector3(0.21, 0.7, 0.01), Vector3(0.21, 0.16, 0.01)]
		for part: Array in [[mast, 0.6], [sail, 1.0]]:
			var points: Array = part[0].map(func(point: Vector3) -> Vector3: return turn * point)
			_face(tool, points, part[1])
			points.reverse()
			_face(tool, points, part[1])


static func _harbour(tool: SurfaceTool) -> void:
	# The jetty points to the front; the tile is turned towards the sea.
	for i in 5:
		_box(tool, Vector3(0, TOP - 0.02, 0.2 + i * 0.24), Vector3(0.42, 0.07, 0.18), 0.78)
	for z: float in [0.72, 1.24]:
		for x: float in [-0.22, 0.22]:
			_box(tool, Vector3(x, -0.25, z), Vector3(0.08, 0.72, 0.08), 0.5)
	_box(tool, Vector3(-0.42, TOP, -0.2), Vector3(0.4, 0.34, 0.5), 1.0)
	_prism(tool, Vector3(-0.42, TOP + 0.34, -0.2), 0.42, 0.0, 0.24, 4, 0.42, PI / 4.0)
	# A small light house.
	_prism(tool, Vector3(0.45, TOP, -0.22), 0.2, 0.14, 0.62, 8, 1.0)
	_prism(tool, Vector3(0.45, TOP + 0.3, -0.22), 0.178, 0.165, 0.14, 8, 0.3)
	_prism(tool, Vector3(0.45, TOP + 0.62, -0.22), 0.19, 0.0, 0.2, 8, 0.42)


## A flat ring that marks a place, in one tone: the paint decides.
static func _ring(tool: SurfaceTool) -> void:
	for i in 6:
		var a := Vector3(cos(PI / 6.0 + TAU * i / 6.0), 0, sin(PI / 6.0 + TAU * i / 6.0))
		var b := Vector3(cos(PI / 6.0 + TAU * (i + 1) / 6.0), 0, sin(PI / 6.0 + TAU * (i + 1) / 6.0))
		_face(tool, [a * 0.9, b * 0.9, b * 0.72, a * 0.72], 1.0)
		_face(tool, [a * 0.72, b * 0.72, b * 0.9, a * 0.9], 1.0)
