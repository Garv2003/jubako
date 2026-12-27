extends RefCounted
## Odd little pictures put together from drawn parts: a thing with a face, on
## legs or wheels, with something on top, something in its hand, somewhere.
## Drawn in a square from -100 to 100. See ink.gd for how bright each part is.

const Shapes := preload("res://shared/shapes.gd")

const BODIES := ["a teapot", "a house", "a fish", "an apple", "a clock", "a book", "a cloud", "a cup", "a boot", "an egg", "a mushroom", "a suitcase", "a cactus"]
const FEET := ["with long legs", "on wheels", "with four legs", "on a spring", "on skis", "on a ball"]
const TOPS := ["a crown", "a tall hat", "a candle", "a flower", "a bird", "an umbrella", "a propeller", "a bow", "feelers", "a chimney"]
const HANDS := ["a balloon", "a flag", "a spoon", "a key", "a fishing rod", "a net", "an ice cream", "a broom", "a lantern", "a trumpet"]
const FACES := ["happy", "asleep", "with one eye", "surprised", "with glasses", "with a moustache"]
const PLACES := ["on a hill", "at sea", "at night", "in the rain", "in the snow", "in the sun", "in the clouds", "in a garden"]
const PARTS := [BODIES, FEET, TOPS, HANDS, FACES, PLACES]

const W := Color.WHITE
const B := Color.BLACK
const G := Color(0.6, 0.6, 0.6)


static func count() -> int:
	return PARTS.reduce(func(all: int, list: Array) -> int: return all * list.size(), 1)


static func pick(rng: RandomNumberGenerator) -> Array[int]:
	var made: Array[int] = []
	for list: Array in PARTS:
		made.append(rng.randi_range(0, list.size() - 1))
	return made


## "A happy teapot on wheels with a crown, holding a key, in the rain."
static func words(spec: Array[int]) -> String:
	return "%s %s, %s, with %s, holding %s, %s" % [BODIES[spec[0]], FACES[spec[4]], FEET[spec[1]], TOPS[spec[2]], HANDS[spec[3]], PLACES[spec[5]]]


## Draws every part whose number is not below 0, so ink.gd can measure each.
static func draw(on: CanvasItem, spec: Array[int], at: Vector2, size: float) -> void:
	on.draw_set_transform(at, 0.0, Vector2.ONE * size / 200.0)
	if spec[5] >= 0:
		_place(on, spec[5])
	if spec[1] >= 0:
		_feet(on, spec[1])
	if spec[3] >= 0:
		_hand(on, spec[3])
	if spec[2] >= 0:
		_top(on, spec[2])
	if spec[0] >= 0:
		_body(on, spec[0])
	if spec[4] >= 0:
		_face(on, spec[4])
	on.draw_set_transform(Vector2.ZERO)


static func _poly(on: CanvasItem, points: Array, ink: Color) -> void:
	on.draw_colored_polygon(PackedVector2Array(points), ink)


static func _line(on: CanvasItem, points: Array, wide: float, ink := W) -> void:
	on.draw_polyline(PackedVector2Array(points), ink, wide)


static func _bar(on: CanvasItem, x: float, y: float, w: float, h: float, r: float, ink := W) -> void:
	Shapes.bar(on, Rect2(x, y, w, h), r, ink)


static func _oval(on: CanvasItem, at: Vector2, r: Vector2, ink: Color) -> void:
	var points := PackedVector2Array()
	for i in 28:
		points.append(at + Vector2.from_angle(TAU * i / 28.0) * r)
	on.draw_colored_polygon(points, ink)


## Each fills about 64 across and 56 down around the middle, and leaves room for
## a face there.
static func _body(on: CanvasItem, which: int) -> void:
	match which:
		0:  # teapot
			Shapes.ring(on, Vector2(-34, 0), 18, 0.35, W)
			_poly(on, [Vector2(20, 14), Vector2(26, -2), Vector2(46, -20), Vector2(52, -14), Vector2(34, 18)], W)
			_oval(on, Vector2(0, 2), Vector2(34, 28), W)
			_line(on, [Vector2(-22, -16), Vector2(22, -16)], 3, B)
		1:  # house
			_poly(on, [Vector2(-40, -10), Vector2(0, -34), Vector2(40, -10)], W)
			on.draw_rect(Rect2(-31, -6, 62, 36), W)
			on.draw_rect(Rect2(17, 12, 10, 18), B)
		2:  # fish
			_poly(on, [Vector2(-24, 0), Vector2(-52, -24), Vector2(-46, 0), Vector2(-52, 24)], W)
			_oval(on, Vector2(4, 0), Vector2(38, 27), W)
			on.draw_arc(Vector2(-22, 0), 14, -1.0, 1.0, 10, B, 3)
		3:  # apple
			for x in [-13.0, 13.0]:
				Shapes.disc(on, Vector2(x, -4), 21, W)
				Shapes.disc(on, Vector2(x * 0.75, 12), 18, W)
			_poly(on, [Vector2(4, -26), Vector2(14, -38), Vector2(28, -36), Vector2(18, -26)], W)
		4:  # clock
			Shapes.disc(on, Vector2.ZERO, 32, W)
			Shapes.ring(on, Vector2.ZERO, 28, 0.1, B)
			for i in 12:
				var way := Vector2.from_angle(TAU * i / 12.0)
				on.draw_line(way * 20, way * 24, B, 2.5)
			for x in [-22.0, 22.0]:
				Shapes.disc(on, Vector2(x, -30), 9, W)
		5:  # book
			_bar(on, -30, -30, 60, 60, 5)
			on.draw_rect(Rect2(-23, -30, 3.5, 60), B)
			for y in [22.0, 26.0]:
				_line(on, [Vector2(-18, y), Vector2(30, y)], 1.6, B)
		6:  # cloud
			for spot: Vector3 in [Vector3(-26, 6, 18), Vector3(0, -8, 26), Vector3(26, 4, 20), Vector3(0, 12, 20)]:
				Shapes.disc(on, Vector2(spot.x, spot.y), spot.z, W)
		7:  # cup
			Shapes.ring(on, Vector2(32, -2), 16, 0.35, W)
			_poly(on, [Vector2(-32, -28), Vector2(32, -28), Vector2(24, 28), Vector2(-24, 28)], W)
			_line(on, [Vector2(-28, -20), Vector2(28, -20)], 3, B)
		8:  # boot
			_poly(on, [Vector2(-26, -34), Vector2(18, -34), Vector2(18, 2), Vector2(42, 10), Vector2(46, 28), Vector2(-26, 28)], W)
			_line(on, [Vector2(-26, 21), Vector2(46, 21)], 3, B)
			_line(on, [Vector2(-26, -25), Vector2(18, -25)], 3, B)
		9:  # egg
			_oval(on, Vector2(0, 2), Vector2(27, 32), W)
			_line(on, [Vector2(-22, 18), Vector2(-14, 12), Vector2(-7, 19), Vector2(0, 12), Vector2(7, 19), Vector2(14, 12), Vector2(22, 18)], 3, B)
		10:  # mushroom
			_bar(on, -18, -6, 36, 36, 10)
			_poly(on, _half(Vector2(0, -8), Vector2(42, 28)), W)
			for spot: Vector2 in [Vector2(-22, -18), Vector2(0, -28), Vector2(22, -18)]:
				Shapes.disc(on, spot, 5.5, B)
		11:  # suitcase
			_bar(on, -16, -38, 32, 18, 6)
			_bar(on, -10, -32, 20, 14, 3, B)
			_bar(on, -38, -26, 76, 54, 8)
			for x in [-29.0, 26.0]:
				on.draw_rect(Rect2(x, -26, 3, 54), B)
		12:  # cactus
			_bar(on, -18, -36, 36, 66, 17)
			_bar(on, -40, -18, 12, 26, 6)
			_bar(on, -40, -2, 26, 11, 5)
			_bar(on, 28, -26, 12, 26, 6)
			_bar(on, 14, -10, 26, 11, 5)


static func _half(at: Vector2, r: Vector2) -> Array:
	return range(17).map(func(i: int) -> Vector2: return at + Vector2(-cos(PI * i / 16.0) * r.x, -sin(PI * i / 16.0) * r.y))


static func _feet(on: CanvasItem, which: int) -> void:
	match which:
		0:
			for x in [-13.0, 13.0]:
				_line(on, [Vector2(x, 24), Vector2(x, 66)], 5)
				_bar(on, x - 5, 63, 20, 9, 4)
		1:
			for x in [-18.0, 18.0]:
				Shapes.disc(on, Vector2(x, 54), 19, B)
				Shapes.ring(on, Vector2(x, 54), 17, 0.35, W)
				Shapes.disc(on, Vector2(x, 54), 4, W)
			on.draw_rect(Rect2(-24, 28, 48, 8), W)
		2:
			for x in [-24.0, -9.0, 9.0, 24.0]:
				_bar(on, x - 5, 22, 10, 48, 4)
		3:
			var points := []
			for i in 8:
				points.append(Vector2(-14 if i % 2 == 0 else 14, 28 + i * 5.4))
			_line(on, points, 4.5)
			_bar(on, -22, 65, 44, 7, 3)
		4:
			for x in [-12.0, 12.0]:
				_line(on, [Vector2(x, 24), Vector2(x, 58)], 5)
			for y in [58.0, 67.0]:
				_line(on, [Vector2(-46, y), Vector2(40, y), Vector2(52, y - 9)], 4.5)
		5:
			Shapes.disc(on, Vector2(0, 50), 23, W)
			on.draw_arc(Vector2(-26, 50), 24, -0.95, 0.95, 12, B, 3)
			on.draw_arc(Vector2(26, 50), 24, PI - 0.95, PI + 0.95, 12, B, 3)


static func _top(on: CanvasItem, which: int) -> void:
	match which:
		0:
			_poly(on, [Vector2(-22, -30), Vector2(-26, -60), Vector2(-12, -46), Vector2(0, -66), Vector2(12, -46), Vector2(26, -60), Vector2(22, -30)], W)
			_line(on, [Vector2(-22, -38), Vector2(22, -38)], 3, B)
		1:
			on.draw_rect(Rect2(-17, -76, 34, 44), W)
			on.draw_rect(Rect2(-17, -48, 34, 6), B)
			_bar(on, -30, -40, 60, 9, 4)
		2:
			on.draw_rect(Rect2(-7, -66, 14, 40), W)
			_oval(on, Vector2(0, -79), Vector2(6.5, 11), W)
			Shapes.disc(on, Vector2(0, -76), 3, B)
		3:
			_line(on, [Vector2(0, -26), Vector2(0, -56)], 4.5)
			for i in 6:
				Shapes.disc(on, Vector2(0, -66) + Vector2.from_angle(TAU * i / 6.0) * 12, 8.5, W)
			Shapes.disc(on, Vector2(0, -66), 7, B)
			_poly(on, [Vector2(0, -36), Vector2(16, -48), Vector2(18, -38)], W)
		4:
			_oval(on, Vector2(0, -48), Vector2(18, 12), W)
			Shapes.disc(on, Vector2(14, -63), 10, W)
			_poly(on, [Vector2(22, -68), Vector2(36, -62), Vector2(22, -58)], W)
			_poly(on, [Vector2(-14, -52), Vector2(-34, -62), Vector2(-28, -44)], W)
			Shapes.disc(on, Vector2(16, -65), 2.4, B)
			_line(on, [Vector2(-10, -50), Vector2(-2, -43), Vector2(8, -49)], 2.5, B)
			for x in [-5.0, 5.0]:
				_line(on, [Vector2(x, -38), Vector2(x, -26)], 3)
		5:
			_line(on, [Vector2(0, -26), Vector2(0, -60)], 4.5)
			_poly(on, _half(Vector2(0, -54), Vector2(46, 32)), W)
			for x in [-15.0, 15.0]:
				_line(on, [Vector2(x, -54), Vector2(x * 0.6, -80)], 2.5, B)
		6:
			_line(on, [Vector2(0, -26), Vector2(0, -56)], 5)
			for x in [-22.0, 22.0]:
				_oval(on, Vector2(x, -58), Vector2(21, 6.5), W)
			Shapes.disc(on, Vector2(0, -58), 6.5, W)
		7:
			for side in [-1.0, 1.0]:
				_poly(on, [Vector2(0, -42), Vector2(side * 30, -58), Vector2(side * 30, -28)], W)
			Shapes.disc(on, Vector2(0, -43), 10, B)
			Shapes.disc(on, Vector2(0, -43), 7.5, W)
		8:
			for side in [-1.0, 1.0]:
				_line(on, [Vector2(side * 7, -26), Vector2(side * 12, -52), Vector2(side * 24, -64)], 4)
				Shapes.disc(on, Vector2(side * 26, -68), 8, W)
		9:
			on.draw_rect(Rect2(4, -58, 18, 36), W)
			on.draw_rect(Rect2(1, -62, 24, 8), W)
			for spot: Vector3 in [Vector3(10, -72, 5), Vector3(2, -80, 7), Vector3(-10, -86, 9)]:
				Shapes.ring(on, Vector2(spot.x, spot.y), spot.z, 0.35, W)


static func _hand(on: CanvasItem, which: int) -> void:
	_line(on, [Vector2(24, 8), Vector2(48, 18), Vector2(62, 2)], 5)
	_line(on, [Vector2(-22, 10), Vector2(-46, 24)], 5)
	match which:
		0:
			_line(on, [Vector2(62, 16), Vector2(62, -24)], 2.5)
			_oval(on, Vector2(62, -44), Vector2(17, 21), W)
			_poly(on, [Vector2(62, -26), Vector2(56, -18), Vector2(68, -18)], W)
			_line(on, [Vector2(55, -54), Vector2(53, -46)], 3, B)
		1:
			_line(on, [Vector2(62, 20), Vector2(62, -64)], 4)
			_poly(on, [Vector2(62, -64), Vector2(94, -52), Vector2(62, -38)], W)
			Shapes.disc(on, Vector2(71, -51), 4.5, B)
		2:
			_line(on, [Vector2(62, 24), Vector2(62, -34)], 5)
			_oval(on, Vector2(62, -46), Vector2(12, 17), W)
			_oval(on, Vector2(62, -47), Vector2(6, 10), B)
		3:
			_line(on, [Vector2(62, 14), Vector2(62, -40)], 6)
			Shapes.ring(on, Vector2(62, -50), 16, 0.4, W)
			for y in [2.0, 12.0]:
				_line(on, [Vector2(62, y), Vector2(76, y)], 6)
		4:
			_line(on, [Vector2(54, 18), Vector2(84, -62)], 4)
			_line(on, [Vector2(84, -62), Vector2(90, -4)], 2)
			_oval(on, Vector2(90, 8), Vector2(7, 11), W)
			_poly(on, [Vector2(90, 14), Vector2(82, 28), Vector2(98, 28)], W)
		5:
			_line(on, [Vector2(58, 22), Vector2(68, -30)], 4.5)
			Shapes.ring(on, Vector2(72, -48), 19, 0.2, W)
			for i in [-1.0, 0.0, 1.0]:
				_line(on, [Vector2(72 + i * 9, -62), Vector2(72 + i * 9, -34)], 1.8)
				_line(on, [Vector2(57, -48 + i * 9), Vector2(87, -48 + i * 9)], 1.8)
		6:
			_poly(on, [Vector2(48, -10), Vector2(76, -10), Vector2(62, 26)], W)
			_line(on, [Vector2(52, -5), Vector2(70, 7)], 2.2, B)
			for spot: Vector2 in [Vector2(54, -18), Vector2(70, -18), Vector2(62, -32)]:
				Shapes.disc(on, spot, 11, W)
		7:
			_line(on, [Vector2(62, 30), Vector2(62, -34)], 4.5)
			_poly(on, [Vector2(54, -34), Vector2(70, -34), Vector2(80, -66), Vector2(44, -66)], W)
			for x in [-6.0, 0.0, 6.0]:
				_line(on, [Vector2(62 + x, -44), Vector2(62 + x * 1.6, -66)], 2.2, B)
		8:
			on.draw_arc(Vector2(62, 2), 11, PI, TAU, 10, W, 3)
			_bar(on, 46, 4, 32, 7, 3)
			on.draw_rect(Rect2(49, 10, 26, 30), W, false, 3.5)
			_oval(on, Vector2(62, 27), Vector2(6, 9), W)
			_bar(on, 46, 39, 32, 7, 3)
		9:
			_line(on, [Vector2(46, 10), Vector2(74, -18)], 6)
			_poly(on, [Vector2(68, -16), Vector2(74, -10), Vector2(98, -20), Vector2(78, -42)], W)
			for i in 3:
				Shapes.disc(on, Vector2(50 + i * 7, -4 - i * 7), 3.6, W)


static func _face(on: CanvasItem, which: int) -> void:
	match which:
		0:
			for x in [-9.0, 9.0]:
				Shapes.disc(on, Vector2(x, -4), 3.6, B)
			on.draw_arc(Vector2(0, 2), 9, 0.3, PI - 0.3, 12, B, 3)
		1:
			for x in [-10.0, 10.0]:
				on.draw_arc(Vector2(x, -6), 5.5, 0.2, PI - 0.2, 8, B, 2.8)
			Shapes.disc(on, Vector2(0, 8), 2.8, B)
		2:
			Shapes.disc(on, Vector2(0, -4), 10, B)
			Shapes.disc(on, Vector2(0, -4), 7.4, W)
			Shapes.disc(on, Vector2(1.5, -3), 4, B)
			_line(on, [Vector2(-7, 12), Vector2(7, 12)], 3, B)
		3:
			for x in [-10.0, 10.0]:
				Shapes.ring(on, Vector2(x, -5), 5.5, 0.4, B)
			Shapes.disc(on, Vector2(0, 9), 5, B)
		4:
			for x in [-10.0, 10.0]:
				Shapes.ring(on, Vector2(x, -4), 8.6, 0.3, B)
				Shapes.disc(on, Vector2(x, -4), 2.6, B)
			on.draw_arc(Vector2(0, 4), 7, 0.4, PI - 0.4, 10, B, 2.8)
		5:
			for x in [-9.0, 9.0]:
				Shapes.disc(on, Vector2(x, -7), 3.4, B)
				_poly(on, [Vector2(0, 2), Vector2(x * 1.9, 9), Vector2(x * 1.5, 4), Vector2(x * 0.6, 0)] if x > 0.0 else [Vector2(0, 2), Vector2(x * 0.6, 0), Vector2(x * 1.5, 4), Vector2(x * 1.9, 9)], B)


static func _place(on: CanvasItem, which: int) -> void:
	match which:
		0:
			_poly(on, _half(Vector2(0, 98), Vector2(96, 26)), W)
			_poly(on, _half(Vector2(0, 98), Vector2(90, 21)), B)
		1:
			for row in 2:
				var points := []
				for i in 25:
					points.append(Vector2(-96 + i * 8, 80 + row * 12 + sin(i * 1.05 + row) * 4))
				_line(on, points, 3.5)
		2:
			Shapes.disc(on, Vector2(-70, -68), 18, W)
			Shapes.disc(on, Vector2(-62, -72), 15, B)
			for spot: Vector2 in [Vector2(-84, -28), Vector2(-54, -40), Vector2(-92, 8), Vector2(-40, -84)]:
				_line(on, [spot - Vector2(5, 0), spot + Vector2(5, 0)], 2.4)
				_line(on, [spot - Vector2(0, 5), spot + Vector2(0, 5)], 2.4)
			_line(on, [Vector2(-80, 76), Vector2(80, 76)], 3.5)
		3:
			for spot: Vector3 in [Vector3(-80, -72, 11), Vector3(-66, -78, 14), Vector3(-52, -71, 11)]:
				Shapes.disc(on, Vector2(spot.x, spot.y), spot.z, W)
			for i in 9:
				var at := Vector2(-88 + (i % 3) * 18, -50 + (i / 3) * 24)
				_line(on, [at, at + Vector2(-4, 12)], 2.8)
			_line(on, [Vector2(-80, 76), Vector2(80, 76)], 3.5)
		4:
			for i in 11:
				Shapes.disc(on, Vector2(-92 + (i * 37) % 60, -88 + i * 13), 4, W)
			_poly(on, _half(Vector2(0, 92), Vector2(90, 15)), W)
		5:
			Shapes.disc(on, Vector2(-68, -66), 14, W)
			for i in 10:
				var way := Vector2.from_angle(TAU * i / 10.0)
				_line(on, [Vector2(-68, -66) + way * 18, Vector2(-68, -66) + way * 26], 3)
			_line(on, [Vector2(-80, 76), Vector2(80, 76)], 3.5)
		6:
			for cloud: Vector2 in [Vector2(-62, 84), Vector2(0, 90), Vector2(62, 84), Vector2(-72, -58)]:
				for spot: Vector3 in [Vector3(-14, 2, 9), Vector3(0, -4, 12), Vector3(14, 2, 9)]:
					Shapes.disc(on, cloud + Vector2(spot.x, spot.y), spot.z, G)
		7:
			_line(on, [Vector2(-90, 78), Vector2(90, 78)], 3.5)
			for x in [-78.0, -58.0, 60.0, 80.0]:
				_line(on, [Vector2(x, 78), Vector2(x, 60)], 3)
				for i in 5:
					Shapes.disc(on, Vector2(x, 52) + Vector2.from_angle(TAU * i / 5.0) * 6, 4, W)
