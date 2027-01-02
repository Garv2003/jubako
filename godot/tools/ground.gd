extends SceneTree
## Paints what grows and lies outside, seen from above: grass, soil and snow as
## tiles (red and green are the slope, blue the tone), a branch of a fir and a
## twig with leaves (red is the tone, green the snow on it).
##   godot --headless --path godot -s tools/ground.gd [-- grass soil powder branch leaves]

const SIDE := 512
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var wanted := OS.get_cmdline_user_args()
	for what: String in ["grass", "soil", "powder", "branch", "leaves"]:
		if wanted.is_empty() or what in wanted:
			rng.seed = 11
			(call(what) as Image).save_png("res://shared/stage/%s.png" % what)
	quit()


func _noise(often: float, rounds := 4, number := 1) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = number
	noise.frequency = often
	noise.fractal_octaves = rounds
	return noise.get_seamless_image(SIDE, SIDE)


## Thousands of blades that lie over each other, the highest on top.
func grass() -> Image:
	var high := PackedFloat32Array()
	high.resize(SIDE * SIDE)
	var out := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGB8)
	out.fill(Color(0.5, 0.5, 0.05))
	for blade in 7000:
		var at := Vector2(rng.randf(), rng.randf()) * SIDE
		var way := Vector2.from_angle(rng.randf() * TAU)
		var bend := rng.randf_range(-0.035, 0.035)
		var long := rng.randf_range(24.0, 58.0)
		var thick := rng.randf_range(1.6, 3.0)
		var tone := rng.randf_range(0.45, 1.0)
		var top := rng.randf_range(0.5, 1.0)
		for step in int(long):
			var part := step / long
			way = way.rotated(bend)
			at += way
			var side := way.orthogonal()
			var wide := thick * (1.0 - part * part)
			var lift := top * sin(part * 2.2) / 1.0
			for k in range(-3, 4):
				if absf(k) > wide:
					continue
				var p := at + side * k
				var i := posmod(int(p.x), SIDE) + SIDE * posmod(int(p.y), SIDE)
				if lift <= high[i]:
					continue
				high[i] = lift
				# A blade is folded along its middle and leans to where it grows.
				var slope := side * signf(k) * 0.32 + way * (part - 0.3) * 0.5
				var light := tone * (0.22 + 0.78 * part) * (0.8 if k == 0 else 1.0)
				out.set_pixel(i % SIDE, i / SIDE, Color(0.5 + slope.x * 0.5, 0.5 + slope.y * 0.5, light))
	return out


func _relief(high: Callable, tone: Callable, steep: float) -> Image:
	var list := PackedFloat32Array()
	list.resize(SIDE * SIDE)
	for y in SIDE:
		for x in SIDE:
			list[x + SIDE * y] = high.call(x, y)
	var out := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGB8)
	for y in SIDE:
		for x in SIDE:
			var dx := list[(x + 1) % SIDE + SIDE * y] - list[posmod(x - 1, SIDE) + SIDE * y]
			var dy := list[x + SIDE * ((y + 1) % SIDE)] - list[x + SIDE * posmod(y - 1, SIDE)]
			out.set_pixel(x, y, Color(clampf(0.5 - dx * steep, 0, 1), clampf(0.5 - dy * steep, 0, 1), clampf(tone.call(x, y, list[x + SIDE * y]), 0, 1)))
	return out


## Trodden earth: crumbs, small stones and a few cracks.
func soil() -> Image:
	var large := _noise(0.012)
	var fine := _noise(0.09, 3, 2)
	var stones := PackedFloat32Array()
	stones.resize(SIDE * SIDE)
	for stone in 900:
		var at := Vector2(rng.randf(), rng.randf()) * SIDE
		var r := 1.5 + 7.0 * pow(rng.randf(), 4.0)
		var flat := rng.randf_range(0.6, 1.0)
		var turn := rng.randf() * TAU
		for y in range(-int(r) - 1, int(r) + 2):
			for x in range(-int(r) - 1, int(r) + 2):
				var p := Vector2(x, y).rotated(turn) * Vector2(1, 1.0 / flat)
				var h := 1.0 - p.length_squared() / (r * r)
				if h > 0.0:
					var i := posmod(int(at.x) + x, SIDE) + SIDE * posmod(int(at.y) + y, SIDE)
					stones[i] = maxf(stones[i], sqrt(h) * r / 8.0)
	return _relief(func(x: int, y: int) -> float: return large.get_pixel(x, y).r * 0.8 + fine.get_pixel(x, y).r * 0.28 + stones[x + SIDE * y] * 0.55,
			func(x: int, y: int, _h: float) -> float: return 0.15 + large.get_pixel(x, y).r * 0.45 + fine.get_pixel(x, y).r * 0.25 + minf(stones[x + SIDE * y], 0.5) * 0.7, 3.2)


## Snow that has lain a day: soft hollows, and grains on top.
func powder() -> Image:
	var soft := _noise(0.005, 2, 3)
	var crust := _noise(0.016, 2, 4)
	var grain := _noise(0.30, 2, 5)
	return _relief(func(x: int, y: int) -> float: return soft.get_pixel(x, y).r * 3.0 + crust.get_pixel(x, y).r * 0.8 + grain.get_pixel(x, y).r * 0.06,
			func(x: int, y: int, _h: float) -> float: return 0.60 + (soft.get_pixel(x, y).r - 0.5) * 0.45 + (grain.get_pixel(x, y).r - 0.5) * 0.30, 3.0)


func _line(out: Image, a: Vector2, b: Vector2, wide: float, tone: float, snow: float) -> void:
	var long := a.distance_to(b)
	for step in int(long * 1.5) + 1:
		var part := step / maxf(1.0, long * 1.5)
		var p := a.lerp(b, part)
		var r := maxf(0.5, wide * (1.0 - part * 0.6))
		for y in range(int(p.y - r), int(p.y + r) + 1):
			for x in range(int(p.x - r), int(p.x + r) + 1):
				if x >= 0 and y >= 0 and x < out.get_width() and y < out.get_height():
					out.set_pixel(x, y, Color(tone, snow, 0, 1))


## The stem is at the left in the middle, the tip at the right.
func branch() -> Image:
	var out := Image.create_empty(512, 256, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.3, 0.4, 0, 0))
	var needles := func(from: Vector2, to: Vector2, size: float) -> void:
		var way := (to - from).normalized()
		var many := int(from.distance_to(to) / 1.5)
		for i in many:
			var part := float(i) / many
			for side: float in [-1.0, 1.0]:
				var out_way := way.rotated(side * rng.randf_range(0.55, 1.05))
				var long := size * rng.randf_range(0.6, 1.0) * (1.0 - part * 0.45)
				var at := from.lerp(to, part)
				# Snow lies on the middle of a twig, the ends of the needles are bare.
				_line(out, at, at + out_way * long, 1.3, rng.randf_range(0.25, 1.0), rng.randf_range(0.0, 0.75) * (1.0 - part * 0.3))
		_line(out, from, to, 2.2, 0.35, 0.95)
	for i in 15:
		var part := i / 15.0
		for side: float in [-1.0, 1.0]:
			var from := Vector2(20 + part * 440, 128)
			var long := (112.0 * sin(minf(1.0, part * 2.6 + 0.35) * PI * 0.5) * (1.0 - part * 0.80)) * rng.randf_range(0.8, 1.0)
			needles.call(from, from + Vector2.RIGHT.rotated(side * rng.randf_range(0.75, 1.0)) * long * 1.1, 21.0)
	needles.call(Vector2(4, 128), Vector2(500, 128), 24.0)
	return out


func leaves() -> Image:
	var out := Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.3, 0, 0, 0))
	for i in 14:
		_line(out, Vector2(128, 128), Vector2(128, 128) + Vector2.from_angle(rng.randf() * TAU) * 95.0, 1.6, 0.2, 0.0)
	for leaf in 130:
		var at := Vector2(128, 128) + Vector2.from_angle(rng.randf() * TAU) * 104.0 * sqrt(rng.randf())
		var way := (at - Vector2(128, 128)).normalized().rotated(rng.randf_range(-0.9, 0.9))
		var long := rng.randf_range(17.0, 27.0)
		var tone := rng.randf_range(0.35, 1.0)
		for y in range(-28, 29):
			for x in range(-28, 29):
				var p := Vector2(x, y)
				var along := p.dot(way) / long + 0.5
				var off := p.dot(way.orthogonal()) / long
				if along < 0.0 or along > 1.0 or absf(off) > 0.27 * sin(pow(along, 0.8) * PI):
					continue
				var q := at + p
				if Rect2(0, 0, 256, 256).has_point(q):
					out.set_pixelv(Vector2i(q), Color(tone * (0.6 if absf(off) < 0.025 else 0.85 if off < 0.0 else 1.0), 0, 0, 1))
	return out
