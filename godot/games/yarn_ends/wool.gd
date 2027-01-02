extends RefCounted
## Draws the wool: rows of stitches, loose yarn and wooden spools. The pictures
## are made by make_yarn.gd.

const Ui := preload("res://shared/ui.gd")
const Stitches := preload("res://games/yarn_ends/stitches.png")
const Strand := preload("res://games/yarn_ends/strand.png")

const SORTS := 3.0
const WAYS := 16
const GAP := 0.35  # cells between two stitches
const SIDE := 1.1  # cells a stitch fills
## Which wool and which tone each kind has. They also differ by their sign.
const SORT := [0, 0, 1, 0, 2, 0]
const TONE := [1.0, 0.30, 1.0, 0.60, 1.0, -1.0]  # below 0: the accent
const ROWS := 8  # of yarn on a spool
const CORE := 0.30  # everything about a spool is in shares of its height
const FLANGE := 0.46
const SQUASH := 0.24  # how far one looks down on it

static var _spool: ArrayMesh
static var _rows: Array = []  # [sort][phase]


static func ink(kind: int) -> Color:
	var tone: float = TONE[kind]
	return Ui.ACCENT if tone < 0.0 else Color(tone, tone, tone)


# --- Stitches -------------------------------------------------------------------

## Places of the stitches along a path of cells, in cells, from its loose end on.
static func stitches(path: PackedInt32Array, wide: int) -> PackedVector2Array:
	var line := PackedVector2Array()
	var cells := PackedVector2Array()
	for cell in path:
		cells.append(Vector2(cell % wide + 0.5, cell / wide + 0.5))
	cells.insert(0, cells[0] + (cells[0] - cells[1]) * 0.22)
	cells.append(cells[-1] + (cells[-1] - cells[-2]) * 0.22)
	# Round at the corners: a curve from middle to middle.
	line.append(cells[0])
	for i in range(1, cells.size() - 1):
		var a := (cells[i - 1] + cells[i]) / 2.0 if i > 1 else cells[0]
		var b := (cells[i] + cells[i + 1]) / 2.0 if i < cells.size() - 2 else cells[-1]
		for k in range(1, 9):
			var t := k / 8.0
			line.append(a.lerp(cells[i], t).lerp(cells[i].lerp(b, t), t))
	var long := 0.0
	for i in line.size() - 1:
		long += line[i].distance_to(line[i + 1])
	var count := maxi(2, roundi(long / GAP))
	var step := long / count
	var found := PackedVector2Array([line[0]])
	var gone := 0.0
	for i in line.size() - 1:
		var part := line[i].distance_to(line[i + 1])
		while found.size() <= count and gone + part >= found.size() * step - 0.0001:
			found.append(line[i].lerp(line[i + 1], clampf((found.size() * step - gone) / maxf(part, 0.0001), 0.0, 1.0)))
		gone += part
	return found


## Corners and picture places of all stitches, the last one first, so that the
## loose end lies on top and a part of the list is a thread half undone.
static func sheet(places: PackedVector2Array, kind: int) -> Dictionary:
	var points := PackedVector2Array()
	var spots := PackedVector2Array()
	var order := PackedInt32Array()
	for i in range(places.size() - 1, -1, -1):
		var ahead := places[maxi(i - 1, 0)] - places[mini(i + 1, places.size() - 1)]
		var way := posmod(roundi(ahead.angle() / TAU * WAYS), WAYS)
		var rest := ahead.angle() - TAU * way / WAYS
		var x := Vector2.from_angle(rest) * SIDE / 2.0
		var y := x.orthogonal() * -1.0
		var first := points.size()
		points.append_array([places[i] - x - y, places[i] + x - y, places[i] + x + y, places[i] - x + y])
		var from := Vector2(SORT[kind] / SORTS, float(way) / WAYS)
		var size := Vector2(1.0 / SORTS, 1.0 / WAYS)
		spots.append_array([from, from + Vector2(size.x, 0), from + size, from + Vector2(0, size.y)])
		order.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	return {"points": points, "spots": spots, "order": order, "mesh": _mesh(points, PackedColorArray(), spots, order)}


## Draws the thread without its first `undone` stitches.
static func row(canvas: CanvasItem, made: Dictionary, undone: int, place: Transform2D, color: Color) -> void:
	var left: int = made.points.size() / 4 - undone
	if left <= 0:
		return
	if undone == 0:
		canvas.draw_mesh(made.mesh, Stitches, place, color)
		return
	canvas.draw_set_transform_matrix(place)
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), made.order, made.points,
			PackedColorArray([color]), made.spots, PackedInt32Array(), PackedFloat32Array(), Stitches.get_rid(), left * 2)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


## Loose yarn along a line. The canvas must repeat its pictures.
static func yarn(canvas: CanvasItem, line: PackedVector2Array, kind: int, thick: float, slide := 0.0) -> void:
	var color := ink(kind)
	var top: float = (SORT[kind] + 0.04) / SORTS
	var low: float = (SORT[kind] + 0.96) / SORTS
	var u := slide
	var points := PackedVector2Array()
	var spots := PackedVector2Array()
	var order := PackedInt32Array()
	for i in line.size():
		var side := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal() * thick / 2.0
		if i > 0:
			u += line[i].distance_to(line[i - 1]) / (thick * 3.0)
			order.append_array([i * 2 - 2, i * 2, i * 2 + 1, i * 2 - 2, i * 2 + 1, i * 2 - 1])
		points.append(line[i] + side)
		points.append(line[i] - side)
		spots.append(Vector2(u, top))
		spots.append(Vector2(u, low))
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), order, points, PackedColorArray([color]), spots, PackedInt32Array(), PackedFloat32Array(), Strand.get_rid())


# --- Spools ---------------------------------------------------------------------

## How bright the front of something round is at an angle from 0 (right) to PI (left).
static func _light(angle: float) -> float:
	return 0.24 + 0.76 * pow(maxf(0.0, cos(angle - 2.05)), 1.4) + 0.10 * pow(maxf(0.0, cos(angle - 0.15)), 6.0)


static func prepare() -> void:
	if _spool != null:
		return
	var points := PackedVector2Array()
	var inks := PackedColorArray()
	# [height, radius, tone] from below, turned on a lathe.
	_turned(points, inks, [[0.50, FLANGE, 0.5], [0.46, FLANGE + 0.01, 0.9], [0.40, FLANGE, 0.75], [0.37, FLANGE - 0.03, 0.5]])
	_disc(points, inks, 0.37, FLANGE - 0.03, 0.62, 0.34)
	_turned(points, inks, [[0.37, CORE - 0.05, 0.45], [-0.37, CORE - 0.05, 0.55]])
	_spool = _mesh(points, inks)
	for sort in 3:
		var phases := []
		for phase in 4:
			var at := PackedVector2Array()
			var tones := PackedColorArray()
			var spots := PackedVector2Array()
			var half := 0.72 * 0.5
			for i in 12:
				var corners := []
				for k: int in [i, i + 1]:
					var a := PI * k / 12.0
					for side: float in [-1.0, 1.0]:
						var tone := _light(a)
						corners.append([Vector2(cos(a), sin(a) * 0.6 + side * half), Color(tone, tone, tone), Vector2(a * 0.62 + phase / 12.0, (sort + 0.5 + side * 0.42) / SORTS)])
				for k: int in [0, 1, 3, 0, 3, 2]:
					at.append(corners[k][0])
					tones.append(corners[k][1])
					spots.append(corners[k][2])
			phases.append(_mesh(at, tones, spots))
		_rows.append(phases)


static func _turned(points: PackedVector2Array, inks: PackedColorArray, line: Array) -> void:
	for i in line.size() - 1:
		for k in 20:
			var corners := []
			for a: float in [PI * k / 20.0, PI * (k + 1) / 20.0]:
				for row: Array in [line[i], line[i + 1]]:
					var tone: float = row[2] * _light(a)
					corners.append([Vector2(cos(a) * row[1], row[0] + sin(a) * row[1] * SQUASH), Color(tone, tone, tone)])
			for c: int in [0, 1, 3, 0, 3, 2]:
				points.append(corners[c][0])
				inks.append(corners[c][1])


static func _disc(points: PackedVector2Array, inks: PackedColorArray, high: float, r: float, left: float, right: float) -> void:
	for k in 32:
		for a: float in [-1.0, k * TAU / 32.0, (k + 1) * TAU / 32.0]:
			var out := Vector2.ZERO if a < 0.0 else Vector2(cos(a), sin(a) * SQUASH) * r
			var tone := lerpf(left, right, out.x / r * 0.5 + 0.5)
			points.append(out + Vector2(0, high))
			inks.append(Color(tone, tone, tone))


static func _mesh(points: PackedVector2Array, inks: PackedColorArray, spots := PackedVector2Array(), order := PackedInt32Array()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	if not inks.is_empty():
		arrays[Mesh.ARRAY_COLOR] = inks
	if not spots.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = spots
	if not order.is_empty():
		arrays[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return made


static var _lid: ArrayMesh


## A spool `high` tall round `at`, with `wound` threads of wool on it. `turn`
## makes it spin while it takes more.
static func spool(canvas: CanvasItem, at: Vector2, high: float, kind: int, wound: float, turn := 0.0) -> void:
	if _lid == null:
		var points := PackedVector2Array()
		var inks := PackedColorArray()
		_turned(points, inks, [[-0.37, FLANGE - 0.03, 0.5], [-0.41, FLANGE, 0.8], [-0.46, FLANGE + 0.01, 1.0], [-0.50, FLANGE - 0.02, 1.0]])
		_disc(points, inks, -0.50, FLANGE - 0.02, 0.98, 0.62)
		_disc(points, inks, -0.50, FLANGE * 0.62, 0.80, 0.50)
		_disc(points, inks, -0.50, FLANGE * 0.58, 0.86, 0.56)
		_disc(points, inks, -0.50, 0.10, 0.05, 0.05)
		_lid = _mesh(points, inks)
	canvas.draw_mesh(_spool, null, Transform2D(0.0, Vector2(high, high), 0.0, at))
	var full := int(wound)
	var part := (wound - full) * ROWS
	var step := 0.74 / ROWS
	var phase := posmod(int(turn * 12.0), 4)
	var color := ink(kind)
	for i in ROWS:
		# It is wound up and down by turns; the lowest row comes first.
		var layers := full + clampf(part - (i if full % 2 == 0 else ROWS - 1 - i), 0.0, 1.0)
		if layers <= 0.0:
			continue
		var r := CORE - 0.05 + 0.05 * minf(layers, 3.0)
		var y := 0.37 - step * (i + 0.5)
		canvas.draw_mesh(_rows[SORT[kind]][(phase + i) % 4], Strand, Transform2D(Vector2(r * high, 0), Vector2(0, step * 1.5 * high), at + Vector2(0, y * high)), color)
	canvas.draw_mesh(_lid, null, Transform2D(0.0, Vector2(high, high), 0.0, at))
