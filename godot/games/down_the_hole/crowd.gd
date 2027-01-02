extends RefCounted
## How Down a Hole looks: little people in coats and hats, holes in the paving,
## hedges, and the square itself, each made once into a mesh. Sizes are shares of
## `cell`, the side of a slab.

const Stamp := preload("res://games/hex_heaps/stamp.gd")
const Signs := preload("res://shared/signs.gd")

const SKIN := Color(0.78, 0.78, 0.78)


## A person seen from the front and a little from above, feet at zero. Coat and
## hat belong to the sign. `up` puts the arms up.
static func person(sign: int, cell: float, up: bool) -> ArrayMesh:
	var all := Stamp.new()
	var coat: Color = Signs.PAPER[sign]
	if coat.r < 0.3:
		coat = coat.lightened(0.05)
	var c := cell
	var place := Transform2D(0.0, Vector2(c, c), 0.0, Vector2.ZERO)
	all.shadow(place * Stamp.oval(Vector2(0.07, 0.0), Vector2(0.33, 0.12), 18), c * 0.13, 0.6)
	# Shoes, legs.
	for side: float in [-1.0, 1.0]:
		_part(all, place * Stamp.oval(Vector2(side * 0.105, -0.015), Vector2(0.085, 0.05), 12), Color(0.1, 0.1, 0.1))
		_part(all, place * Stamp.box(Rect2(side * 0.1 - 0.05, -0.13, 0.1, 0.1)), Color(0.22, 0.22, 0.22))
	# Arms hang beside the coat or wave.
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector2(side * 0.2, -0.5)
		var hand := Vector2(side * 0.34, -0.83) if up else Vector2(side * 0.285, -0.25)
		_part(all, _limb(place * shoulder, place * hand, c * 0.12, c * 0.095), coat.darkened(0.16))
		_part(all, Stamp.oval(place * hand, Vector2(0.05, 0.05) * c, 12), SKIN.darkened(0.08 if side < 0.0 else 0.25))
	# The coat: round shoulders, wider at the hem.
	var line := PackedVector2Array([Vector2(-0.12, -0.585), Vector2(0.12, -0.585), Vector2(0.225, -0.52), Vector2(0.245, -0.33), Vector2(0.27, -0.09), Vector2(0.0, -0.065), Vector2(-0.27, -0.09), Vector2(-0.245, -0.33), Vector2(-0.225, -0.52)])
	line = Stamp.rounded(place * line, c * 0.05, 3)
	all.fill(Stamp.grown(line, maxf(1.6, c * 0.022)), Color.BLACK)
	all.fill(line, coat, 0.2)
	all.bevel(line, c * 0.05, coat.lightened(0.16) if coat.r < 0.5 else coat, 0.5, Color(coat, 0.0))
	all.sign(sign, place * Vector2(0.0, -0.3), c * 0.155, Signs.INK[sign])
	# Collar, and the head over it.
	_part(all, place * Stamp.oval(Vector2(0, -0.575), Vector2(0.12, 0.05), 14), coat.darkened(0.3))
	all.fill(Stamp.oval(place * Vector2(0, -0.69), Vector2(0.158, 0.163) * c, 22), Color.BLACK)
	all.ball(place * Vector2(0, -0.69), Vector2(0.138, 0.143) * c, SKIN, 0.5)
	for side: float in [-1.0, 1.0]:
		all.fill(Stamp.oval(place * Vector2(side * 0.05, -0.675), Vector2(0.016, 0.022) * c, 8), Color.BLACK)
	all.line(place * Vector2(-0.03, -0.615), place * Vector2(0.03, -0.615), c * 0.018, Color(0.15, 0.15, 0.15))
	_hat(all, place, sign, c)
	return all.mesh()


static func _part(all: Stamp, line: PackedVector2Array, ink: Color) -> void:
	all.fill(Stamp.grown(line, 1.8), Color.BLACK)
	all.fill(line, ink, 0.25)


static func _limb(from: Vector2, to: Vector2, wide: float, thin: float) -> PackedVector2Array:
	var side := (to - from).normalized().orthogonal() * 0.5
	return Stamp.rounded(PackedVector2Array([from + side * wide, to + side * thin, to - side * thin, from - side * wide]), thin * 0.4, 2) if side.x * (to - from).y < 0.0 else Stamp.rounded(PackedVector2Array([from - side * wide, to - side * thin, to + side * thin, from + side * wide]), thin * 0.4, 2)


## Bowler, bobble hat, cap, top hat, long hair, and a hood.
static func _hat(all: Stamp, place: Transform2D, sign: int, c: float) -> void:
	var dark := Color(0.16, 0.16, 0.16)
	var pale := Color(0.9, 0.9, 0.9)
	match sign:
		0:
			_part(all, place * _dome(0.125, 0.15, -0.765), dark.lightened(0.08))
			_part(all, place * Stamp.oval(Vector2(0, -0.765), Vector2(0.2, 0.034), 20), dark.lightened(0.08))
		1:
			_part(all, place * _dome(0.145, 0.16, -0.76), pale)
			_part(all, place * Stamp.rounded(Stamp.box(Rect2(-0.155, -0.79, 0.31, 0.055)), 0.02, 2), pale.darkened(0.25))
			all.fill(Stamp.oval(place * Vector2(0, -0.935), Vector2(0.056, 0.056) * c, 12), Color.BLACK)
			all.ball(place * Vector2(0, -0.935), Vector2(0.046, 0.046) * c, pale, 0.5)
		2:
			_part(all, place * _dome(0.15, 0.13, -0.765), dark)
			_part(all, place * Stamp.oval(Vector2(0.11, -0.765), Vector2(0.125, 0.03), 16), dark.lightened(0.1))
		3:
			_part(all, place * Stamp.rounded(Stamp.box(Rect2(-0.11, -0.98, 0.22, 0.23)), 0.02, 2), Color(0.55, 0.55, 0.55))
			all.fill(place * Stamp.box(Rect2(-0.11, -0.82, 0.22, 0.045)), Color(0.95, 0.95, 0.95))
			_part(all, place * Stamp.oval(Vector2(0, -0.765), Vector2(0.19, 0.034), 20), Color(0.55, 0.55, 0.55))
		4:
			for side: float in [-1.0, 1.0]:
				_part(all, place * Stamp.oval(Vector2(side * 0.135, -0.65), Vector2(0.05, 0.125), 14), dark.lightened(0.05))
			_part(all, place * _dome(0.165, 0.115, -0.745), dark.lightened(0.05))
		5:
			_part(all, place * _dome(0.16, 0.15, -0.745), pale.darkened(0.3))
			for i in 3:
				all.line(place * Vector2(-0.07 + i * 0.07, -0.76), place * Vector2(-0.055 + i * 0.055, -0.865), c * 0.014, Color(0.2, 0.2, 0.2))


static func _dome(half: float, high: float, foot: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in 13:
		var way := PI + PI * i / 12.0
		line.append(Vector2(cos(way) * half, foot + sin(way) * high))
	return line


## A hole with walls that go down: the lamp reaches the far one. `rim` is the
## ring round it.
static func hole(size: Vector2i, cell: float, rim: Color) -> ArrayMesh:
	var all := Stamp.new()
	var half := Vector2(size) * cell / 2.0
	var line := Stamp.rounded(Stamp.box(Rect2(-half, half * 2.0).grow(-cell * 0.045)), cell * 0.3, 7)
	all.fill(Stamp.grown(line, 2.0), Color.BLACK)
	all.fill(line, rim)
	all.bevel(line, cell * 0.03, rim.lightened(0.25), 0.4, rim)
	var edge := Stamp.grown(line, -cell * 0.075)
	all.fill(edge, Color(0.02, 0.02, 0.02))
	# Bricks on the far walls, lower right, fading into the deep.
	var deep := Stamp.grown(line, -cell * 0.25)
	for i in edge.size():
		var j := (i + 1) % edge.size()
		var out := (edge[j] - edge[i]).normalized().orthogonal()
		var lit := 0.06 + 0.42 * maxf(0.0, -out.dot(Stamp.LAMP))
		all.four(edge[i], edge[j], deep[j], deep[i], Color(lit, lit, lit), Color(lit, lit, lit), Color(0.02, 0.02, 0.02), Color(0.02, 0.02, 0.02))
	return all.mesh()


## The slab that closes a full hole.
static func lid(size: Vector2i, cell: float) -> ArrayMesh:
	var all := Stamp.new()
	var half := Vector2(size) * cell / 2.0
	var line := Stamp.rounded(Stamp.box(Rect2(-half, half * 2.0).grow(-cell * 0.05)), cell * 0.3, 7)
	all.fill(line, Color(0.42, 0.42, 0.42), 0.2)
	all.bevel(line, cell * 0.05, Color(0.66, 0.66, 0.66), 0.6)
	return all.mesh()


## The square: a kerb, slabs of stone, and a clipped hedge in a trough on every
## slab that is closed.
static func square(board: Dictionary, rect: Rect2, cell: float) -> ArrayMesh:
	var all := Stamp.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var kerb := Stamp.rounded(Stamp.box(rect.grow(15.0)), 20.0)
	all.shadow(Stamp.grown(Transform2D(0.0, Vector2(5, 12)) * kerb, 6.0), 30.0, 0.7)
	all.fill(kerb, Color(0.36, 0.36, 0.36), 0.25)
	all.bevel(kerb, 4.0, Color(0.6, 0.6, 0.6), 0.6)
	all.fill(Stamp.rounded(Stamp.box(rect.grow(3.0)), 8.0), Color(0.04, 0.04, 0.04))
	for at: int in board.crowd.size():
		var place := Rect2(rect.position + Vector2(at % board.wide, at / board.wide) * cell, Vector2(cell, cell)).grow(-1.6)
		var tone := rng.randf_range(0.155, 0.215)
		var slab := Stamp.rounded(Stamp.box(place), 6.0, 2)
		all.fill(slab, Color(tone, tone, tone), 0.14)
		all.bevel(slab, 2.6, Color(tone, tone, tone).lightened(0.14), 0.7)
		for i in 5:
			var spot := place.position + Vector2(rng.randf_range(0.1, 0.9), rng.randf_range(0.1, 0.9)) * cell
			var dark := tone * rng.randf_range(0.55, 1.35)
			all.fill(Stamp.oval(spot, Vector2(rng.randf_range(1.0, 2.6), rng.randf_range(0.8, 1.8)), 6), Color(dark, dark, dark))
	for at: int in board.crowd.size():
		if board.walls[at]:
			_hedge(all, rect.position + (Vector2(at % board.wide, at / board.wide) + Vector2(0.5, 0.5)) * cell, cell, rng)
	return all.mesh()


static func _hedge(all: Stamp, at: Vector2, cell: float, rng: RandomNumberGenerator) -> void:
	var trough := Stamp.rounded(Stamp.box(Rect2(at - Vector2(0.44, 0.1) * cell, Vector2(0.88, 0.53) * cell)), cell * 0.08, 3)
	all.shadow(Stamp.grown(Transform2D(0.0, Vector2(0.06, 0.07) * cell) * trough, 3.0), cell * 0.2, 0.65)
	all.fill(Stamp.grown(trough, 2.0), Color.BLACK)
	all.fill(trough, Color(0.47, 0.47, 0.47), 0.2)
	all.bevel(trough, cell * 0.04, Color(0.66, 0.66, 0.66), 0.6)
	all.fill(Stamp.rounded(Stamp.box(Rect2(at - Vector2(0.43, 0.4) * cell, Vector2(0.86, 0.56) * cell)), cell * 0.16, 4), Color(0.05, 0.05, 0.05))
	# Pointed leaves from the back to the front, darker towards the foot and the right.
	for row in 8:
		for i in 9:
			var off := Vector2((i - 4) * 0.093 + 0.04 * (row % 2) - 0.02, -0.36 + row * 0.066)
			var tone := clampf(0.58 - row * 0.05 - i * 0.018 + rng.randf_range(-0.09, 0.09), 0.1, 0.75)
			var long := Vector2.from_angle(rng.randf_range(-2.5, -0.6)) * cell * rng.randf_range(0.06, 0.08)
			var side := long.orthogonal() * 0.55
			var leaf := at + off * cell
			all.fill(PackedVector2Array([leaf - long * 1.25, leaf + side * 1.3, leaf + long * 1.25, leaf - side * 1.3]), Color(0.03, 0.03, 0.03))
			all.fill(PackedVector2Array([leaf - long, leaf + side, leaf + long]), Color(tone, tone, tone).darkened(0.3))
			all.fill(PackedVector2Array([leaf - long, leaf + long, leaf - side]), Color(tone, tone, tone))
