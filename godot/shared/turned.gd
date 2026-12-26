extends RefCounted
## Words for the person across the phone: centred on a point, and turned round
## when `turned` is true. The canvas transform is plain again afterwards.


static func say(canvas: CanvasItem, turned: bool, at: Vector2, text: String, size: int, color: Color, wide := 640.0) -> void:
	if text == "":
		return
	canvas.draw_set_transform(at, PI if turned else 0.0)
	canvas.draw_string(ThemeDB.fallback_font, Vector2(-wide / 2.0, size * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, wide, size, color)
	canvas.draw_set_transform(Vector2.ZERO)
