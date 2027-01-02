extends "res://tools/heads.gd"
## Takes pictures of sculpted animals from above, heading to the right, for flat
## games, and of a walking cat from its side and from behind. Needs a window:
##   godot --path godot --position -4000,0 -s tools/from_above.gd -- cat|frog|walk

const CELL_SIDE := 192


func _initialize() -> void:
	await process_frame
	var photo := Photo.new(Vector2i(CELL_SIDE, CELL_SIDE))
	root.add_child(photo)
	var shots: Array[Image] = []
	var to := ""
	if "cat" in OS.get_cmdline_user_args():
		to = "res://games/here_cat/cats.png"
		for i in 4:
			var it := _crawler(i) if i < 3 else _curled()
			shots.append(await photo.take(_tipped(it.make(), 0.50 if i < 3 else 0.0), Rect2(-285, -185, 370, 370) if i < 3 else Rect2(-120, -120, 240, 240), false))
	elif "frog" in OS.get_cmdline_user_args():
		to = "res://games/tongue_out/frogs.png"
		for i in 2:
			shots.append(await photo.take(_tipped(_sitting_frog(i == 1).make(), 0.18), Rect2(-185, -145, 290, 290), false))
	else:
		to = "res://games/back_to_door/cat.png"
		for i in 4:
			shots.append(await photo.take(_walker(i % 2).make(), Rect2(-95 if i < 2 else -180, -205, 360, 360), true, 0.0, Color.WHITE, -PI / 2.0 + 0.35 if i < 2 else PI - 0.25))
	var sheet := Image.create_empty(CELL_SIDE * shots.size(), CELL_SIDE, false, Image.FORMAT_RGBA8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, CELL_SIDE, CELL_SIDE), Vector2i(CELL_SIDE * i, 0))
	sheet.fix_alpha_edges()
	sheet.save_png(to)
	quit()


## Lies with its back to the camera and its nose to the right; `lean` lifts the
## face towards us.
func _tipped(mesh: ArrayMesh, lean: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.append_from(mesh, 0, Transform3D(Basis(Vector3.UP, -lean) * Basis(Vector3.DOWN, Vector3.BACK, Vector3.LEFT), Vector3.ZERO))
	return tool.commit()


## Two steps of a walk, and cross with a tail like a brush.
func _crawler(pose: int) -> Sculpt:
	var it := _cat_head(pose == 2)
	var coat := it.layer(grey(0.74, PLAIN), 0.018, [], _fur())
	coat.limb(Vector3(0, -0.16, 0.24), Vector3(0, -0.13, 0.70), 0.185, 0.220, 0.05)
	for side: float in [-1.0, 1.0]:
		var step := 0.13 * side * (1.0 if pose == 0 else -1.0 if pose == 1 else 0.0)
		coat.limb(Vector3(side * 0.13, -0.20, 0.28), Vector3(side * 0.24, -0.34, 0.16 + step), 0.085, 0.064, 0.03)
		coat.egg(Vector3(side * 0.25, -0.36, 0.11 + step), Vector3(0.074, 0.050, 0.100), 0.03)
		coat.limb(Vector3(side * 0.15, -0.18, 0.70), Vector3(side * 0.27, -0.34, 0.72 - step), 0.110, 0.066, 0.03)
		coat.egg(Vector3(side * 0.28, -0.36, 0.67 - step), Vector3(0.074, 0.050, 0.105), 0.03)
	var bend := 0.16 if pose == 0 else -0.16
	var thick := 0.090 if pose == 2 else 0.046
	coat.limb(Vector3(0, -0.06, 0.86), Vector3(bend, 0.02, 1.08), thick, thick, 0.03)
	coat.limb(Vector3(bend, 0.02, 1.08), Vector3(bend * 0.3, 0.06, 1.34), thick, thick * 0.7, 0.03)
	var bars := it.layer(grey(0.45, PLAIN), 0.016)
	for z: float in [0.40, 0.55, 0.70]:
		bars.limb(Vector3(-0.13, 0.035, z), Vector3(0.13, 0.035, z), 0.026, 0.026)
	return it


## Asleep in a ring, its chin on its tail.
func _curled() -> Sculpt:
	var it := Sculpt.new()
	it.want = 16000
	var coat := it.layer(grey(0.74, PLAIN), 0.018, [], _fur())
	for k in 10:
		var a := 0.5 + k * 0.42
		var b := a + 0.42
		var fat := 0.155 + 0.075 * sin(k / 9.0 * PI)
		coat.limb(Vector3(cos(a), 0, sin(a)) * 0.27, Vector3(cos(b), 0, sin(b)) * 0.27, fat, fat, 0.05)
	coat.egg(Vector3(0, -0.02, 0), Vector3(0.24, 0.150, 0.24), 0.05)
	var tail := it.layer(grey(0.60, PLAIN), 0.016, [], _fur())
	for k in 7:
		var a := 4.6 + k * 0.30
		tail.limb(Vector3(cos(a) * 0.44, 0.04, sin(a) * 0.44), Vector3(cos(a + 0.3) * 0.44, 0.04, sin(a + 0.3) * 0.44), 0.070 - k * 0.004, 0.066 - k * 0.004, 0.03)
	# The head lies on the paws and is turned up to us; down in the picture is +x.
	var head := it.layer(grey(0.82, PLAIN), 0.016, [], _fur())
	head.egg(Vector3(0.25, 0.20, 0.05), Vector3(0.190, 0.160, 0.205), 0.03)
	for side: float in [-1.0, 1.0]:
		head.limb(Vector3(0.14, 0.27, 0.05 + side * 0.13), Vector3(0.02, 0.33, 0.05 + side * 0.20), 0.075, 0.018, 0.03)
	it.layer(grey(0.96, PLAIN), 0.014).egg(Vector3(0.36, 0.285, 0.05), Vector3(0.060, 0.050, 0.085), 0.015)
	var bars := it.layer(grey(0.45, PLAIN), 0.015)
	for k in 5:
		var a := 2.0 + k * 0.42
		bars.limb(Vector3(cos(a) * 0.15, 0.20, sin(a) * 0.15), Vector3(cos(a) * 0.36, 0.19, sin(a) * 0.36), 0.024, 0.020)
	var fine := Clay.new()
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(0.27, 0.365, 0.05 + side * 0.095)
		fine.pill(eye + Vector3(-0.012, 0, -0.042), eye + Vector3(0.016, 0, 0), 0.011, grey(0.05, PLAIN))
		fine.pill(eye + Vector3(0.016, 0, 0), eye + Vector3(-0.012, 0, 0.042), 0.011, grey(0.05, PLAIN))
	fine.ball(Vector3(0.335, 0.345, 0.05), Vector3(0.020, 0.014, 0.028), grey(0.2, SHINY))
	it.stick(fine, [])
	return it


func _sitting_frog(sorry: bool) -> Sculpt:
	var it := _frog_head(sorry)
	var wet := it.layer(grey(0.70, SHINY), 0.018)
	wet.egg(Vector3(0, -0.12, 0.34), Vector3(0.330, 0.220, 0.360), 0.08)
	wet.egg(Vector3(0.33, -0.18, 0.50), Vector3(0.130, 0.130, 0.240), 0.03).both()
	wet.limb(Vector3(0.38, -0.24, 0.66), Vector3(0.50, -0.30, 0.34), 0.070, 0.050, 0.03).both()
	wet.limb(Vector3(0.30, -0.20, 0.12), Vector3(0.46, -0.30, -0.10), 0.075, 0.050, 0.03).both()
	for toe: float in [-0.10, 0.0, 0.10]:
		wet.limb(Vector3(0.46, -0.30, -0.10), Vector3(0.48 + toe, -0.31, -0.25 + absf(toe) * 0.4), 0.030, 0.028, 0.01).both()
		wet.limb(Vector3(0.50, -0.30, 0.34), Vector3(0.56 + toe, -0.31, 0.18 + absf(toe) * 0.4), 0.032, 0.030, 0.01).both()
	var spots := it.layer(grey(0.44, SHINY), 0.016)
	for at: Vector3 in [Vector3(0.10, 0.075, 0.30), Vector3(-0.13, 0.070, 0.42), Vector3(0.06, 0.055, 0.54), Vector3(-0.02, 0.085, 0.22)]:
		spots.egg(at, Vector3(0.050, 0.030, 0.045))
	return it


## On its feet, seen from the side or from behind.
func _walker(step: int) -> Sculpt:
	var it := _cat_head(false)
	var coat := it.layer(grey(0.74, PLAIN), 0.018, [], _fur())
	coat.limb(Vector3(0, -0.22, 0.24), Vector3(0, -0.20, 0.78), 0.180, 0.195, 0.05)
	for side: float in [-1.0, 1.0]:
		var go := 0.13 * side * (1.0 if step == 0 else -1.0)
		coat.limb(Vector3(side * 0.11, -0.28, 0.24), Vector3(side * 0.12, -0.66, 0.22 + go), 0.085, 0.056, 0.03)
		coat.egg(Vector3(side * 0.12, -0.69, 0.18 + go), Vector3(0.066, 0.046, 0.090), 0.02)
		coat.limb(Vector3(side * 0.12, -0.26, 0.80), Vector3(side * 0.13, -0.66, 0.84 - go), 0.110, 0.056, 0.03)
		coat.egg(Vector3(side * 0.13, -0.69, 0.80 - go), Vector3(0.066, 0.046, 0.090), 0.02)
	coat.limb(Vector3(0, -0.10, 0.94), Vector3(0, 0.12, 1.08), 0.050, 0.046, 0.03)
	coat.limb(Vector3(0, 0.12, 1.08), Vector3(0.05, 0.42, 1.06), 0.046, 0.036, 0.03)
	var bars := it.layer(grey(0.45, PLAIN), 0.016)
	for z: float in [0.40, 0.55, 0.70]:
		bars.limb(Vector3(0, -0.018, z), Vector3(0.165, -0.14, z), 0.026, 0.018).both()
	return it
