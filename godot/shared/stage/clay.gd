extends RefCounted
## Joins simple shapes, each in its own colour, into one mesh: a figure of twenty
## parts then costs one draw call.

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _inks := PackedColorArray()
var _order := PackedInt32Array()


func add(mesh: Mesh, at: Transform3D, color: Color) -> void:
	var parts := mesh.surface_get_arrays(0)
	var first := _points.size()
	var turn := at.basis.inverse().transposed()
	for point: Vector3 in parts[Mesh.ARRAY_VERTEX]:
		_points.append(at * point)
		_inks.append(color)
	for normal: Vector3 in parts[Mesh.ARRAY_NORMAL]:
		_normals.append((turn * normal).normalized())
	for i: int in parts[Mesh.ARRAY_INDEX]:
		_order.append(first + i)


func ball(at: Vector3, half: Vector3, color: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 20 if half.x > 0.1 else 10 if half.x > 0.04 else 7
	mesh.rings = 10 if half.x > 0.1 else 5 if half.x > 0.04 else 3
	add(mesh, Transform3D(Basis.from_scale(half), at), color)


func pill(from: Vector3, to: Vector3, r: float, color: Color) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = r
	mesh.height = from.distance_to(to) + r * 2.0
	mesh.radial_segments = 12 if r > 0.03 else 6
	mesh.rings = 3 if r > 0.03 else 1
	add(mesh, Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) / 2.0), color)


func disc(at: Vector3, r: float, high: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r * 0.95
	mesh.bottom_radius = r
	mesh.height = high
	mesh.radial_segments = 24
	mesh.rings = 0
	add(mesh, Transform3D(Basis.IDENTITY, at), color)


func box(at: Vector3, size: Vector3, r: float, color: Color) -> void:
	add(rounded(size, r), Transform3D(Basis.IDENTITY, at), color)


## A dark eye with a glint, `out` is the way it looks.
func eye(at: Vector3, half: Vector3, out := Vector3.BACK) -> void:
	ball(at, half, Color(0.02, 0.02, 0.02))
	ball(at + out * minf(half.x, half.z) * 0.75 + Vector3(-half.x * 0.3, half.y * 0.4, 0), half * 0.36, Color.WHITE)


## A ring lying flat.
func hoop(at: Vector3, r: float, thick: float, color: Color) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = r - thick
	mesh.outer_radius = r + thick
	mesh.rings = 24 if r > 0.13 else 14
	mesh.ring_segments = 6
	add(mesh, Transform3D(Basis.from_scale(Vector3(1, 0.7, 1)), at), color)


## A flat shape, seen from above as `shape`, from `low` to `high`.
func slab(shape: PackedVector2Array, low: float, high: float, color: Color) -> void:
	var faces := Geometry2D.triangulate_polygon(shape)
	var first := _points.size()
	for point in shape:
		_points.append(Vector3(point.x, high, point.y))
		_normals.append(Vector3.UP)
		_inks.append(color)
	for i in range(0, faces.size(), 3):
		var a := shape[faces[i]]
		var turn := (shape[faces[i + 1]] - a).cross(shape[faces[i + 2]] - a) > 0.0
		_order.append_array([first + faces[i], first + faces[i + 1], first + faces[i + 2]] if turn else [first + faces[i], first + faces[i + 2], first + faces[i + 1]])
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var out := (b - a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((a + b) / 2.0 + out * 0.001, shape):
			out = -out
		first = _points.size()
		for point: Vector3 in [Vector3(a.x, high, a.y), Vector3(b.x, high, b.y), Vector3(b.x, low, b.y), Vector3(a.x, low, a.y)]:
			_points.append(point)
			_normals.append(Vector3(out.x, 0, out.y))
			_inks.append(color)
		var right := (b - a).cross(out) < 0.0
		_order.append_array([first, first + 1, first + 2, first, first + 2, first + 3] if right else [first, first + 2, first + 1, first, first + 3, first + 2])


## A cut stone: eight flat faces.
func jewel(at: Vector3, half: Vector3, color: Color) -> void:
	for up: float in [1.0, -1.0]:
		for i in 4:
			var a := Vector3(cos(i * PI / 2.0), 0, sin(i * PI / 2.0)) * half
			var b := Vector3(cos((i + 1) * PI / 2.0), 0, sin((i + 1) * PI / 2.0)) * half
			var tip := Vector3(0, half.y * up, 0)
			var out := (b - a).cross(tip - a).normalized()
			out *= signf(out.dot(a + b + tip))
			var first := _points.size()
			for point: Vector3 in [a, b, tip]:
				_points.append(at + point)
				_normals.append(out)
				_inks.append(color)
			_order.append_array([first, first + 1, first + 2] if up > 0.0 else [first, first + 2, first + 1])


func mesh() -> ArrayMesh:
	return _made(_points, _normals, _inks, _order)


## A box with soft edges, in 108 triangles. Edges too small to see stay sharp: 12.
static func rounded(size: Vector3, r: float) -> ArrayMesh:
	var box := BoxMesh.new()
	if r <= 0.02:
		box.size = size
		var plain := box.get_mesh_arrays()
		var white := PackedColorArray()
		white.resize(plain[Mesh.ARRAY_VERTEX].size())
		white.fill(Color.WHITE)
		return _made(plain[Mesh.ARRAY_VERTEX], plain[Mesh.ARRAY_NORMAL], white, plain[Mesh.ARRAY_INDEX])
	box.size = Vector3.ONE * 2.0
	box.subdivide_width = 2
	box.subdivide_height = 2
	box.subdivide_depth = 2
	var parts := box.get_mesh_arrays()
	var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = parts[Mesh.ARRAY_NORMAL]
	var inks := PackedColorArray()
	var core := size / 2.0 - Vector3.ONE * r
	for i in points.size():
		var middle := Vector3()
		var out := Vector3()
		for k in 3:
			middle[k] = signf(points[i][k]) * core[k]
			out[k] = signf(points[i][k]) if absf(points[i][k]) > 0.9 else 0.0
		normals[i] = out.normalized()
		points[i] = middle + normals[i] * r
		inks.append(Color.WHITE)
	return _made(points, normals, inks, parts[Mesh.ARRAY_INDEX])


static func _made(points: PackedVector3Array, normals: PackedVector3Array, inks: PackedColorArray, order: PackedInt32Array) -> ArrayMesh:
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_NORMAL] = normals
	parts[Mesh.ARRAY_COLOR] = inks
	parts[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return made
