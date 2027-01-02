extends RefCounted
## How Ant Line looks: ants, crumbs, leaves, nests and the patch of soil, each
## made once into a mesh.

const Stamp := preload("res://games/hex_heaps/stamp.gd")
const Signs := preload("res://shared/signs.gd")
const Ui := preload("res://shared/ui.gd")

const WAYS := 24  # directions an ant is drawn in
const STEPS := 6  # and steps of its walk
const KINDS := 3  # crumbs of one sign are not all alike

static var _ants := {}


## An ant of length `size` at `at`, heading along `way`. `walk` counts steps.
static func draw(canvas: CanvasItem, at: Vector2, way: float, walk: float, size: float) -> void:
	var turn := posmod(roundi(way / TAU * WAYS), WAYS)
	var step := posmod(int(walk * STEPS), STEPS)
	var key := [turn, step, int(size), Ui.ACCENT]
	if not _ants.has(key):
		if _ants.size() > 400:
			_ants.clear()
		_ants[key] = _ant(TAU * turn / WAYS, float(step) / STEPS, size)
	canvas.draw_mesh(_ants[key], null, Transform2D(0.0, at))


## Head, chest and tail, six legs that move three by three, and two feelers.
static func _ant(way: float, step: float, size: float) -> ArrayMesh:
	var all := Stamp.new()
	var place := Transform2D(way, Vector2(size, size), 0.0, Vector2.ZERO)
	var fall := Vector2(0.07, 0.13) * size
	for part: Array in [[Vector2(-0.3, 0), Vector2(0.24, 0.17)], [Vector2(0.02, 0), Vector2(0.14, 0.1)], [Vector2(0.27, 0), Vector2(0.14, 0.13)]]:
		all.fill(Transform2D(0.0, fall) * (place * Stamp.oval(part[0], part[1] * 1.1, 14)), Color(0, 0, 0, 0.45))
	var leg := Ui.ACCENT.darkened(0.25)
	for edge: bool in [true, false]:
		var ink := Color.BLACK if edge else leg
		var more := 2.6 if edge else 0.0
		for side: float in [-1.0, 1.0]:
			for i in 3:
				var swing := sin((step + (0.5 if (i % 2 == 0) == (side > 0.0) else 0.0)) * TAU) * 0.085
				var hip := Vector2(0.09 - i * 0.08, side * 0.07)
				var knee := Vector2(0.19 - i * 0.19 + swing * 0.6, side * 0.25)
				var foot := Vector2(0.3 - i * 0.3 + swing, side * 0.4)
				all.line(place * hip, place * knee, size * 0.055 + more, ink)
				all.line(place * knee, place * foot, size * 0.05 + more, ink, size * 0.025 + more)
			# Feelers with a bend.
			var bend := Vector2(0.47, side * (0.15 + 0.03 * sin(step * TAU)))
			all.line(place * Vector2(0.35, side * 0.06), place * bend, size * 0.04 + more, ink)
			all.line(place * bend, place * (bend + Vector2(0.14, side * 0.02)), size * 0.035 + more, ink, size * 0.02 + more)
	for part: Array in [[Vector2(-0.3, 0), Vector2(0.24, 0.17)], [Vector2(0.02, 0), Vector2(0.14, 0.1)], [Vector2(0.27, 0), Vector2(0.14, 0.13)]]:
		_body(all, place, part[0], part[1])
	for side: float in [-1.0, 1.0]:
		all.fill(place * Stamp.oval(Vector2(0.32, side * 0.07), Vector2(0.032, 0.032), 8), Color.BLACK)
	return all.mesh()


## A shiny egg, lit from the upper left whichever way the ant goes.
static func _body(all: Stamp, place: Transform2D, at: Vector2, half: Vector2) -> void:
	all.fill(place * Stamp.oval(at, half + Vector2(0.035, 0.035), 18), Color.BLACK)
	var line: PackedVector2Array = place * Stamp.oval(at, half, 18)
	var middle := place * at
	var lamp: Vector2 = Stamp.LAMP
	var shine := middle + lamp * half.y * place.get_scale().x * 0.45
	for i in line.size():
		var j := (i + 1) % line.size()
		var a := Ui.ACCENT.darkened(0.45 - 0.4 * (line[i] - middle).normalized().dot(lamp))
		var b := Ui.ACCENT.darkened(0.45 - 0.4 * (line[j] - middle).normalized().dot(lamp))
		all.three(line[i], line[j], shine, a, b, Ui.ACCENT.lightened(0.55))


## A rough crumb of baked dough with its sign in it, in a box of side `cell`.
static func crumb(sign: int, kind: int, cell: float) -> Stamp:
	var rng := RandomNumberGenerator.new()
	rng.seed = sign * 10 + kind + 3
	var paper: Color = Signs.PAPER[sign]
	if paper.r < 0.3:
		paper = paper.lightened(0.06)
	var line := PackedVector2Array()
	for i in 14:
		var way := Vector2.from_angle(TAU * i / 14.0)
		var square := way / maxf(absf(way.x), absf(way.y))
		line.append(way.lerp(square, 0.62) * cell * rng.randf_range(0.425, 0.475))
	var all := Stamp.new()
	all.fill(Transform2D(0.0, Vector2(0.05, 0.08) * cell) * line, Color(0, 0, 0, 0.6))
	all.fill(line, paper.darkened(0.06), 0.16)
	all.bevel(line, cell * 0.085, paper.lightened(0.22) if paper.r < 0.5 else paper.darkened(0.04), 0.5, Color(paper.darkened(0.06), 0.0))
	for i in 5:  # air holes
		var at := Vector2.from_angle(rng.randf() * TAU) * cell * rng.randf_range(0.3, 0.38)
		all.fill(Stamp.oval(at, Vector2(1, 0.8) * cell * rng.randf_range(0.02, 0.04), 7), paper.darkened(0.45) if paper.r > 0.5 else paper.lightened(0.25))
	all.sign(sign, Vector2.ZERO, cell * 0.25, Signs.INK[sign])
	return all


## A flat stone with room for a sign and a number.
static func stone(size: Vector2, ink: Color) -> ArrayMesh:
	var all := Stamp.new()
	var line := PackedVector2Array()
	for i in 20:
		var way := Vector2.from_angle(TAU * i / 20.0)
		var square := way / maxf(absf(way.x), absf(way.y))
		line.append(way.lerp(square, 0.72) * size * 0.5 * (1.0 + 0.025 * sin(i * 2.4)))
	all.shadow(Transform2D(0.0, Vector2(3, 7)) * Stamp.grown(line, 3.0), 14.0, 0.7)
	all.fill(Transform2D(0.0, Vector2(0, 6)) * line, ink.darkened(0.55))
	all.fill(line, ink, 0.12)
	all.bevel(line, 4.0, ink.lightened(0.25), 0.45, Color(ink, 0.0))
	return all.mesh()


static func frame(size: Vector2) -> ArrayMesh:
	var all := Stamp.new()
	var line := Stamp.rounded(Stamp.box(Rect2(-size / 2.0, size)), 20.0)
	all.bevel(Stamp.grown(line, 4.0), 14.0, Color.BLACK, 0.0)
	all.bevel(line, 7.0, Color.WHITE, 0.0)
	return all.mesh()


## A fallen leaf for ants to wait on, `size` wide and high.
static func leaf(size: Vector2) -> ArrayMesh:
	var all := Stamp.new()
	var line := PackedVector2Array()
	for side: float in [-1.0, 1.0]:
		for i in 9:
			var t := i / 9.0
			var x := lerpf(-0.5, 0.5, t) * -side
			var wave := 0.5 * pow(sin(PI * t), 0.75) * (1.0 + 0.05 * sin(i * 2.1))
			line.append(Vector2(x, side * wave) * size)
	all.shadow(Transform2D(0.0, Vector2(4, 9)) * line, 15.0, 0.65)
	all.fill(line, Color(0.3, 0.3, 0.3), 0.25)
	all.bevel(line, 3.0, Color(0.5, 0.5, 0.5), 0.55, Color(0.3, 0.3, 0.3, 0.0))
	all.line(Vector2(-0.6, 0.05) * size, Vector2(0.46, 0) * size, 5.0, Color(0.46, 0.46, 0.46), 1.5)
	for i in 5:
		var x := -0.34 + i * 0.15
		for side: float in [-1.0, 1.0]:
			all.line(Vector2(x, 0) * size, Vector2(x + 0.11, side * 0.36 * sin(PI * (x + 0.58))) * size, 2.6, Color(0.42, 0.42, 0.42), 1.0)
	return all.mesh()


## A heap of earth with a hole on top, and grains all round.
static func nest(r: float, number: int) -> ArrayMesh:
	var all := Stamp.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = number + 20
	all.shadow(Stamp.oval(Vector2(0.08, 0.2) * r, Vector2(1.2, 0.86) * r), r * 0.45, 0.6)
	all.ball(Vector2(0, 0.08) * r, Vector2(1.06, 0.74) * r, Color(0.34, 0.34, 0.34), 0.25)
	for i in 70:
		var way := rng.randf() * TAU
		var far := rng.randf_range(0.5, 1.14)
		var at := Vector2.from_angle(way) * Vector2(1.0, 0.7) * far * r + Vector2(0, 0.06 * r)
		var big := r * rng.randf_range(0.045, 0.1)
		var tone := rng.randf_range(0.3, 0.62) * (1.0 - 0.3 * Vector2.from_angle(way).dot(Vector2(0.6, 0.8)))
		all.ball(at, Vector2(big, big * 0.85), Color(tone, tone, tone), 0.35)
	all.fill(Stamp.oval(Vector2(0, -0.06) * r, Vector2(0.44, 0.29) * r), Color(0.5, 0.5, 0.5), -0.4)
	all.fill(Stamp.oval(Vector2(0, -0.04) * r, Vector2(0.38, 0.24) * r), Color(0.015, 0.015, 0.015))
	return all.mesh()


## Smooth soil with stones on three sides.
static func patch(rect: Rect2, cell: float) -> ArrayMesh:
	var all := Stamp.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var line := Stamp.rounded(Stamp.box(rect.grow(8.0)), 16.0)
	all.fill(line, Color(0.085, 0.085, 0.085), 0.2)
	for i in 160:
		var tone := rng.randf_range(0.03, 0.2)
		var at := rect.position + Vector2(rng.randf(), rng.randf()) * rect.size
		var big := rng.randf_range(1.0, 2.6)
		all.fill(Stamp.oval(at, Vector2(big, big * 0.8), 7), Color(tone, tone, tone))
	var spots := PackedVector2Array()
	var r := clampf(cell * 0.27, 9.0, 13.0)
	var edge := rect.grow(r + 1.0)
	var at := Vector2(edge.position.x, edge.end.y)
	while at.y > edge.position.y:
		spots.append(at)
		at.y -= r * 1.75
	at = edge.position
	while at.x < edge.end.x:
		spots.append(at)
		at.x += r * 1.75
	at = Vector2(edge.end.x, edge.position.y)
	while at.y < edge.end.y + 2.0:
		spots.append(at)
		at.y += r * 1.75
	for spot in spots:
		all.fill(Stamp.oval(spot + Vector2(0.3, 0.45) * r, Vector2(r, r) * 1.1, 14), Color(0, 0, 0, 0.5))
	for spot in spots:
		var tone := rng.randf_range(0.3, 0.55)
		var half := Vector2(rng.randf_range(0.9, 1.1), rng.randf_range(0.8, 1.0)) * r
		all.ball(spot + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * r * 0.12, half, Color(tone, tone, tone), 0.25)
	return all.mesh()
