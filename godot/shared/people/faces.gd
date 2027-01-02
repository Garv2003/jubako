extends RefCounted
## Ten animals, calm or found out, with or without a hat. The pictures come from
## tools/heads.gd.

const Heads := preload("res://shared/people/heads.png")
const CELL := 192.0
const HAT := 8  # the picture after the animals

enum { CAT, DOG, RABBIT, PIG, BEAR, OWL, FROG, DUCK, LION = 9, PANDA }
## Who plays for which seat: neighbours differ most in outline.
const PLAYERS := [CAT, RABBIT, BEAR, DUCK, PIG, OWL, FROG, PANDA, DOG, LION]
const NAMES := ["cat", "dog", "rabbit", "pig", "bear", "owl", "frog", "duck"]
## Where a hat sits, in shares of the picture from its middle.
const BROW := [-0.20, -0.20, -0.06, -0.20, -0.22, -0.17, -0.17, -0.20]


## `size` is half the side of the box the animal fills. `mood` is 0 for calm, 1
## for found out.
static func draw(canvas: CanvasItem, who: int, at: Vector2, size: float, hat: bool, mood := 0, color := Color.WHITE) -> void:
	var wide := size * 2.35
	canvas.draw_texture_rect_region(Heads, Rect2(at - Vector2(0.5, 0.5) * wide, Vector2(wide, wide)), Rect2(who * CELL, mood * CELL, CELL, CELL), color)
	if hat:
		var tall := wide * 0.80
		# The brim is at 0.53 of the hat's own picture.
		canvas.draw_texture_rect_region(Heads, Rect2(at + Vector2(-0.5 * tall, BROW[who] * wide - 0.53 * tall), Vector2(tall, tall)), Rect2(HAT * CELL, 0, CELL, CELL), color)
