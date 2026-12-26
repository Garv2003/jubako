extends RefCounted
## Household things for the cupboard, drawn from discs, bars and triangles in a
## box from -50 to 50 that stands on its lower edge. Each has a second look: the
## cat falls asleep, the lamp goes on, the apple has a bite.

const Shapes := preload("res://shared/shapes.gd")

const NAMES := ["cat", "cup", "clock", "plant", "lamp", "fish bowl", "teapot", "boot", "house", "ball",
	"duck", "hat", "candle", "umbrella", "apple", "robot", "bear", "gift"]
## What the second look says, for the answer.
const NEWS := ["The cat fell asleep", "The cup got hot", "The clock moved on", "The plant grew a flower",
	"The lamp went on", "The fish swam away", "The teapot got stripes", "The boot got a hole",
	"Somebody opened the door", "The ball lost its stripe", "The duck shut its eyes", "The hat lost its band",
	"The candle was lit", "The umbrella got dots", "Somebody bit the apple", "The robot is cross",
	"The bear lost its bow", "The gift lost its bow"]
const COUNT := 18
## Things that look clearly different when they face the other way.
const SIDED := [1, 6, 7, 10, 14]

const W := Color.WHITE
const K := Color.BLACK
const G := Color(0.66, 0.66, 0.66)
const D := Color(0.42, 0.42, 0.42)

static var _c: CanvasItem


## `at` is the middle of the box and `side` its width.
static func draw(canvas: CanvasItem, kind: int, at: Vector2, side: float, upside := false, mirror := false, second := false) -> void:
	_c = canvas
	var by := side / 100.0
	canvas.draw_set_transform(at, 0.0, Vector2(-by if mirror else by, -by if upside else by))
	match kind:
		0: _cat(second)
		1: _cup(second)
		2: _clock(second)
		3: _plant(second)
		4: _lamp(second)
		5: _bowl(second)
		6: _teapot(second)
		7: _boot(second)
		8: _house(second)
		9: _ball(second)
		10: _duck(second)
		11: _hat(second)
		12: _candle(second)
		13: _umbrella(second)
		14: _apple(second)
		15: _robot(second)
		16: _bear(second)
		17: _gift(second)
	canvas.draw_set_transform(Vector2.ZERO)


static func _disc(x: float, y: float, r: float, ink: Color) -> void:
	Shapes.disc(_c, Vector2(x, y), r, ink)


static func _ring(x: float, y: float, r: float, thick: float, ink: Color) -> void:
	Shapes.ring(_c, Vector2(x, y), r, thick, ink)


static func _bar(x: float, y: float, w: float, h: float, r: float, ink: Color) -> void:
	Shapes.bar(_c, Rect2(x, y, w, h), r, ink)


static func _line(a: Vector2, b: Vector2, wide: float, ink: Color) -> void:
	_c.draw_line(a, b, ink, wide)


## Corners in order round the shape; it must not have dents.
static func _fan(points: Array, ink: Color) -> void:
	for i in range(1, points.size() - 1, 2):
		var last: Vector2 = points[mini(i + 2, points.size() - 1)]
		_c.draw_primitive(PackedVector2Array([points[0], points[i], points[i + 1], last]), PackedColorArray([ink, ink, ink, ink]), PackedVector2Array())


static func _smile(x: float, y: float, r: float, ink: Color, wide := 3.0, up := true) -> void:
	var from := Vector2(x - r, y)
	for i in range(1, 5):
		var angle := PI - PI * i / 4.0
		var to := Vector2(x + cos(angle) * r, y + sin(angle) * r * (0.8 if up else -0.8))
		_line(from, to, wide, ink)
		from = to


static func _eyes(x: float, y: float, gap: float, r: float, shut: bool) -> void:
	for side: float in [-gap, gap]:
		if shut:
			_smile(x + side, y - 1.0, r * 1.3, K, 3.0)
		else:
			_disc(x + side, y, r, K)


static func _cat(asleep: bool) -> void:
	_ring(30, 30, 19, 0.35, W)
	_bar(-26, -2, 52, 52, 22, W)
	_disc(0, -16, 29, K)
	for side: float in [-1.0, 1.0]:
		_fan([Vector2(side * 25, -48), Vector2(side * 4, -36), Vector2(side * 25, -18)], W)
	_disc(0, -17, 26, W)
	_eyes(0, -19, 11, 4.5, asleep)
	_fan([Vector2(-4, -10), Vector2(4, -10), Vector2(0, -5)], K)
	for side: float in [-1.0, 1.0]:
		_line(Vector2(side * 13, -8), Vector2(side * 30, -11), 2.0, K if absf(side) < 0 else D)
	_line(Vector2(0, 28), Vector2(0, 50), 3.0, K)


static func _cup(hot: bool) -> void:
	_ring(26, 18, 18, 0.35, W)
	_bar(-34, -6, 60, 56, 14, W)
	_bar(-34, -6, 60, 12, 6, G)
	_disc(-4, 26, 9, K)
	if hot:
		for x: float in [-20.0, -4.0, 12.0]:
			_line(Vector2(x, -14), Vector2(x + 6, -24), 5.0, W)
			_line(Vector2(x + 6, -24), Vector2(x, -34), 5.0, W)
			_line(Vector2(x, -34), Vector2(x + 6, -44), 5.0, W)


static func _clock(later: bool) -> void:
	_disc(0, 2, 44, W)
	_disc(0, 2, 36, K)
	_disc(0, 2, 33, W)
	for i in 4:
		var way := Vector2.from_angle(i * PI / 2.0)
		_line(Vector2(0, 2) + way * 24, Vector2(0, 2) + way * 31, 5.0, K)
	_line(Vector2(0, 2), Vector2(0, -20), 5.0, K)
	_line(Vector2(0, 2), Vector2(-14, 12) if later else Vector2(16, 2), 7.0, K)
	_disc(-30, 45, 6, W)
	_disc(30, 45, 6, W)


static func _plant(bloom: bool) -> void:
	_line(Vector2(0, 16), Vector2(0, -26), 6.0, G)
	for way in [Vector2(-26, -20), Vector2(26, -20), Vector2(-30, 4), Vector2(30, 4)]:
		_line(Vector2(0, way.y + 18), way, 11.0, G)
		_disc(way.x, way.y, 9, G)
	if bloom:
		for i in 5:
			var at := Vector2.from_angle(TAU * i / 5.0 - PI / 2.0) * 12.0
			_disc(at.x, at.y - 32, 9, W)
		_disc(0, -32, 6, K)
	else:
		_disc(0, -30, 10, G)
	_fan([Vector2(-26, 14), Vector2(26, 14), Vector2(19, 50), Vector2(-19, 50)], W)
	_bar(-31, 10, 62, 13, 4, W)
	_line(Vector2(-25, 26), Vector2(25, 26), 3.0, K)


static func _lamp(on: bool) -> void:
	_bar(-4, 0, 8, 46, 2, G)
	_bar(-24, 41, 48, 9, 4, G)
	_fan([Vector2(-18, -44), Vector2(18, -44), Vector2(36, 4), Vector2(-36, 4)], W if on else D)
	if on:
		for x: float in [-26.0, 0.0, 26.0]:
			_line(Vector2(x * 0.9, 10), Vector2(x * 1.3, 24), 5.0, W)


static func _bowl(empty: bool) -> void:
	_disc(0, 6, 44, W)
	_disc(0, 6, 38, K)
	_bar(-30, -48, 60, 20, 2, K)
	_bar(-31, -34, 62, 7, 3, W)
	_line(Vector2(-33, -10), Vector2(33, -10), 4.0, G)
	if not empty:
		_fan([Vector2(8, 12), Vector2(25, 0), Vector2(25, 26)], W)
		_disc(-4, 13, 15, W)
		_disc(-11, 10, 3.5, K)
	for x: float in [-14.0, 0.0, 12.0]:
		_disc(x, 39, 4, G)


static func _teapot(stripes: bool) -> void:
	_ring(32, 14, 17, 0.35, W)
	_fan([Vector2(-20, 34), Vector2(-20, 14), Vector2(-50, -14), Vector2(-42, -20)], W)
	_disc(0, 18, 32, W)
	_line(Vector2(-22, -5), Vector2(22, -5), 4.0, K)
	_disc(0, -18, 7, W)
	if stripes:
		for y: float in [10.0, 24.0]:
			_line(Vector2(-29, y), Vector2(29, y), 6.0, K)


static func _boot(hole: bool) -> void:
	_bar(-26, -46, 36, 84, 6, W)
	_bar(-26, 8, 68, 34, 15, W)
	_bar(-28, 40, 72, 10, 4, G)
	_line(Vector2(-26, -30), Vector2(10, -30), 4.0, K)
	for y: float in [-16.0, -4.0]:
		_line(Vector2(-2, y), Vector2(10, y), 4.0, K)
	if hole:
		_disc(26, 24, 8, K)


static func _house(open: bool) -> void:
	_bar(18, -44, 11, 26, 1, G)
	_fan([Vector2(0, -48), Vector2(46, -8), Vector2(-46, -8)], W)
	_bar(-34, -4, 68, 54, 2, W)
	_bar(-26, 8, 20, 18, 2, K)
	_line(Vector2(-16, 8), Vector2(-16, 26), 3.0, W)
	_bar(4, 10, 22, 40, 2, K)
	if not open:
		_bar(7, 13, 16, 37, 2, G)
		_disc(19, 32, 2.5, K)


static func _ball(plain: bool) -> void:
	_disc(0, 14, 36, W)
	if not plain:
		_bar(-35, 7, 70, 14, 2, K)
		_disc(0, 14, 13, K)
		_disc(0, 14, 7, W)


static func _duck(asleep: bool) -> void:
	_fan([Vector2(20, 8), Vector2(48, -8), Vector2(36, 26)], W)
	_disc(18, 18, 20, W)
	_bar(-28, 4, 58, 34, 17, W)
	_disc(-16, -16, 21, W)
	_fan([Vector2(-32, -22), Vector2(-50, -12), Vector2(-32, -6)], G)
	if asleep:
		_smile(-19, -19, 5.5, K)
	else:
		_disc(-19, -19, 4.5, K)
	_smile(14, 14, 11, K)
	for x: float in [-14.0, 18.0]:
		_disc(x, 42, 8, G)


static func _hat(plain: bool) -> void:
	_bar(-26, -30, 52, 72, 6, W)
	_bar(-46, 36, 92, 13, 6, W)
	if not plain:
		_bar(-26, 14, 52, 16, 0, K)
		_disc(14, 22, 5, W)


static func _candle(lit: bool) -> void:
	_bar(-13, -10, 26, 50, 3, W)
	_disc(-9, 0, 7, W)
	_bar(-32, 38, 64, 12, 6, G)
	_line(Vector2(0, -10), Vector2(0, -20), 4.0, G)
	if lit:
		_fan([Vector2(0, -49), Vector2(9, -30), Vector2(-9, -30)], W)
		_disc(0, -27, 10, W)
		_disc(0, -25, 4, K)


static func _umbrella(dots: bool) -> void:
	var round: Array = [Vector2(0, 4)]
	for i in 11:
		round.append(Vector2(0, 4) - Vector2.from_angle(PI * i / 10.0) * Vector2(46, 48))
	_fan(round, W)
	for x: float in [-30.0, 0.0, 30.0]:
		_disc(x, 6, 15, K)
	_bar(-3, -8, 6, 50, 1, G)
	_smile(8, 40, 9, G, 6.0)
	if dots:
		for at in [Vector2(-22, -18), Vector2(0, -28), Vector2(22, -18)]:
			_disc(at.x, at.y, 6, K)


static func _apple(bitten: bool) -> void:
	_line(Vector2(0, -16), Vector2(5, -36), 5.0, G)
	_fan([Vector2(5, -30), Vector2(20, -44), Vector2(34, -38), Vector2(22, -26)], G)
	_disc(-13, 12, 27, W)
	_disc(13, 12, 27, W)
	_disc(-8, 26, 24, W)
	_disc(8, 26, 24, W)
	if bitten:
		for at in [Vector2(40, 0), Vector2(36, 13), Vector2(42, 25)]:
			_disc(at.x, at.y, 11, K)


static func _robot(cross: bool) -> void:
	_line(Vector2(0, -34), Vector2(0, -46), 4.0, G)
	_disc(0, -45, 5, W)
	_bar(-26, -36, 52, 40, 6, W)
	_eyes(0, -20, 12, 5.5, false)
	if cross:
		_smile(0, -3, 8, K, 3.0, false)
		for side: float in [-1.0, 1.0]:
			_line(Vector2(side * 5, -26), Vector2(side * 19, -32), 4.0, K)
	else:
		_smile(0, -9, 8, K)
	_bar(-20, 7, 40, 30, 4, G)
	_disc(-7, 20, 4, K)
	_disc(7, 20, 4, K)
	for side: float in [-1.0, 1.0]:
		_bar(side * 30 - 5, 8, 10, 24, 4, W)
		_bar(side * 11 - 6, 38, 12, 12, 2, W)


static func _bear(bare: bool) -> void:
	for side: float in [-1.0, 1.0]:
		_disc(side * 20, -38, 10, W)
		_disc(side * 24, 42, 9, W)
		_disc(side * 28, 14, 10, W)
	_disc(0, 24, 27, W)
	_disc(0, 28, 15, G)
	_disc(0, -20, 29, K)
	_disc(0, -20, 26, W)
	_eyes(0, -24, 10, 4, false)
	_disc(0, -12, 9, G)
	_disc(0, -15, 4, K)
	if not bare:
		for side: float in [-1.0, 1.0]:
			_fan([Vector2(0, 7), Vector2(side * 19, -3), Vector2(side * 19, 17)], K)
		_disc(0, 7, 5, K)


static func _gift(bare: bool) -> void:
	_bar(-34, -2, 68, 52, 3, W)
	_bar(-40, -14, 80, 16, 3, G)
	_bar(-6, -14, 12, 64, 0, K)
	if not bare:
		_ring(-14, -26, 15, 0.4, W)
		_ring(14, -26, 15, 0.4, W)
		_disc(0, -18, 7, W)
