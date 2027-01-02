extends RefCounted
## The six chess pieces, carved by tools/chessmen.gd. Side 0 is pale and takes the
## colour given, side 1 is black with a white edge, so the sides never differ by
## colour alone. Used by take_them_all too.

const Shapes := preload("res://shared/shapes.gd")
const Men := preload("res://games/chess/men.png")
const CELL := 192.0


## `kind` from 1: pawn, knight, bishop, rook, queen, king. `radius` is about half
## a square of the board.
static func draw(canvas: CanvasItem, kind: int, side: int, at: Vector2, radius: float, color: Color) -> void:
	var wide := radius * 2.72
	# Its foot stands a little below the middle of the square.
	var foot := at + Vector2(0, radius * 0.66)
	canvas.draw_set_transform(foot + Vector2(radius * 0.16, radius * 0.02), 0.0, Vector2(1.0, 0.45))
	Shapes.shadow(canvas, Vector2.ZERO, radius * 0.92, 0.7 * color.a)
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_texture_rect_region(Men, Rect2(foot.x - wide / 2.0, foot.y - wide * 0.865, wide, wide), Rect2((kind - 1) * CELL, side * CELL, CELL, CELL),
		color if side == 0 else Color(1, 1, 1, color.a))
