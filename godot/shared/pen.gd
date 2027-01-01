extends RefCounted
## Takes the same drawing calls as a canvas and makes one mesh of them, with soft
## edges. Something drawn again and again then costs a single call.

const SOFT := 0.5  # half the width of a soft edge

var _points := PackedVector2Array()
var _inks := PackedColorArray()
var _order := PackedInt32Array()


func mesh() -> ArrayMesh:
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = _points
	parts[Mesh.ARRAY_COLOR] = _inks
	parts[Mesh.ARRAY_INDEX] = _order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return made


func draw_triangles(order: PackedInt32Array, points: PackedVector2Array, color: Color) -> void:
	var first := _points.size()
	_points.append_array(points)
	for i in points.size():
		_inks.append(color)
	for i in order:
		_order.append(first + i)


func draw_colored_polygon(points: PackedVector2Array, color: Color) -> void:
	draw_triangles(Geometry2D.triangulate_polygon(points), points, color)


func draw_line(from: Vector2, to: Vector2, color: Color, width := 1.0, _smooth := true) -> void:
	draw_polyline(PackedVector2Array([from, to]), color, width)


## Four rows of points along the line: clear, full, full, clear.
func draw_polyline(points: PackedVector2Array, color: Color, width := 1.0, _smooth := true) -> void:
	var n := points.size()
	var closed := n > 2 and points[0].is_equal_approx(points[-1])
	var full := maxf(0.0, width / 2.0 - SOFT)
	var clear := width / 2.0 + SOFT
	var none := Color(color, 0.0)
	var first := _points.size()
	for i in n:
		var before := points[i - 1] if i > 0 else points[n - 2] if closed else points[i]
		var after := points[i + 1] if i < n - 1 else points[1] if closed else points[i]
		var a := (points[i] - before).normalized()
		var b := (after - points[i]).normalized()
		if a == Vector2.ZERO:
			a = b
		if b == Vector2.ZERO:
			b = a
		var out := (a + b).normalized().orthogonal()
		if out == Vector2.ZERO:
			out = a.orthogonal()
		# Corners reach out further, sharp ones only a little.
		out /= maxf(0.6, out.dot(a.orthogonal()))
		for far: float in [-clear, -full, full, clear]:
			_points.append(points[i] + out * far)
		_inks.append_array([none, color, color, none])
	for i in n - 1:
		var at := first + i * 4
		for k in 3:
			_order.append_array([at + k, at + k + 1, at + k + 4, at + k + 1, at + k + 5, at + k + 4])


func draw_circle(at: Vector2, r: float, color: Color, _filled := true, _width := -1.0, _smooth := true) -> void:
	var many := clampi(int(r * 1.5), 10, 32)
	var first := _points.size()
	_points.append(at)
	_inks.append(color)
	for i in many:
		var way := Vector2.from_angle(TAU * i / many)
		_points.append(at + way * maxf(0.0, r - SOFT))
		_points.append(at + way * (r + SOFT))
		_inks.append_array([color, Color(color, 0.0)])
	for i in many:
		var a := first + 1 + i * 2
		var b := first + 1 + (i + 1) % many * 2
		_order.append_array([first, a, b, a, a + 1, b, a + 1, b + 1, b])


func draw_arc(at: Vector2, r: float, from: float, to: float, many: int, color: Color, width := 1.0, _smooth := true) -> void:
	var points := PackedVector2Array()
	for i in many:
		points.append(at + Vector2.from_angle(lerpf(from, to, float(i) / (many - 1))) * r)
	draw_polyline(points, color, width)
