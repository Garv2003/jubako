extends SceneTree
## Works out the pictures of pieces and balls with light on them, for
## shared/shapes.gd. No window needed:
##   godot --headless --path godot -s tools/stones.gd
## From the left: a turned stone, the gleam on it, a ball, the gleam on it, and a
## soft shadow. The stone and the ball are grey, to be drawn in any colour.

const CELL := 192
const FINE := 2  # samples along each side of a pixel
const MARGIN := 3.0
const LAMP := Vector3(-0.46, -0.60, 0.66)


func _init() -> void:
	var sheet := Image.create_empty(CELL * 5, CELL, false, Image.FORMAT_RGBA8)
	for cell in 5:
		for y in CELL:
			for x in CELL:
				var all := Vector2.ZERO  # tone times cover, cover
				for k in FINE * FINE:
					var p := (Vector2(x + (k % FINE + 0.5) / FINE, y + (k / FINE + 0.5) / FINE) - Vector2.ONE * CELL / 2.0) / (CELL / 2.0 - MARGIN)
					var got := _at(cell, p)
					all += Vector2(got.x * got.y, got.y)
				var tone := all.x / maxf(all.y, 0.0001)
				sheet.set_pixel(cell * CELL + x, y, Color(tone, tone, tone, all.y / (FINE * FINE)))
	sheet.fix_alpha_edges()
	sheet.save_png("res://shared/stones.png")
	quit()


## Height of a turned stone: a round edge, a groove, a rim and a hollow middle.
func _high(r: float) -> float:
	var h := 0.20 * sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, (r - 0.80) / 0.20), 2.0)))
	h -= 0.035 * exp(-pow((r - 0.70) / 0.035, 2.0))
	h -= 0.055 * smoothstep(0.58, 0.44, r)
	return h


func _gleam(n: Vector3, sharp: float) -> float:
	return pow(maxf(0.0, n.dot((LAMP.normalized() + Vector3(0, 0, 1)).normalized())), sharp)


## The tone and the cover at a place, both from 0 to 1.
func _at(cell: int, p: Vector2) -> Vector2:
	var r := p.length()
	if cell == 4:
		return Vector2(0.0, pow(smoothstep(1.0, 0.45, r), 1.3))
	if r > 1.0:
		return Vector2.ZERO
	var lamp := LAMP.normalized()
	var n: Vector3
	if cell < 2:
		var slope := (_high(r + 0.004) - _high(r - 0.004)) / 0.008
		var out := p / maxf(r, 0.0001)
		n = Vector3(-out.x * slope, -out.y * slope, 1.0).normalized()
		if cell == 0:
			var light := maxf(0.0, n.dot(lamp))
			return Vector2(clampf(0.16 + 1.06 * light, 0.0, 1.0) * lerpf(1.0, 0.72, smoothstep(0.90, 1.0, r)), 1.0)
		return Vector2(1.0, 0.55 * _gleam(n, 42.0) * (1.0 if r > 0.44 else 0.55))
	n = Vector3(p.x, p.y, sqrt(maxf(0.0, 1.0 - r * r)))
	if cell == 2:
		var light := maxf(0.0, n.dot(lamp))
		# Dark at the far side, with light thrown back by the ground at its rim.
		var back := 0.26 * smoothstep(0.62, 0.98, r) * maxf(0.0, Vector2(p.x, p.y).dot(Vector2(0.5, 0.8)))
		return Vector2(clampf(0.20 + 0.80 * pow(light, 0.85) + back, 0.0, 1.0), 1.0)
	# A window with a cross in it, bent by the ball, and a thin bright rim.
	var q := Vector2(n.x + 0.40, n.y + 0.46)
	q = Vector2(q.x * 0.82 - q.y * 0.57, q.x * 0.57 + q.y * 0.82)
	var pane := smoothstep(0.235, 0.205, absf(q.x)) * smoothstep(0.165, 0.135, absf(q.y)) * smoothstep(0.010, 0.026, absf(q.x)) * smoothstep(0.010, 0.026, absf(q.y))
	var rim := 0.30 * pow(r, 9.0) * smoothstep(0.0, 1.0, Vector2(p.x, p.y).dot(Vector2(0.45, 0.75)))
	return Vector2(1.0, clampf(pane * 0.80 + 0.20 * _gleam(n, 10.0) + rim, 0.0, 1.0))
