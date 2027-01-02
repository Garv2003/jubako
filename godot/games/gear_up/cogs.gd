extends RefCounted
## Cogs of brushed metal, each made once as a few flat meshes. One module is one
## unit, so they are drawn with the size of a module as scale.

const Works := preload("res://games/gear_up/works.gd")
const Shapes := preload("res://shared/shapes.gd")

static var _edges: Array[ArrayMesh] = []
static var _bodies: Array[ArrayMesh] = []
static var _lights: Array[ArrayMesh] = []
static var _bell: ArrayMesh
static var _clapper: ArrayMesh
static var _arrow: ArrayMesh


static func prepare() -> void:
	if not _edges.is_empty():
		return
	for size in 3:
		_edges.append(_edge(size))
		_bodies.append(_body(size))
		_lights.append(_light(size))
	_make_signs()


static func shadow(canvas: CanvasItem, size: int, at: Vector2, turn: float, unit: float, deep := 1.0) -> void:
	canvas.draw_mesh(_edges[size], null, Transform2D(turn, Vector2(unit, unit), 0.0, at + Vector2(0.35, 0.8) * unit * deep), Color(0, 0, 0, 0.55))


## The cog without its axle. `rim` is the colour of its outline.
static func draw(canvas: CanvasItem, size: int, at: Vector2, turn: float, unit: float, ink := Color.WHITE, rim := Color.BLACK) -> void:
	var place := Transform2D(turn, Vector2(unit, unit), 0.0, at)
	if rim != Color.BLACK:
		canvas.draw_mesh(_edges[size], null, place.scaled_local(Vector2.ONE * (1.0 + 0.3 / Works.RADIUS[size])), rim)
	canvas.draw_mesh(_bodies[size], null, place, ink)
	# The shine stays where the lamp is while the cog turns.
	canvas.draw_mesh(_lights[size], null, Transform2D(0.0, Vector2(unit, unit), 0.0, at))


static func axle(canvas: CanvasItem, at: Vector2, unit: float) -> void:
	Shapes.disc(canvas, at, unit * 1.75, Color(0.08, 0.08, 0.08))
	Shapes.sphere(canvas, at, unit * 1.35, Color(0.85, 0.85, 0.85))


## An arrow over the top and down one side, clockwise for 1. `r` is its radius.
static func arrow(canvas: CanvasItem, at: Vector2, r: float, way: int, ink: Color) -> void:
	canvas.draw_mesh(_arrow, null, Transform2D(Vector2(r * way, 0), Vector2(0, r), at), ink)


## A bell that hangs from `at` and is 9 modules high.
static func bell(canvas: CanvasItem, at: Vector2, swing: float, unit: float, ink: Color) -> void:
	var place := Transform2D(swing, Vector2(unit, unit), 0.0, at)
	canvas.draw_mesh(_clapper, null, place.translated_local(Vector2(-swing * 3.0, 0)), ink)
	canvas.draw_mesh(_bell, null, place, ink)


static func _make_signs() -> void:
	var sheet := Sheet.new()
	sheet.disc(Vector2(0, 8.7), 1.25, _grey(0.7))
	_clapper = sheet.mesh()
	sheet = Sheet.new()
	sheet.disc(Vector2(0, 0.3), 1.0, Color.WHITE)
	var right: Array[Vector2] = [Vector2(0.9, 0.5), Vector2(2.2, 1.2), Vector2(2.9, 2.6), Vector2(3.1, 4.4), Vector2(3.5, 6.0), Vector2(4.0, 6.8)]
	sheet.wall(right, Color.WHITE)
	sheet.wall([Vector2(4.0, 6.8), Vector2(4.25, 7.15)], _grey(0.6))
	sheet.wall([Vector2(4.25, 7.15), Vector2(4.7, 7.6), Vector2(4.7, 8.2)], Color.WHITE)
	_bell = sheet.mesh()
	# Round a circle of radius 1, with a head where it ends.
	sheet = Sheet.new()
	var start := -PI / 2.0 - 2.1
	var end := -PI / 2.0 + 1.75
	for i in 36:
		var a := Vector2.from_angle(lerpf(start, end, i / 36.0))
		var b := Vector2.from_angle(lerpf(start, end, (i + 1) / 36.0))
		for part: Array in [[0.895, 0.915, 0.0, 1.0], [0.915, 1.085, 1.0, 1.0], [1.085, 1.105, 1.0, 0.0]]:
			sheet.four(a * part[0], b * part[0], b * part[1], a * part[1], Color(1, 1, 1, part[2]), Color(1, 1, 1, part[3]))
	var way := Vector2.from_angle(end)
	sheet.points.append_array([way * 0.74, way * 1.26, Vector2.from_angle(end + 0.36)])
	sheet.inks.append_array([Color.WHITE, Color.WHITE, Color.WHITE])
	_arrow = sheet.mesh()


## Round the cog once: [angle, radius] for every corner of every tooth.
static func _corners(size: int) -> Array:
	var teeth: int = Works.TEETH[size]
	var r: float = Works.RADIUS[size]
	var found := []
	for i in teeth:
		for part: Array in [[-0.5, -1.2], [-0.3, -1.15], [-0.235, 0.0], [-0.2, 0.55], [-0.13, 0.85], [0.13, 0.85], [0.2, 0.55], [0.235, 0.0], [0.3, -1.15]]:
			found.append([(i + part[0]) * TAU / teeth, r + part[1]])
	return found


static func _ring(corners: Array, grow: float) -> PackedVector2Array:
	var flat := PackedVector2Array()
	for corner: Array in corners:
		flat.append(Vector2.from_angle(corner[0]) * corner[1])
	if grow == 0.0:
		return flat
	var grown := PackedVector2Array()
	for i in flat.size():
		var out := (flat[(i + 1) % flat.size()] - flat[i - 1]).normalized().orthogonal()
		if out.dot(flat[i]) < 0.0:
			out = -out
		grown.append(flat[i] + out * grow)
	return grown


static func _circle(corners: Array, r: float) -> PackedVector2Array:
	var found := PackedVector2Array()
	for corner: Array in corners:
		found.append(Vector2.from_angle(corner[0]) * r)
	return found


## Triangles between closed lines, each of one shade that runs into the next.
class Sheet:
	var points := PackedVector2Array()
	var inks := PackedColorArray()

	func band(outer: PackedVector2Array, inner: PackedVector2Array, out_ink: Color, in_ink: Color) -> void:
		for i in outer.size():
			var j := (i + 1) % outer.size()
			points.append_array([outer[i], outer[j], inner[i], inner[i], outer[j], inner[j]])
			inks.append_array([out_ink, out_ink, in_ink, in_ink, out_ink, in_ink])

	func fill(line: PackedVector2Array, edge: Color, middle: Color, at := Vector2.ZERO) -> void:
		for i in line.size():
			points.append_array([line[i], line[(i + 1) % line.size()], at])
			inks.append_array([edge, edge, middle])

	func four(a: Vector2, b: Vector2, c: Vector2, d: Vector2, near: Color, far: Color) -> void:
		points.append_array([a, b, c, a, c, d])
		inks.append_array([near, near, far, near, far, far])

	## A line down the right side, and the same on the left, filled between.
	func wall(right: Array, ink: Color) -> void:
		for i in right.size() - 1:
			var a: Vector2 = right[i]
			var b: Vector2 = right[i + 1]
			four(Vector2(-a.x, a.y), a, b, Vector2(-b.x, b.y), ink, ink)
			for side: float in [-1.0, 1.0]:  # soft edges
				var flip := Vector2(side, 1)
				var soft := Vector2(0.16, 0)
				points.append_array([a * flip, b * flip, (b + soft) * flip, a * flip, (b + soft) * flip, (a + soft) * flip])
				var clear := Color(ink, 0.0)
				inks.append_array([ink, ink, clear, ink, clear, clear])

	func disc(at: Vector2, r: float, ink: Color) -> void:
		var line := PackedVector2Array()
		var soft := PackedVector2Array()
		for i in 24:
			line.append(at + Vector2.from_angle(i * TAU / 24) * r)
			soft.append(at + Vector2.from_angle(i * TAU / 24) * (r + 0.14))
		fill(line, ink, ink, at)
		band(soft, line, Color(ink, 0.0), ink)

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_COLOR] = inks
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
		return made


static func _grey(tone: float) -> Color:
	return Color(tone, tone, tone)


static func _edge(size: int) -> ArrayMesh:
	var corners := _corners(size)
	var sheet := Sheet.new()
	var line := _ring(corners, 0.26)
	sheet.fill(line, Color.WHITE, Color.WHITE)
	sheet.band(_ring(corners, 0.42), line, Color(1, 1, 1, 0), Color.WHITE)
	return sheet.mesh()


static func _body(size: int) -> ArrayMesh:
	var corners := _corners(size)
	var r: float = Works.RADIUS[size]
	var sheet := Sheet.new()
	# Its black outline is part of it.
	var out := _ring(corners, 0.26)
	sheet.band(_ring(corners, 0.42), out, Color(0, 0, 0, 0), Color.BLACK)
	sheet.fill(out, Color.BLACK, Color.BLACK)
	var line := _ring(corners, 0.0)
	var face := _ring(corners, -0.24)
	var rim := _circle(corners, r - 2.3)
	sheet.band(_ring(corners, 0.1), line, Color(1, 1, 1, 0), _grey(0.95))
	sheet.band(line, face, _grey(0.95), _grey(0.76))  # a worn, bright edge
	sheet.band(face, rim, _grey(0.76), _grey(0.82))
	if size == 0:
		sheet.fill(rim, _grey(0.82), _grey(0.7))
		for i in 3:
			sheet.disc(Vector2.from_angle(i * TAU / 3) * 2.45, 0.5, _grey(0.16))
		return sheet.mesh()
	# A turned groove, a thinner web with holes, and a hub.
	var low := _circle(corners, r - 2.75)
	var hub := _circle(corners, 3.3)
	sheet.band(rim, low, _grey(0.3), _grey(0.5))
	sheet.band(low, hub, _grey(0.5), _grey(0.62))
	sheet.fill(hub, _grey(0.9), _grey(0.78))
	var holes: int = [0, 5, 6][size]
	var middle := (r - 2.75 + 3.3) / 2.0
	var big: float = [0.0, 1.12, 2.15][size]
	for i in holes:
		var place := Vector2.from_angle((i + 0.5) * TAU / holes) * middle
		sheet.disc(place, big + 0.28, _grey(0.78))
		sheet.disc(place, big, _grey(0.07))
	return sheet.mesh()


static func _light(size: int) -> ArrayMesh:
	var sheet := Sheet.new()
	var r: float = Works.RADIUS[size] - 0.9
	var parts := 64
	for i in parts:
		var inks: Array[Color] = []
		for j: int in [i, i + 1]:
			var wave := cos(2.0 * (j * TAU / parts + 0.9))
			inks.append(Color(1, 1, 1, 0.34 * wave * wave) if wave > 0.0 else Color(0, 0, 0, 0.34 * wave * wave))
		var one := Vector2.from_angle(i * TAU / parts)
		var two := Vector2.from_angle((i + 1) * TAU / parts)
		sheet.points.append_array([one * r, two * r, one * 1.6, one * 1.6, two * r, two * 1.6])
		sheet.inks.append_array([inks[0], inks[1], inks[0], inks[0], inks[1], inks[1]])
	return sheet.mesh()
