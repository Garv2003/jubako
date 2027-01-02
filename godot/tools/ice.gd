extends SceneTree
## Works out shared/ice.png, a frozen lake at night seen from above, for
## shared/ice.gd. No window needed:
##   godot --headless --path godot -s tools/ice.gd
## Dark and clear, with cloudy snow in it, cracks, the marks of skates, and the
## northern lights and the moon mirrored in it.

const SIDE := 640


func _init() -> void:
	var soft := _noise(3, 0.006, 4)
	var bent := _noise(8, 0.010, 3)
	var fine := _noise(5, 0.09, 3)
	var cells := FastNoiseLite.new()
	cells.seed = 11
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_DIV
	cells.frequency = 0.0042
	cells.fractal_type = FastNoiseLite.FRACTAL_NONE
	var skates := _skates()
	var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGB8)
	for y in SIDE:
		for x in SIDE:
			var p := Vector2(x, y)
			var q := p + Vector2(bent.get_noise_2d(x, y), bent.get_noise_2d(x + 900, y)) * 46.0
			var cloud := smoothstep(-0.10, 0.55, soft.get_noise_2d(x, y) + 0.25 * fine.get_noise_2d(x, y))
			var ink := Color(0.085, 0.100, 0.120).lerp(Color(0.20, 0.215, 0.24), cloud)
			# The sky, pulled long as in any wet floor.
			var high := p / SIDE
			var curtain := smoothstep(0.15, 0.75, 0.5 + 0.9 * soft.get_noise_2d(q.x * 1.7 + 300.0, q.y * 0.16))
			var tall := smoothstep(0.02, 0.30, high.y) * smoothstep(0.95, 0.45, high.y)
			ink += Color(0.03, 0.20, 0.14).lerp(Color(0.16, 0.07, 0.22), smoothstep(0.35, 0.75, high.y)) * curtain * tall * 0.60
			var moon := Vector2((high.x - 0.30) / 0.12, (high.y - 0.30) / 0.20)
			ink += Color(0.30, 0.32, 0.35) * exp(-moon.length_squared()) * (0.75 + 0.5 * fine.get_noise_2d(x * 0.5, y * 3.0))
			# Cracks: a white line with a soft white wall going down beside it.
			var edge := cells.get_noise_2d(q.x, q.y) + 1.0
			edge = -edge if edge < 0.0 else edge
			var crack := smoothstep(0.955, 0.995, edge) * smoothstep(-0.25, 0.35, soft.get_noise_2d(x + 500, y))
			ink += Color(0.30, 0.32, 0.34) * crack * crack + Color(0.03, 0.033, 0.036) * smoothstep(0.75, 0.97, edge)
			ink += Color.WHITE * (skates[y * SIDE + x] * 0.20 + 0.03 * fine.get_noise_2d(x * 2.0, y * 2.0))
			ink.a = 1.0
			image.set_pixel(x, y, ink.clamp())
	image.save_png("res://shared/ice.png")
	quit()


func _noise(number: int, often: float, many: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = number
	noise.frequency = often
	noise.fractal_octaves = many
	return noise


## Thin bows left by skates, each one pixel wide.
func _skates() -> PackedFloat32Array:
	var all := PackedFloat32Array()
	all.resize(SIDE * SIDE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 90:
		var at := Vector2(rng.randf(), rng.randf()) * SIDE
		var way := rng.randf() * TAU
		var bend := rng.randf_range(-0.008, 0.008)
		var long := rng.randi_range(60, 260)
		var strong := rng.randf_range(0.25, 1.0)
		for k in long:
			at += Vector2.from_angle(way)
			way += bend
			var fade := strong * sin(PI * k / long)
			var low := Vector2i(at.floor())
			var part := at - Vector2(low)
			for c in 4:
				var spot := low + Vector2i(c % 2, c / 2)
				if spot.x >= 0 and spot.y >= 0 and spot.x < SIDE and spot.y < SIDE:
					var share := (part.x if c % 2 else 1.0 - part.x) * (part.y if c / 2 else 1.0 - part.y)
					all[spot.y * SIDE + spot.x] = minf(1.0, all[spot.y * SIDE + spot.x] + share * fade)
	return all
