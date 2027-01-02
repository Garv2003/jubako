extends TextureRect
## The night sky behind the home screen and the pages that open from it. A
## picture, so it costs a weak phone nothing.

const Picture := preload("res://assets/home_sky.png")  # from tools/home_sky.gd
const FOOT := 0.885  # the castle stands on this part of its height
const MIDDLE := 0.535  # the moon and the castle stand around this part of it


var ground := 420.0  # where the castle stands on the screen


func _init() -> void:
	texture = Picture
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## It covers the width, and goes up slower than the list does.
func place(scrolled := 0.0) -> void:
	var view := get_viewport().get_visible_rect().size
	var full := Picture.get_size()
	var grow := maxf(ground / (full.y * FOOT), view.x / full.x)
	size = full * grow
	position.x = clampf(view.x / 2.0 - full.x * MIDDLE * grow, view.x - size.x, 0.0)
	position.y = ground - size.y * FOOT - scrolled * 0.55
	visible = position.y + size.y > 0.0
