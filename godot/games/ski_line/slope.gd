extends RefCounted
## What is on the slope at night: skier, firs under snow, gates.

const Clay := preload("res://shared/stage/clay.gd")
const SNOW := Color(0.92, 0.92, 0.92)
const BLACK := Color(0.03, 0.03, 0.03)


static func fir() -> ArrayMesh:
	var it := Clay.new()
	it.cone(Vector3.ZERO, 0.2, 2.0, Color(0.20, 0.20, 0.20), 6)
	it.cone(Vector3.ZERO, 0.8, 0.22, SNOW, 9)
	for tier in 4:
		var low := 0.45 + tier * 0.62
		var wide := 1.10 - tier * 0.23
		# Branches like a star, and a smaller star of snow on them.
		it.star(Vector3(0, low, 0), wide, 1.15, 8, 0.72, tier * 0.5, Color(0.20, 0.20, 0.20))
		it.star(Vector3(0, low + 0.17, 0), wide * 0.90, 1.05, 8, 0.58, tier * 0.5, SNOW)
	return it.mesh()


## The flag hangs inwards over the fast lane, to the right if `way` is 1.
static func gate(way: float, lane: float, ink: Color) -> ArrayMesh:
	var it := Clay.new()
	it.pill(Vector3(0, 0, 0), Vector3(0, 2.55, 0), 0.10, ink)
	for y: float in [0.55, 1.15]:
		it.disc(Vector3(0, y, 0), 0.112, 0.22, SNOW)
	it.ball(Vector3(0, 2.68, 0), Vector3.ONE * 0.15, SNOW)
	it.ball(Vector3(0, 0, 0), Vector3(0.42, 0.18, 0.42), SNOW)
	# Cloth in the wind.
	for i in 6:
		var wave := sin(i * 1.2) * 0.07
		it.box(Vector3(way * (0.12 + (i + 0.5) * lane / 6.5), 2.16 - i * 0.015, wave), Vector3(lane / 6.0, 0.72, 0.05), 0.0, ink if i != 2 and i != 3 else SNOW)
	for i in 3:
		it.box(Vector3(way * (0.2 + i * 0.33), 0.03, 0), Vector3(0.18, 0.04, 1.6), 0.0, ink)
	return it.mesh()


## Seen from behind, going along -z.
static func skier(ink: Color) -> ArrayMesh:
	var it := Clay.new()
	var dark := ink.darkened(0.35)
	for side: float in [-1.0, 1.0]:
		it.box(Vector3(side * 0.2, 0.05, -0.05), Vector3(0.16, 0.05, 1.8), 0.0, SNOW)
		it.box(Vector3(side * 0.2, 0.08, -0.05), Vector3(0.05, 0.02, 1.7), 0.0, ink)
		it.pill(Vector3(side * 0.2, 0.06, -0.94), Vector3(side * 0.2, 0.26, -1.18), 0.06, SNOW)
		it.pill(Vector3(side * 0.2, 0.16, 0.08), Vector3(side * 0.2, 0.18, -0.14), 0.12, BLACK)
		it.pill(Vector3(side * 0.2, 0.25, 0.05), Vector3(side * 0.24, 0.55, -0.16), 0.13, dark)
		it.pill(Vector3(side * 0.24, 0.55, -0.16), Vector3(side * 0.15, 0.80, 0.16), 0.155, dark)
		it.pill(Vector3(side * 0.30, 1.30, 0.0), Vector3(side * 0.52, 1.00, 0.10), 0.12, ink)
		it.pill(Vector3(side * 0.52, 1.00, 0.10), Vector3(side * 0.56, 0.95, -0.20), 0.105, ink)
		it.ball(Vector3(side * 0.56, 0.95, -0.28), Vector3.ONE * 0.12, BLACK)
		it.pill(Vector3(side * 0.56, 1.06, -0.32), Vector3(side * 0.68, 0.34, 0.75), 0.028, Color(0.7, 0.7, 0.7))
		it.disc(Vector3(side * 0.67, 0.40, 0.66), 0.09, 0.02, BLACK)
		it.pill(Vector3(side * 0.13, 1.32, 0.16), Vector3(side * 0.13, 1.02, 0.34), 0.035, BLACK)
	it.ball(Vector3(0, 0.82, 0.14), Vector3(0.27, 0.22, 0.25), dark)
	it.pill(Vector3(0, 0.92, 0.12), Vector3(0, 1.24, 0.0), 0.28, ink)
	it.box(Vector3(0, 1.12, 0.33), Vector3(0.34, 0.40, 0.20), 0.06, SNOW)  # a pack
	it.box(Vector3(0, 1.06, 0.44), Vector3(0.22, 0.16, 0.06), 0.0, Color(0.5, 0.5, 0.5))
	it.hoop(Vector3(0, 1.45, 0), 0.14, 0.07, SNOW)
	it.pill(Vector3(0.05, 1.46, 0.12), Vector3(0.20, 1.42, 0.50), 0.075, SNOW)
	it.pill(Vector3(0.02, 1.46, 0.12), Vector3(0.06, 1.34, 0.46), 0.065, SNOW)
	it.ball(Vector3(0, 1.69, 0), Vector3(0.235, 0.23, 0.245), ink)
	it.hoop(Vector3(0, 1.68, 0), 0.225, 0.045, BLACK)
	it.ball(Vector3(0, 1.97, 0.0), Vector3.ONE * 0.10, SNOW)
	return it.mesh()
