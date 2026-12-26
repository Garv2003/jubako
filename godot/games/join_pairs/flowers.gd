extends RefCounted
## Ten flowers and garden things with ten different outlines, in white. When
## their vine is whole they open: the heart of the flower takes the accent.

const Kit := preload("res://shared/level_kit.gd")
const Shapes := preload("res://shared/shapes.gd")
const COUNT := 10


static func draw(canvas: CanvasItem, kind: int, at: Vector2, r: float, open: bool, accent: Color) -> void:
	var ink := Color.WHITE
	var core := accent if open else Color(0.3, 0.3, 0.3)
	match kind:
		0:  # daisy: many round petals
			for i in 8:
				Shapes.disc(canvas, at + Vector2.from_angle(TAU * i / 8.0) * r * 0.68, r * 0.26, ink)
			Shapes.disc(canvas, at, r * 0.52, Color.BLACK)
			Shapes.disc(canvas, at, r * 0.4, core)
		1:  # tulip: a cup with three points
			Shapes.disc(canvas, at + Vector2(0, r * 0.22), r * 0.72, ink)
			for x: float in [-1.0, 0.0, 1.0]:
				Kit.three(canvas, at + Vector2(x * 0.48 - 0.26, 0.14) * r, at + Vector2(x * 0.62, -0.95) * r, at + Vector2(x * 0.48 + 0.26, 0.14) * r, ink)
			Kit.three(canvas, at + Vector2(-0.25, 0.35) * r, at + Vector2(0, -0.3) * r, at + Vector2(0.25, 0.35) * r, core)
			Shapes.disc(canvas, at + Vector2(0, 0.37) * r, r * 0.26, core)
		2:  # star flower
			Kit.star(canvas, at, r * 1.04, ink)
			Shapes.disc(canvas, at, r * 0.26, core)
		3:  # mushroom
			Shapes.bar(canvas, Rect2(at + Vector2(-0.27, 0.0) * r, Vector2(0.54, 0.92) * r), r * 0.2, Color(0.75, 0.75, 0.75))
			Shapes.bar(canvas, Rect2(at + Vector2(-0.95, -0.85) * r, Vector2(1.9, 1.05) * r), r * 0.5, ink)
			for spot: Vector2 in [Vector2(-0.45, -0.25), Vector2(0.05, -0.52), Vector2(0.5, -0.2)]:
				Shapes.disc(canvas, at + spot * r, r * 0.17, core)
		4:  # clover: three big leaves and a stalk
			canvas.draw_line(at, at + Vector2(0.2, 0.95) * r, ink, r * 0.2)
			for i in 3:
				Shapes.disc(canvas, at + Vector2(0, -0.12) * r + Vector2.from_angle(-PI / 2.0 + TAU * i / 3.0) * r * 0.5, r * 0.4, ink)
			Shapes.disc(canvas, at + Vector2(0, -0.12) * r, r * 0.2, core)
		5:  # heart leaf
			for x: float in [-0.42, 0.42]:
				Shapes.disc(canvas, at + Vector2(x, -0.3) * r, r * 0.5, ink)
			Kit.three(canvas, at + Vector2(-0.86, -0.08) * r, at + Vector2(0.86, -0.08) * r, at + Vector2(0, 0.95) * r, ink)
			Kit.three(canvas, at + Vector2(-0.3, -0.12) * r, at + Vector2(0.3, -0.12) * r, at + Vector2(0, 0.38) * r, core)
		6:  # bellflower: a bell with a clapper
			Shapes.bar(canvas, Rect2(at + Vector2(-0.52, -0.9) * r, Vector2(1.04, 1.3) * r), r * 0.5, ink)
			Kit.four(canvas, at + Vector2(-0.52, 0.0) * r, at + Vector2(0.52, 0.0) * r, at + Vector2(0.92, 0.6) * r, at + Vector2(-0.92, 0.6) * r, ink)
			Shapes.disc(canvas, at + Vector2(0, 0.7) * r, r * 0.24, core if open else Color(0.75, 0.75, 0.75))
		7:  # windmill: four sharp blades
			for i in 4:
				var way := Vector2.from_angle(PI / 2.0 * i)
				Kit.three(canvas, at, at + way * r * 1.0, at + (way + way.orthogonal()) * r * 0.62, ink)
			Shapes.disc(canvas, at, r * 0.2, core)
		8:  # snail
			Shapes.bar(canvas, Rect2(at + Vector2(-0.95, 0.42) * r, Vector2(1.9, 0.36) * r), r * 0.18, ink)
			canvas.draw_line(at + Vector2(0.78, 0.6) * r, at + Vector2(0.85, -0.25) * r, ink, r * 0.2)
			Shapes.disc(canvas, at + Vector2(0.85, -0.28) * r, r * 0.17, ink)
			Shapes.disc(canvas, at + Vector2(-0.15, -0.08) * r, r * 0.66, ink)
			Shapes.disc(canvas, at + Vector2(-0.15, -0.08) * r, r * 0.44, Color.BLACK)
			Shapes.disc(canvas, at + Vector2(-0.08, -0.03) * r, r * 0.27, core if open else ink)
		9:  # butterfly
			for x: float in [-1.0, 1.0]:
				Kit.three(canvas, at + Vector2(x * 0.08, 0) * r, at + Vector2(x * 0.98, -0.82) * r, at + Vector2(x * 0.82, 0.2) * r, ink)
				Kit.three(canvas, at + Vector2(x * 0.08, 0) * r, at + Vector2(x * 0.78, 0.22) * r, at + Vector2(x * 0.55, 0.85) * r, ink)
				Shapes.disc(canvas, at + Vector2(x * 0.62, -0.28) * r, r * 0.15, core)
			Shapes.bar(canvas, Rect2(at + Vector2(-0.09, -0.6) * r, Vector2(0.18, 1.25) * r), r * 0.09, Color(0.6, 0.6, 0.6))
