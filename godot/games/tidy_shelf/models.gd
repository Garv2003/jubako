extends RefCounted
## Things in three dimensions, each made of turned, cut and bent parts. They stand
## on y = 0, are at most 2 high, and are seen from +z. Used by make_things.gd here
## and by the one in merge_orders to take pictures.

const Clay := preload("res://shared/stage/clay.gd")

var _root := Node3D.new()
var _spot := Transform3D.IDENTITY  # where parts are added

static var _paints := {}


func thing(name: String) -> Node3D:
	_root = Node3D.new()
	_spot = Transform3D.IDENTITY
	call(name)
	_fit(name)
	return _root


## In the middle from left to right, and not wider than its picture.
func _fit(_name: String, wide := 2.04) -> void:
	var box := AABB()
	for node in _root.get_children():
		var part: AABB = node.transform * node.mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	var size := minf(1.0, wide / box.size.x)
	for node in _root.get_children():
		node.transform = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(-box.get_center().x * size, 0, 0)) * node.transform
	_root.set_meta("half", box.size.x * size / 2.0)


# --- Materials ------------------------------------------------------------------

static func paint(tone: float, rough := 0.5, metal := 0.0, accent := false, clear := 1.0) -> StandardMaterial3D:
	var key := [tone, rough, metal, accent, clear]
	if not _paints.has(key):
		var made := StandardMaterial3D.new()
		made.albedo_color = Color(tone * 0.88, tone * 0.88, tone * 0.88, clear)
		made.roughness = rough
		made.metallic = metal
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		if clear < 1.0:
			made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS if clear > 0.6 else BaseMaterial3D.TRANSPARENCY_ALPHA
		if accent:
			made.set_meta("accent", true)
		_paints[key] = made
	return _paints[key]


static func china(tone := 0.92) -> StandardMaterial3D:
	return paint(tone, 0.16)

static func cloth(tone := 0.6) -> StandardMaterial3D:
	return paint(tone, 1.0)

static func wood(tone := 0.45) -> StandardMaterial3D:
	return paint(tone, 0.62)

static func steel(tone := 0.8) -> StandardMaterial3D:
	return paint(tone, 0.24, 0.85)

static func glass(clear := 0.25, tone := 0.9) -> StandardMaterial3D:
	return paint(tone, 0.05, 0.0, false, clear)

static func vivid(rough := 0.5, tone := 0.86) -> StandardMaterial3D:
	return paint(tone, rough, 0.0, true)


# --- Parts ----------------------------------------------------------------------

func put(mesh: Mesh, at: Transform3D, look: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = _spot * at
	node.material_override = look
	_root.add_child(node)


static func _at(x: float, y: float, z: float, turn := Vector3.ZERO, size := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), Vector3(x, y, z))


## Three corners in the order that makes the side of their normals the outside.
static func _three(tool: SurfaceTool, points: Array, normals: Array) -> void:
	var order := [0, 1, 2]
	if (points[1] - points[0]).cross(points[2] - points[0]).dot(normals[0] + normals[1] + normals[2]) > 0.0:
		order = [0, 2, 1]
	for i: int in order:
		tool.set_normal(normals[i])
		tool.add_vertex(points[i])


## Turned on a lathe: [radius, height] from below. Corners sharper than about 35
## degrees stay sharp.
func lathe(line: Array, look: Material, at := Transform3D.IDENTITY, sides := 64, squash := 1.0) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ways := []
	for i in line.size() - 1:
		var along := Vector2(line[i + 1][0] - line[i][0], line[i + 1][1] - line[i][1])
		ways.append(Vector2(along.y, -along.x).normalized())
	for i in line.size() - 1:
		var low: Vector2 = ways[i]
		var high: Vector2 = ways[i]
		if i > 0 and ways[i - 1].dot(ways[i]) > 0.82:
			low = (ways[i - 1] + ways[i]).normalized()
		if i < ways.size() - 1 and ways[i + 1].dot(ways[i]) > 0.82:
			high = (ways[i + 1] + ways[i]).normalized()
		for k in sides:
			var corners := []
			for a: float in [TAU * k / sides, TAU * (k + 1) / sides]:
				for end: Array in [[line[i], low], [line[i + 1], high]]:
					corners.append([Vector3(cos(a) * end[0][0], end[0][1], sin(a) * end[0][0] * squash), Vector3(cos(a) * end[1].x, end[1].y, sin(a) * end[1].x).normalized()])
			for c: Array in [[0, 1, 3], [0, 3, 2]]:
				_three(tool, c.map(func(i: int) -> Vector3: return corners[i][0]), c.map(func(i: int) -> Vector3: return corners[i][1]))
	put(tool.commit(), at, look)


func ball(at: Vector3, half: Vector3, look: Material, turn := Vector3.ZERO) -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 40
	mesh.rings = 20
	put(mesh, _at(at.x, at.y, at.z, turn, half * 2.0), look)


func box(at: Vector3, size: Vector3, r: float, look: Material, turn := Vector3.ZERO) -> void:
	var mesh: Mesh = Clay.rounded(size, r)
	put(mesh, _at(at.x, at.y, at.z, turn), look)


func rod(from: Vector3, to: Vector3, r: float, look: Material, r2 := -1.0) -> void:
	tube(PackedVector3Array([from, to]), r, look, r2)


## A round bar along a line, with round ends; its thickness runs from r to r2.
func tube(line: PackedVector3Array, r: float, look: Material, r2 := -1.0) -> void:
	r2 = r if r2 < 0.0 else r2
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Vector3.ZERO
	var rings := []
	for i in line.size():
		var along := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = along.cross(Vector3.BACK if absf(along.z) < 0.9 else Vector3.UP).normalized()
		side = (side - along * side.dot(along)).normalized()
		var up := along.cross(side)
		var ring := []
		for k in 17:
			var a := TAU * k / 16.0
			var out := side * cos(a) + up * sin(a)
			ring.append([line[i] + out * lerpf(r, r2, float(i) / (line.size() - 1)), out])
		rings.append(ring)
	for i in rings.size() - 1:
		for k in 16:
			for c: Array in [[rings[i][k], rings[i][k + 1], rings[i + 1][k + 1]], [rings[i][k], rings[i + 1][k + 1], rings[i + 1][k]]]:
				_three(tool, c.map(func(one: Array) -> Vector3: return one[0]), c.map(func(one: Array) -> Vector3: return one[1]))
	put(tool.commit(), Transform3D.IDENTITY, look)
	ball(line[0], Vector3.ONE * r, look)
	ball(line[-1], Vector3.ONE * r2, look)


## A bow through three points.
static func bow(a: Vector3, b: Vector3, c: Vector3, parts := 16) -> PackedVector3Array:
	var found := PackedVector3Array()
	for i in parts + 1:
		var t := float(i) / parts
		found.append(a.lerp(b, t).lerp(b.lerp(c, t), t))
	return found


static func circle(at: Vector3, r: float, x := Vector3.RIGHT, y := Vector3.UP, from := 0.0, to := TAU) -> PackedVector3Array:
	var found := PackedVector3Array()
	for i in 33:
		var a := lerpf(from, to, i / 32.0)
		found.append(at + (x * cos(a) + y * sin(a)) * r)
	return found


func hoop(at: Vector3, r: float, thick: float, look: Material, x := Vector3.RIGHT, y := Vector3.BACK) -> void:
	tube(circle(at, r, x, y), thick, look)


## A flat shape in x and y, `deep` thick, round its own z.
func plate(shape: PackedVector2Array, deep: float, look: Material, at := Transform3D.IDENTITY) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := Geometry2D.triangulate_polygon(shape)
	for z: float in [deep / 2.0, -deep / 2.0]:
		var out := Vector3(0, 0, signf(z))
		for i in range(0, faces.size(), 3):
			_three(tool, [0, 1, 2].map(func(k: int) -> Vector3: return Vector3(shape[faces[i + k]].x, shape[faces[i + k]].y, z)), [out, out, out])
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var out := (b - a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((a + b) / 2.0 + out * 0.002, shape):
			out = -out
		var way := Vector3(out.x, out.y, 0)
		var half := Vector3(0, 0, deep / 2.0)
		var one := Vector3(a.x, a.y, 0)
		var two := Vector3(b.x, b.y, 0)
		_three(tool, [one + half, two + half, two - half], [way, way, way])
		_three(tool, [one + half, two - half, one - half], [way, way, way])
	put(tool.commit(), at, look)


## A leaf or petal from `from` along `way`, folded a little and hanging at its end.
func leaf(from: Vector3, way: Vector3, long: float, wide: float, look: Material, hang := 0.25, face := Vector3.UP) -> void:
	way = way.normalized()
	var side := way.cross(face).normalized()
	var up := side.cross(way).normalized()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var rows := []
	for i in 11:
		var t := i / 10.0
		var w := wide * sin(pow(t, 0.75) * PI) * (1.0 - t * 0.15)
		var middle := from + way * long * t - up * hang * long * t * t
		rows.append([middle + side * w / 2.0 + up * w * 0.16, middle, middle - side * w / 2.0 + up * w * 0.16])
	for i in 10:
		for k in 2:
			for c: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i + 1, k]]:
				tool.add_vertex(rows[c[0]][c[1]])
	tool.generate_normals()
	put(tool.commit(), Transform3D.IDENTITY, look)


func flower(at: Vector3, r: float, look: Material, heart: Material, petals := 9, face := Vector3(0, 0.35, 1)) -> void:
	face = face.normalized()
	var x := face.cross(Vector3.UP).normalized()
	var y := x.cross(face).normalized()
	for row in 2:
		for i in petals:
			var a := TAU * (i + row * 0.5) / petals
			var way := (x * cos(a) + y * sin(a) + face * (0.18 + row * 0.22)).normalized()
			leaf(at + way * r * 0.2, way, r * (0.86 - row * 0.14), r * 0.52, look, 0.22, face)
	ball(at + face * r * 0.10, Vector3(r, r, r) * 0.34, heart)


func pot(r: float, high: float, look: Material, soil := true) -> void:
	lathe([[0, 0], [r * 0.72, 0], [r * 0.95, high * 0.74], [r * 1.08, high * 0.74], [r * 1.10, high], [r * 0.96, high], [r * 0.94, high * 0.88], [0, high * 0.88]], look)
	if soil:
		lathe([[r * 0.94, high * 0.89], [0, high * 0.94]], cloth(0.10))


# --- Things on a shelf ----------------------------------------------------------

func bottle() -> void:
	lathe([[0, 0.02], [0.36, 0.0], [0.42, 0.05], [0.42, 1.05], [0.38, 1.22], [0.17, 1.44], [0.145, 1.55], [0.145, 1.78], [0.18, 1.79], [0.18, 1.87], [0.13, 1.88]], paint(0.10, 0.08))
	lathe([[0.425, 0.30], [0.428, 0.31], [0.428, 0.92], [0.425, 0.93]], paint(0.93, 0.8))
	lathe([[0.431, 0.50], [0.432, 0.51], [0.432, 0.71], [0.431, 0.72]], vivid(0.8))
	lathe([[0.125, 1.80], [0.13, 2.0], [0.0, 2.0]], wood(0.62))


func cup() -> void:
	lathe([[0, 0.04], [0.40, 0.0], [0.46, 0.04], [0.58, 0.16], [0.60, 0.30], [0.60, 1.12], [0.57, 1.15], [0.53, 1.12], [0.53, 0.35], [0, 0.30]], china())
	lathe([[0.606, 0.44], [0.608, 0.45], [0.608, 0.56], [0.606, 0.57]], china(0.07))
	lathe([[0.606, 0.66], [0.608, 0.67], [0.608, 0.84], [0.606, 0.85]], china(0.07))
	tube(bow(Vector3(0.58, 0.95, 0), Vector3(1.18, 1.02, 0.05), Vector3(0.98, 0.56, 0.05)), 0.075, china())
	tube(bow(Vector3(0.98, 0.56, 0.05), Vector3(0.88, 0.34, 0.05), Vector3(0.58, 0.32, 0)), 0.075, china())
	lathe([[0.53, 0.98], [0, 0.98]], paint(0.04, 0.1))


func book() -> void:
	# Two that lean together: a thick dark one and a white one in front of it.
	_spot = _at(-0.12, 0.0, 0.0, Vector3(0, 0.42, 0))
	box(Vector3(-0.27, 0.93, 0), Vector3(0.44, 1.86, 1.0), 0.05, paint(0.13, 0.55))
	for y: float in [0.28, 0.40, 1.46, 1.58]:
		box(Vector3(-0.27, y, 0.505), Vector3(0.45, 0.045, 0.02), 0.0, paint(0.85, 0.35, 0.5))
	box(Vector3(-0.27, 1.02, 0.505), Vector3(0.34, 0.46, 0.02), 0.0, paint(0.9, 0.8))
	box(Vector3(0.20, 0.78, 0.0), Vector3(0.40, 1.56, 0.94), 0.05, vivid(0.6))
	for y: float in [0.20, 1.34]:
		box(Vector3(0.20, y, 0.475), Vector3(0.41, 0.10, 0.02), 0.0, paint(0.08, 0.5))
	box(Vector3(0.55, 0.62, -0.02), Vector3(0.24, 1.24, 0.88), 0.04, paint(0.82, 0.7))
	for y: float in [0.3, 0.45, 0.6]:
		box(Vector3(0.55, y, 0.425), Vector3(0.14, 0.05, 0.02), 0.0, paint(0.1, 0.5))


func clock() -> void:
	for side: float in [-1.0, 1.0]:
		rod(Vector3(side * 0.36, 0.34, 0), Vector3(side * 0.56, 0.05, 0), 0.07, steel(0.5))
		_spot = _at(side * 0.40, 1.52, 0, Vector3(0, 0, -side * 0.55))
		lathe([[0.30, 0.0], [0.27, 0.13], [0.16, 0.22], [0.05, 0.25], [0.05, 0.30], [0, 0.31]], steel(0.85))
	_spot = Transform3D.IDENTITY
	tube(bow(Vector3(-0.20, 1.72, 0), Vector3(0, 2.12, 0), Vector3(0.20, 1.72, 0)), 0.05, steel(0.6))
	_spot = _at(0, 0.88, 0, Vector3(PI / 2, 0, 0))
	lathe([[0, -0.30], [0.66, -0.30], [0.74, -0.22], [0.76, 0.20], [0.72, 0.30], [0.64, 0.31], [0.62, 0.24]], paint(0.10, 0.25))
	lathe([[0.62, 0.24], [0, 0.24]], paint(0.96, 0.5))
	_spot = _at(0, 0.88, 0.25)
	for i in 12:
		var way := Vector2.from_angle(TAU * i / 12)
		box(Vector3(way.x, way.y, 0.0) * 0.51, Vector3(0.15 if i % 3 == 0 else 0.07, 0.05, 0.02), 0.0, paint(0.05, 0.5), Vector3(0, 0, way.angle()))
	rod(Vector3(0, 0, 0.03), Vector3(-0.21, 0.24, 0.03), 0.035, paint(0.04, 0.4))
	rod(Vector3(0, 0, 0.05), Vector3(0.26, 0.36, 0.05), 0.030, paint(0.04, 0.4))
	ball(Vector3(0, 0, 0.06), Vector3(0.07, 0.07, 0.05), vivid(0.3))


func teddy() -> void:
	var fur := cloth(0.50)
	var pale := cloth(0.86)
	ball(Vector3(0, 0.62, 0), Vector3(0.50, 0.55, 0.42), fur)
	ball(Vector3(0, 0.58, 0.20), Vector3(0.34, 0.38, 0.27), pale)
	for side: float in [-1.0, 1.0]:
		ball(Vector3(side * 0.42, 0.20, 0.34), Vector3(0.22, 0.22, 0.36), fur, Vector3(0, side * 0.35, 0))
		ball(Vector3(side * 0.51, 0.22, 0.66), Vector3(0.15, 0.15, 0.06), pale, Vector3(0, side * 0.35, 0))
		ball(Vector3(side * 0.52, 0.72, 0.16), Vector3(0.16, 0.34, 0.17), fur, Vector3(0, 0, side * 0.55))
		ball(Vector3(side * 0.37, 1.80, -0.02), Vector3(0.20, 0.20, 0.11), fur)
		ball(Vector3(side * 0.37, 1.79, 0.07), Vector3(0.12, 0.12, 0.06), pale)
		ball(Vector3(side * 0.19, 1.50, 0.395), Vector3(0.055, 0.065, 0.04), paint(0.02, 0.1))
		ball(Vector3(side * 0.18, 1.02, 0.34), Vector3(0.20, 0.13, 0.07), vivid(0.8), Vector3(0, 0, side * 0.3))
	ball(Vector3(0, 1.42, 0), Vector3(0.49, 0.45, 0.42), fur)
	ball(Vector3(0, 1.32, 0.34), Vector3(0.21, 0.16, 0.16), pale)
	ball(Vector3(0, 1.39, 0.49), Vector3(0.08, 0.055, 0.05), paint(0.03, 0.2))
	tube(bow(Vector3(-0.09, 1.28, 0.475), Vector3(0, 1.20, 0.50), Vector3(0.09, 1.28, 0.475)), 0.016, paint(0.05, 0.6))
	ball(Vector3(0, 1.02, 0.39), Vector3(0.075, 0.075, 0.06), vivid(0.8))


func lamp() -> void:
	lathe([[0, 0], [0.42, 0], [0.44, 0.04], [0.42, 0.10], [0.14, 0.16], [0.08, 0.22], [0.15, 0.36], [0.24, 0.52], [0.20, 0.72], [0.07, 0.86], [0.06, 1.1]], china(0.12))
	lathe([[0.80, 0.98], [0.46, 1.92]], paint(0.95, 0.9))
	lathe([[0.79, 0.99], [0.45, 1.91]], paint(0.7, 0.9))
	lathe([[0.805, 0.97], [0.81, 1.00], [0.775, 1.09], [0.77, 1.08]], vivid(0.7))
	lathe([[0.478, 1.84], [0.485, 1.85], [0.462, 1.925], [0.455, 1.92]], vivid(0.7))
	ball(Vector3(0, 1.97, 0), Vector3(0.05, 0.05, 0.05), steel())


func plant() -> void:
	pot(0.46, 0.66, paint(0.88, 0.7))
	lathe([[0.415, 0.22], [0.42, 0.23], [0.445, 0.38], [0.44, 0.39]], paint(0.1, 0.6))
	for i in 11:
		var a := i * 2.4
		var high := 0.35 + 0.10 * (i % 4)
		leaf(Vector3(cos(a) * 0.1, 0.58, sin(a) * 0.1), Vector3(cos(a), high * 2.6, sin(a) * 0.7 + 0.15), 1.15 - 0.05 * (i % 3), 0.36, vivid(0.45, 0.62 + 0.10 * (i % 3)), 0.35)


func camera() -> void:
	box(Vector3(0, 0.56, 0), Vector3(1.66, 1.00, 0.52), 0.10, paint(0.09, 0.75))
	box(Vector3(0, 1.00, 0), Vector3(1.66, 0.22, 0.54), 0.06, steel(0.85))
	box(Vector3(0, 1.20, 0), Vector3(0.52, 0.26, 0.44), 0.06, steel(0.85))
	box(Vector3(0, 1.20, 0.225), Vector3(0.34, 0.15, 0.02), 0.0, paint(0.02, 0.05))
	_spot = _at(0, 0.54, 0.26, Vector3(PI / 2, 0, 0))
	lathe([[0.44, 0], [0.45, 0.10], [0.40, 0.11], [0.40, 0.26], [0.37, 0.29], [0.33, 0.29], [0.30, 0.20], [0.0, 0.15]], steel(0.75))
	lathe([[0.31, 0.21], [0.22, 0.25], [0.0, 0.28]], paint(0.02, 0.03))
	_spot = Transform3D.IDENTITY
	lathe([[0.13, 0], [0.13, 0.09], [0, 0.09]], vivid(0.3), _at(0.58, 1.11, 0))
	lathe([[0.15, 0], [0.15, 0.12], [0, 0.12]], steel(0.6), _at(-0.58, 1.11, 0))
	ball(Vector3(0.60, 0.99, 0.28), Vector3(0.07, 0.05, 0.02), paint(0.95, 0.1))


func radio() -> void:
	box(Vector3(0, 0.68, 0), Vector3(1.72, 1.20, 0.52), 0.17, wood(0.34))
	box(Vector3(0, 0.68, 0.25), Vector3(1.50, 0.98, 0.06), 0.03, paint(0.90, 0.6))
	for i in 7:
		box(Vector3(-0.30, 0.34 + i * 0.115, 0.285), Vector3(0.74, 0.045, 0.03), 0.0, paint(0.10, 0.6))
	_spot = _at(0.47, 0.82, 0.27, Vector3(PI / 2, 0, 0))
	lathe([[0.24, 0], [0.24, 0.04], [0, 0.04]], paint(0.06, 0.2))
	lathe([[0.15, 0.04], [0.14, 0.12], [0, 0.12]], vivid(0.35))
	_spot = _at(0, 0, 0.28)
	for x: float in [0.33, 0.61]:
		ball(Vector3(x, 0.40, 0), Vector3(0.09, 0.09, 0.07), steel(0.5))
	_spot = Transform3D.IDENTITY
	rod(Vector3(0.60, 1.26, -0.1), Vector3(0.20, 1.96, -0.1), 0.022, steel())
	ball(Vector3(0.20, 1.96, -0.1), Vector3.ONE * 0.045, steel())
	for x: float in [-0.6, 0.6]:
		ball(Vector3(x, 0.06, 0), Vector3(0.10, 0.07, 0.2), paint(0.05, 0.6))


func candle() -> void:
	lathe([[0, 0.02], [0.52, 0.0], [0.66, 0.10], [0.70, 0.16], [0.64, 0.16], [0.50, 0.09], [0.26, 0.09], [0.27, 0.30], [0.22, 0.30]], steel(0.62))
	hoop(Vector3(0.80, 0.20, 0), 0.16, 0.045, steel(0.62), Vector3.RIGHT, Vector3.UP)
	lathe([[0.20, 0.10], [0.20, 1.32], [0.17, 1.38], [0.10, 1.33], [0, 1.32]], paint(0.93, 0.45))
	rod(Vector3(0.17, 1.30, 0.10), Vector3(0.19, 0.98, 0.10), 0.045, paint(0.95, 0.4))
	rod(Vector3(-0.06, 1.34, 0.17), Vector3(-0.07, 1.14, 0.18), 0.04, paint(0.95, 0.4))
	rod(Vector3(0, 1.32, 0), Vector3(0.01, 1.46, 0), 0.018, paint(0.04, 0.9))
	_flame(Vector3(0, 1.42, 0), 0.58)


func _flame(at: Vector3, high: float) -> void:
	var fire := paint(0.95, 0.9, 0.0, true).duplicate()
	fire.set_meta("accent", true)
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lathe([[0, 0], [high * 0.16, high * 0.10], [high * 0.21, high * 0.28], [high * 0.15, high * 0.55], [high * 0.05, high * 0.85], [0, high]], fire, _at(at.x, at.y, at.z))
	var core := paint(1.0, 0.9, 0.0, false, 0.98).duplicate()
	core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lathe([[0, 0], [high * 0.09, high * 0.08], [high * 0.10, high * 0.2], [0, high * 0.5]], core, _at(at.x, at.y + high * 0.05, at.z + high * 0.19))


func globe() -> void:
	lathe([[0, 0], [0.46, 0], [0.48, 0.05], [0.40, 0.11], [0.12, 0.17], [0.07, 0.24], [0.07, 0.36]], wood(0.30))
	tube(circle(Vector3(0, 1.10, 0), 0.76, Vector3(1, 0, 0), Vector3.UP, -2.0, 1.2), 0.045, steel(0.75))
	_spot = _at(0, 1.10, 0, Vector3(0, 0, -0.40))
	ball(Vector3.ZERO, Vector3.ONE * 0.66, paint(0.17, 0.28))
	# Land: patches that follow the ball.
	for land: Array in [[-0.5, 0.45, 0.34, 0.24, 0.4], [-0.30, 0.10, 0.17, 0.22, -0.3], [-0.20, -0.42, 0.18, 0.30, 0.1], [0.62, 0.50, 0.44, 0.22, -0.1], [0.50, -0.02, 0.24, 0.34, 0.2], [0.98, 0.28, 0.20, 0.20, 0.0], [1.05, -0.45, 0.16, 0.12, 0.2]]:
		_land(land[0], land[1], land[2], land[3], land[4])
	rod(Vector3(0, -0.76, 0), Vector3(0, 0.78, 0), 0.03, steel(0.8))


func _land(lon: float, lat: float, wide: float, high: float, lean: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := []
	for i in 25:
		var a := TAU * i / 24
		var r := 1.0 + 0.22 * sin(a * 3.0 + lon * 9.0) + 0.12 * sin(a * 5.0 + lat * 7.0)
		rim.append(Vector2(cos(a) * wide, sin(a) * high).rotated(lean) * r)
	var on := func(p: Vector2) -> Vector3:
		return Vector3(sin(lon + p.x) * cos(lat + p.y), sin(lat + p.y), cos(lon + p.x) * cos(lat + p.y))
	for i in 24:
		for ring in 3:
			var a: Vector2 = rim[i] * ring / 3.0
			var b: Vector2 = rim[i + 1] * ring / 3.0
			var c: Vector2 = rim[i + 1] * (ring + 1) / 3.0
			var d: Vector2 = rim[i] * (ring + 1) / 3.0
			for part: Array in [[a, b, c], [a, c, d]]:
				_three(tool, part.map(func(p: Vector2) -> Vector3: return on.call(p) * 0.668), part.map(on))
	put(tool.commit(), Transform3D.IDENTITY, vivid(0.6))


func teapot() -> void:
	lathe([[0, 0], [0.34, 0], [0.38, 0.05], [0.62, 0.26], [0.70, 0.52], [0.64, 0.80], [0.44, 1.00], [0.34, 1.04]], china(0.94))
	lathe([[0.40, 1.02], [0.36, 1.10], [0.20, 1.20], [0.07, 1.23], [0.06, 1.28]], china(0.94))
	ball(Vector3(0, 1.35, 0), Vector3.ONE * 0.10, vivid(0.2))
	lathe([[0.702, 0.44], [0.712, 0.47], [0.712, 0.58], [0.702, 0.61]], china(0.07))
	tube(bow(Vector3(-0.58, 0.42, 0), Vector3(-0.90, 0.50, 0), Vector3(-1.02, 1.02, 0)), 0.15, china(0.94), 0.075)
	tube(bow(Vector3(0.52, 0.90, 0), Vector3(1.24, 1.06, 0), Vector3(0.96, 0.52, 0)), 0.065, china(0.94))
	tube(bow(Vector3(0.96, 0.52, 0), Vector3(0.86, 0.30, 0), Vector3(0.60, 0.30, 0)), 0.065, china(0.94))


func trophy() -> void:
	box(Vector3(0, 0.15, 0), Vector3(0.84, 0.30, 0.62), 0.03, paint(0.07, 0.25))
	box(Vector3(0, 0.15, 0.315), Vector3(0.44, 0.15, 0.02), 0.0, vivid(0.3))
	lathe([[0.30, 0.30], [0.30, 0.34], [0.10, 0.44], [0.07, 0.62], [0.13, 0.72], [0.40, 0.90], [0.56, 1.24], [0.60, 1.80], [0.64, 1.82], [0.64, 1.88], [0.56, 1.88], [0.50, 1.3], [0, 1.0]], steel(0.92))
	for side: float in [-1.0, 1.0]:
		tube(bow(Vector3(side * 0.58, 1.66, 0), Vector3(side * 1.16, 1.70, 0), Vector3(side * 0.82, 1.22, 0)), 0.055, steel(0.92))
		tube(bow(Vector3(side * 0.82, 1.22, 0), Vector3(side * 0.66, 0.98, 0), Vector3(side * 0.44, 0.98, 0)), 0.055, steel(0.92))


func hourglass() -> void:
	for y: float in [0.0, 1.74]:
		lathe([[0, y], [0.60, y], [0.64, y + 0.04], [0.64, y + 0.15], [0.60, y + 0.19], [0, y + 0.19]], wood(0.30))
	for a: float in [0.5, 2.64, 4.2, 5.2]:
		rod(Vector3(cos(a) * 0.54, 0.16, sin(a) * 0.5), Vector3(cos(a) * 0.54, 1.78, sin(a) * 0.5), 0.045, wood(0.36))
	lathe([[0, 0.20], [0.38, 0.20], [0.37, 0.30], [0.16, 0.56], [0.0, 0.66]], vivid(0.95))
	lathe([[0.03, 0.96], [0.06, 1.0], [0.24, 1.18], [0.26, 1.24], [0, 1.24]], vivid(0.95))
	rod(Vector3(0, 0.6, 0), Vector3(0, 0.98, 0), 0.014, vivid(0.95))
	lathe([[0.42, 0.19], [0.43, 0.40], [0.34, 0.66], [0.10, 0.88], [0.055, 0.96], [0.10, 1.04], [0.34, 1.28], [0.43, 1.52], [0.42, 1.74]], glass(0.22, 0.95))


func car() -> void:
	var body := PackedVector2Array()
	for p: Vector2 in [Vector2(-0.94, 0.28), Vector2(-0.96, 0.58), Vector2(-0.86, 0.70), Vector2(-0.52, 0.76), Vector2(-0.30, 1.14), Vector2(-0.18, 1.20), Vector2(0.34, 1.20), Vector2(0.48, 1.12), Vector2(0.72, 0.76), Vector2(0.92, 0.66), Vector2(0.96, 0.54), Vector2(0.96, 0.28)]:
		body.append(p)
	plate(body, 0.66, vivid(0.22, 0.9))
	plate(PackedVector2Array([Vector2(-0.40, 0.78), Vector2(-0.22, 1.09), Vector2(0.02, 1.09), Vector2(0.02, 0.78)]), 0.68, paint(0.05, 0.06))
	plate(PackedVector2Array([Vector2(0.10, 0.78), Vector2(0.10, 1.09), Vector2(0.34, 1.09), Vector2(0.54, 0.78)]), 0.68, paint(0.05, 0.06))
	box(Vector3(0, 0.44, 0), Vector3(1.96, 0.09, 0.70), 0.03, steel(0.9))
	for x: float in [-0.55, 0.55]:
		_spot = _at(x, 0.27, 0.30, Vector3(PI / 2, 0, 0))
		lathe([[0, -0.08], [0.27, -0.08], [0.28, 0.0], [0.27, 0.08], [0.17, 0.09], [0.16, 0.05]], paint(0.06, 0.8))
		lathe([[0.16, 0.05], [0.07, 0.07], [0.06, 0.12], [0, 0.12]], steel(0.9))
	_spot = Transform3D.IDENTITY
	ball(Vector3(-0.95, 0.58, 0.20), Vector3(0.04, 0.08, 0.09), paint(1.0, 0.1))


func duck() -> void:
	var coat := paint(0.95, 0.30)
	ball(Vector3(0.02, 0.56, 0), Vector3(0.80, 0.50, 0.56), coat)
	ball(Vector3(0.66, 0.86, 0), Vector3(0.28, 0.18, 0.22), coat, Vector3(0, 0, 0.9))
	ball(Vector3(-0.34, 1.32, 0.02), Vector3(0.45, 0.43, 0.42), coat)
	ball(Vector3(0.20, 0.66, 0.46), Vector3(0.40, 0.25, 0.14), paint(0.72, 0.35), Vector3(0, 0, 0.25))
	ball(Vector3(-0.78, 1.24, 0.08), Vector3(0.22, 0.07, 0.17), vivid(0.3))
	ball(Vector3(-0.76, 1.16, 0.08), Vector3(0.17, 0.05, 0.14), vivid(0.3, 0.6))
	ball(Vector3(-0.48, 1.46, 0.37), Vector3(0.07, 0.085, 0.05), paint(0.02, 0.05))


func birdhouse() -> void:
	plate(PackedVector2Array([Vector2(-0.54, 0.12), Vector2(0.54, 0.12), Vector2(0.54, 1.12), Vector2(0, 1.72), Vector2(-0.54, 1.12)]), 0.72, wood(0.80))
	for i in 3:
		box(Vector3(0, 0.37 + i * 0.25, 0.362), Vector3(1.08, 0.015, 0.01), 0.0, wood(0.35))
	box(Vector3(0, 0.07, 0.06), Vector3(1.30, 0.14, 1.0), 0.03, wood(0.28))
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * 0.36, 1.43, 0.04), Vector3(1.10, 0.12, 1.0), 0.03, vivid(0.6), Vector3(0, 0, -side * 0.84))
	_spot = _at(0, 0.98, 0.35, Vector3(PI / 2, 0, 0))
	lathe([[0.25, 0], [0.25, 0.04], [0.20, 0.05], [0.20, 0.02], [0, 0.02]], paint(0.03, 0.9))
	_spot = Transform3D.IDENTITY
	rod(Vector3(0, 0.56, 0.30), Vector3(0, 0.56, 0.62), 0.045, wood(0.28))


func jar() -> void:
	lathe([[0, 0.02], [0.50, 0.0], [0.56, 0.06], [0.56, 1.05], [0, 1.05]], paint(0.16, 0.25))
	lathe([[0.57, 0.0], [0.62, 0.06], [0.62, 1.12], [0.52, 1.30], [0.50, 1.40]], glass(0.20, 0.95))
	box(Vector3(0, 0.56, 0.60), Vector3(0.66, 0.50, 0.06), 0.02, paint(0.95, 0.8))
	ball(Vector3(-0.08, 0.53, 0.64), Vector3(0.11, 0.11, 0.02), paint(0.1, 0.5))
	ball(Vector3(0.10, 0.51, 0.64), Vector3(0.11, 0.11, 0.02), paint(0.1, 0.5))
	tube(bow(Vector3(-0.08, 0.62, 0.64), Vector3(-0.02, 0.72, 0.64), Vector3(0.08, 0.74, 0.64)), 0.015, paint(0.1, 0.5))
	# A cloth over the lid, with folds.
	var skirt := vivid(0.95)
	lathe([[0.60, 1.38], [0.57, 1.52], [0.50, 1.60], [0, 1.64]], skirt)
	for i in 20:
		var a := TAU * i / 20
		leaf(Vector3(cos(a) * 0.54, 1.48, sin(a) * 0.54), Vector3(cos(a) * 0.55, -1, sin(a) * 0.55), 0.40, 0.26, skirt, -0.1, Vector3(cos(a), 0.2, sin(a)))
	hoop(Vector3(0, 1.38, 0), 0.60, 0.035, paint(0.9, 0.7))


