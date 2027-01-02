extends "res://tools/people.gd"
## Takes the pictures of the things on the counter and of the guests. Needs a window:
##   godot --path godot --position -4000,0 -s games/merge_orders/make_things.gd [-- things|0..5]
## Without words it makes all, which takes some minutes; a number makes that guest.
## things.png: a chain in each row, then the crate; below, the parts that take the
## colour of the game. guests.png: each guest waiting and glad; below, the same.

const Studio := preload("res://games/tidy_shelf/studio.gd")
const Goods := preload("res://games/merge_orders/goods.gd")
const Photo := preload("res://tools/photo.gd")
const CELL := Vector2i(144, 144)
const FACE := Vector2i(208, 208)


func _initialize() -> void:
	await process_frame
	var wanted := OS.get_cmdline_user_args()
	if wanted.is_empty() or "things" in wanted:
		await _things()
	for kind in 6:
		if wanted.is_empty() or str(kind) in wanted:
			await _guest(kind)
	quit()


func _things() -> void:
	var studio := Studio.new(CELL, 22.0, 2.42)
	root.add_child(studio)
	var goods := Goods.new()
	var sheet := Image.create_empty(CELL.x * 7, CELL.y * 10, false, Image.FORMAT_RGBA8)
	var rows: Array = Goods.CHAINS + [["crate"]]
	for y in rows.size():
		for x in rows[y].size():
			var thing := goods.thing(rows[y][x])
			var shots: Array[Image] = await studio.take_two(thing, 0.92)
			studio.stand(shots[0], thing.get_meta("half") * 0.84, 0.92, 0.36)
			for k in 2:
				sheet.blit_rect(shots[k], Rect2i(Vector2i.ZERO, CELL), Vector2i(x * CELL.x, (y + k * 5) * CELL.y))
			thing.free()
	sheet.fix_alpha_edges()
	sheet.save_png("res://games/merge_orders/things.png")


## The heads of the people at the bus stop, on shoulders of their own.
func _guest(kind: int) -> void:
	var photo := Photo.new(FACE)
	root.add_child(photo)
	var path := "res://games/merge_orders/guests.png"
	var size := Vector2i(FACE.x * 6, FACE.y * 4)
	var sheet := Image.load_from_file(path) if FileAccess.file_exists(path) else Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	sheet.convert(Image.FORMAT_RGBA8)
	for glad in 2:
		var mesh := _bust(kind, glad == 1).make()
		var shots: Array[Image] = await photo.take_two(mesh, Rect2(-104, -262, 208, 208), [0.20, -0.16, 0.14, -0.20, 0.18, -0.14][kind])
		for k in 2:
			sheet.blit_rect(shots[k], Rect2i(Vector2i.ZERO, FACE), Vector2i(kind * FACE.x, (glad + k * 2) * FACE.y))
	sheet.save_png(path)
	photo.free()


func _bust(kind: int, glad: bool) -> Sculpt:
	var it := _rider(kind, true)
	it.want = 999999
	it.layers.assign(it.layers.filter(func(one: Sculpt.Layer) -> bool: return one.zoom > 1.0))
	for one in it.layers:
		one.cell *= 0.72
	if glad:  # the face is made anew, with an open mouth
		var glasses := _stuck(it, kind)
		it.points.clear()
		it.normals.clear()
		it.inks.clear()
		it.order.clear()
		it.joints.clear()
		it.pulls.clear()
		it.zoom = 1.34
		it.move = Vector3(0, -1.455, 0)
		_features(it, it.layers[0], kind != 3, "open")
		if glasses:
			_glasses(it)
		it.zoom = 1.0
		it.move = Vector3.ZERO
	var folds := func(p: Vector3) -> float:
		return 0.006 * sin(p.y * 46.0 + 4.0 * sin(p.x * 9.0))
	var coat := it.layer(grey([0.50, 0.66, 0.34, 0.72, 0.30, 0.56][kind], PLAIN), 0.012, [], folds)
	coat.egg(Vector3(0, 0.34, 0.01), Vector3(0.270, 0.270, 0.180))
	coat.limb(Vector3(0.225, 0.47, 0.0), Vector3(0.330, 0.18, -0.02), 0.100, 0.100, 0.03).both()
	it.layer(SKIN, 0.012).limb(Vector3(0, 0.50, 0.015), Vector3(0, 0.72, 0.01), 0.095, 0.085)
	match kind:
		0, 3:  # a scarf
			var scarf := it.layer(Color.WHITE, 0.012, [], func(p: Vector3) -> float: return 0.006 * sin(atan2(p.x, p.z) * 22.0))
			scarf.egg(Vector3(0, 0.590, 0.0), Vector3(0.170, 0.062, 0.150))
			scarf.limb(Vector3(0.07, 0.56, -0.14), Vector3(0.095, 0.24, -0.20), 0.050, 0.060)
		1, 4:  # beads
			for i in 15:
				var a := lerpf(-1.15, 1.15, i / 14.0)
				var at := it.touch(Vector3(sin(a) * 0.155, 0.545 - cos(a) * 0.105, -0.5), Vector3.BACK, [coat])
				it.layer(Color(1, 1, 1, SHINE), 0.008).egg(at, Vector3.ONE * 0.026)
		_:  # a collar and a tie
			var shirt := it.layer(grey(0.97, PLAIN), 0.010)
			shirt.limb(Vector3(0.018, 0.545, -0.125), Vector3(0.115, 0.575, -0.065), 0.034, 0.028).both()
			var tie := it.layer(Color.WHITE, 0.010)
			tie.egg(Vector3(0, 0.530, -0.150), Vector3(0.034, 0.032, 0.028))
			tie.limb(Vector3(0, 0.50, -0.165), Vector3(0, 0.25, -0.200), 0.022, 0.046, 0.01)
	return it


func _stuck(_it: Sculpt, kind: int) -> bool:
	return kind == 3


func _glasses(it: Sculpt) -> void:
	var glasses := Clay.new()
	for side: float in [-1.0, 1.0]:
		for i in 12:
			var a := Vector3(side * 0.062 + sin(TAU * i / 12.0) * 0.046, 1.688 + cos(TAU * i / 12.0) * 0.044, -0.182)
			var b := Vector3(side * 0.062 + sin(TAU * (i + 1) / 12.0) * 0.046, 1.688 + cos(TAU * (i + 1) / 12.0) * 0.044, -0.182)
			glasses.pill(a, b, 0.008, grey(0.12, SHINY))
	it.stick(glasses, [])
