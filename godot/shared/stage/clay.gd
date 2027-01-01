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
	mesh.radial_segments = 20 if half.x > 0.1 else 10
	mesh.rings = 10 if half.x > 0.1 else 5
	add(mesh, Transform3D(Basis.from_scale(half), at), color)


func pill(from: Vector3, to: Vector3, r: float, color: Color) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = r
	mesh.height = from.distance_to(to) + r * 2.0
	mesh.radial_segments = 12
	mesh.rings = 3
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


func mesh() -> ArrayMesh:
	return _made(_points, _normals, _inks, _order)


## A box with soft edges, in 108 triangles.
static func rounded(size: Vector3, r: float) -> ArrayMesh:
	var box := BoxMesh.new()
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
