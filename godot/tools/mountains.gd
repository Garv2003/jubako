extends SceneTree
## Makes shared/stage/mountains*.png: peaks worn down by running water.
##   godot --headless --path godot -s tools/mountains.gd
## In mountains.png red and green are the way the rock faces, blue is snow and
## alpha is light: less in hollows and in the shadow of other peaks.
## mountains_tall.png is the height, high and low byte.

const W := 512
const H := 192
const DROPS := 90000
const OUT := "res://shared/stage/mountains%s.png"
const SUN := Vector3(-0.85, 0.42, 0.30)  # where the moonlight comes from

var h := PackedFloat32Array()


func _init() -> void:
	var ridge := FastNoiseLite.new()
	ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.seed = 12
	ridge.frequency = 0.0085
	ridge.fractal_octaves = 6
	ridge.fractal_gain = 0.48
	ridge.fractal_weighted_strength = 0.55
	ridge.domain_warp_enabled = true
	ridge.domain_warp_amplitude = 22.0
	ridge.domain_warp_frequency = 0.012
	var big := FastNoiseLite.new()
	big.seed = 5
	big.frequency = 0.011
	big.fractal_octaves = 2
	h.resize(W * H)
	for y in H:
		for x in W:
			# The same at both ends, so that it can go all the way round.
			var part := float(x) / W
			var a := _rock(ridge, big, x, y)
			var b := _rock(ridge, big, x - W, y)
			h[y * W + x] = lerpf(a, b, smoothstep(0.8, 1.0, part))
	_wear()
	_slump()
	_soften()
	var low := 9.0
	var high := -9.0
	for v in h:
		low = minf(low, v)
		high = maxf(high, v)
	var span := high - low
	var look := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	var tall := Image.create_empty(W / 2, H / 2, false, Image.FORMAT_RG8)
	for y in H:
		for x in W:
			var here := _at(x, y)
			var v := (here - low) / span
			var dx := (_at(x + 1, y) - _at(x - 1, y)) * 0.5
			var dy := (_at(x, y + 1) - _at(x, y - 1)) * 0.5
			var steep := sqrt(dx * dx + dy * dy)
			# Snow slides off steep rock and stays in the hollows.
			var around := 0.0
			var hidden := 0.0
			for i in 12:
				var way := Vector2.from_angle(i * TAU / 12)
				for far: float in [2.0, 5.0, 10.0]:
					var there := _at(roundi(x + way.x * far), roundi(y + way.y * far))
					around += there / 36.0
					hidden += maxf(0.0, (there - here) / far) / 36.0
			var hollow := around - here
			var snow := clampf(1.45 - steep * 0.62 + hollow * 0.45 + (v - 0.4) * 0.5, 0.0, 1.0)
			# The mountains throw shadows on each other.
			var lit := 1.0
			for i in range(1, 46):
				var over := _smooth(x + SUN.x * i, clampf(y + SUN.z * i, 0, H - 2)) - (here + SUN.y * i)
				lit = minf(lit, clampf(1.0 - over * 1.4, 0.0, 1.0))
			var n := Vector3(-dx, 1.0, -dy).normalized()
			look.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.z * 0.5 + 0.5, snow, clampf(1.0 - hidden * 0.9, 0.2, 1.0) * lerpf(0.3, 1.0, lit)))
			if x % 2 == 0 and y % 2 == 0:
				var whole := roundi(v * 65535.0)
				tall.set_pixel(x / 2, y / 2, Color8(whole >> 8, whole & 255, 0))
	look.save_png(OUT % "")
	tall.save_png(OUT % "_tall")
	print("MOUNTAINS ", low, " ", high)
	quit()


func _rock(ridge: FastNoiseLite, big: FastNoiseLite, x: int, y: int) -> float:
	var v := ridge.get_noise_2d(x, y) * 0.5 + 0.5
	return pow(v, 1.5) * (0.72 + 0.5 * big.get_noise_2d(x, y)) * 34.0


func _at(x: int, y: int) -> float:
	return h[clampi(y, 0, H - 1) * W + posmod(x, W)]


## Drops of water run down, take rock where they are fast and leave it where slow.
func _wear() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for drop in DROPS:
		var x := rng.randf() * W
		var y := rng.randf_range(1, H - 3)
		var way := Vector2.ZERO
		var speed := 1.0
		var water := 1.0
		var load := 0.0
		for step in 40:
			var i := int(x)
			var j := int(y)
			if j < 1 or j > H - 3:
				break
			var u := x - i
			var v := y - j
			var n := (i + 1) % W
			i %= W
			var a := h[j * W + i]
			var b := h[j * W + n]
			var c := h[(j + 1) * W + i]
			var d := h[(j + 1) * W + n]
			var was := (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v
			way = way * 0.1 - Vector2((b - a) * (1 - v) + (d - c) * v, (c - a) * (1 - u) + (d - b) * u) * 0.9
			if way.length_squared() < 1e-8:
				break
			way = way.normalized()
			x = fposmod(x + way.x, W)
			y += way.y
			if y < 1 or y > H - 3:
				break
			var drop_by := _smooth(x, y) - was
			var most := maxf(-drop_by, 0.01) * speed * water * 5.0
			var give := 0.0
			if load > most or drop_by > 0.0:
				give = minf(drop_by, load) if drop_by > 0.0 else (load - most) * 0.3
			else:
				give = -minf((most - load) * 0.28, -drop_by)
			load -= give
			h[j * W + i] += give * (1 - u) * (1 - v)
			h[j * W + n] += give * u * (1 - v)
			h[(j + 1) * W + i] += give * (1 - u) * v
			h[(j + 1) * W + n] += give * u * v
			speed = sqrt(maxf(0.0, speed * speed - drop_by * 4.0))
			water *= 0.985


func _smooth(x: float, y: float) -> float:
	var i := int(x)
	var j := int(y)
	return lerpf(lerpf(_at(i, j), _at(i + 1, j), x - i), lerpf(_at(i, j + 1), _at(i + 1, j + 1), x - i), y - j)


## Takes off needles of a single point.
func _soften() -> void:
	for y in H:
		for x in W:
			var most := -99.0
			for other: Vector2i in [Vector2i(x + 1, y), Vector2i(x - 1, y), Vector2i(x, y + 1), Vector2i(x, y - 1)]:
				most = maxf(most, _at(other.x, other.y))
			h[y * W + x] = minf(h[y * W + x], most - 0.1)


## Loose rock falls until no side is too steep.
func _slump() -> void:
	for again in 4:
		for y in H - 1:
			for x in W:
				for other: Vector2i in [Vector2i(x + 1, y), Vector2i(x, y + 1)]:
					var one := y * W + x
					var two := other.y * W + other.x % W
					var by := h[one] - h[two]
					if absf(by) > 1.5:
						var part := (absf(by) - 1.5) * 0.25 * signf(by)
						h[one] -= part
						h[two] += part
