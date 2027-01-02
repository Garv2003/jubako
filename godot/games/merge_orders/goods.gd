extends "res://games/tidy_shelf/models.gd"
## The things of Merge Orders in three dimensions: four chains of seven. Used by
## make_things.gd to take their pictures.

const CHAINS := [
	["seeds", "sprout", "seedling", "tulip", "sunflower", "bouquet", "basket"],
	["wheat", "sack", "dough", "bun", "loaf", "cake", "tower"],
	["drop", "tumbler", "teacup", "teapot", "kettle", "barrel", "samovar"],
	["match_stick", "tealight", "candle", "lantern", "lamp", "candelabra", "lighthouse"],
]


func _fit(name: String, wide := 1.96) -> void:
	# The first steps of a chain are small things, but not too small to see.
	super(name, wide)


func _soil(r: float) -> void:
	lathe([[0, 0], [r, 0], [r * 1.02, 0.05], [r * 0.8, 0.22], [r * 0.4, 0.34], [0, 0.37]], cloth(0.13))
	for i in 16:
		var a := i * 2.4
		var far := r * (0.25 + 0.7 * fposmod(i * 0.37, 1.0))
		ball(Vector3(cos(a) * far, 0.30 * (1.0 - far / r) + 0.06, sin(a) * far), Vector3.ONE * (0.05 + 0.02 * (i % 3)), cloth(0.20))


func seeds() -> void:
	_soil(0.80)
	for one: Array in [[-0.32, 0.44, 0.34, 0.5], [0.34, 0.40, 0.36, -0.6], [0.0, 0.55, -0.06, 0.1]]:
		ball(Vector3(one[0], one[1], one[2]), Vector3(0.17, 0.29, 0.13), paint(0.94, 0.35), Vector3(0.3, 0, one[3]))
		for k: float in [-0.07, 0.07]:
			ball(Vector3(one[0] + k, one[1] + 0.02, one[2] + 0.09), Vector3(0.022, 0.21, 0.03), paint(0.08, 0.4), Vector3(0.3, 0, one[3]))


func sprout() -> void:
	_soil(0.72)
	tube(bow(Vector3(0, 0.3, 0), Vector3(0.06, 0.7, 0), Vector3(0, 1.05, 0)), 0.055, vivid(0.5, 0.7))
	leaf(Vector3(0, 1.0, 0), Vector3(-0.8, 0.55, 0.25), 0.82, 0.44, vivid(0.4, 0.9), 0.3)
	leaf(Vector3(0, 1.0, 0), Vector3(0.85, 0.75, 0.2), 0.74, 0.42, vivid(0.4, 0.75), 0.3)


func seedling() -> void:
	pot(0.50, 0.72, wood(0.40))
	tube(bow(Vector3(0, 0.6, 0), Vector3(0.1, 1.1, 0), Vector3(0, 1.62, 0)), 0.045, vivid(0.5, 0.7))
	for one: Array in [[0.95, -1.0, 0.72], [1.10, 1.0, 0.72], [1.36, -0.8, 0.58], [1.48, 0.8, 0.52]]:
		leaf(Vector3(0.04, one[0], 0), Vector3(one[1], 0.55, 0.35), one[2], 0.40, vivid(0.4, 0.75 + 0.15 * float(one[1] > 0)), 0.35)
	leaf(Vector3(0, 1.58, 0), Vector3(0.1, 1, 0.1), 0.38, 0.18, vivid(0.4, 0.95), 0.0, Vector3.BACK)


func tulip() -> void:
	pot(0.44, 0.58, china(0.94))
	lathe([[0.415, 0.2], [0.425, 0.21], [0.44, 0.34], [0.43, 0.35]], china(0.08))
	rod(Vector3(0, 0.5, 0), Vector3(0, 1.3, 0), 0.05, paint(0.55, 0.6))
	leaf(Vector3(0, 0.5, 0.05), Vector3(-0.55, 1, 0.1), 0.95, 0.30, paint(0.62, 0.5), 0.25, Vector3.BACK)
	leaf(Vector3(0, 0.5, 0.05), Vector3(0.6, 1, 0.1), 0.85, 0.30, paint(0.52, 0.5), 0.25, Vector3.BACK)
	_cup_flower(Vector3(0, 1.28, 0), 0.72)


func _cup_flower(at: Vector3, high: float, look: Material = null) -> void:
	look = vivid(0.45) if look == null else look
	lathe([[0, 0], [high * 0.28, high * 0.10], [high * 0.43, high * 0.34], [high * 0.42, high * 0.60], [high * 0.34, high * 0.78]], look, _at(at.x, at.y, at.z))
	for i in 6:
		var a := TAU * i / 6.0 + 0.5
		var out := Vector3(cos(a), 0, sin(a))
		leaf(at + out * high * 0.30 + Vector3(0, high * 0.1, 0), out * 0.12 + Vector3.UP, high * 0.92, high * 0.50, look, -0.10, out)


func sunflower() -> void:
	pot(0.42, 0.46, wood(0.40))
	rod(Vector3(0, 0.4, -0.05), Vector3(0, 1.2, -0.05), 0.055, paint(0.55, 0.6))
	leaf(Vector3(0, 0.62, 0), Vector3(-1, 0.35, 0.25), 0.66, 0.34, paint(0.62, 0.5), 0.3)
	leaf(Vector3(0, 0.56, 0), Vector3(1, 0.45, 0.25), 0.62, 0.34, paint(0.52, 0.5), 0.3)
	var face := Vector3(0, 0.25, 1).normalized()
	for row in 2:
		for i in 15:
			var a := TAU * (i + row * 0.5) / 15.0
			var way := (Vector3(cos(a), sin(a) * 0.97, -sin(a) * 0.24) + face * (0.05 + 0.12 * row)).normalized()
			leaf(Vector3(0, 1.30, 0) + way * 0.25, way, 0.48, 0.22, vivid(0.5, 0.78 + 0.18 * row), 0.1, face)
	_spot = _at(0, 1.30, 0.0, Vector3(1.32, 0, 0))
	lathe([[0.33, -0.05], [0.34, 0.03], [0.26, 0.10], [0, 0.13]], cloth(0.12))
	for i in 40:
		var r := 0.30 * sqrt((i + 0.5) / 40.0)
		ball(Vector3(cos(i * 2.4) * r, 0.14 - r * r * 0.9, sin(i * 2.4) * r), Vector3.ONE * 0.026, paint(0.5, 0.5))


func bouquet() -> void:
	lathe([[0, 0], [0.26, 0], [0.30, 0.05], [0.40, 0.34], [0.36, 0.62], [0.22, 0.80], [0.26, 0.92], [0.23, 0.92], [0.18, 0.80]], china(0.10))
	for one: Array in [[-0.55, 1.28, 0.10, 0.30], [0.55, 1.30, 0.10, 0.30], [0.0, 1.62, -0.10, 0.33], [-0.24, 1.16, 0.36, 0.27], [0.28, 1.14, 0.36, 0.27]]:
		tube(bow(Vector3(0, 0.8, 0), Vector3(one[0] * 0.3, 1.0, one[2]), Vector3(one[0], one[1], one[2] - 0.06)), 0.03, paint(0.5, 0.6))
	for i in 7:
		var a := PI * (i + 0.5) / 7.0
		leaf(Vector3(0, 0.9, 0.05), Vector3(cos(a), 0.35 + sin(a) * 0.5, 0.35), 0.75, 0.26, paint(0.55, 0.5), 0.35)
	flower(Vector3(0.0, 1.62, -0.10), 0.40, paint(0.96, 0.6), vivid(0.6))
	flower(Vector3(-0.56, 1.28, 0.10), 0.36, vivid(0.5), paint(0.10, 0.8))
	flower(Vector3(0.56, 1.30, 0.10), 0.36, vivid(0.5), paint(0.10, 0.8))
	flower(Vector3(-0.22, 1.12, 0.38), 0.30, paint(0.96, 0.6), vivid(0.6))
	flower(Vector3(0.28, 1.10, 0.38), 0.30, paint(0.96, 0.6), vivid(0.6))


func basket() -> void:
	for k in 6:  # woven rows
		var r := 0.62 + k * 0.045
		for i in 20:
			var a := TAU * i / 20.0
			var out := 0.02 if (i + k) % 2 else -0.015
			ball(Vector3(cos(a) * (r + out), 0.07 + k * 0.125, sin(a) * (r + out) * 0.85), Vector3(0.13, 0.072, 0.05), wood(0.58 if (i + k) % 2 else 0.42), Vector3(0, -a + PI / 2, 0))
	lathe([[0, 0.02], [0.58, 0.0], [0.80, 0.7], [0.0, 0.66]], wood(0.16), Transform3D.IDENTITY, 48, 0.85)
	hoop(Vector3(0, 0.76, 0), 0.88, 0.06, wood(0.62), Vector3.RIGHT, Vector3.BACK * 0.85)
	tube(circle(Vector3(0, 0.76, 0), 0.88, Vector3.RIGHT, Vector3.UP * 1.30, 0.0, PI), 0.055, wood(0.62))
	for one: Array in [[-0.56, 0.96, 0.10, 0], [0.56, 0.98, 0.08, 1], [0.0, 1.22, -0.15, 1], [-0.28, 0.92, 0.48, 1], [0.30, 0.94, 0.48, 0], [-0.32, 1.22, -0.02, 2], [0.32, 1.20, 0.05, 2], [0.0, 1.0, 0.34, 2]]:
		flower(Vector3(one[0], one[1], one[2]), 0.34, [vivid(0.5), paint(0.96, 0.6), vivid(0.5, 0.62)][one[3]], [paint(0.10, 0.8), vivid(0.6), paint(0.92, 0.6)][one[3]], 8)
	for i in 9:
		var a := TAU * i / 9.0
		leaf(Vector3(cos(a) * 0.55, 0.78, sin(a) * 0.45), Vector3(cos(a), 0.35, sin(a)), 0.45, 0.22, paint(0.5, 0.5), 0.4)


func wheat() -> void:
	for one: Array in [[-0.55, 1.45], [0.55, 1.48], [0.0, 1.72]]:
		var top := Vector3(one[0], one[1], 0.1 if one[0] == 0.0 else 0.0)
		tube(bow(Vector3(one[0] * -0.25, 0.02, 0), Vector3(0, 0.6, 0), top * Vector3(1, 0.62, 1)), 0.030, paint(0.72, 0.7))
		var from := top * Vector3(0.94, 0.60, 1)
		var way := (top - from).normalized()
		var side := Vector3(way.y, -way.x, 0)
		for i in 5:
			for s: float in [-1.0, 1.0]:
				var at := from + way * (i * 0.17) + side * s * 0.085 + Vector3(0, 0, 0.04)
				ball(at, Vector3(0.075, 0.145, 0.075), vivid(0.5, 0.95 - 0.06 * i), Vector3(0, 0, atan2(-way.x, way.y) - s * 0.45))
				rod(at + way * 0.1, at + way * 0.42 + side * s * 0.16, 0.010, paint(0.85, 0.7))
		ball(from + way * 0.90 + Vector3(0, 0, 0.04), Vector3(0.075, 0.15, 0.075), vivid(0.5), Vector3(0, 0, atan2(-way.x, way.y)))
	hoop(Vector3(0, 0.55, 0), 0.10, 0.045, paint(0.95, 0.7))


func sack() -> void:
	lathe([[0, 0], [0.56, 0.0], [0.70, 0.10], [0.74, 0.40], [0.68, 0.85], [0.50, 1.16], [0.28, 1.28], [0.26, 1.34]], cloth(0.86), Transform3D.IDENTITY, 64, 0.82)
	for i in 14:
		var a := TAU * i / 14.0
		leaf(Vector3(cos(a) * 0.20, 1.30, sin(a) * 0.17), Vector3(cos(a) * 0.55, 1, sin(a) * 0.5), 0.46, 0.24, cloth(0.92), 0.1, Vector3(cos(a), 0.1, sin(a)))
	hoop(Vector3(0, 1.31, 0), 0.24, 0.06, vivid(0.7), Vector3.RIGHT, Vector3.BACK * 0.85)
	tube(bow(Vector3(0.05, 1.30, 0.24), Vector3(0.20, 1.1, 0.45), Vector3(0.16, 0.94, 0.52)), 0.035, vivid(0.7))
	tube(bow(Vector3(0.0, 1.30, 0.24), Vector3(-0.10, 1.1, 0.46), Vector3(-0.02, 0.90, 0.54)), 0.035, vivid(0.7))
	# A wheat ear printed on it.
	for i in 4:
		for s: float in [-1.0, 1.0]:
			ball(Vector3(s * 0.085, 0.36 + i * 0.12, 0.605), Vector3(0.05, 0.085, 0.03), paint(0.10, 0.9), Vector3(0, 0, -s * 0.5))
	rod(Vector3(0, 0.20, 0.60), Vector3(0, 0.84, 0.575), 0.018, paint(0.10, 0.9))


func dough() -> void:
	lathe([[0, 0.02], [0.36, 0.0], [0.42, 0.06], [0.80, 0.50], [0.94, 0.86], [0.97, 0.92], [0.92, 0.94], [0.86, 0.84], [0.5, 0.5]], china(0.20))
	lathe([[0.895, 0.62], [0.905, 0.63], [0.945, 0.77], [0.935, 0.78]], china(0.95))
	lathe([[0.86, 0.84], [0.78, 1.00], [0.50, 1.18], [0.20, 1.24], [0, 1.25]], paint(0.95, 0.75))
	ball(Vector3(-0.25, 1.10, 0.25), Vector3(0.34, 0.14, 0.28), paint(0.95, 0.75), Vector3(0, 0, 0.2))
	rod(Vector3(0.34, 1.0, 0.05), Vector3(0.80, 1.85, -0.10), 0.055, wood(0.66), 0.075)


func bun() -> void:
	ball(Vector3(0, 0.52, 0), Vector3(0.92, 0.58, 0.80), vivid(0.35, 0.72))
	ball(Vector3(0, 0.22, 0), Vector3(0.88, 0.22, 0.77), paint(0.90, 0.7))
	for one: Array in [[-0.75, 0.75], [0.75, -0.75]]:
		tube(bow(Vector3(one[0] * 0.62, 0.90, 0.38), Vector3(0, 1.42, 0.22), Vector3(one[1] * 0.62, 0.86, 0.02 + 0.36 * float(one[0] > 9))), 0.07, paint(0.95, 0.7))
	for i in 16:
		var a := i * 2.4
		var r := 0.2 + 0.5 * fposmod(i * 0.41, 1.0)
		var x := cos(a) * r
		var z := sin(a) * r * 0.8 + 0.1
		var y := 0.52 + 0.58 * sqrt(maxf(0.0, 1.0 - pow(x / 0.92, 2.0) - pow(z / 0.8, 2.0)))
		ball(Vector3(x, y, z), Vector3(0.035, 0.022, 0.05), paint(0.98, 0.5), Vector3(0.3, a, 0))


func loaf() -> void:
	_spot = _at(0, 0, 0, Vector3(0, 0.45, 0))
	var crust := vivid(0.45, 0.70)
	box(Vector3(0, 0.40, 0), Vector3(1.86, 0.76, 0.92), 0.22, crust)
	for i in 4:
		ball(Vector3(-0.66 + i * 0.44, 0.78, 0), Vector3(0.34, 0.36, 0.50), crust)
	for i in 4:
		tube(bow(Vector3(-0.80 + i * 0.44, 0.98, 0.30), Vector3(-0.62 + i * 0.44, 1.26, 0.0), Vector3(-0.44 + i * 0.44, 0.98, -0.30)), 0.055, paint(0.97, 0.8))
	# Cut at one end, with a slice beside it.
	box(Vector3(0.94, 0.48, 0), Vector3(0.03, 0.74, 0.76), 0.0, paint(0.97, 0.9))


func cake() -> void:
	lathe([[0, 0], [0.34, 0.0], [0.38, 0.08], [0.14, 0.14], [0.14, 0.26], [0.92, 0.34], [0.96, 0.38], [0.92, 0.40], [0, 0.40]], china(0.92))
	lathe([[0.74, 0.40], [0.76, 0.44], [0.76, 1.02], [0.70, 1.08], [0, 1.08]], paint(0.20, 0.75))
	lathe([[0.77, 0.66], [0.775, 0.67], [0.775, 0.76], [0.77, 0.77]], paint(0.95, 0.6))
	lathe([[0.79, 0.98], [0.80, 1.06], [0.74, 1.14], [0, 1.16]], paint(0.96, 0.45))
	for i in 14:
		var a := TAU * i / 14.0
		ball(Vector3(cos(a) * 0.77, 0.94 - 0.05 * (i % 3), sin(a) * 0.77), Vector3(0.085, 0.14 + 0.04 * (i % 3), 0.085), paint(0.96, 0.45))
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		ball(Vector3(cos(a) * 0.58, 1.20, sin(a) * 0.58), Vector3(0.11, 0.10, 0.11), paint(0.97, 0.5))
		ball(Vector3(cos(a) * 0.58, 1.34, sin(a) * 0.58), Vector3(0.085, 0.085, 0.085), vivid(0.15))
	ball(Vector3(0, 1.28, 0), Vector3(0.17, 0.16, 0.17), vivid(0.12))
	tube(bow(Vector3(0, 1.42, 0), Vector3(0.04, 1.60, 0), Vector3(0.18, 1.74, 0)), 0.022, paint(0.3, 0.6))


func tower() -> void:
	lathe([[0, 0], [0.98, 0.0], [1.0, 0.05], [0.96, 0.08], [0, 0.08]], steel(0.85))
	for tier: Array in [[0.82, 0.08, 0.50, 0.94], [0.58, 0.58, 0.46, 0.94], [0.36, 1.04, 0.42, 0.94]]:
		var r: float = tier[0]
		var low: float = tier[1]
		var top: float = low + tier[2]
		lathe([[r, low], [r + 0.01, low + 0.02], [r + 0.01, top - 0.05], [r - 0.04, top], [0, top]], paint(tier[3], 0.5))
		lathe([[r + 0.012, low + 0.02], [r + 0.022, low + 0.03], [r + 0.022, low + 0.12], [r + 0.012, low + 0.13]], vivid(0.5))
		var many := int(r * 22)
		for i in many:
			var a := TAU * i / many
			ball(Vector3(cos(a) * (r + 0.01), top - 0.04, sin(a) * (r + 0.01)), Vector3(0.062, 0.052, 0.062), paint(0.98, 0.5))
			if i % 2 == 0:
				ball(Vector3(cos(a) * (r + 0.02), low + tier[2] * 0.55, sin(a) * (r + 0.02)), Vector3.ONE * 0.030, paint(0.10, 0.3))
	flower(Vector3(0, 1.60, 0.0), 0.34, vivid(0.45), paint(0.97, 0.6), 8, Vector3(0, 0.8, 1))


func drop() -> void:
	lathe([[0, 0.10], [0.22, 0.14], [0.46, 0.34], [0.52, 0.58], [0.44, 0.84], [0.26, 1.14], [0.10, 1.48], [0, 1.74]], vivid(0.05, 0.85), Transform3D.IDENTITY, 64)
	ball(Vector3(-0.20, 0.72, 0.42), Vector3(0.07, 0.16, 0.05), paint(1.0, 0.1), Vector3(0, 0, -0.3))
	ball(Vector3(-0.12, 0.48, 0.48), Vector3(0.05, 0.05, 0.03), paint(1.0, 0.1))


func tumbler() -> void:
	lathe([[0, 0.16], [0.43, 0.16], [0.53, 1.02], [0, 1.02]], vivid(0.08, 0.72))
	box(Vector3(-0.14, 1.02, 0.14), Vector3(0.34, 0.34, 0.34), 0.05, glass(0.62, 1.0), Vector3(0.4, 0.5, 0.3))
	box(Vector3(0.20, 0.96, -0.05), Vector3(0.32, 0.32, 0.32), 0.05, glass(0.62, 1.0), Vector3(0.2, 1.1, 0.5))
	lathe([[0, 0.0], [0.44, 0.0], [0.47, 0.04], [0.62, 1.42], [0.585, 1.44], [0.57, 1.40], [0.46, 0.14], [0, 0.12]], glass(0.24, 1.0))
	rod(Vector3(-0.10, 0.25, 0.1), Vector3(0.52, 1.92, -0.05), 0.05, paint(0.95, 0.4))
	for i in 4:
		rod(Vector3(0.28 + i * 0.062, 1.27 + i * 0.165, 0.01 - i * 0.01), Vector3(0.305 + i * 0.062, 1.34 + i * 0.165, 0.0 - i * 0.01), 0.054, paint(0.08, 0.4))
	# A slice of lemon on the rim.
	_spot = _at(-0.56, 1.40, 0.12, Vector3(PI / 2, 0.5, 0))
	lathe([[0, -0.04], [0.27, -0.04], [0.28, 0.0], [0.27, 0.04], [0, 0.04]], vivid(0.4))
	lathe([[0.22, 0.041], [0, 0.045]], paint(0.97, 0.5))


func teacup() -> void:
	lathe([[0, 0.02], [0.40, 0.0], [0.50, 0.04], [0.92, 0.16], [0.97, 0.20], [0.92, 0.21], [0.46, 0.10], [0, 0.10]], china(0.94))
	lathe([[0.80, 0.165], [0.88, 0.192], [0.89, 0.20], [0.80, 0.18]], vivid(0.2))
	_spot = _at(0, 0.10, 0)
	lathe([[0, 0.02], [0.26, 0.0], [0.30, 0.05], [0.52, 0.30], [0.62, 0.66], [0.65, 0.92], [0.61, 0.92], [0.56, 0.6], [0, 0.3]], china(0.94))
	lathe([[0.622, 0.62], [0.632, 0.63], [0.652, 0.78], [0.645, 0.79]], vivid(0.2))
	lathe([[0.59, 0.80], [0, 0.80]], paint(0.07, 0.08))
	tube(bow(Vector3(0.60, 0.74, 0), Vector3(1.06, 0.84, 0), Vector3(0.90, 0.48, 0)), 0.055, china(0.94))
	tube(bow(Vector3(0.90, 0.48, 0), Vector3(0.78, 0.26, 0), Vector3(0.52, 0.28, 0)), 0.055, china(0.94))
	_spot = Transform3D.IDENTITY
	for x: float in [-0.18, 0.16]:  # steam
		var line := PackedVector3Array()
		for i in 14:
			line.append(Vector3(x + sin(i * 0.62) * 0.09, 1.10 + i * 0.058, 0))
		tube(line, 0.05, glass(0.55, 1.0), 0.015)


func kettle() -> void:
	lathe([[0, 0], [0.74, 0.0], [0.80, 0.06], [0.76, 0.34], [0.58, 0.82], [0.40, 1.02], [0.36, 1.04]], steel(0.80))
	lathe([[0.765, 0.20], [0.79, 0.21], [0.775, 0.31], [0.76, 0.32]], vivid(0.3))
	lathe([[0.38, 1.04], [0.34, 1.12], [0.14, 1.18], [0, 1.19]], steel(0.80))
	ball(Vector3(0, 1.25, 0), Vector3.ONE * 0.10, paint(0.05, 0.3))
	tube(bow(Vector3(-0.60, 0.50, 0), Vector3(-0.92, 0.62, 0), Vector3(-1.02, 0.98, 0)), 0.15, steel(0.80), 0.09)
	tube(circle(Vector3(0, 0.98, 0), 0.56, Vector3.RIGHT, Vector3.UP * 1.6, 0.25, PI - 0.25), 0.045, steel(0.6))
	tube(circle(Vector3(0, 0.98, 0), 0.56, Vector3.RIGHT, Vector3.UP * 1.6, 1.05, PI - 1.05), 0.085, paint(0.07, 0.5))


func barrel() -> void:
	_spot = _at(0, 0.98, 0.0, Vector3(PI / 2, 0, 0))
	lathe([[0, -0.66], [0.58, -0.66], [0.72, -0.30], [0.75, 0.0], [0.72, 0.30], [0.58, 0.66], [0.52, 0.66], [0.52, 0.60], [0, 0.60]], wood(0.52))
	for i in 7:
		box(Vector3(-0.45 + i * 0.15, 0.61, 0), Vector3(0.012, 0.01, 2.0 * sqrt(0.26 - pow(-0.45 + i * 0.15, 2.0) * 0.99)), 0.0, wood(0.15))
	for z: float in [-0.30, 0.44]:
		lathe([[0.70 if z > 0 else 0.73, z - 0.07], [0.72 if z > 0 else 0.755, z - 0.06], [0.69 if z > 0 else 0.765, z + 0.06], [0.67 if z > 0 else 0.745, z + 0.07]], steel(0.55))
	lathe([[0.60, 0.58], [0.615, 0.585], [0.60, 0.665], [0.585, 0.67]], steel(0.6))
	_spot = Transform3D.IDENTITY
	rod(Vector3(0, 0.66, 0.58), Vector3(0, 0.66, 0.92), 0.065, vivid(0.25))
	rod(Vector3(0, 0.66, 0.88), Vector3(0, 0.50, 0.92), 0.055, vivid(0.25))
	rod(Vector3(-0.13, 0.84, 0.80), Vector3(0.13, 0.84, 0.80), 0.045, vivid(0.25))
	rod(Vector3(0, 0.66, 0.80), Vector3(0, 0.84, 0.80), 0.035, vivid(0.25))
	for x: float in [-0.52, 0.52]:
		box(Vector3(x, 0.20, 0.30), Vector3(0.22, 0.40, 0.18), 0.03, wood(0.30), Vector3(0, 0, -x * 0.5))
	box(Vector3(0, 0.10, 0.30), Vector3(1.40, 0.14, 0.20), 0.03, wood(0.30))


func samovar() -> void:
	for a: float in [0.6, 2.54, 3.9, 5.5]:
		ball(Vector3(cos(a) * 0.40, 0.07, sin(a) * 0.4), Vector3(0.11, 0.08, 0.11), steel(0.7))
	lathe([[0, 0.10], [0.46, 0.10], [0.48, 0.18], [0.20, 0.28], [0.20, 0.36], [0.44, 0.50], [0.56, 0.76], [0.58, 1.06], [0.50, 1.22], [0.34, 1.28], [0.34, 1.36], [0.24, 1.40]], steel(0.95))
	lathe([[0.57, 0.84], [0.592, 0.85], [0.60, 0.98], [0.585, 0.99]], vivid(0.25))
	for s: float in [-1.0, 1.0]:
		tube(bow(Vector3(s * 0.54, 1.10, 0), Vector3(s * 0.96, 1.16, 0), Vector3(s * 0.80, 0.84, 0)), 0.05, steel(0.85))
		rod(Vector3(s * 0.80, 0.84, 0), Vector3(s * 0.54, 0.78, 0), 0.05, steel(0.85))
	rod(Vector3(0, 0.66, 0.50), Vector3(0, 0.62, 0.86), 0.055, steel(0.85))
	rod(Vector3(0, 0.62, 0.84), Vector3(0, 0.48, 0.87), 0.045, steel(0.85))
	hoop(Vector3(0, 0.82, 0.74), 0.085, 0.032, paint(0.06, 0.4), Vector3.RIGHT, Vector3.UP)
	# A small teapot keeps warm on top.
	_spot = _at(0, 1.38, 0, Vector3.ZERO, Vector3.ONE * 0.44)
	lathe([[0, 0], [0.34, 0], [0.38, 0.05], [0.62, 0.26], [0.70, 0.52], [0.64, 0.80], [0.44, 1.00], [0.34, 1.04]], china(0.12))
	lathe([[0.40, 1.02], [0.36, 1.10], [0.20, 1.20], [0, 1.24]], china(0.12))
	ball(Vector3(0, 1.32, 0), Vector3.ONE * 0.10, vivid(0.2))
	tube(bow(Vector3(-0.58, 0.42, 0), Vector3(-0.90, 0.50, 0), Vector3(-1.02, 1.02, 0)), 0.14, china(0.12), 0.07)
	tube(bow(Vector3(0.52, 0.90, 0), Vector3(1.34, 1.0, 0), Vector3(0.60, 0.30, 0)), 0.07, china(0.12))


func match_stick() -> void:
	rod(Vector3(-0.60, 0.16, 0.2), Vector3(0.28, 1.04, 0), 0.062, wood(0.82))
	ball(Vector3(0.34, 1.10, 0), Vector3(0.13, 0.16, 0.13), paint(0.10, 0.7), Vector3(0, 0, -0.78))
	_flame(Vector3(0.38, 1.10, 0), 0.82)


func tealight() -> void:
	lathe([[0, 0], [0.66, 0.0], [0.70, 0.04], [0.72, 0.44], [0.76, 0.47], [0.70, 0.48], [0.67, 0.40]], steel(0.85))
	lathe([[0.67, 0.38], [0, 0.38]], paint(0.96, 0.3))
	rod(Vector3(0, 0.38, 0), Vector3(0.01, 0.54, 0), 0.022, paint(0.05, 0.9))
	_flame(Vector3(0, 0.50, 0), 0.78)


func lantern() -> void:
	lathe([[0, 0], [0.56, 0.0], [0.60, 0.05], [0.56, 0.16], [0.44, 0.22], [0, 0.22]], paint(0.10, 0.35))
	lathe([[0.17, 0.22], [0.17, 0.52], [0, 0.52]], paint(0.96, 0.4))
	_flame(Vector3(0, 0.54, 0), 0.52)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		rod(Vector3(cos(a) * 0.48, 0.18, sin(a) * 0.48), Vector3(cos(a) * 0.44, 1.18, sin(a) * 0.44), 0.035, paint(0.10, 0.35))
	lathe([[0.45, 0.20], [0.47, 0.5], [0.45, 1.16]], glass(0.16, 1.0))
	lathe([[0.60, 1.14], [0.62, 1.18], [0.30, 1.42], [0.18, 1.46], [0.16, 1.56], [0.08, 1.60], [0, 1.60]], paint(0.10, 0.35))
	tube(circle(Vector3(0, 1.60, 0), 0.26, Vector3.RIGHT, Vector3.UP, -0.2, PI + 0.2), 0.035, steel(0.7))


func candelabra() -> void:
	lathe([[0, 0], [0.44, 0.0], [0.46, 0.05], [0.16, 0.14], [0.08, 0.26], [0.12, 0.40], [0.07, 0.52], [0.06, 1.06]], steel(0.9))
	for s: float in [-1.0, 1.0]:
		tube(bow(Vector3(0, 0.60, 0), Vector3(s * 0.74, 0.50, 0), Vector3(s * 0.72, 0.98, 0)), 0.045, steel(0.9))
	for one: Array in [[-0.72, 0.98], [0.0, 1.08], [0.72, 0.98]]:
		_spot = _at(one[0], one[1], 0)
		lathe([[0.05, 0], [0.18, 0.05], [0.19, 0.09], [0.10, 0.10]], steel(0.9))
		lathe([[0.09, 0.08], [0.09, 0.50], [0, 0.52]], paint(0.96, 0.4))
		_flame(Vector3(0, 0.52, 0), 0.38)
	_spot = Transform3D.IDENTITY


func lighthouse() -> void:
	for i in 9:
		var a := TAU * i / 9.0
		ball(Vector3(cos(a) * 0.52, 0.09, sin(a) * 0.5), Vector3(0.28, 0.17 + 0.05 * (i % 3), 0.24), paint(0.28 + 0.06 * (i % 2), 0.95), Vector3(0, a, 0.2))
	for i in 5:
		var low := 0.10 + i * 0.25
		var r := 0.42 - i * 0.030
		lathe([[r, low], [r - 0.030, low + 0.25]], vivid(0.6) if i % 2 else paint(0.95, 0.6))
	box(Vector3(0, 0.30, 0.40), Vector3(0.17, 0.28, 0.06), 0.02, paint(0.05, 0.6))
	for y: float in [0.74, 1.05]:
		ball(Vector3(0.0, y, 0.345 - (y - 0.74) * 0.14), Vector3(0.055, 0.075, 0.03), paint(0.05, 0.3))
	lathe([[0.27, 1.34], [0.40, 1.36], [0.40, 1.41], [0, 1.41]], paint(0.10, 0.5))
	hoop(Vector3(0, 1.53, 0), 0.38, 0.016, paint(0.10, 0.5))
	for i in 10:
		var a := TAU * i / 10.0
		rod(Vector3(cos(a) * 0.38, 1.40, sin(a) * 0.38), Vector3(cos(a) * 0.38, 1.53, sin(a) * 0.38), 0.012, paint(0.10, 0.5))
	var shine := vivid(0.9, 1.0).duplicate()
	shine.set_meta("accent", true)
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lathe([[0.19, 1.41], [0.19, 1.68]], shine)
	for i in 6:
		var a := TAU * i / 6.0
		rod(Vector3(cos(a) * 0.20, 1.41, sin(a) * 0.20), Vector3(cos(a) * 0.20, 1.68, sin(a) * 0.20), 0.016, paint(0.06, 0.5))
	lathe([[0.27, 1.67], [0.27, 1.70], [0.10, 1.86], [0.03, 1.90], [0.03, 1.99], [0, 2.0]], paint(0.10, 0.4))


## The crate that gives new things, open at the top, with straw in it.
func crate() -> void:
	_spot = _at(0, 0, 0, Vector3(0, 0.42, 0))
	for k in 3:
		for side: float in [-1.0, 1.0]:
			box(Vector3(0, 0.20 + k * 0.33, side * 0.60), Vector3(1.50, 0.28, 0.09), 0.02, wood(0.62 - 0.05 * (k % 2)))
			box(Vector3(side * 0.70, 0.20 + k * 0.33, 0), Vector3(0.09, 0.28, 1.20), 0.02, wood(0.52 + 0.05 * (k % 2)))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			box(Vector3(x * 0.68, 0.53, z * 0.60), Vector3(0.20, 1.08, 0.20), 0.03, wood(0.42))
	box(Vector3(0, 0.40, 0), Vector3(1.3, 0.7, 1.1), 0.0, paint(0.03, 1.0))
	box(Vector3(0, 0.53, 0.655), Vector3(0.50, 0.40, 0.03), 0.02, paint(0.93, 0.8))
	rod(Vector3(0, 0.42, 0.68), Vector3(0, 0.64, 0.68), 0.035, vivid(0.6))
	rod(Vector3(-0.11, 0.53, 0.68), Vector3(0.11, 0.53, 0.68), 0.035, vivid(0.6))
	for i in 46:
		var a := i * 2.4
		var at := Vector3(cos(a) * 0.5 * fposmod(i * 0.37, 1.0), 0.98 + 0.05 * (i % 3), sin(a) * 0.42 * fposmod(i * 0.61, 1.0))
		var way := Vector3(cos(a * 1.7), 0.5 * sin(i), sin(a * 1.7)).normalized()
		tube(bow(at - way * 0.2, at + Vector3(0, 0.16, 0), at + way * 0.22), 0.020, paint(0.80 - 0.1 * (i % 3), 0.8))
