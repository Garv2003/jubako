extends SceneTree
## Spins the yarn of Yarn Ends, point by point, into two pictures:
## stitches.png has one knitted stitch in 16 directions (down) and three sorts of
## wool (across), so that the light stays at the upper left whichever way a row
## of stitches runs. strand.png has a piece of the same wool that repeats.
##   godot --headless --path godot -s games/yarn_ends/make_yarn.gd

const CELL := 72
const WAYS := 16
const SORTS := 3  # plain, two strands of different tone, flecked
const LONG := 96
const THICK := 32
const LAMP := Vector3(-0.48, -0.62, 0.62)

var _noise := FastNoiseLite.new()


func _initialize() -> void:
	_noise.seed = 4
	_noise.frequency = 1.0
	_noise.fractal_octaves = 2
	var sheet := Image.create_empty(CELL * SORTS, CELL * WAYS, false, Image.FORMAT_RGBA8)
	for sort in SORTS:
		for way in WAYS:
			for y in CELL:
				for x in CELL:
					sheet.set_pixel(sort * CELL + x, way * CELL + y, _smooth(x, y, TAU * way / WAYS, sort))
	sheet.fix_alpha_edges()
	sheet.save_png("res://games/yarn_ends/stitches.png")
	var strand := Image.create_empty(LONG, THICK * SORTS, false, Image.FORMAT_RGBA8)
	for sort in SORTS:
		for y in THICK:
			for x in LONG:
				var sum := Color(0, 0, 0, 0)
				for i in 4:
					var v := ((y + 0.25 + 0.5 * (i / 2)) / THICK * 2.0 - 1.0) * 1.25
					var one := _wool((x + 0.25 + 0.5 * (i % 2)) / LONG * 4.0, v, 0.0, sort, 4.0)
					sum += Color(one.r * one.a, one.g * one.a, one.b * one.a, one.a) / 4.0
				strand.set_pixel(x, sort * THICK + y, _whole(sum))
	strand.fix_alpha_edges()
	strand.save_png("res://games/yarn_ends/strand.png")
	quit()


static func _whole(sum: Color) -> Color:
	return Color(0, 0, 0, 0) if sum.a < 0.004 else Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a, sum.a)


func _smooth(x: int, y: int, turn: float, sort: int) -> Color:
	var sum := Color(0, 0, 0, 0)
	for i in 9:
		var p := Vector2(x + (i % 3 + 0.5) / 3.0, y + (i / 3 + 0.5) / 3.0) / CELL * 2.0 - Vector2.ONE
		var one := _stitch(p.rotated(-turn), turn, sort)
		sum += Color(one.r * one.a, one.g * one.a, one.b * one.a, one.a) / 9.0
	return _whole(sum)


## A stitch is two bent leaves of yarn that meet at their lower end. It looks
## along +x; the box is -1 to 1.
func _stitch(p: Vector2, turn: float, sort: int) -> Color:
	var found := Color(0, 0, 0, 0)
	for side: float in [-1.0, 1.0]:
		# The middle line of a leaf runs from the foot outwards and a little back in.
		var t := clampf((p.x + 0.86) / 1.62, 0.0, 1.0)
		var line := side * (0.14 + 0.40 * sin(t * PI * 0.62))
		var lean := side * 0.40 * cos(t * PI * 0.62) * PI * 0.62 / 1.62
		var wide := 0.345 * sqrt(clampf(1.0 - pow(absf(t * 2.0 - 1.0), 3.2), 0.0, 1.0)) + 0.02
		if p.x < -0.9 or p.x > 0.8:
			continue
		var v := (p.y - line) * cos(atan(lean)) / wide
		var along := t * 1.9 + side * 0.17
		var one := _wool(along, v, turn + atan(lean), sort, 1e9, side)
		# Deep in the fold little light gets in.
		var deep := 0.55 + 0.45 * smoothstep(0.0, 0.34, t)
		one = Color(one.r * deep, one.g * deep, one.b * deep, one.a)
		found = one if one.a >= found.a else found
	return found


## Twisted wool: `u` along it, in turns, `v` across from -1 to 1.
func _wool(u: float, v: float, turn: float, sort: int, every: float, hand := 1.0) -> Color:
	var near := u if every > 1e6 else fposmod(u, every)
	var fuzz := _noise.get_noise_2d(near * 21.0 if every > 1e6 else 21.0 * every * sin(near / every * TAU) / TAU, cos(near / minf(every, 9.0) * TAU) * 9.0 + signf(v) * 7.0)
	var edge := 1.0 + fuzz * 0.24
	var far := absf(v) / edge
	if far >= 1.0:
		return Color(1, 1, 1, 0)
	var high := sqrt(maxf(0.0, 1.0 - v * v * 0.94))
	# Plies go round slantwise: three of them, with a dark groove between.
	var round_it := asin(clampf(v, -1.0, 1.0)) / PI
	var ply := fposmod((u * 1.5 - hand * round_it * 1.1) * 2.0, 1.0)
	var number := int(floorf((u * 1.5 - hand * round_it * 1.1) * 2.0))
	var groove := sin(ply * PI)
	var tilt := cos(ply * PI) * 0.62
	var normal := Vector3(-tilt * 0.8, v + tilt * 0.35 * hand, high).normalized()
	var flat := Vector2(normal.x, normal.y).rotated(turn)
	var light := maxf(0.0, Vector3(flat.x, flat.y, normal.z).dot(LAMP.normalized()))
	# Fine hairs along the plies.
	var hair := _noise.get_noise_2d(ply * 30.0 + number * 5.0, sin(u * TAU) * 5.0 + v * 3.0) * 0.16
	var tone := (0.30 + 0.78 * light) * (0.50 + 0.50 * pow(groove, 0.6)) + hair * 0.7
	match sort:
		1:
			tone *= 1.05 if posmod(number, 2) == 0 else 0.24
		2:
			var spot := _noise.get_noise_2d(sin(u * TAU) * 0.9 + number * 3.1, v * 0.8 + 40.0)
			tone *= 0.16 if spot > 0.10 else 0.98
	tone = clampf(tone, 0.03, 1.0)
	return Color(tone, tone, tone, smoothstep(1.0, 0.90, far))
