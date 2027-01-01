extends RefCounted
## Characters drawn in black, white and the accent. Each is made of smooth
## outlines in a small space of its own: 1.0 is its size, x is ahead, y is to its
## right. They never touch the canvas' transform, so games can use their own.

const INK := Color.BLACK
const GREY := Color(0.62, 0.62, 0.62)

static var _smooth := {}


## Where a figure stands, which way it looks and how big it is.
static func place(at: Vector2, angle: float, size: float) -> Transform2D:
	return Transform2D(angle, Vector2(size, size), 0.0, at)


## A filled outline through the given points, rounded between them.
static func blob(canvas: CanvasItem, where: Transform2D, points: PackedVector2Array, color: Color, edge := 0.0, edge_color := INK) -> void:
	var line: PackedVector2Array = where * _round(points)
	if edge > 0.0:
		canvas.draw_polyline(line, edge_color, edge * 2.0, true)
	canvas.draw_colored_polygon(line.slice(0, -1), color)
	canvas.draw_polyline(line, color, 1.0, true)


static func oval(canvas: CanvasItem, where: Transform2D, at: Vector2, half: Vector2, color: Color, edge := 0.0, edge_color := INK) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at + Vector2.from_angle(TAU * i / 8.0) * half)
	blob(canvas, where, points, color, edge, edge_color)


## A soft line, thick at its start and thin at its end.
static func tail(canvas: CanvasItem, where: Transform2D, points: PackedVector2Array, thick: float, color: Color, edge := 0.0) -> void:
	var line := where * _open(points)
	var size := where.get_scale().x
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in line.size():
		var along := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal()
		var wide := thick * size * lerpf(0.5, 0.2, float(i) / (line.size() - 1))
		left.append(line[i] + along * wide)
		right.append(line[i] - along * wide)
	right.reverse()
	left.append_array(right)
	left.append(left[0])
	var end := thick * size * 0.2
	if edge > 0.0:
		canvas.draw_polyline(left, INK, edge * 2.0, true)
		canvas.draw_circle(line[-1], end + edge, INK, true, -1.0, true)
	# As plain triangles: a sharp bend folds the shape, which a polygon cannot be.
	var order := PackedInt32Array()
	var last := line.size() * 2 - 1
	for i in line.size() - 1:
		order.append_array([i, i + 1, last - i, i + 1, last - i - 1, last - i])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), order, left, PackedColorArray([color]))
	canvas.draw_polyline(left, color, 1.0, true)
	canvas.draw_circle(line[-1], end, color, true, -1.0, true)

## An eye that looks along `look`, from 0 (shut) to 1 (wide open).
static func eye(canvas: CanvasItem, where: Transform2D, at: Vector2, r: float, look: Vector2, open := 1.0) -> void:
	if open <= 0.15:
		canvas.draw_line(where * (at - Vector2(0, r)), where * (at + Vector2(0, r)), INK, r * 0.6 * where.get_scale().x, true)
		return
	oval(canvas, where, at, Vector2(r, r), Color.WHITE, r * 0.3 * where.get_scale().x)
	canvas.draw_circle(where * (at + look * r * 0.35), r * 0.58 * where.get_scale().x, INK, true, -1.0, true)


## Seen from above. `step` swings from -1 to 1 while it runs.
static func mouse(canvas: CanvasItem, where: Transform2D, ink: Color, step := 0.0) -> void:
	tail(canvas, where, [Vector2(-0.28, 0), Vector2(-0.42, 0.09 * step), Vector2(-0.56, -0.11 * step), Vector2(-0.70, 0.08 * step)], 0.09, ink)
	for side: float in [-1.0, 1.0]:
		oval(canvas, where, Vector2(0.10 + 0.07 * step * side, 0.20 * side), Vector2(0.09, 0.05), ink)
		oval(canvas, where, Vector2(-0.22 - 0.07 * step * side, 0.22 * side), Vector2(0.11, 0.06), ink)
	blob(canvas, where, [Vector2(-0.33, 0), Vector2(-0.24, -0.20), Vector2(0.0, -0.20), Vector2(0.26, -0.11), Vector2(0.45, 0), Vector2(0.26, 0.11), Vector2(0.0, 0.20), Vector2(-0.24, 0.20)], ink)
	for side: float in [-1.0, 1.0]:
		oval(canvas, where, Vector2(0.06, 0.21 * side), Vector2(0.12, 0.13), ink, 0.025 * where.get_scale().x)
		oval(canvas, where, Vector2(0.07, 0.22 * side), Vector2(0.06, 0.07), INK)
		oval(canvas, where, Vector2(0.27, 0.07 * side), Vector2(0.035, 0.035), INK)
		for hair: float in [0.10, 0.24]:
			canvas.draw_line(where * Vector2(0.38, 0.03 * side), where * Vector2(0.34, hair * side), ink, 1.5, true)
	oval(canvas, where, Vector2(0.44, 0), Vector2(0.045, 0.045), INK)


## A night guard from the front, with a lamp held out towards `angle`.
static func guard(canvas: CanvasItem, at: Vector2, size: float, angle: float, asleep: bool) -> void:
	var where := place(at, 0.0, size)
	var line := 0.05 * size
	var look := Vector2.from_angle(angle)
	var side := 1.0 if look.x >= 0.0 else -1.0
	for leg: float in [-1.0, 1.0]:
		oval(canvas, where, Vector2(0.11 * leg, 0.41), Vector2(0.11, 0.07), GREY, line)
	blob(canvas, where, [Vector2(-0.22, 0.02), Vector2(-0.26, 0.26), Vector2(-0.20, 0.38), Vector2(0.20, 0.38), Vector2(0.26, 0.26), Vector2(0.22, 0.02), Vector2(0, -0.06)], Color.WHITE, line)
	canvas.draw_line(where * Vector2(-0.23, 0.25), where * Vector2(0.23, 0.25), INK, line, true)
	canvas.draw_line(where * Vector2(0, 0.06), where * Vector2(0, 0.25), INK, line * 0.7, true)
	tail(canvas, where, [Vector2(-0.20 * side, 0.06), Vector2(-0.30 * side, 0.16), Vector2(-0.27 * side, 0.27)], 0.14, Color.WHITE, line)
	oval(canvas, where, Vector2(0, -0.14), Vector2(0.22, 0.19), Color.WHITE, line)
	if asleep:
		for eye_side: float in [-1.0, 1.0]:
			canvas.draw_arc(where * Vector2(0.09 * eye_side, -0.13), 0.05 * size, 0.2, PI - 0.2, 8, INK, line * 0.8, true)
	elif look.y > -0.75:
		for eye_side: float in [-1.0, 1.0]:
			oval(canvas, where, Vector2(0.08 * eye_side, -0.11) + look * Vector2(0.07, 0.02), Vector2(0.03, 0.045), INK)
		canvas.draw_line(where * (Vector2(-0.08, -0.02) + look * 0.05), where * (Vector2(0.08, -0.02) + look * 0.05), INK, line, true)
	# A flat cap, wider at the top, with a badge and a peak.
	blob(canvas, where, [Vector2(-0.22, -0.24), Vector2(-0.31, -0.40), Vector2(0, -0.50), Vector2(0.31, -0.40), Vector2(0.22, -0.24), Vector2(0, -0.22)], GREY, line)
	oval(canvas, where, Vector2(0, -0.36), Vector2(0.05, 0.055), Color.WHITE)
	oval(canvas, where, Vector2(look.x * 0.06, -0.23), Vector2(0.25, 0.04), INK)
	if not asleep:
		var hand := Vector2(0.20 * side, 0.10) + look * 0.20
		tail(canvas, where, [Vector2(0.18 * side, 0.06), (Vector2(0.24 * side, 0.12) + hand) / 2.0, hand], 0.14, Color.WHITE, line)
		var lamp := Transform2D(angle, Vector2(size, size), 0.0, where * hand)
		blob(canvas, lamp, [Vector2(-0.06, -0.05), Vector2(0.10, -0.06), Vector2(0.20, -0.11), Vector2(0.22, 0), Vector2(0.20, 0.11), Vector2(0.10, 0.06), Vector2(-0.06, 0.05)], GREY, line)


## A cat on tiptoe, from the front. `step` swings from -1 to 1 while it walks.
static func cat(canvas: CanvasItem, at: Vector2, size: float, look: Vector2, ink: Color, step := 0.0) -> void:
	var where := place(at + Vector2(0, -absf(step) * size * 0.05), step * 0.10, size)
	var line := 0.05 * size
	var side := -1.0 if look.x > 0.0 else 1.0
	tail(canvas, where, [Vector2(0.14 * side, 0.30), Vector2(0.36 * side, 0.30), Vector2(0.43 * side, 0.08), Vector2((0.34 - 0.08 * step) * side, -0.10)], 0.13, ink, line)
	for leg: float in [-1.0, 1.0]:
		oval(canvas, where, Vector2(0.11 * leg, 0.41 - maxf(0.0, step * leg) * 0.08), Vector2(0.10, 0.07), Color.WHITE, line)
	blob(canvas, where, [Vector2(-0.15, 0.04), Vector2(-0.22, 0.26), Vector2(-0.15, 0.39), Vector2(0.15, 0.39), Vector2(0.22, 0.26), Vector2(0.15, 0.04)], ink, line)
	if look.y > -0.75:
		oval(canvas, where, Vector2(0, 0.25), Vector2(0.11, 0.12), Color.WHITE)
	for ear: float in [-1.0, 1.0]:
		var tip: PackedVector2Array = where * PackedVector2Array([Vector2(0.30 * ear, -0.14), Vector2(0.28 * ear, -0.52), Vector2(0.03 * ear, -0.31)])
		canvas.draw_polyline(tip + PackedVector2Array([tip[0], tip[1]]), INK, line * 2.0, true)
		canvas.draw_colored_polygon(tip, ink)
		canvas.draw_colored_polygon(where * PackedVector2Array([Vector2(0.24 * ear, -0.28), Vector2(0.245 * ear, -0.42), Vector2(0.13 * ear, -0.33)]), INK)
	oval(canvas, where, Vector2(0, -0.13), Vector2(0.31, 0.23), ink, line)
	if look.y <= -0.75:
		return
	# The band of a thief, with the eyes in it.
	var turn := look * Vector2(0.05, 0.02)
	blob(canvas, where, [Vector2(-0.30, -0.15), Vector2(-0.14, -0.26), Vector2(0, -0.22), Vector2(0.14, -0.26), Vector2(0.30, -0.15), Vector2(0.14, -0.05), Vector2(0, -0.10), Vector2(-0.14, -0.05)], INK)
	for eye_side: float in [-1.0, 1.0]:
		oval(canvas, where, Vector2(0.13 * eye_side, -0.155) + turn, Vector2(0.065, 0.07), Color.WHITE)
		oval(canvas, where, Vector2(0.13 * eye_side, -0.15) + turn * 1.7, Vector2(0.025, 0.05), INK)
	oval(canvas, where, Vector2(0, -0.03) + turn, Vector2(0.035, 0.025), INK)


## Somebody in a hard hat, from the front, who leans the way they push.
static func worker(canvas: CanvasItem, at: Vector2, size: float, look: Vector2, ink: Color, push := 0.0) -> void:
	var where := place(at, look.x * push * 0.16, size)
	var line := 0.045 * size
	for side: float in [-1.0, 1.0]:
		blob(canvas, where, [Vector2(0.05 * side, 0.20), Vector2(0.07 * side, 0.43), Vector2(0.24 * side, 0.44), Vector2(0.23 * side, 0.20)], Color.WHITE, line)
	# Overalls with a pocket.
	blob(canvas, where, [Vector2(-0.24, 0.0), Vector2(-0.28, 0.24), Vector2(-0.16, 0.34), Vector2(0.16, 0.34), Vector2(0.28, 0.24), Vector2(0.24, 0.0), Vector2(0.0, -0.08)], ink, line)
	canvas.draw_line(where * Vector2(-0.09, 0.19), where * Vector2(0.09, 0.19), INK, line, true)
	for side: float in [-1.0, 1.0]:
		var hand := Vector2(0.33 * side, 0.15) + look * Vector2(0.06, 0.12) + look * push * 0.10
		if look.x != 0.0:
			hand = Vector2(look.x * (0.36 + push * 0.08), 0.02 + 0.13 * side)
		tail(canvas, where, [Vector2(0.20 * side, 0.03), (Vector2(0.28 * side, 0.08) + hand) / 2.0, hand], 0.15, ink, line)
		oval(canvas, where, hand, Vector2(0.07, 0.07), Color.WHITE, line * 0.8)
	oval(canvas, where, Vector2(0, -0.17), Vector2(0.25, 0.22), Color.WHITE, line)
	if look.y >= 0.0:
		for side: float in [-1.0, 1.0]:
			oval(canvas, where, Vector2(0.09 * side, -0.14) + look * Vector2(0.07, 0.03), Vector2(0.032, 0.05), INK)
		canvas.draw_line(where * (Vector2(-0.05, -0.03) + look * 0.05), where * (Vector2(0.05, -0.03) + look * 0.05), INK, line * 0.8, true)
	# The hat: a dome, a ridge and a brim.
	blob(canvas, where, [Vector2(-0.26, -0.24), Vector2(-0.22, -0.42), Vector2(0, -0.50), Vector2(0.22, -0.42), Vector2(0.26, -0.24), Vector2(0, -0.27)], ink, line)
	canvas.draw_line(where * Vector2(0, -0.47), where * Vector2(0, -0.31), INK, line * 0.8, true)
	oval(canvas, where, Vector2(look.x * 0.05, -0.25), Vector2(0.32, 0.045), ink, line * 0.8)


## Somebody waiting, from the front, 1.0 tall, with room for a sign on the
## chest. `kind` picks the hair or hat, so a crowd is made of people.
static func passenger(canvas: CanvasItem, at: Vector2, size: float, ink: Color, kind: int) -> void:
	var where := place(at, 0.0, size)
	var line := 0.035 * size
	blob(canvas, where, [Vector2(-0.20, -0.06), Vector2(-0.35, 0.04), Vector2(-0.38, 0.38), Vector2(-0.30, 0.47), Vector2(0.30, 0.47), Vector2(0.38, 0.38), Vector2(0.35, 0.04), Vector2(0.20, -0.06)], ink, line)
	for side: float in [-1.0, 1.0]:
		canvas.draw_line(where * Vector2(0.27 * side, 0.20), where * Vector2(0.28 * side, 0.45), INK, line, true)
	oval(canvas, where, Vector2(0, -0.24), Vector2(0.20, 0.19), ink, line)
	for side: float in [-1.0, 1.0]:
		oval(canvas, where, Vector2(0.075 * side, -0.21), Vector2(0.024, 0.034), INK)
	canvas.draw_line(where * Vector2(-0.04, -0.12), where * Vector2(0.04, -0.12), INK, line * 0.7, true)
	match kind % 4:
		0:  # short hair
			blob(canvas, where, [Vector2(-0.21, -0.24), Vector2(-0.19, -0.42), Vector2(0, -0.47), Vector2(0.19, -0.42), Vector2(0.21, -0.24), Vector2(0.08, -0.33), Vector2(-0.10, -0.31)], INK)
			blob(canvas, where, [Vector2(-0.16, -0.34), Vector2(-0.13, -0.42), Vector2(0, -0.45), Vector2(0.14, -0.41), Vector2(0.16, -0.34), Vector2(0.02, -0.38)], GREY * ink)
		1:  # a bun
			oval(canvas, where, Vector2(0, -0.47), Vector2(0.085, 0.075), ink, line)
			canvas.draw_line(where * Vector2(-0.17, -0.33), where * Vector2(0.17, -0.33), INK, line * 1.2, true)
		2:  # a cap
			blob(canvas, where, [Vector2(-0.21, -0.30), Vector2(-0.17, -0.43), Vector2(0, -0.48), Vector2(0.17, -0.43), Vector2(0.21, -0.30)], GREY * ink, line)
			blob(canvas, where, [Vector2(-0.05, -0.32), Vector2(0.30, -0.33), Vector2(0.33, -0.29), Vector2(-0.05, -0.27)], GREY * ink, line)
		3:  # long hair
			for side: float in [-1.0, 1.0]:
				blob(canvas, where, [Vector2(0.03 * side, -0.41), Vector2(0.20 * side, -0.35), Vector2(0.25 * side, -0.07), Vector2(0.17 * side, -0.07), Vector2(0.14 * side, -0.26)], GREY * ink, line * 0.8)


## Somebody with a lamp on the helmet, from the front.
static func explorer(canvas: CanvasItem, at: Vector2, size: float, look: Vector2, ink: Color, step := 0.0) -> void:
	var where := place(at + Vector2(0, -absf(step) * size * 0.05), step * 0.08, size)
	var line := 0.05 * size
	for side: float in [-1.0, 1.0]:
		oval(canvas, where, Vector2(0.12 * side, 0.42 - maxf(0.0, step * side) * 0.08), Vector2(0.11, 0.07), Color.WHITE, line)
		oval(canvas, where, Vector2(0.27 * side, 0.20 + 0.05 * step * side), Vector2(0.08, 0.08), Color.WHITE, line)
	blob(canvas, where, [Vector2(-0.19, 0.02), Vector2(-0.24, 0.24), Vector2(-0.18, 0.39), Vector2(0.18, 0.39), Vector2(0.24, 0.24), Vector2(0.19, 0.02)], ink, line)
	for side: float in [-1.0, 1.0]:
		canvas.draw_line(where * Vector2(0.10 * side, 0.06), where * Vector2(0.10 * side, 0.36), INK, line * 0.8, true)
	oval(canvas, where, Vector2(0, -0.12), Vector2(0.26, 0.21), Color.WHITE, line)
	var turn := look.limit_length(1.0) * Vector2(0.08, 0.04)
	for side: float in [-1.0, 1.0]:
		oval(canvas, where, Vector2(0.095 * side, -0.08) + turn, Vector2(0.035, 0.05), INK)
	blob(canvas, where, [Vector2(-0.29, -0.20), Vector2(-0.24, -0.40), Vector2(0, -0.48), Vector2(0.24, -0.40), Vector2(0.29, -0.20), Vector2(0, -0.24)], ink, line)
	oval(canvas, where, Vector2(turn.x, -0.33), Vector2(0.10, 0.10), Color.WHITE, line)
	oval(canvas, where, Vector2(turn.x, -0.33), Vector2(0.045, 0.045), INK)


## A firefly from above, its head up. `flap` swings from -1 to 1.
static func firefly(canvas: CanvasItem, at: Vector2, size: float, ink: Color, flap: float, glow: float) -> void:
	var where := place(at, 0.0, size)
	var line := 0.05 * size
	for side: float in [-1.0, 1.0]:
		for wing: Array in [[Vector2(0.44, -0.16 + flap * 0.07), Vector2(0.24, 0.13)], [Vector2(0.36, 0.08 - flap * 0.05), Vector2(0.17, 0.10)]]:
			oval(canvas, where, wing[0] * Vector2(side, 1.0), wing[1], Color.WHITE, line)
		canvas.draw_polyline(where * PackedVector2Array([Vector2(0.06 * side, -0.38), Vector2(0.13 * side, -0.52), Vector2(0.22 * side, -0.55)]), Color.WHITE, line * 0.8, true)
	oval(canvas, where, Vector2(0, 0.24), Vector2(0.17 + 0.02 * glow, 0.25 + 0.02 * glow), ink, line)
	for y: float in [0.16, 0.29]:
		canvas.draw_line(where * Vector2(-0.13, y), where * Vector2(0.13, y), INK, line * 0.8, true)
	oval(canvas, where, Vector2(0, -0.06), Vector2(0.15, 0.15), GREY, line)
	oval(canvas, where, Vector2(0, -0.28), Vector2(0.17, 0.14), Color.WHITE, line)
	for side: float in [-1.0, 1.0]:
		oval(canvas, where, Vector2(0.075 * side, -0.31), Vector2(0.035, 0.045), INK)


## The head of a snake, and its tongue when it is out (0 to 1).
static func snake_head(canvas: CanvasItem, where: Transform2D, ink: Color, tongue := 0.0) -> void:
	var line := 0.12 * where.get_scale().x
	if tongue > 0.0:
		var tip := 0.95 + 0.45 * tongue
		for side: float in [-1.0, 1.0]:
			canvas.draw_polyline(where * PackedVector2Array([Vector2(0.85, 0), Vector2(tip - 0.16, 0), Vector2(tip, 0.13 * side)]), Color.WHITE, line * 0.7, true)
	blob(canvas, where, [Vector2(0.98, 0), Vector2(0.80, -0.36), Vector2(0.22, -0.66), Vector2(-0.42, -0.52), Vector2(-0.68, 0), Vector2(-0.42, 0.52), Vector2(0.22, 0.66), Vector2(0.80, 0.36)], ink, line)
	for side: float in [-1.0, 1.0]:
		eye(canvas, where, Vector2(0.22, 0.36 * side), 0.19, Vector2(0.9, 0.1 * side))
		oval(canvas, where, Vector2(0.80, 0.12 * side), Vector2(0.04, 0.04), INK)
	blob(canvas, where, [Vector2(0.02, 0), Vector2(-0.22, -0.16), Vector2(-0.44, 0), Vector2(-0.22, 0.16)], INK)


static func _round(points: PackedVector2Array) -> PackedVector2Array:
	var found: Variant = _smooth.get(points)
	if found != null:
		return found
	var line := PackedVector2Array()
	var n := points.size()
	for i in n:
		for k in 6:
			line.append(points[i].cubic_interpolate(points[(i + 1) % n], points[i - 1], points[(i + 2) % n], k / 6.0))
	line.append(line[0])
	# Outlines that move with a step are many; the still ones come back here.
	if _smooth.size() > 400:
		_smooth.clear()
	_smooth[points] = line
	return line


static func _open(points: PackedVector2Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	var last := points.size() - 1
	for i in last:
		for k in 7:
			line.append(points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, last)], k / 7.0))
	line.append(points[last])
	return line
