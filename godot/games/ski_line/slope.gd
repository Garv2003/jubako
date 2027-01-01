extends RefCounted
## What is on the slope at night: firs under snow and gates.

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

