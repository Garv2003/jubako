extends Node3D
## The board: twelve numbers round a middle worth 25, a thin ring that counts
## three times and one at the edge that counts twice. One mesh for all of it.

const Ui := preload("res://shared/ui.gd")

const NUMBERS: Array[int] = [12, 1, 9, 4, 11, 2, 8, 5, 10, 3, 7, 6]
const MIDDLE := 0.115
const TRIPLE := Vector2(0.53, 0.66)
const DOUBLE := Vector2(0.87, 1.0)
const WEDGE := TAU / 12.0
const GAP := 0.007

var _face := MeshInstance3D.new()
var _gold := MeshInstance3D.new()  # places that end the game now


func _init() -> void:
	var back := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.27
	disc.bottom_radius = 1.27
	disc.height = 0.06
	disc.radial_segments = 48
	disc.rings = 1
	back.mesh = disc
	back.rotation.x = PI / 2.0
	back.position.z = -0.05
	back.material_override = Ui.paint(Color(0.1, 0.1, 0.1))
	add_child(back)
	var paint := Ui.paint(Color.WHITE)
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_face.material_override = paint
	_gold.material_override = paint
	_gold.position.z = 0.012
	add_child(_face)
	add_child(_gold)
	var maker := SurfaceTool.new()
	maker.begin(Mesh.PRIMITIVE_TRIANGLES)
	maker.set_smooth_group(-1)  # every face is flat
	for i in 12:
		var light := i % 2 == 0
		var field := Color(0.8, 0.8, 0.8) if light else Color(0.24, 0.24, 0.24)
		var ring := Color(0.36, 0.36, 0.36) if light else Color.WHITE
		_patch(maker, i, Vector2(MIDDLE, TRIPLE.x), field)
		_patch(maker, i, TRIPLE, ring)
		_patch(maker, i, Vector2(TRIPLE.y, DOUBLE.x), field)
		_patch(maker, i, DOUBLE, ring)
	for i in 12:
		_patch(maker, i, Vector2(0.0, MIDDLE), Color.WHITE)
	_face.mesh = maker.commit()
	for i in 12:
		var label := Label3D.new()
		label.text = str(NUMBERS[i])
		label.font_size = 96
		label.pixel_size = 0.00155
		label.outline_size = 0
		label.modulate = Color.WHITE
		label.position = Vector3(sin(i * WEDGE) * 1.135, cos(i * WEDGE) * 1.135, 0.01)
		add_child(label)


## One field: wedge `i` between two radii, a hair smaller all round.
static func _patch(maker: SurfaceTool, i: int, radii: Vector2, color: Color, up := 0.0) -> void:
	var low := maxf(0.0, radii.x + (GAP if radii.x > 0.0 else 0.0))
	var high := radii.y - GAP
	var steps := 5
	maker.set_color(color)
	for s in steps:
		var a := (i - 0.5 + float(s) / steps) * WEDGE
		var b := (i - 0.5 + float(s + 1) / steps) * WEDGE
		if s == 0 and low > 0.0:
			a += GAP / low * 0.6
		if s == steps - 1 and low > 0.0:
			b -= GAP / low * 0.6
		var p := [Vector3(sin(a) * low, cos(a) * low, up), Vector3(sin(a) * high, cos(a) * high, up),
			Vector3(sin(b) * high, cos(b) * high, up), Vector3(sin(b) * low, cos(b) * low, up)]
		for k in [0, 1, 2, 0, 2, 3]:
			maker.add_vertex(p[k])


## What a dart at this point counts: [points, times, number]. Zero is beside.
static func value(at: Vector2) -> Array[int]:
	var far := at.length()
	if far > DOUBLE.y:
		return [0, 0, 0]
	if far <= MIDDLE:
		return [25, 1, 25]
	var number := NUMBERS[posmod(roundi(atan2(at.x, at.y) / WEDGE), 12)]
	var times := 3 if far >= TRIPLE.x and far <= TRIPLE.y else 2 if far >= DOUBLE.x else 1
	return [number * times, times, number]


## Every place worth aiming at: the middles of all fields.
static func places() -> PackedVector2Array:
	var found := PackedVector2Array([Vector2.ZERO])
	for i in 12:
		var way := Vector2(sin(i * WEDGE), cos(i * WEDGE))
		for far: float in [0.36, (TRIPLE.x + TRIPLE.y) / 2.0, 0.765, (DOUBLE.x + DOUBLE.y) / 2.0]:
			found.append(way * far)
	return found


## Marks the fields that bring exactly this many: coloured, with a black spot.
func mark(left: int, shown: bool) -> void:
	_gold.visible = false
	if not shown or left > 36:
		return
	var maker := SurfaceTool.new()
	maker.begin(Mesh.PRIMITIVE_TRIANGLES)
	maker.set_smooth_group(-1)  # every face is flat
	var any := false
	for i in 12:
		for ring in [[1, Vector2(MIDDLE, TRIPLE.x)], [3, TRIPLE], [1, Vector2(TRIPLE.y, DOUBLE.x)], [2, DOUBLE]]:
			if NUMBERS[i] * ring[0] == left:
				any = true
				_patch(maker, i, ring[1], Color.BLACK)
				_patch(maker, i, ring[1] + Vector2(0.012, -0.012), Ui.ACCENT, 0.008)
				_spot(maker, Vector2(sin(i * WEDGE), cos(i * WEDGE)) * (ring[1].x + ring[1].y) / 2.0)
	if left == 25:
		any = true
		for i in 12:
			_patch(maker, i, Vector2(0, MIDDLE - 0.012), Ui.ACCENT, 0.008)
		_spot(maker, Vector2.ZERO)
	if any:
		_gold.mesh = maker.commit()
		_gold.visible = true


static func _spot(maker: SurfaceTool, at: Vector2) -> void:
	maker.set_color(Color.BLACK)
	for i in 8:
		for by: Vector2 in [Vector2.ZERO, Vector2.from_angle(-i * TAU / 8.0), Vector2.from_angle(-(i + 1) * TAU / 8.0)]:
			maker.add_vertex(Vector3(at.x + by.x * 0.026, at.y + by.y * 0.026, 0.016))
