extends RefCounted
## What stands in the five parts of the house, one or more shapes for each, and
## the small things on the floor.

const Clay := preload("res://shared/stage/clay.gd")


static func tone(t: float) -> Color:
	return Color(t, t, t)


static func blocks(place: int) -> Array[ArrayMesh]:
	var made: Array[ArrayMesh] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3 + place
	for kind in [1, 3, 2, 3, 2][place]:
		var it := Clay.new()
		match place:
			0:  # a hedge, clipped square, with leaves
				it.box(Vector3(0, 0.22, 0), Vector3(1.0, 0.44, 1.0), 0.10, tone(0.20))
				for i in 46:
					var at := Vector3(rng.randf_range(-0.46, 0.46), 0.43, rng.randf_range(-0.46, 0.46))
					if i > 30:
						at = Vector3(rng.randf_range(-0.46, 0.46), rng.randf_range(0.08, 0.38), 0.49)
					it.add(Clay.rounded(Vector3(0.15, 0.05, 0.10), 0.02), Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))), at), tone(rng.randf_range(0.22, 0.50)))
			1:  # a plinth with a vase, a bust or a picture
				it.box(Vector3(0, 0.15, 0), Vector3(0.97, 0.30, 0.97), 0.03, tone(0.50))
				it.box(Vector3(0, 0.32, 0), Vector3(0.84, 0.06, 0.84), 0.02, tone(0.62))
				match kind:
					0:
						it.ball(Vector3(0, 0.52, 0), Vector3(0.20, 0.19, 0.20), tone(0.75))
						it.disc(Vector3(0, 0.72, 0), 0.10, 0.12, tone(0.75))
						it.hoop(Vector3(0, 0.78, 0), 0.10, 0.03, tone(0.85))
						it.hoop(Vector3(0, 0.54, 0), 0.19, 0.025, tone(0.25))
					1:
						it.disc(Vector3(0, 0.38, 0), 0.20, 0.08, tone(0.35))
						it.ball(Vector3(0, 0.47, 0), Vector3(0.22, 0.11, 0.13), tone(0.80))
						it.ball(Vector3(0, 0.67, 0.01), Vector3(0.12, 0.15, 0.13), tone(0.80))
						it.ball(Vector3(0, 0.665, 0.14), Vector3(0.022, 0.04, 0.03), tone(0.80))
						it.ball(Vector3(0, 0.75, -0.02), Vector3(0.13, 0.09, 0.13), tone(0.62))
					2:
						var back := Basis(Vector3.RIGHT, -0.75)
						it.add(Clay.rounded(Vector3(0.68, 0.56, 0.06), 0.02), Transform3D(back, Vector3(0, 0.50, 0)), tone(0.72))
						it.add(Clay.rounded(Vector3(0.54, 0.42, 0.04), 0.01), Transform3D(back, Vector3(0, 0.52, 0.03)), tone(0.10))
						it.add(Clay.rounded(Vector3(0.24, 0.20, 0.03), 0.01), Transform3D(back * Basis(Vector3.BACK, 0.78), Vector3(-0.04, 0.50, 0.055)), tone(0.55))
						it.ball(Vector3(0.15, 0.62, 0.0), Vector3(0.05, 0.05, 0.05), tone(0.75))
			2:  # shelves of books
				it.box(Vector3(0, 0.24, -0.04), Vector3(1.0, 0.48, 0.90), 0.03, tone(0.17))
				for row in 2:
					var x := -0.44
					while x < 0.40:
						var wide := rng.randf_range(0.07, 0.13)
						var high := rng.randf_range(0.24, 0.36)
						var shade := [0.28, 0.42, 0.58, 0.72][rng.randi() % 4] as float
						it.box(Vector3(x + wide / 2.0, 0.42 + high * 0.28, -0.24 + row * 0.42), Vector3(wide * 0.92, high * 0.6, 0.30), 0.012, tone(shade))
						it.box(Vector3(x + wide / 2.0, 0.42 + high * 0.28, -0.085 + row * 0.42), Vector3(wide * 0.96, 0.03, 0.012), 0.004, tone(minf(1.0, shade + 0.3)))
						x += wide
			3:  # worktops with a stove, a sink, or a pot
				it.box(Vector3(0, 0.19, 0), Vector3(0.98, 0.38, 0.96), 0.02, tone(0.34))
				it.box(Vector3(0, 0.41, 0), Vector3(1.0, 0.07, 1.0), 0.02, tone(0.66))
				for x: float in [-0.24, 0.24]:
					it.box(Vector3(x, 0.20, 0.485), Vector3(0.42, 0.28, 0.02), 0.008, tone(0.44))
					it.box(Vector3(x, 0.29, 0.50), Vector3(0.14, 0.025, 0.03), 0.01, tone(0.80))
				match kind:
					0:
						it.box(Vector3(0, 0.45, 0), Vector3(0.80, 0.03, 0.80), 0.01, tone(0.10))
						for spot: Vector2 in [Vector2(-0.19, -0.19), Vector2(0.19, -0.19), Vector2(-0.19, 0.19), Vector2(0.19, 0.19)]:
							it.hoop(Vector3(spot.x, 0.475, spot.y), 0.12, 0.022, tone(0.45))
							it.disc(Vector3(spot.x, 0.475, spot.y), 0.045, 0.03, tone(0.45))
					1:
						it.box(Vector3(0, 0.445, 0.04), Vector3(0.70, 0.02, 0.56), 0.008, tone(0.12))
						it.pill(Vector3(0, 0.44, -0.34), Vector3(0, 0.64, -0.34), 0.03, tone(0.85))
						it.pill(Vector3(0, 0.64, -0.34), Vector3(0, 0.62, -0.10), 0.03, tone(0.85))
					2:
						it.disc(Vector3(0.05, 0.54, 0), 0.24, 0.20, tone(0.52))
						it.hoop(Vector3(0.05, 0.64, 0), 0.23, 0.02, tone(0.80))
						it.disc(Vector3(0.05, 0.65, 0), 0.22, 0.03, tone(0.62))
						it.ball(Vector3(0.05, 0.69, 0), Vector3(0.04, 0.035, 0.04), tone(0.10))
			4:  # barrels, standing and lying
				if kind == 0:
					it.disc(Vector3(0, 0.27, 0), 0.43, 0.54, tone(0.36))
					for y: float in [0.10, 0.44]:
						it.hoop(Vector3(0, y, 0), 0.425, 0.03, tone(0.70))
					it.hoop(Vector3(0, 0.54, 0), 0.38, 0.03, tone(0.52))
					for i in 5:
						it.box(Vector3(-0.26 + i * 0.13, 0.545, 0), Vector3(0.12, 0.02, sqrt(0.13 - pow(-0.26 + i * 0.13, 2.0)) * 2.0), 0.006, tone(0.34 + 0.05 * (i % 2)))
				else:
					var lie := Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0, 0.33, 0))
					var drum := CylinderMesh.new()
					drum.top_radius = 0.33
					drum.bottom_radius = 0.33
					drum.height = 0.90
					drum.radial_segments = 20
					drum.rings = 0
					it.add(drum, lie, tone(0.36))
					for x: float in [-0.36, -0.14, 0.14, 0.36]:
						var band := CylinderMesh.new()
						band.top_radius = 0.345
						band.bottom_radius = 0.345
						band.height = 0.06
						band.radial_segments = 20
						band.rings = 0
						it.add(band, Transform3D(lie.basis, Vector3(x, 0.33, 0)), tone(0.70))
					for z: float in [-0.36, 0.36]:
						it.box(Vector3(0, 0.05, z), Vector3(0.94, 0.10, 0.10), 0.02, tone(0.26))
		made.append(it.mesh())
	return made


static func bush() -> ArrayMesh:
	var it := Clay.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 7:
		var way := Vector2.from_angle(TAU * i / 7.0) * 0.24
		it.ball(Vector3(way.x, 0.22, way.y), Vector3(0.23, 0.22, 0.23), tone(0.24))
	it.ball(Vector3(0, 0.34, 0), Vector3(0.28, 0.24, 0.28), tone(0.30))
	for i in 60:
		var way := Vector2.from_angle(rng.randf() * TAU)
		var out := sqrt(rng.randf()) * 0.44
		it.add(Clay.rounded(Vector3(0.15, 0.035, 0.09), 0.015), Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU, rng.randf_range(-0.7, 0.7))), Vector3(way.x * out, 0.60 - out * out * 1.7, way.y * out)), tone(rng.randf_range(0.42, 0.82)))
	return it.mesh()


static func rug() -> ArrayMesh:
	var it := Clay.new()
	it.box(Vector3(0, 0.015, 0), Vector3(1.0, 0.03, 0.74), 0.01, tone(0.16))
	for z: float in [-0.30, 0.30]:
		it.box(Vector3(0, 0.03, z), Vector3(1.0, 0.012, 0.05), 0.004, tone(0.62))
	for i in 4:
		it.add(Clay.rounded(Vector3(0.15, 0.012, 0.15), 0.004), Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(-0.375 + i * 0.25, 0.03, 0)), tone(0.62))
	for i in 10:
		for z: float in [-0.41, 0.41]:
			it.box(Vector3(-0.45 + i * 0.1, 0.01, z), Vector3(0.03, 0.015, 0.09), 0.005, tone(0.55))
	return it.mesh()


## Boards that lie loose, one of them broken.
static func creak() -> ArrayMesh:
	var it := Clay.new()
	for i in 3:
		var z := -0.28 + i * 0.28
		it.add(Clay.rounded(Vector3(0.92, 0.05, 0.25), 0.015), Transform3D(Basis(Vector3.UP, [0.03, -0.05, 0.02][i]), Vector3(0, 0.03, z)), tone(0.55 + 0.1 * (i % 2)))
		for x: float in [-0.38, 0.38]:
			it.ball(Vector3(x, 0.06, z), Vector3(0.02, 0.012, 0.02), tone(0.1))
	var from := Vector3(-0.22, 0.058, -0.40)
	for to: Vector3 in [Vector3(-0.06, 0.058, -0.16), Vector3(-0.15, 0.058, 0.04), Vector3(0.12, 0.058, 0.20), Vector3(0.05, 0.058, 0.40)]:
		it.pill(from, to, 0.022, tone(0.0))
		from = to
	return it.mesh()


static func cake() -> ArrayMesh:
	var it := Clay.new()
	it.disc(Vector3(0, 0.03, 0), 0.36, 0.035, tone(0.75))
	it.disc(Vector3(0, 0.13, 0), 0.27, 0.16, tone(0.95))
	it.hoop(Vector3(0, 0.135, 0), 0.262, 0.022, tone(0.22))
	it.disc(Vector3(0, 0.235, 0), 0.275, 0.05, tone(1.0))
	for i in 8:
		var way := Vector2.from_angle(TAU * i / 8.0) * 0.215
		it.ball(Vector3(way.x, 0.275, way.y), Vector3(0.055, 0.045, 0.055), tone(1.0))
	return it.mesh()


static func cherry() -> ArrayMesh:
	var it := Clay.new()
	it.ball(Vector3(0, 0.345, 0), Vector3.ONE * 0.10, Color.WHITE)
	return it.mesh()
