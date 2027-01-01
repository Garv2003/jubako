extends RefCounted
## Cars and lorries made by code. They look along x, stand on y = 0, and each is
## one mesh. `paint()` gives the colour; the wheels are apart, so they can turn.

const Clay := preload("res://shared/stage/clay.gd")
const Ui := preload("res://shared/ui.gd")
const LookOf := preload("res://shared/stage/motor.gdshader")

const PAINT := Color(1, 1, 1, 1.0)
const CLOTH := Color(1, 1, 1, 0.9)
const PLAIN := Color(0.8, 0.8, 0.8, 0.8)
const RUBBER := Color(0.13, 0.13, 0.13, 0.8)
const BLACK := Color(0.05, 0.05, 0.05, 0.8)
const GLASS := Color(0, 0, 0, 0.7)
const METAL := Color(0.75, 0.75, 0.75, 0.6)
const LAMP := Color(1, 1, 1, 0.5)
const TAIL := Color(1, 1, 1, 0.4)

static var _made := {}


static func paint(tint: Color) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = LookOf
	look.set_shader_parameter("tint", tint)
	return look


static func node(mesh: Mesh, look: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = look
	made.position = at
	return made


static func _slanted(clay: Clay, at: Vector3, size: Vector3, turn: float, ink: Color) -> void:
	clay.add(Clay.rounded(size, 0.0), Transform3D(Basis(Vector3.BACK, turn), at), ink)


## A tyre with a rim of five spokes, turning round z.
static func wheel(r: float, thick: float) -> ArrayMesh:
	var key := ["wheel", r, thick]
	if not _made.has(key):
		var it := Clay.new()
		it.wheel(Vector3.ZERO, r, thick * 0.76, RUBBER)
		it.wheel(Vector3.ZERO, r * 0.93, thick, RUBBER)
		for side: float in [-1.0, 1.0]:
			var out := side * thick * 0.5
			it.wheel(Vector3(0, 0, out), r * 0.66, thick * 0.06, METAL)
			for i in 5:
				var way := Vector2.from_angle(i * TAU / 5.0) * r * 0.40
				it.wheel(Vector3(way.x, way.y, out), r * 0.15, thick * 0.10, BLACK)
			it.wheel(Vector3(0, 0, out), r * 0.15, thick * 0.16, METAL)
		_made[key] = it.mesh()
	return _made[key]


## A low sports car, one unit long.
static func racer() -> ArrayMesh:
	if not _made.has("racer"):
		var it := Clay.new()
		it.loft([[-0.50, 0.20, 0.08, 0.20], [-0.47, 0.225, 0.06, 0.235], [-0.30, 0.250, 0.05, 0.245], [-0.12, 0.222, 0.05, 0.225],
				[0.10, 0.218, 0.05, 0.205], [0.28, 0.246, 0.05, 0.205], [0.42, 0.222, 0.05, 0.165], [0.49, 0.17, 0.06, 0.12], [0.51, 0.13, 0.07, 0.10]], 3.4, PAINT)
		it.loft([[-0.36, 0.12, 0.18, 0.232], [-0.22, 0.165, 0.18, 0.31], [-0.06, 0.168, 0.18, 0.325], [0.06, 0.170, 0.18, 0.295], [0.20, 0.15, 0.17, 0.20]], 2.8, GLASS)
		it.loft([[-0.25, 0.115, 0.29, 0.312], [-0.20, 0.130, 0.29, 0.326], [-0.04, 0.130, 0.29, 0.334], [0.02, 0.118, 0.29, 0.322]], 4.0, PAINT)
		for side: float in [-1.0, 1.0]:
			for x: float in [-0.30, 0.28]:
				it.wheel(Vector3(x, 0.10, side * 0.236), 0.118, 0.03, BLACK)
			it.ball(Vector3(0.435, 0.135, side * 0.145), Vector3(0.045, 0.022, 0.045), LAMP)
			it.box(Vector3(-0.50, 0.18, side * 0.13), Vector3(0.02, 0.028, 0.09), 0.0, TAIL)
			it.ball(Vector3(0.09, 0.235, side * 0.235), Vector3(0.022, 0.018, 0.03), PAINT)
			it.box(Vector3(-0.44, 0.27, side * 0.15), Vector3(0.05, 0.08, 0.015), 0.0, BLACK)
			it.box(Vector3(0.24, 0.212, side * 0.07), Vector3(0.10, 0.008, 0.035), 0.0, BLACK)
		it.box(Vector3(-0.46, 0.315, 0), Vector3(0.09, 0.018, 0.44), 0.0, PAINT)
		it.box(Vector3(0.47, 0.055, 0), Vector3(0.10, 0.015, 0.38), 0.0, BLACK)
		_made.racer = it.mesh()
	return _made.racer


## The cab of a lorry, `long` and `wide`, from `low` to `high`, its middle at x = 0.
static func cab(long: float, wide: float, low: float, high: float) -> ArrayMesh:
	var key := ["cab", long, wide, low, high]
	if _made.has(key):
		return _made[key]
	var it := Clay.new()
	var w := wide / 2.0
	var h := high - low
	var l := long / 2.0
	var nose := low + h * 0.50
	it.loft([[-l, w * 0.95, low, high - h * 0.04], [-l * 0.9, w, low, high], [l * 0.25, w, low, high], [l * 0.48, w * 0.99, low, high - h * 0.10],
			[l * 0.90, w * 0.97, low, nose + h * 0.04], [l, w * 0.93, low + h * 0.03, nose - h * 0.03]], 8.0, PAINT)
	# The windscreen lies on the slope from the roof to the nose.
	var top := Vector3(l * 0.42, high - h * 0.10, 0)
	var foot := Vector3(l * 0.90, nose + h * 0.07, 0)
	_slanted(it, (top + foot) / 2.0 + Vector3(0.02, 0.02, 0), Vector3(top.distance_to(foot), 0.03, wide * 0.84), atan2(foot.y - top.y, foot.x - top.x), GLASS)
	for side: float in [-1.0, 1.0]:
		it.box(Vector3(-l * 0.08, low + h * 0.70, side * w), Vector3(long * 0.44, h * 0.30, 0.03), 0.0, GLASS)
		it.box(Vector3(-l * 0.58, low + h * 0.48, side * w), Vector3(0.02, h * 0.80, 0.015), 0.0, BLACK)
		it.box(Vector3(-l * 0.38, low + h * 0.44, side * (w + 0.01)), Vector3(long * 0.12, h * 0.03, 0.03), 0.0, METAL)
		it.ball(Vector3(l * 0.98, low + h * 0.16, side * w * 0.70), Vector3(0.05, h * 0.075, w * 0.16), LAMP)
		it.pill(Vector3(l * 0.5, low + h * 0.80, side * w), Vector3(l * 0.62, low + h * 0.80, side * (w + 0.10)), 0.018, BLACK)
		it.box(Vector3(l * 0.62, low + h * 0.74, side * (w + 0.11)), Vector3(0.05, h * 0.24, 0.09), 0.02, BLACK)
		it.pill(Vector3(-l * 1.06, low + h * 0.2, side * w * 0.80), Vector3(-l * 1.06, high + h * 0.14, side * w * 0.80), 0.045, METAL)
	for i in 4:
		it.box(Vector3(l * 1.0, low + h * (0.20 + i * 0.07), 0), Vector3(0.03, h * 0.035, wide * 0.44), 0.0, METAL if i % 2 == 0 else BLACK)
	it.box(Vector3(l * 1.02, low + h * 0.03, 0), Vector3(0.09, h * 0.12, wide * 0.98), 0.03, METAL)
	for i in 5:
		it.ball(Vector3(l * 0.22, high + 0.01, (i - 2) * wide * 0.17), Vector3(0.05, 0.03, 0.04), TAIL)
	# A shield that leads the wind over the load.
	it.loft([[-l * 0.95, w * 0.80, high - 0.03, high + h * 0.15], [-l * 0.5, w * 0.78, high - 0.03, high + h * 0.12], [l * 0.02, w * 0.62, high - 0.03, high + 0.01]], 5.0, PAINT)
	_made[key] = it.mesh()
	return _made[key]


## The box of a trailer: ribs all round, a frame, doors and lamps behind (-x).
static func container(long: float, wide: float, low: float, high: float, lamps := true) -> ArrayMesh:
	var key := ["box", long, wide, low, high, lamps]
	if _made.has(key):
		return _made[key]
	var it := Clay.new()
	var mid := (low + high) / 2.0
	var tall := high - low
	it.box(Vector3(0, mid, 0), Vector3(long, tall, wide) * 0.975, 0.0, Color(0.80, 0.80, 0.80))
	var ribs := int(long / 0.17)
	for i in ribs:
		var x := (i + 0.5) / ribs * long - long / 2.0
		it.box(Vector3(x, high - tall * 0.0125, 0), Vector3(long / ribs * 0.5, 0.025, wide * 0.94), 0.0, PAINT)
		for side: float in [-1.0, 1.0]:
			it.box(Vector3(x, mid, side * wide * 0.4925), Vector3(long / ribs * 0.5, tall * 0.9, 0.025), 0.0, PAINT)
	for side: float in [-1.0, 1.0]:
		for y: float in [low + 0.025, high - 0.02]:
			it.box(Vector3(0, y, side * (wide / 2.0 - 0.02)), Vector3(long, 0.055, 0.055), 0.0, PAINT)
		for end: float in [-1.0, 1.0]:
			it.box(Vector3(end * (long / 2.0 - 0.02), mid, side * (wide / 2.0 - 0.02)), Vector3(0.055, tall, 0.055), 0.0, PAINT)
			it.box(Vector3(end * (long / 2.0 - 0.02), high - 0.02, 0), Vector3(0.055, 0.055, wide), 0.0, PAINT)
		it.pill(Vector3(-long / 2.0 - 0.01, low + 0.06, side * 0.12), Vector3(-long / 2.0 - 0.01, high - 0.06, side * 0.12), 0.012, METAL)
		if lamps:
			it.box(Vector3(-long / 2.0 - 0.01, low - 0.02, side * wide * 0.38), Vector3(0.04, 0.06, wide * 0.18), 0.0, TAIL)
	_made[key] = it.mesh()
	return _made[key]


## Frame under a lorry, from x = `from` to `to`.
static func frame(from: float, to: float, wide: float, high: float) -> ArrayMesh:
	var key := ["frame", from, to, wide, high]
	if not _made.has(key):
		var it := Clay.new()
		var mid := (from + to) / 2.0
		for side: float in [-1.0, 1.0]:
			it.box(Vector3(mid, high, side * wide * 0.22), Vector3(to - from, 0.10, 0.07), 0.0, METAL)
			it.pill(Vector3(mid - 0.14, high - 0.07, side * wide * 0.38), Vector3(mid + 0.14, high - 0.07, side * wide * 0.38), 0.085, METAL)
		for i in 5:
			it.box(Vector3(lerpf(from, to, (i + 0.5) / 5.0), high, 0), Vector3(0.06, 0.08, wide * 0.5), 0.0, RUBBER)
		_made[key] = it.mesh()
	return _made[key]


## Light of two lamps on the ground, from x = 0 forwards.
static func beams(long: float, apart: float, power := 0.30) -> MeshInstance3D:
	var drawn := SurfaceTool.new()
	drawn.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		for i in 8:
			for k in 6:
				for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var far := (i + corner.x) / 8.0
					var across := (k + corner.y) / 3.0 - 1.0
					var light := power * (1.0 - across * across) * (1.0 - far) * minf(1.0, far * 8.0 + 0.5)
					drawn.set_color(Color(light, light, light))
					drawn.add_vertex(Vector3(far * long, 0, side * apart / 2.0 + across * lerpf(apart * 0.25, long * 0.30, far)))
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.vertex_color_use_as_albedo = true
	var made := node(drawn.commit(), look)
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made


## A car from above for a flat game, in the middle of the picture and looking
## along x: shadow, body, glass, lamps and their light.
static func flat(canvas: CanvasItem, long: float, wide: float, ink: Color, van := false) -> void:
	var l := long / 2.0
	var w := wide / 2.0
	for side: float in [-1.0, 1.0]:
		var at := Vector2(l * 0.94, side * w * 0.62)
		canvas.draw_polygon(PackedVector2Array([at, at + Vector2(long * 0.9, -w * 0.75), at + Vector2(long * 0.9, w * 0.75)]),
				PackedColorArray([Color(1, 1, 1, 0.34), Color(1, 1, 1, 0), Color(1, 1, 1, 0)]))
	canvas.draw_colored_polygon(_outline(l + 3, w + 3, van, Vector2(5, 7)), Color(0, 0, 0, 0.55))
	for x: float in [-0.58, 0.56]:
		canvas.draw_rect(Rect2(x * l - l * 0.17, -w * 1.09, l * 0.34, w * 2.18), Color(0.03, 0.03, 0.03))
	canvas.draw_colored_polygon(_outline(l, w, van), ink.darkened(0.28))
	canvas.draw_colored_polygon(_outline(l * 0.97, w * 0.84, van), ink)
	var glass := Color(0.06, 0.06, 0.06)
	if van:
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(l * 0.44, -w * 0.74), Vector2(l * 0.72, -w * 0.64), Vector2(l * 0.72, w * 0.64), Vector2(l * 0.44, w * 0.74)]), glass)
		for i in 5:
			canvas.draw_line(Vector2(l * (-0.84 + i * 0.25), -w * 0.72), Vector2(l * (-0.84 + i * 0.25), w * 0.72), ink.darkened(0.16), 2.0)
	else:
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(l * 0.06, -w * 0.62), Vector2(l * 0.36, -w * 0.76), Vector2(l * 0.36, w * 0.76), Vector2(l * 0.06, w * 0.62)]), glass)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(-l * 0.48, -w * 0.62), Vector2(-l * 0.70, -w * 0.70), Vector2(-l * 0.70, w * 0.70), Vector2(-l * 0.48, w * 0.62)]), glass)
		for side: float in [-1.0, 1.0]:
			canvas.draw_rect(Rect2(-l * 0.44, side * w * 0.76 - w * 0.07, l * 0.48, w * 0.14), glass)
		canvas.draw_line(Vector2(l * 0.42, 0), Vector2(l * 0.9, 0), ink.darkened(0.16), 2.0)
	canvas.draw_line(Vector2(l * 0.10, -w * 0.3), Vector2(l * 0.32, -w * 0.44), Color(1, 1, 1, 0.4), 2.0)
	for side: float in [-1.0, 1.0]:
		canvas.draw_circle(Vector2(l * 0.90, side * w * 0.60), w * 0.15, Color.WHITE)
		canvas.draw_rect(Rect2(-l * 0.98, side * w * 0.62 - w * 0.14, l * 0.08, w * 0.28), Color(0.02, 0.02, 0.02) if van else Ui.ACCENT)


static func _outline(l: float, w: float, van: bool, by := Vector2.ZERO) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 28:
		var way := Vector2.from_angle(TAU * i / 28.0)
		var square := 0.22 if van else 0.36
		points.append(by + Vector2(signf(way.x) * pow(absf(way.x), square) * l, signf(way.y) * pow(absf(way.y), square * 0.9) * w))
	return points
