extends RefCounted
## A row of stars, full for those still to be had and hollow for those lost.

const Ui := preload("res://shared/ui.gd")


static func shape(at: Vector2, size: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (size if i % 2 == 0 else size * 0.45))
	return points


## `at` is the middle of the row.
static func row(canvas: CanvasItem, at: Vector2, full: int, of := 3, size := 17.0, color := Color.WHITE) -> void:
	for i in of:
		var points := shape(at + Vector2((i - (of - 1) / 2.0) * size * 2.35, 0), size)
		if i < full:
			canvas.draw_colored_polygon(points, color)
		points.append(points[0])
		canvas.draw_polyline(points, color if i < full else Color(0.5, 0.5, 0.5), 2.5, true)


## Where the row goes on every screen of these games: right of the title.
static func corner(game: CanvasItem, hud: CanvasLayer) -> Vector2:
	return Vector2(game.get_viewport_rect().size.x - 80.0, hud.area().position.y - 102.0)
