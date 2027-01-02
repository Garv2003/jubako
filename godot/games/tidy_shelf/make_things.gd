extends SceneTree
## Takes the pictures of the things on the shelves. Needs a window:
##   godot --path godot --position -4000,0 -s games/tidy_shelf/make_things.gd
## things.png has the things in greys in its upper half, and in its lower half
## only the parts that take the colour of the game.

const Studio := preload("res://games/tidy_shelf/studio.gd")
const Models := preload("res://games/tidy_shelf/models.gd")
const ALL := ["cup", "bottle", "teddy", "clock", "plant", "book", "lamp", "camera", "duck", "candle", "globe", "trophy", "radio", "teapot", "hourglass", "birdhouse", "car", "jar"]
const CELL := Vector2i(168, 176)
const ROW := 9


func _initialize() -> void:
	await process_frame
	var studio := Studio.new(CELL, 9.0, 2.24)
	root.add_child(studio)
	var models := Models.new()
	var down := ceili(float(ALL.size()) / ROW)
	var sheet := Image.create_empty(CELL.x * ROW, CELL.y * down * 2, false, Image.FORMAT_RGBA8)
	for i in ALL.size():
		var thing := models.thing(ALL[i])
		var shots: Array[Image] = await studio.take_two(thing, 1.02)
		studio.stand(shots[0], thing.get_meta("half") * 0.86, 1.02)
		for k in 2:
			sheet.blit_rect(shots[k], Rect2i(Vector2i.ZERO, CELL), Vector2i(i % ROW * CELL.x, (i / ROW + k * down) * CELL.y))
		thing.free()
	sheet.fix_alpha_edges()
	sheet.save_png("res://games/tidy_shelf/things.png")
	quit()
