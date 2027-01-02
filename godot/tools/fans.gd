extends "res://tools/people.gd"
## Takes the pictures of the people in the stands. Needs a window:
##   godot --path godot --position -4000,0 -s tools/fans.gd

const Photo := preload("res://tools/photo.gd")
const CELL := Vector2i(128, 128)


func _initialize() -> void:
	await process_frame
	var photo := Photo.new(CELL)
	root.add_child(photo)
	var sheet := Image.create_empty(CELL.x * 6, CELL.y, false, Image.FORMAT_RGBA8)
	for i in 6:
		var shot: Image = await photo.take(_rider(i, true).make(), Rect2(-125, -233, 250, 250), true, 0.0, Color(1, 0.02, 0.02))
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(CELL.x * i, 0))
	sheet.fix_alpha_edges()
	sheet.save_png("res://shared/stage/fans.png")
	quit()
