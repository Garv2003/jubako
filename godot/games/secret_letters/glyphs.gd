extends RefCounted
## Twenty-four drawn shapes that differ in outline, one for each letter of a
## secret saying. Made for black ground: holes are black.

const Shapes := preload("res://shared/shapes.gd")
const Signs := preload("res://shared/signs.gd")

const COUNT := 24
const PLUS := [Vector2(-0.3, -0.95), Vector2(0.3, -0.95), Vector2(0.3, -0.3), Vector2(0.95, -0.3), Vector2(0.95, 0.3), Vector2(0.3, 0.3), Vector2(0.3, 0.95), Vector2(-0.3, 0.95), Vector2(-0.3, 0.3), Vector2(-0.95, 0.3), Vector2(-0.95, -0.3), Vector2(-0.3, -0.3)]
const ARROW := [Vector2(0, -0.98), Vector2(0.85, -0.05), Vector2(0.32, -0.05), Vector2(0.32, 0.95), Vector2(-0.32, 0.95), Vector2(-0.32, -0.05), Vector2(-0.85, -0.05)]
const BOLT := [Vector2(0.3, -1), Vector2(-0.7, 0.18), Vector2(-0.08, 0.18), Vector2(-0.3, 1), Vector2(0.7, -0.25), Vector2(0.08, -0.25)]
const HOUSE := [Vector2(0, -0.98), Vector2(1, -0.05), Vector2(0.72, -0.05), Vector2(0.72, 0.9), Vector2(-0.72, 0.9), Vector2(-0.72, -0.05), Vector2(-1, -0.05)]
const FLAG := [Vector2(-0.62, -0.95), Vector2(0.9, -0.42), Vector2(-0.38, 0.12), Vector2(-0.38, 0.98), Vector2(-0.62, 0.98)]

static var _paths := {}


static func draw(canvas: CanvasItem, sign: int, at: Vector2, size: float, color: Color) -> void:
	match sign:
		0:
			Shapes.disc(canvas, at, size * 0.92, color)
		1:
			Shapes.ring(canvas, at, size * 0.95, 0.35, color)
		2:
			_fill(canvas, [Vector2(0, -0.92), Vector2(0.98, 0.8), Vector2(-0.98, 0.8)], at, size, color)
		3:
			Shapes.tile(canvas, at, size * 1.75, 0.08, color)
			Shapes.tile(canvas, at, size * 0.95, 0.08, Color.BLACK)
		4:
			_fill(canvas, [Vector2(0, -1), Vector2(0.72, 0), Vector2(0, 1), Vector2(-0.72, 0)], at, size, color)
		5:
			_fill(canvas, PLUS, at, size, color)
		6:
			Signs.draw(canvas, 2, at, size, color)
		7:
			_fill(canvas, _star(), at, size, color)
		8:
			Signs.draw(canvas, 4, at, size * 1.05, color)
		9:
			_fill(canvas, _moon(), at, size, color)
		10:
			_fill(canvas, _drop(), at, size, color)
		11:
			_fill(canvas, ARROW, at, size, color)
		12:
			Signs.draw(canvas, 5, at, size, color)
		13:
			for spot: Vector2 in [Vector2(0, -0.55), Vector2(-0.58, 0.45), Vector2(0.58, 0.45)]:
				Shapes.disc(canvas, at + spot * size, size * 0.4, color)
		14:
			for low: float in [-0.42, 0.42]:
				var line := PackedVector2Array()
				for i in 13:
					line.append(at + Vector2(-0.95 + i * 1.9 / 12.0, low + sin(i / 12.0 * TAU) * 0.24) * size)
				canvas.draw_polyline(line, color, size * 0.32, true)
		15:
			_fill(canvas, BOLT, at, size, color)
		16:
			_fill(canvas, HOUSE, at, size, color)
			canvas.draw_rect(Rect2(at + Vector2(-0.2, 0.3) * size, Vector2(0.4, 0.62) * size), Color.BLACK)
		17:
			_fill(canvas, [Vector2(-0.78, -0.92), Vector2(0.78, -0.92), Vector2(0.1, 0), Vector2(0.78, 0.92), Vector2(-0.78, 0.92), Vector2(-0.1, 0)], at, size, color)
		18:
			_fill(canvas, _bowl(), at, size, color)
		19:
			for by: float in [-0.38, 0.38]:
				canvas.draw_line(at + Vector2(by, -0.95) * size, at + Vector2(by, 0.95) * size, color, size * 0.27)
				canvas.draw_line(at + Vector2(-0.95, by) * size, at + Vector2(0.95, by) * size, color, size * 0.27)
		20:
			for i in 5:
				Shapes.disc(canvas, at + Vector2.from_angle(-PI / 2.0 + i * TAU / 5.0) * size * 0.58, size * 0.4, color)
			Shapes.disc(canvas, at, size * 0.32, Color.BLACK)
		21:
			_fill(canvas, _fish(), at, size, color)
			Shapes.disc(canvas, at + Vector2(0.5, -0.1) * size, size * 0.12, Color.BLACK)
		22:
			_fill(canvas, FLAG, at, size, color)
		23:
			Shapes.ring(canvas, at + Vector2(0.5, -0.05) * size, size * 0.48, 0.4, color)
			canvas.draw_rect(Rect2(at + Vector2(-0.9, -0.75) * size, Vector2(1.4, 1.5) * size), color)


static func _fill(canvas: CanvasItem, path: Array, at: Vector2, size: float, color: Color) -> void:
	var points := PackedVector2Array()
	for point: Vector2 in path:
		points.append(at + point * size)
	canvas.draw_colored_polygon(points, color)
	points.append(points[0])
	canvas.draw_polyline(points, color, 1.5, true)


static func _star() -> Array:
	if not _paths.has(7):
		_paths[7] = range(10).map(func(i: int) -> Vector2:
			return Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (1.02 if i % 2 == 0 else 0.44))
	return _paths[7]


static func _moon() -> Array:
	if not _paths.has(9):
		var path := []
		for i in 15:
			path.append(Vector2(-0.05, 0) + Vector2.from_angle(deg_to_rad(-58.0 - i * 244.0 / 14.0)) * 0.95)
		for i in 11:
			path.append(Vector2(0.42, 0) + Vector2.from_angle(deg_to_rad(92.0 + i * 176.0 / 10.0)) * 0.78)
		_paths[9] = path
	return _paths[9]


static func _drop() -> Array:
	if not _paths.has(10):
		var path := [Vector2(0, -1)]
		for i in 13:
			path.append(Vector2(0, 0.33) + Vector2.from_angle(deg_to_rad(-25.0 + i * 230.0 / 12.0)) * 0.64)
		_paths[10] = path
	return _paths[10]


static func _bowl() -> Array:
	if not _paths.has(18):
		_paths[18] = range(13).map(func(i: int) -> Vector2:
			return Vector2(0, -0.45) + Vector2.from_angle(PI * i / 12.0) * Vector2(0.98, 1.2))
	return _paths[18]


static func _fish() -> Array:
	if not _paths.has(21):
		var path := [Vector2(-0.98, -0.6), Vector2(-0.45, -0.18)]
		for i in 13:
			path.append(Vector2(0.25, 0) + Vector2.from_angle(deg_to_rad(-160.0 + i * 320.0 / 12.0)) * Vector2(0.74, 0.55))
		path.append_array([Vector2(-0.45, 0.18), Vector2(-0.98, 0.6)])
		_paths[21] = path
	return _paths[21]
