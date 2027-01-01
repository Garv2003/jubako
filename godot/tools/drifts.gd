extends SceneTree
## Makes shared/stage/drifts.png for snow and sand: slope in red and green, tone
## in blue, height in alpha. It repeats without a seam.
##   godot --headless --path godot -s tools/drifts.gd

const SIZE := 256


func _init() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 9
	noise.frequency = 0.014
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.42
	noise.domain_warp_enabled = true
	noise.domain_warp_amplitude = 24.0
	noise.domain_warp_frequency = 0.01
	var tall := noise.get_seamless_image(SIZE, SIZE, false, false, 0.25)
	var out := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var here := tall.get_pixel(x, y).r
			var dx := tall.get_pixel((x + 1) % SIZE, y).r - tall.get_pixel(posmod(x - 1, SIZE), y).r
			var dy := tall.get_pixel(x, (y + 1) % SIZE).r - tall.get_pixel(x, posmod(y - 1, SIZE)).r
			out.set_pixel(x, y, Color(0.5 - dx * 7.0, 0.5 - dy * 7.0, here, here).clamp())
	out.save_png("res://shared/stage/drifts.png")
	quit()
