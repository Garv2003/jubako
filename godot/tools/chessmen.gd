extends "res://tools/fans.gd"
## Turns and carves the six pieces of a chess set, for games/chess/men.gd. Needs a
## window:
##   godot --path godot --position -4000,0 -s tools/chessmen.gd
## Above the pale side with a dark edge, below the black side with a white one.

const SIDE := 192
const TILT := 0.30  # seen a little from above
## Outlines from the foot up: distance from the middle, height.
const FOOT := [[0.0, 0.0], [0.34, 0.0], [0.37, 0.03], [0.37, 0.08], [0.33, 0.115], [0.29, 0.13], [0.315, 0.16], [0.295, 0.20]]
const PAWN := [[0.19, 0.27], [0.135, 0.38], [0.12, 0.48], [0.205, 0.51], [0.205, 0.54], [0.11, 0.57], [0.155, 0.60], [0.185, 0.66], [0.19, 0.715], [0.175, 0.78], [0.13, 0.835], [0.07, 0.865], [0.0, 0.875]]
const ROOK := [[0.235, 0.27], [0.20, 0.40], [0.19, 0.56], [0.27, 0.61], [0.285, 0.64], [0.285, 0.74], [0.19, 0.74], [0.18, 0.67], [0.0, 0.67]]
const BISHOP := [[0.20, 0.28], [0.14, 0.42], [0.12, 0.60], [0.22, 0.63], [0.22, 0.66], [0.12, 0.685], [0.175, 0.73], [0.19, 0.79], [0.165, 0.87], [0.10, 0.96], [0.045, 1.00], [0.06, 1.03], [0.05, 1.07], [0.0, 1.085]]
const QUEEN := [[0.215, 0.28], [0.15, 0.45], [0.13, 0.68], [0.235, 0.71], [0.235, 0.745], [0.14, 0.77], [0.16, 0.86], [0.245, 1.02], [0.20, 1.02], [0.15, 1.00], [0.10, 1.05], [0.0, 1.07]]
const KING := [[0.225, 0.28], [0.16, 0.45], [0.145, 0.70], [0.25, 0.73], [0.25, 0.765], [0.15, 0.79], [0.17, 0.87], [0.235, 1.01], [0.215, 1.04], [0.10, 1.085], [0.0, 1.095]]


func _initialize() -> void:
	await process_frame
	var photo := Photo.new(Vector2i(SIDE, SIDE))
	root.add_child(photo)
	var sheet := Image.create_empty(SIDE * 6, SIDE * 2, false, Image.FORMAT_RGBA8)
	for kind in 6:
		for side in 2:
			var shot: Image = await photo.take(_piece(kind, 0.80 if side == 0 else 0.44), Rect2(-150, -271, 300, 300), false)
			sheet.blit_rect(_edged(shot, Color(0.03, 0.03, 0.03) if side == 0 else Color.WHITE), Rect2i(0, 0, SIDE, SIDE), Vector2i(SIDE * kind, SIDE * side))
	sheet.fix_alpha_edges()
	sheet.save_png("res://games/chess/men.png")
	quit()


func _piece(kind: int, tone: float) -> ArrayMesh:
	var clay := Clay.new()
	var ink := grey(tone, SHINY)
	var line: Array = FOOT + [PAWN, [[0.27, 0.25], [0.16, 0.27], [0.0, 0.27]], BISHOP, ROOK, QUEEN, KING][kind]
	clay.add(_turned(line), Transform3D.IDENTITY, ink)
	var dark := grey(0.04, PLAIN)
	match kind:
		1:
			var horse := _horse(tone).make().surface_get_arrays(0)
			var first: int = clay._points.size()
			clay._points.append_array(horse[Mesh.ARRAY_VERTEX])
			clay._normals.append_array(horse[Mesh.ARRAY_NORMAL])
			clay._inks.append_array(horse[Mesh.ARRAY_COLOR])
			for i: int in horse[Mesh.ARRAY_INDEX]:
				clay._order.append(first + i)
		2:  # the cut in the hat
			clay.pill(Vector3(0.015, 0.80, 0.195), Vector3(0.115, 0.925, 0.10), 0.016, dark)
		3:
			for i in 6:
				var turn := Basis(Vector3.UP, (i + 0.5) * TAU / 6.0)
				clay.add(Clay.rounded(Vector3(0.155, 0.13, 0.085), 0.021), Transform3D(turn, turn * Vector3(0, 0.79, 0.238)), ink)
		4:
			for i in 8:
				clay.ball(Vector3(0, 1.045, 0) + Vector3(0.222, 0, 0).rotated(Vector3.UP, (i + 0.5) * TAU / 8.0), Vector3.ONE * 0.045, ink)
			clay.ball(Vector3(0, 1.10, 0), Vector3.ONE * 0.06, ink)
		5:
			clay.add(Clay.rounded(Vector3(0.075, 0.25, 0.07), 0.021), Transform3D(Basis.IDENTITY, Vector3(0, 1.19, 0)), ink)
			clay.add(Clay.rounded(Vector3(0.20, 0.075, 0.07), 0.021), Transform3D(Basis.IDENTITY, Vector3(0, 1.215, 0)), ink)
	var tilt := Basis(Vector3.RIGHT, TILT)
	for i in clay._points.size():
		clay._points[i] = tilt * clay._points[i]
		clay._normals[i] = tilt * clay._normals[i]
	return clay.mesh()


## Turned on a lathe. Corners sharper than half a right angle stay sharp.
func _turned(line: Array) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var order := PackedInt32Array()
	var many := 48
	var flats: Array[Vector2] = []
	for i in line.size() - 1:
		var step := Vector2(line[i + 1][0] - line[i][0], line[i + 1][1] - line[i][1])
		flats.append(Vector2(step.y, -step.x).normalized())
	for i in line.size() - 1:
		for end in 2:
			var here := flats[i]
			var next := i + (1 if end else -1)
			if next >= 0 and next < flats.size() and here.dot(flats[next]) > 0.55:
				here = (here + flats[next]).normalized()
			for k in many:
				var out := Vector3(1, 0, 0).rotated(Vector3.UP, k * TAU / many)
				points.append(out * line[i + end][0] + Vector3.UP * line[i + end][1])
				normals.append(out * here.x + Vector3.UP * here.y)
		var from := i * many * 2
		for k in many:
			var j := (k + 1) % many
			order.append_array([from + k, from + many + k, from + many + j, from + k, from + many + j, from + j])
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_NORMAL] = normals
	parts[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return mesh


## A horse that looks to the left, three quarters to us.
func _horse(tone: float) -> Sculpt:
	var it := Sculpt.new()
	it.want = 14000
	var turn := Basis(Vector3.UP, 0.35)
	var v := func(x: float, y: float, z := 0.0) -> Vector3: return turn * Vector3(x, y, z)
	var coat := it.layer(grey(tone, SHINY), 0.014)
	coat.limb(v.call(0.02, 0.24), v.call(0.13, 0.52), 0.21, 0.165, 0.03)
	coat.limb(v.call(0.13, 0.52), v.call(0.04, 0.82), 0.165, 0.115, 0.03)
	coat.limb(v.call(0.03, 0.83), v.call(-0.20, 0.66), 0.120, 0.072, 0.03)
	coat.limb(v.call(-0.19, 0.67), v.call(-0.245, 0.615), 0.078, 0.066, 0.015)
	coat.egg(v.call(-0.02, 0.72), Vector3(0.10, 0.10, 0.10), 0.02)
	for side: float in [-1.0, 1.0]:
		coat.limb(v.call(0.06, 0.91, side * 0.055), v.call(0.05, 1.03, side * 0.07), 0.042, 0.010, 0.012)
	# The mane, in locks.
	var mane := it.layer(grey(tone * 0.80, SHINY), 0.014, [], func(p: Vector3) -> float: return 0.010 * sin(p.y * 70.0 + p.x * 20.0))
	mane.limb(v.call(0.10, 0.92), v.call(0.22, 0.74), 0.052, 0.062, 0.02)
	mane.limb(v.call(0.22, 0.74), v.call(0.285, 0.48), 0.062, 0.050, 0.02)
	var fine := Clay.new()
	var dark := grey(0.04, SHINY)
	var out: Vector3 = v.call(0.0, 0.0, 1.0)
	fine.ball(v.call(-0.035, 0.815, 0.103), Vector3(0.030, 0.026, 0.020), dark)
	fine.ball(v.call(-0.042, 0.824, 0.122), Vector3.ONE * 0.008, Color(1, 1, 1, SHINY))
	fine.ball(v.call(-0.262, 0.645, 0.050), Vector3(0.014, 0.017, 0.012), dark)
	fine.pill(v.call(-0.285, 0.592, 0.040), v.call(-0.20, 0.615, 0.064), 0.008, dark)
	it.stick(fine, [])
	return it


## With an edge all round, so that both sides stand out from any square.
func _edged(shot: Image, ink: Color) -> Image:
	var out := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	var wide := 4
	for y in SIDE:
		for x in SIDE:
			var near := 0.0
			for dy in range(-wide, wide + 1):
				for dx in range(-wide, wide + 1):
					var far := Vector2(dx, dy).length()
					if far < wide + 0.5 and x + dx >= 0 and y + dy >= 0 and x + dx < SIDE and y + dy < SIDE:
						near = maxf(near, shot.get_pixel(x + dx, y + dy).a * clampf(wide + 0.5 - far, 0.0, 1.0))
			var body := shot.get_pixel(x, y)
			var whole := body.a + near * (1.0 - body.a)
			var tone := ink.lerp(body, body.a / maxf(whole, 0.001))
			out.set_pixel(x, y, Color(tone.r, tone.g, tone.b, whole))
	return out
