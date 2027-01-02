extends "res://tools/people.gd"
## Takes the pictures of the child in From Here. Needs a window:
##   godot --path godot --position -4000,0 -s tools/visitor.gd

const Photo := preload("res://tools/photo.gd")
const CELL := Vector2i(360, 360)


func _initialize() -> void:
	await process_frame
	var photo := Photo.new(CELL)
	root.add_child(photo)
	var sheet := Image.create_empty(CELL.x * 4, CELL.y, false, Image.FORMAT_RGBA8)
	for i in 4:
		var mesh := (child(i == 1) if i < 2 else child_head(i == 3)).make()
		var shot: Image = await photo.take(mesh, Rect2(-100, -185, 200, 200) if i < 2 else Rect2(-100, -100, 200, 200), true)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(CELL.x * i, 0))
	sheet.fix_alpha_edges()
	sheet.save_png("res://games/from_here/visitor.png")
	quit()
