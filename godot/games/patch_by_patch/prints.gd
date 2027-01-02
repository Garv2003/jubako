extends RefCounted
## Eight printed cloths in greys, each patch drawn in few calls.

const Shapes := preload("res://shared/shapes.gd")

const COUNT := 8
## The ground and the print of each.
const INKS := [[0.62, 0.45], [0.4, 0.56], [0.74, 0.55], [0.34, 0.5], [0.55, 0.72], [0.68, 0.86], [0.46, 0.3], [0.8, 0.62]]


static func draw(canvas: CanvasItem, kind: int, rect: Rect2, unit: float, thread: Color) -> void:
	var ground := Color(INKS[kind][0], INKS[kind][0], INKS[kind][0])
	var ink := Color(INKS[kind][1], INKS[kind][1], INKS[kind][1])
	canvas.draw_rect(rect.grow(2.5), Color(0.03, 0.03, 0.03))
	canvas.draw_rect(rect, ground)
	var gap := unit / 4.0
	match kind:
		0:  # broad stripes
			canvas.draw_multiline(_down(rect, gap * 2.0), ink, gap)
		1:  # dots, every second row moved by half
			var row := 0
			var y := rect.position.y + gap
			while y < rect.end.y - gap * 0.4:
				var x := rect.position.x + gap * (1.0 if row % 2 == 0 else 2.0)
				while x < rect.end.x - gap * 0.4:
					Shapes.disc(canvas, Vector2(x, y), gap * 0.27, ink)
					x += gap * 2.0
				y += gap
				row += 1
		2:  # slanting stripes
			canvas.draw_multiline(_slant(rect, gap * 1.6), ink, gap * 0.45)
		3:  # boards across
			canvas.draw_multiline(_across(rect, gap), ink, gap * 0.28)
		4:  # big checks
			canvas.draw_multiline(_down(rect, gap * 2.0), Color(ink, 0.55), gap)
			canvas.draw_multiline(_across(rect, gap * 2.0), Color(ink, 0.55), gap)
		5:  # little crosses
			var lines := PackedVector2Array()
			var arm := gap * 0.3
			for y in range(1, roundi(rect.size.y / gap), 2):
				for x in range(1, roundi(rect.size.x / gap), 2):
					var at := rect.position + Vector2(x, y) * gap
					lines.append_array([at - Vector2(arm, 0), at + Vector2(arm, 0), at - Vector2(0, arm), at + Vector2(0, arm)])
			canvas.draw_multiline(lines, ink, gap * 0.22)
		6:  # a net
			canvas.draw_multiline(_slant(rect, gap * 2.0), ink, gap * 0.2)
			canvas.draw_multiline(_slant(rect, gap * 2.0, true), ink, gap * 0.2)
		7:  # waves
			var lines := PackedVector2Array()
			for row in range(1, roundi(rect.size.y / gap / 1.5) + 1):
				var y := rect.position.y + row * gap * 1.5 - gap * 0.75
				if y > rect.end.y - gap * 0.5:
					break
				var steps := roundi(rect.size.x / gap)
				var wide := rect.size.x / steps
				for x in steps:
					var up := gap * (0.28 if x % 2 else -0.28)
					lines.append_array([Vector2(rect.position.x + x * wide, y + up), Vector2(rect.position.x + (x + 1) * wide, y - up)])
			canvas.draw_multiline(lines, ink, gap * 0.25)
	# The hem, a little in from the edge, sewn with one thread.
	var hem := rect.grow(-unit * 0.085)
	canvas.draw_multiline(stitches(hem, unit * 0.13), Color(0.03, 0.03, 0.03), 8.0)
	canvas.draw_multiline(stitches(hem, unit * 0.13), thread, 4.0)


## Dashes round a rectangle that meet in every corner.
static func stitches(rect: Rect2, long: float) -> PackedVector2Array:
	var found := PackedVector2Array()
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var count := maxi(1, roundi((a.distance_to(b) / long - 1.0) / 2.0)) * 2 + 1
		for j in range(0, count, 2):
			found.append(a.lerp(b, j / float(count)))
			found.append(a.lerp(b, (j + 1.0) / count))
	return found


static func _down(rect: Rect2, gap: float) -> PackedVector2Array:
	var lines := PackedVector2Array()
	var count := roundi(rect.size.x / gap)
	for i in count:
		var x := rect.position.x + (i + 0.5) * rect.size.x / count
		lines.append_array([Vector2(x, rect.position.y), Vector2(x, rect.end.y)])
	return lines


static func _across(rect: Rect2, gap: float) -> PackedVector2Array:
	var lines := PackedVector2Array()
	var count := roundi(rect.size.y / gap)
	for i in count:
		var y := rect.position.y + (i + 0.5) * rect.size.y / count
		lines.append_array([Vector2(rect.position.x, y), Vector2(rect.end.x, y)])
	return lines


static func _slant(rect: Rect2, gap: float, other := false) -> PackedVector2Array:
	var lines := PackedVector2Array()
	# Kept a little inside, as the ends of a thick slanting line stick out.
	var box := rect.grow(-3.0)
	var sum := gap * 0.5
	while sum < box.size.x + box.size.y:
		var a := Vector2(maxf(0.0, sum - box.size.y), minf(sum, box.size.y))
		var b := Vector2(minf(sum, box.size.x), maxf(0.0, sum - box.size.x))
		if other:
			a.x = box.size.x - a.x
			b.x = box.size.x - b.x
		lines.append_array([box.position + a, box.position + b])
		sum += gap
	return lines
