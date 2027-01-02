extends RefCounted
## How Screw Loose looks: brushed steel plates, screws and boxes, each made once
## into a mesh. `unit` is how many pixels one unit of the board is.

const Logic := preload("res://games/screw_loose/logic.gd")
const Stamp := preload("res://games/hex_heaps/stamp.gd")
const Signs := preload("res://shared/signs.gd")

const TONES := [0.5, 0.66, 0.42, 0.58, 0.74, 0.46, 0.62]


## A plate where it lies, in pixels from the corner of the board. Returns the
## plate and its shadow.
static func plate(board: Dictionary, p: int, last: int, unit: float) -> Array:
	var place := Logic.pose(board, p, last)
	var line := PackedVector2Array()
	for at in place * Logic.outline(board.plates[p][0]):
		line.append(at * unit)
	line = Stamp.rounded(line, 3.2 * unit, 4)
	var tone: float = TONES[(p * 3 + board.plates[p][0]) % TONES.size()]
	var steel := Color(tone, tone, tone)
	var dark := Stamp.new()
	dark.shadow(line, 2.6 * unit, 0.62)
	var all := Stamp.new()
	all.fill(Stamp.grown(line, 1.6), Color(0.03, 0.03, 0.03))
	all.fill(line, steel, 0.16)
	_brush(all, line, place, unit, steel, p)
	_gleam(all, line, unit)
	# A cut edge: bright where it faces the lamp.
	all.bevel(line, 0.75 * unit, steel.lightened(0.18), 0.62)
	all.bevel(Stamp.grown(line, -0.75 * unit), 0.5 * unit, Color(steel.darkened(0.25), 0.6), -0.3, Color(steel, 0.0))
	return [all.mesh(), dark.mesh()]


## Hundreds of fine scratches along the plate.
static func _brush(all: Stamp, line: PackedVector2Array, place: Transform2D, unit: float, steel: Color, p: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = p * 31 + 7
	var way := place.x.normalized()
	var side := way.orthogonal()
	var middle := place.origin * unit
	var inner := Stamp.grown(line, -0.9 * unit)
	var step := 0.52 * unit
	var half := 30.0 * unit
	for i in range(-int(half / step), int(half / step)):
		var off := side * (i + rng.randf_range(-0.4, 0.4)) * step
		for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([middle + off - way * half, middle + off + way * half]), inner):
			var a := part[0]
			var b := part[-1]
			# In pieces, each a little lighter or darker than the steel.
			var far := a.distance_to(b)
			var from := 0.0
			while from < far:
				var to := minf(from + rng.randf_range(4.0, 16.0) * unit, far)
				var lit := steel.lightened(0.3) if rng.randf() < 0.5 else steel.darkened(0.4)
				lit.a = rng.randf_range(0.08, 0.3)
				var none := Color(lit, 0.0)
				var c := a.move_toward(b, from)
				var d := a.move_toward(b, to)
				var thin := side * step * 0.5
				var mid := (c + d) / 2.0
				all.four(c - thin, mid - thin, mid + thin, c + thin, none, lit, lit, none)
				all.four(mid - thin, d - thin, d + thin, mid + thin, lit, none, none, lit)
				from = to


## The lamp lies across the plate as a soft slanting band.
static func _gleam(all: Stamp, line: PackedVector2Array, unit: float) -> void:
	var middle := Vector2.ZERO
	for at in line:
		middle += at / line.size()
	var across := Vector2(0.86, 0.5)
	var along := across.orthogonal()
	var inner := Stamp.grown(line, -0.9 * unit)
	for band: Array in [[-9.0, 6.0, 0.24], [3.5, 2.2, 0.16]]:
		var at: Vector2 = middle + across * band[0] * unit
		for side: float in [-1.0, 1.0]:
			var strip := PackedVector2Array([at - along * 60 * unit, at + along * 60 * unit, at + (along * 60 + across * band[1] * side) * unit, at + (along * -60 + across * band[1] * side) * unit])
			for piece in Geometry2D.intersect_polygons(inner, strip):
				var tones := PackedColorArray()
				for spot in piece:
					tones.append(Color(1, 1, 1, band[2] * (1.0 - clampf(absf((spot - at).dot(across)) / (band[1] * unit), 0.0, 1.0))))
				for i in Geometry2D.triangulate_polygon(piece):
					all.points.append(piece[i])
					all.inks.append(tones[i])


## A screw with a round head and its sign cut into it.
static func screw(sign: int, r: float) -> ArrayMesh:
	var paper: Color = Signs.PAPER[sign]
	var all := Stamp.new()
	all.shadow(Stamp.oval(Vector2(0.1, 0.2) * r, Vector2(1.16, 1.16) * r), r * 0.4, 0.75)
	all.fill(Stamp.oval(Vector2.ZERO, Vector2(r, r) * 1.02, 32), Color(0.02, 0.02, 0.02))
	all.fill(Stamp.oval(Vector2.ZERO, Vector2(r, r) * 0.95, 32), Color(0.62, 0.62, 0.62), 0.5)
	all.ball(Vector2.ZERO, Vector2(r, r) * 0.84, paper.lightened(0.04), 0.62)
	all.sign(sign, Vector2(0.03, 0.045) * r, r * 0.56, Color(1, 1, 1, 0.6) if paper.r > 0.5 else Color(0, 0, 0, 0.8))
	all.sign(sign, Vector2.ZERO, r * 0.56, Signs.INK[sign])
	return all.mesh()


## The hole a screw leaves.
static func hole(r: float) -> ArrayMesh:
	var all := Stamp.new()
	all.fill(Stamp.oval(Vector2(0.06, 0.08) * r, Vector2(r, r) * 0.56), Color(0.85, 0.85, 0.85, 0.5))
	all.fill(Stamp.oval(Vector2.ZERO, Vector2(r, r) * 0.52), Color(0.035, 0.035, 0.035), -0.5)
	return all.mesh()


## A box with three places, its middle at zero.
static func box(size: Vector2, r: float) -> ArrayMesh:
	var all := Stamp.new()
	var line := Stamp.rounded(Stamp.box(Rect2(-size / 2.0, size)), 16.0)
	all.shadow(Stamp.grown(Transform2D(0.0, Vector2(4, 9)) * line, 4.0), 20.0, 0.7)
	all.fill(line, Color(0.3, 0.3, 0.3), 0.3)
	all.bevel(line, 4.0, Color(0.62, 0.62, 0.62), 0.6)
	var inner := Stamp.grown(line, -9.0)
	all.fill(inner, Color(0.1, 0.1, 0.1), -0.3)
	all.bevel(inner, 4.0, Color(0.14, 0.14, 0.14), -0.8)
	for i in 3:
		_socket(all, Vector2(place_in_box(i, size), 0), r)
	return all.mesh()


static func place_in_box(i: int, size: Vector2) -> float:
	return (i - 1) * (size.x - 26.0) / 3.0


static func _socket(all: Stamp, at: Vector2, r: float) -> void:
	var line := Stamp.oval(at, Vector2(r, r) * 1.04, 30)
	all.fill(line, Color(0.045, 0.045, 0.045), -0.4)
	all.bevel(line, 2.5, Color(0.22, 0.22, 0.22), -0.85)


## What does not move: the board, with a threaded hole for every screw, and the
## spare row.
static func ground(board: Dictionary, rect: Rect2, unit: float, spares: PackedVector2Array, r: float) -> ArrayMesh:
	var all := Stamp.new()
	var line := Stamp.rounded(Stamp.box(rect), 24.0)
	all.shadow(Stamp.grown(Transform2D(0.0, Vector2(4, 12)) * line, 6.0), 34.0, 0.7)
	all.fill(line, Color(0.115, 0.115, 0.115), 0.35)
	all.bevel(line, 4.0, Color(0.36, 0.36, 0.36), 0.6)
	# Painted wood: long boards with a groove between them.
	for i in range(1, 5):
		var x := rect.position.x + rect.size.x * i / 5.0
		all.line(Vector2(x, rect.position.y + 5), Vector2(x, rect.end.y - 5), 3.0, Color(0.03, 0.03, 0.03))
		all.line(Vector2(x + 2.5, rect.position.y + 5), Vector2(x + 2.5, rect.end.y - 5), 1.5, Color(0.2, 0.2, 0.2))
	for spot: Vector2 in board.spots:
		var at := rect.position + spot * unit
		all.fill(Stamp.oval(at, Vector2(unit, unit) * 1.5, 16), Color(0.02, 0.02, 0.02))
		all.fill(Stamp.oval(at + Vector2(0.4, 0.5) * unit, Vector2(unit, unit) * 0.7, 12), Color(0.16, 0.16, 0.16))
	var bar := Stamp.rounded(Stamp.box(Rect2(spares[0], spares[-1] - spares[0]).grow(r + 11.0)), 20.0)
	all.shadow(Stamp.grown(Transform2D(0.0, Vector2(3, 7)) * bar, 4.0), 18.0, 0.6)
	all.fill(bar, Color(0.15, 0.15, 0.15), 0.3)
	all.bevel(bar, 3.5, Color(0.4, 0.4, 0.4), 0.6)
	for at in spares:
		_socket(all, at, r)
	return all.mesh()
