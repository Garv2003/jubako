extends RefCounted
## A frozen lake as the floor of a game seen from above. The picture comes from
## tools/ice.gd. One call to the graphics card, and lit without a lamp.

const Shapes := preload("res://shared/shapes.gd")
const Picture := preload("res://shared/ice.png")
const SNOW := Color(0.86, 0.88, 0.90)
const ROUND := 72


## A round piece of ice with a wall of snow around it.
static func disc(canvas: CanvasItem, at: Vector2, radius: float, rim := 7.0) -> void:
	Shapes.shadow(canvas, at + Vector2(0.03, 0.05) * radius, radius * 1.16, 0.7)
	_round(canvas, at, radius, rim)


## A rink with round corners.
static func rink(canvas: CanvasItem, rect: Rect2, corner := 24.0, rim := 7.0) -> void:
	var line := PackedVector2Array()
	for i in 4:
		var middle := Vector2(rect.end.x - corner if i in [0, 3] else rect.position.x + corner, rect.end.y - corner if i < 2 else rect.position.y + corner)
		for k in 9:
			line.append(middle + Vector2.from_angle((i + k / 8.0) * PI / 2.0) * corner)
	_fill(canvas, line, rect)
	_rim(canvas, line, rim)


static func _round(canvas: CanvasItem, at: Vector2, radius: float, rim: float) -> void:
	var line := PackedVector2Array()
	for i in ROUND:
		line.append(at + Vector2.from_angle(i * TAU / ROUND) * radius)
	_fill(canvas, line, Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0))
	_rim(canvas, line, rim)


static func _fill(canvas: CanvasItem, line: PackedVector2Array, box: Rect2) -> void:
	# A fan around the middle: a polygon would be cut into triangles in every frame.
	var points := PackedVector2Array([box.get_center()])
	points.append_array(line)
	var spots := PackedVector2Array()
	var long := maxf(box.size.x, box.size.y)
	for point in points:
		spots.append((point - box.get_center()) / long + Vector2(0.5, 0.5))
	var numbers := PackedInt32Array()
	for i in line.size():
		numbers.append_array([0, i + 1, (i + 1) % line.size() + 1])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), numbers, points, PackedColorArray([Color.WHITE]), spots, PackedInt32Array(), PackedFloat32Array(), Picture.get_rid())


static func _rim(canvas: CanvasItem, line: PackedVector2Array, wide: float) -> void:
	if wide <= 0.0:
		return
	var closed := line.duplicate()
	closed.append(line[0])
	closed.append(line[1])
	var under := PackedVector2Array()
	for point in closed:
		under.append(point + Vector2(1.5, 2.5))
	canvas.draw_polyline(under, Color(0, 0, 0, 0.45), wide + 5.0, true)
	canvas.draw_polyline(closed, SNOW, wide, true)
