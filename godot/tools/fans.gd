extends "res://tools/people.gd"
## Takes the pictures of the people in the stands, and with `guests` those of the
## hotel in Lift Duty. Needs a window:
##   godot --path godot --position -4000,0 -s tools/fans.gd [-- guests]

const Photo := preload("res://tools/photo.gd")
const CELL := Vector2i(128, 128)


func _initialize() -> void:
	await process_frame
	if "guests" in OS.get_cmdline_user_args():
		await _guests()
		quit()
		return
	var photo := Photo.new(CELL)
	root.add_child(photo)
	var sheet := Image.create_empty(CELL.x * 6, CELL.y, false, Image.FORMAT_RGBA8)
	for i in 6:
		var shot: Image = await photo.take(_rider(i, true).make(), Rect2(-125, -233, 250, 250), true, 0.0, Color(1, 0.02, 0.02))
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(CELL.x * i, 0))
	sheet.fix_alpha_edges()
	sheet.save_png("res://shared/stage/fans.png")
	quit()


## The passengers of Bus Queue, and a tall hat for whoever is in a hurry.
func _guests() -> void:
	var cell := Vector2i(192, 192)
	var photo := Photo.new(cell)
	root.add_child(photo)
	var sheet := Image.create_empty(cell.x * 7, cell.y, false, Image.FORMAT_RGBA8)
	for i in 7:
		var mesh: Mesh = load("res://shared/people/rider%d.res" % i) if i < 6 else _tall_hat().make()
		var shot: Image = await photo.take(mesh, Rect2(-134, -262, 268, 268), true, 0.0, Color.WHITE, 0.22)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, cell), Vector2i(cell.x * i, 0))
	sheet.fix_alpha_edges()
	sheet.save_png("res://games/lift_duty/guests.png")


func _tall_hat() -> Sculpt:
	var it := Sculpt.new()
	it.want = 4000
	var felt := it.layer(grey(0.30, SHINY), 0.014)
	felt.limb(Vector3(0, 0.50, 0), Vector3(0, 0.90, 0), 0.20, 0.23, 0.01)
	felt.block(Vector3(0, 1.10, 0), Vector3(0.6, 0.22, 0.6), 0.0, 0.01).cut()
	felt.block(Vector3(0, 0.30, 0), Vector3(0.6, 0.20, 0.6), 0.0, 0.01).cut()
	felt.egg(Vector3(0, 0.50, 0), Vector3(0.36, 0.030, 0.36), 0.01)
	var band := it.layer(grey(0.92, PLAIN), 0.014)
	band.limb(Vector3(0, 0.50, 0), Vector3(0, 0.90, 0), 0.212, 0.240, 0.0)
	band.block(Vector3(0, 1.10, 0), Vector3(0.7, 0.45, 0.7), 0.0, 0.0).cut()
	band.block(Vector3(0, 0.25, 0), Vector3(0.7, 0.28, 0.7), 0.0, 0.0).cut()
	return it
