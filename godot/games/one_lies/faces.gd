extends RefCounted
## Eight animals drawn from a few round shapes, white on black, with or without
## a hat.

const Ui := preload("res://shared/ui.gd")
const Shapes := preload("res://shared/shapes.gd")

enum { CAT, DOG, RABBIT, PIG, BEAR, OWL, FROG, DUCK }
const NAMES := ["cat", "dog", "rabbit", "pig", "bear", "owl", "frog", "duck"]
const GREY := Color(0.55, 0.55, 0.55)


## `size` is half the side of the box the animal fills. `mood` is 0 for calm, 1
## for found out.
static func draw(canvas: CanvasItem, who: int, at: Vector2, size: float, hat: bool, mood := 0, color := Color.WHITE) -> void:
	var middle := at + Vector2(0, 0.16) * size
	var eye := 0.3
	var high := -0.1
	match who:
		CAT:
			for side: float in [-1.0, 1.0]:
				_fill(canvas, [Vector2(side * 0.72, -0.86), Vector2(side * 0.66, 0.1), Vector2(side * 0.1, -0.42)], middle, size, color)
			Shapes.disc(canvas, middle, size * 0.7, color)
			for side: float in [-1.0, 1.0]:
				for low: float in [0.18, 0.32]:
					canvas.draw_line(middle + Vector2(side * 0.34, low) * size, middle + Vector2(side * 0.92, low * 1.5 - 0.16) * size, Color.BLACK if low < 0.2 else GREY, size * 0.04)
			_fill(canvas, [Vector2(-0.1, 0.12), Vector2(0.1, 0.12), Vector2(0, 0.24)], middle, size, Color.BLACK)
		DOG:
			Shapes.disc(canvas, middle, size * 0.7, color)
			for side: float in [-1.0, 1.0]:
				Shapes.bar(canvas, Rect2(middle + Vector2(side * 0.72 - 0.19, -0.5) * size, Vector2(0.38, 0.92) * size), size * 0.19, Color.BLACK)
				Shapes.bar(canvas, Rect2(middle + Vector2(side * 0.74 - 0.15, -0.46) * size, Vector2(0.3, 0.84) * size), size * 0.15, color)
			Shapes.disc(canvas, middle + Vector2(0, 0.16) * size, size * 0.15, Color.BLACK)
		RABBIT:
			var apart := 0.62 if hat else 0.3  # ears beside the hat
			for side: float in [-1.0, 1.0]:
				Shapes.bar(canvas, Rect2(middle + Vector2(side * apart - 0.17, -1.14) * size, Vector2(0.34, 0.9) * size), size * 0.17, color)
				Shapes.bar(canvas, Rect2(middle + Vector2(side * apart - 0.07, -1.0) * size, Vector2(0.14, 0.5) * size), size * 0.07, Color.BLACK)
			Shapes.disc(canvas, middle + Vector2(0, 0.06) * size, size * 0.64, color)
			canvas.draw_rect(Rect2(middle + Vector2(-0.11, 0.3) * size, Vector2(0.1, 0.2) * size), Color.BLACK)
			canvas.draw_rect(Rect2(middle + Vector2(0.01, 0.3) * size, Vector2(0.1, 0.2) * size), Color.BLACK)
			Shapes.disc(canvas, middle + Vector2(0, 0.17) * size, size * 0.08, Color.BLACK)
		PIG:
			for side: float in [-1.0, 1.0]:
				_fill(canvas, [Vector2(side * 0.74, -0.66), Vector2(side * 0.68, -0.05), Vector2(side * 0.2, -0.55)], middle, size, color)
			Shapes.disc(canvas, middle, size * 0.7, color)
			Shapes.bar(canvas, Rect2(middle + Vector2(-0.32, 0.06) * size, Vector2(0.64, 0.42) * size), size * 0.2, Color.BLACK)
			for side: float in [-1.0, 1.0]:
				Shapes.disc(canvas, middle + Vector2(side * 0.13, 0.27) * size, size * 0.08, color)
			high = -0.18
		BEAR:
			for side: float in [-1.0, 1.0]:
				Shapes.disc(canvas, middle + Vector2(side * 0.54, -0.52) * size, size * 0.27, color)
				Shapes.disc(canvas, middle + Vector2(side * 0.54, -0.52) * size, size * 0.12, Color.BLACK)
			Shapes.disc(canvas, middle, size * 0.72, color)
			Shapes.disc(canvas, middle + Vector2(0, 0.26) * size, size * 0.3, GREY)
			Shapes.disc(canvas, middle + Vector2(0, 0.14) * size, size * 0.11, Color.BLACK)
		OWL:
			for side: float in [-1.0, 1.0]:
				_fill(canvas, [Vector2(side * 0.68, -0.84), Vector2(side * 0.7, 0.0), Vector2(0, -0.5)], middle, size, color)
			Shapes.disc(canvas, middle, size * 0.72, color)
			for side: float in [-1.0, 1.0]:
				Shapes.disc(canvas, middle + Vector2(side * 0.3, -0.08) * size, size * 0.29, Color.BLACK)
				Shapes.disc(canvas, middle + Vector2(side * 0.3, -0.08) * size, size * 0.22, color)
			_fill(canvas, [Vector2(-0.12, 0.12), Vector2(0.12, 0.12), Vector2(0, 0.4)], middle, size, Color.BLACK)
			high = -0.08
		FROG:
			for side: float in [-1.0, 1.0]:
				Shapes.disc(canvas, middle + Vector2(side * 0.4, -0.5) * size, size * 0.28, color)
			Shapes.bar(canvas, Rect2(middle + Vector2(-0.84, -0.5) * size, Vector2(1.68, 1.12) * size), size * 0.5, color)
			canvas.draw_arc(middle + Vector2(0, -0.1) * size, size * 0.5, PI * 0.18, PI * 0.82, 14, Color.BLACK, size * 0.08, true)
			eye = 0.4
			high = -0.48
		DUCK:
			Shapes.disc(canvas, middle + Vector2(0, -0.06) * size, size * 0.66, color)
			Shapes.bar(canvas, Rect2(middle + Vector2(-0.66, 0.08) * size, Vector2(1.32, 0.44) * size), size * 0.21, Color.BLACK)
			Shapes.bar(canvas, Rect2(middle + Vector2(-0.58, 0.15) * size, Vector2(1.16, 0.3) * size), size * 0.15, GREY)
			high = -0.2
			if not hat:
				for lean: float in [-0.24, 0.0, 0.24]:
					canvas.draw_line(middle + Vector2(lean * 0.4, -0.66) * size, middle + Vector2(lean, -1.0) * size, color, size * 0.09, true)
	for side: float in [-1.0, 1.0]:
		var spot := middle + Vector2(side * eye, high) * size
		if mood == 1:  # looks away, ashamed
			canvas.draw_arc(spot, size * 0.12, PI * 0.1, PI * 0.9, 9, Color.BLACK, size * 0.07, true)
		else:
			Shapes.disc(canvas, spot, size * 0.1, Color.BLACK)
	if hat:
		var top := middle + Vector2(0, -0.52) * size
		canvas.draw_rect(Rect2(top + Vector2(-0.6, -0.08) * size, Vector2(1.2, 0.26) * size), Color.BLACK)
		canvas.draw_rect(Rect2(top + Vector2(-0.38, -0.64) * size, Vector2(0.76, 0.7) * size), Color.BLACK)
		canvas.draw_rect(Rect2(top + Vector2(-0.54, -0.02) * size, Vector2(1.08, 0.14) * size), color)
		canvas.draw_rect(Rect2(top + Vector2(-0.32, -0.58) * size, Vector2(0.64, 0.4) * size), color)
		canvas.draw_rect(Rect2(top + Vector2(-0.32, -0.12) * size, Vector2(0.64, 0.1) * size), color)


static func _fill(canvas: CanvasItem, path: Array, at: Vector2, size: float, color: Color) -> void:
	var points := PackedVector2Array()
	for point: Vector2 in path:
		points.append(at + point * size)
	canvas.draw_colored_polygon(points, color)
	points.append(points[0])
	canvas.draw_polyline(points, color, 1.5, true)
