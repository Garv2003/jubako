extends RefCounted
## A hand with the palm towards us, for games played with hands. The pictures in
## hands.png are made by tools/hands.gd: white, so that any colour can be laid on.

const SHEET := preload("res://shared/hands.png")
const CELL := Vector2i(320, 416)
## What one picture shows, in the measure of `draw`.
const BOX := Rect2(-100, -116, 200, 260)
## Fingers up for each number, thumb last. Six is the thumb alone.
const COUNT := [
	[false, false, false, false, false],
	[true, false, false, false, false],
	[true, true, false, false, false],
	[true, true, true, false, false],
	[true, true, true, true, false],
	[true, true, true, true, true],
	[false, false, false, false, true],
]


## `up` lists which fingers are stretched, as in COUNT. `size` 1 is about 200
## high. `down` turns the hand round, for somebody on the other side.
static func draw(canvas: CanvasItem, at: Vector2, up: Array, color: Color, size := 1.0, down := false) -> void:
	# The sheet has smaller copies of itself for small hands.
	if canvas.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
		canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var box := Rect2(at + BOX.position * size, BOX.size * size)
	if down:
		# A size below nothing mirrors the picture, both ways is half a turn.
		box = Rect2(at - BOX.position * size - BOX.size * size, -BOX.size * size)
	# In plain black no finger could be seen.
	var ink := color if color.get_luminance() > 0.1 else Color(0.20, 0.20, 0.20, color.a)
	canvas.draw_texture_rect_region(SHEET, box, Rect2(Vector2(CELL.x * COUNT.find(up), 0), CELL), ink)
