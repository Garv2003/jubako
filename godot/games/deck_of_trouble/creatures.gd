extends RefCounted
## What is on the cards of Deck of Trouble, drawn in code: silly monsters that
## grow with their number, swords and bottles. Black on a white card, `r` is
## about half the height.

const Shapes := preload("res://shared/shapes.gd")
const Kit := preload("res://shared/level_kit.gd")


## `mood` 1 is glad (it won or it runs off), 0 is grumpy.
static func monster(canvas: CanvasItem, at: Vector2, r: float, club: bool, number: int, ink := Color.BLACK, paper := Color.WHITE) -> void:
	var s := r * (0.6 + 0.4 * number / 13.0)
	at.y += r - s
	# Arms first, so that they grow out of the body.
	if number >= 3:
		for side: float in [-1.0, 1.0]:
			var elbow := at + Vector2(side * s * 0.98, s * 0.28)
			var hand := at + Vector2(side * s * 1.08, -s * (0.05 + 0.02 * number))
			canvas.draw_line(at + Vector2(side * s * 0.5, s * 0.2), elbow, ink, s * 0.15)
			canvas.draw_line(elbow, hand, ink, s * 0.15)
			Shapes.disc(canvas, elbow, s * 0.075, ink)
			for i in 3:
				var out := Vector2.from_angle(-PI / 2.0 + (i - 1) * 0.7) * s * 0.17
				canvas.draw_line(hand, hand + out, ink, s * 0.07)
	for side: float in [-1.0, 1.0]:
		canvas.draw_rect(Rect2(at + Vector2(side * s * 0.3 - s * 0.09, s * 0.6), Vector2(s * 0.18, s * 0.33)), ink)
		Shapes.disc(canvas, at + Vector2(side * s * 0.36, s * 0.92), s * 0.13, ink)
	if number >= 7:
		for side: float in [-1.0, 1.0]:
			Kit.three(canvas, at + Vector2(side * s * 0.62, -s * 0.98), at + Vector2(side * s * 0.62, -s * 0.3), at + Vector2(side * s * 0.2, -s * 0.52), ink)
	if club:
		for lobe: Vector2 in [Vector2(-0.38, 0.24), Vector2(0.38, 0.24), Vector2(0, -0.3)]:
			Shapes.disc(canvas, at + lobe * s, s * 0.47, ink)
		Shapes.disc(canvas, at + Vector2(0, s * 0.1), s * 0.45, ink)
	else:
		Shapes.disc(canvas, at + Vector2(0, s * 0.14), s * 0.66, ink)
		Kit.three(canvas, at + Vector2(0, -s * 0.95), at + Vector2(s * 0.52, -s * 0.24), at + Vector2(-s * 0.52, -s * 0.24), ink)
	# One, two or three eyes.
	var eyes := 1 + number % 3
	var y := -0.16 if club else -0.06
	for i in eyes:
		var big: float = s * [0.25, 0.19, 0.15][eyes - 1]
		var spot := at + Vector2((i - (eyes - 1) / 2.0) * s * [0.0, 0.42, 0.33][eyes - 1], s * (y - (0.1 if eyes == 3 and i == 1 else 0.0)))
		Shapes.disc(canvas, spot, big, paper)
		Shapes.disc(canvas, spot + Vector2(0, big * 0.2), big * 0.46, ink)
		if number >= 5:
			# A heavy lid.
			canvas.draw_rect(Rect2(spot - Vector2(big, big), Vector2(big * 2.0, big * 0.66)), ink)
	_mouth(canvas, at + Vector2(0, s * (y + 0.44)), s, number, ink, paper)
	if number >= 11:
		_hat(canvas, at + Vector2(0, -s * (0.74 if club else 0.72)), s, number, ink, paper)


static func _mouth(canvas: CanvasItem, at: Vector2, s: float, number: int, ink: Color, paper: Color) -> void:
	if number < 5:
		# Small ones only stick out their tongue.
		canvas.draw_line(at - Vector2(s * 0.18, 0), at + Vector2(s * 0.18, 0), paper, s * 0.07)
		Shapes.bar(canvas, Rect2(at + Vector2(s * 0.01, 0), Vector2(s * 0.13, s * 0.18)), s * 0.06, paper)
		return
	var wide := s * (0.24 + number * 0.016)
	var tall := s * (0.1 if number < 9 else 0.19)
	Shapes.bar(canvas, Rect2(at - Vector2(wide, tall * 0.5), Vector2(wide * 2.0, tall * 1.3)), tall * 0.5, paper)
	var teeth := 2 if number < 9 else 4
	for i in teeth:
		var x := at.x - wide * 0.7 + wide * 1.4 * (i + 0.5) / teeth
		Kit.three(canvas, Vector2(x - s * 0.07, at.y - tall * 0.5), Vector2(x + s * 0.07, at.y - tall * 0.5), Vector2(x, at.y + tall * 0.45), ink)


## Jack a feather hat, queen and king a crown.
static func _hat(canvas: CanvasItem, at: Vector2, s: float, number: int, ink: Color, paper: Color) -> void:
	for layer in 2:
		var more := s * 0.05 if layer == 0 else 0.0
		var tone := ink if layer == 0 else paper
		if number == 11:
			canvas.draw_rect(Rect2(at + Vector2(-s * 0.36 - more, s * 0.04 - more), Vector2(s * 0.72 + more * 2, s * 0.09 + more * 2)), tone)
			canvas.draw_rect(Rect2(at + Vector2(-s * 0.2 - more, -s * 0.2 - more), Vector2(s * 0.4 + more * 2, s * 0.26 + more)), tone)
			canvas.draw_line(at + Vector2(s * 0.16, -s * 0.02), at + Vector2(s * 0.42, -s * 0.36), tone, s * 0.07 + more * 2)
			continue
		var points := 3 if number == 12 else 5
		var tall := s * (0.24 if number == 12 else 0.32)
		canvas.draw_rect(Rect2(at + Vector2(-s * 0.32 - more, -more), Vector2(s * 0.64 + more * 2, s * 0.12 + more * 2)), tone)
		for i in points:
			var x := at.x + (i - (points - 1) / 2.0) * s * 0.64 / points
			var half := s * 0.32 / points
			Kit.three(canvas, Vector2(x, at.y - tall - more * 2), Vector2(x + half + more, at.y + 1.0), Vector2(x - half - more, at.y + 1.0), tone)


## Point up. The higher the number, the longer the blade.
static func sword(canvas: CanvasItem, at: Vector2, r: float, number: int, ink := Color.BLACK, turn := 0.0) -> void:
	canvas.draw_set_transform(at, turn, Vector2(r, r))
	var top := 0.35 - 1.3 * (0.35 + 0.65 * number / 13.0)
	var half := 0.09 + 0.004 * number
	Kit.four(canvas, Vector2(-half, top + 0.18), Vector2(half, top + 0.18), Vector2(half, 0.42), Vector2(-half, 0.42), ink)
	Kit.three(canvas, Vector2(0, top), Vector2(half, top + 0.19), Vector2(-half, top + 0.19), ink)
	var wide := 0.28 + 0.015 * number
	Shapes.bar(canvas, Rect2(-wide, 0.38, wide * 2.0, 0.13), 0.06, ink)
	canvas.draw_rect(Rect2(-0.06, 0.5, 0.12, 0.3), ink)
	Shapes.disc(canvas, Vector2(0, 0.86), 0.11, ink)
	if number >= 11:
		for side: float in [-1.0, 1.0]:
			Shapes.disc(canvas, Vector2(side * wide, 0.42), 0.11, ink)
	canvas.draw_set_transform(Vector2.ZERO)


## A round bottle, filled as high as its number.
static func bottle(canvas: CanvasItem, at: Vector2, r: float, number: int, ink := Color.BLACK, paper := Color.WHITE) -> void:
	var s := r * (0.72 + 0.28 * number / 13.0)
	var middle := at + Vector2(0, s * 0.28)
	Shapes.disc(canvas, middle, s * 0.66, ink)
	canvas.draw_rect(Rect2(middle + Vector2(-s * 0.2, -s * 1.05), Vector2(s * 0.4, s * 0.55)), ink)
	Shapes.bar(canvas, Rect2(middle + Vector2(-s * 0.28, -s * 1.12), Vector2(s * 0.56, s * 0.15)), s * 0.06, ink)
	canvas.draw_rect(Rect2(middle + Vector2(-s * 0.15, -s * 1.3), Vector2(s * 0.3, s * 0.2)), ink)
	# The empty part above the drink.
	var level := s * (0.42 - 0.75 * number / 13.0)
	var inner := s * 0.55
	var last := Vector2.ZERO
	var steps := 9
	for i in steps + 1:
		var y := lerpf(-inner, level, i / float(steps))
		var half := sqrt(maxf(0.0, inner * inner - y * y))
		var here := Vector2(half, y)
		if i > 0:
			Kit.four(canvas, middle + Vector2(-last.x, last.y), middle + last, middle + here, middle + Vector2(-here.x, here.y), paper)
		last = here
	for bubble: Vector3 in [Vector3(-0.2, 0.3, 0.07), Vector3(0.14, 0.18, 0.09), Vector3(0.05, 0.42, 0.05)]:
		if bubble.y * s > level + s * 0.1:
			Shapes.disc(canvas, middle + Vector2(bubble.x, bubble.y) * s, bubble.z * s, paper)


static func candle(canvas: CanvasItem, at: Vector2, r: float, lit: bool, ink: Color) -> void:
	canvas.draw_rect(Rect2(at + Vector2(-r * 0.22, -r * 0.2 if lit else r * 0.35), Vector2(r * 0.44, r * (1.0 if lit else 0.45))), ink)
	canvas.draw_rect(Rect2(at + Vector2(-r * 0.5, r * 0.8), Vector2(r, r * 0.16)), ink)
	if lit:
		Shapes.disc(canvas, at + Vector2(0, -r * 0.52), r * 0.2, ink)
		Kit.three(canvas, at + Vector2(0, -r), at + Vector2(r * 0.18, -r * 0.58), at + Vector2(-r * 0.18, -r * 0.58), ink)
