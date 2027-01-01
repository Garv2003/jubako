extends SceneTree
## Makes shared/stage/grain.png, the tone of relief.png as a grey picture, for
## ordinary materials. Pale, as it darkens what it lies on.
##   godot --headless --path godot -s tools/grain.gd

func _init() -> void:
	var from := (load("res://shared/stage/relief.png") as Texture2D).get_image()
	var out := Image.create_empty(from.get_width(), from.get_height(), false, Image.FORMAT_L8)
	for y in from.get_height():
		for x in from.get_width():
			var tone := clampf(0.52 + from.get_pixel(x, y).b * 0.62, 0.0, 1.0)
			out.set_pixel(x, y, Color(tone, tone, tone))
	out.save_png("res://shared/stage/grain.png")
	quit()
