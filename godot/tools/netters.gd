extends "res://tools/heads.gd"
## Sculpts the two players of Over the Net, standing and with their arms up. The
## second row holds only their shirts, to be drawn in the colour of the game.
## Needs a window:
##   godot --path godot --position -4000,0 -s tools/netters.gd

const CELL_SIDE := 256


func _initialize() -> void:
	await process_frame
	var photo := Photo.new(Vector2i(CELL_SIDE, CELL_SIDE))
	root.add_child(photo)
	var sheet := Image.create_empty(CELL_SIDE * 4, CELL_SIDE * 2, false, Image.FORMAT_RGBA8)
	for i in 4:
		var it := _cat_head(false) if i < 2 else _bear_head(false)
		_body(it, 0.74 if i < 2 else 0.84, i % 2 == 1)
		if i < 2:
			var tail := it.layer(grey(0.74, PLAIN), 0.017, [], _fur())
			tail.limb(Vector3(0.0, -0.62, 0.20), Vector3(0.22, -0.60, 0.40), 0.050, 0.046, 0.03)
			tail.limb(Vector3(0.22, -0.60, 0.40), Vector3(0.34, -0.38, 0.44), 0.046, 0.034, 0.03)
		var both: Array[Image] = await photo.take_two(it.make(), Rect2(-130, -112, 260, 260), 0.55 if i < 2 else -0.55)
		for row in 2:
			sheet.blit_rect(both[row], Rect2i(0, 0, CELL_SIDE, CELL_SIDE), Vector2i(CELL_SIDE * i, CELL_SIDE * row))
	sheet.fix_alpha_edges()
	sheet.save_png("res://games/over_net/netters.png")
	quit()


## Small and round under the big head, with a shirt and bare paws.
func _body(it: Sculpt, tone: float, high: bool) -> void:
	var shirt := it.layer(grey(0.96, CLOTH), 0.016, [], func(p: Vector3) -> float: return 0.005 * sin(p.y * 40.0 + p.x * 14.0))
	shirt.egg(Vector3(0, -0.43, 0.04), Vector3(0.235, 0.205, 0.195))
	shirt.block(Vector3(0, -0.70, 0.04), Vector3(0.4, 0.13, 0.4), 0.0, 0.012).cut()
	var hand := Vector3(0.455, 0.20, -0.14) if high else Vector3(0.385, -0.44, -0.20)
	var elbow := Vector3(0.400, -0.16, -0.06) if high else Vector3(0.315, -0.46, -0.04)
	shirt.limb(Vector3(0.155, -0.33, 0.03), Vector3(0.155, -0.33, 0.03).lerp(elbow, 0.75), 0.092, 0.080, 0.03).both()
	var coat := it.layer(grey(tone, PLAIN), 0.016, [], _fur(0.005))
	coat.limb(Vector3(0.155, -0.33, 0.03).lerp(elbow, 0.6), elbow, 0.062, 0.060, 0.02).both()
	coat.limb(elbow, hand, 0.060, 0.064, 0.03).both()
	coat.egg(hand, Vector3(0.078, 0.078, 0.066), 0.03).both()
	# Legs: bent and apart on the ground, drawn up in the air.
	var knee := Vector3(0.150, -0.60, -0.03)
	var foot := Vector3(0.175, -0.635, -0.05) if high else Vector3(0.160, -0.690, -0.06)
	coat.limb(Vector3(0.110, -0.55, 0.05), knee, 0.092, 0.080, 0.03).both()
	coat.egg(foot, Vector3(0.090, 0.056, 0.130), 0.03).both()
	var short := it.layer(grey(0.14, PLAIN), 0.016)
	short.egg(Vector3(0, -0.545, 0.05), Vector3(0.222, 0.100, 0.186))
