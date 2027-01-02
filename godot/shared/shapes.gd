extends RefCounted
## Discs, rings and rounded tiles drawn from small pictures made once. Many of
## them go to the graphics chip together, which is far cheaper than drawing
## smooth circles and style boxes one by one. Use these when a game draws more
## than about ten a frame. Call prepare() from _ready() first.

const SIZE := 128
const HALF := SIZE / 2.0
const MARGIN := 2.0  # clear pixels round the shape, so its edge stays smooth

static var _made := {}
static var _round: Texture2D
static var _cloud: Texture2D


static func prepare(canvas: CanvasItem) -> void:
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


static func disc(canvas: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	_draw(canvas, _picture(1.0, 1.0), at, radius, color)


## A disc with the light of a lamp at the upper left on it, so it looks round.
static func sphere(canvas: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	if _round == null:
		_round = _lit_picture()
	_draw(canvas, _round, at, radius, color)


## A piece of a cloud at night, with the moon at the upper left. Solid in its
## middle; a few of them over each other make one cloud.
static func puff(canvas: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	if _cloud == null:
		_cloud = _cloud_picture()
	_draw(canvas, _cloud, at, radius, color)


static func _cloud_picture() -> Texture2D:
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.022
	noise.fractal_octaves = 4
	for y in SIZE:
		for x in SIZE:
			var p := (Vector2(x + 0.5, y + 0.5) - Vector2(HALF, HALF)) / (HALF - MARGIN)
			var thick := 1.0 - p.length() + noise.get_noise_2d(x, y) * 0.55
			# Thinner towards the moon is brighter.
			var toward := 1.0 - (p + Vector2(0.22, 0.30)).length() + noise.get_noise_2d(x + 9.0, y + 12.0) * 0.9
			var tone := clampf(0.50 + 0.38 * toward - 0.22 * p.y, 0.15, 1.0)
			image.set_pixel(x, y, Color(tone, tone, tone, smoothstep(0.02, 0.34, thick) * smoothstep(1.0, 0.86, p.length())))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _lit_picture() -> Texture2D:
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var lamp := Vector3(-0.45, -0.62, 0.64).normalized()
	for y in SIZE:
		for x in SIZE:
			var p := (Vector2(x + 0.5, y + 0.5) - Vector2(HALF, HALF)) / (HALF - MARGIN)
			var far := p.length()
			var deep := sqrt(maxf(0.0, 1.0 - far * far))
			var light := maxf(0.0, Vector3(p.x, p.y, deep).dot(lamp))
			# Dark at the far side, with a little light from the ground at its rim.
			var tone := 0.36 + 0.64 * smoothstep(0.0, 0.85, light) + 0.16 * smoothstep(0.75, 1.0, far) * maxf(0.0, p.y)
			image.set_pixel(x, y, Color(tone, tone, tone, clampf((1.0 - far) * (HALF - MARGIN) + 0.5, 0.0, 1.0)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## A ring with the given outer radius. `thick` is the share of it that is
## filled, in steps of a twentieth: 1.0 is a disc.
static func ring(canvas: CanvasItem, at: Vector2, radius: float, thick: float, color: Color) -> void:
	_draw(canvas, _picture(1.0, maxf(0.05, snappedf(thick, 0.05))), at, radius, color)


## A rounded square around `at`. `corner` is the corner radius as a share of the
## side, 0.5 at most.
static func tile(canvas: CanvasItem, at: Vector2, side: float, corner: float, color: Color) -> void:
	_draw(canvas, _picture(snappedf(corner * 2.0, 0.04), 1.0), at, side / 2.0, color)


## A block of any length with rounded corners: the picture's two halves with its
## middle pulled long between them. They never overlap, so the edge stays even.
static func bar(canvas: CanvasItem, rect: Rect2, radius: float, color: Color) -> void:
	var short := minf(rect.size.x, rect.size.y)
	if short <= 0.0:
		return
	var picture := _picture(snappedf(minf(radius / short, 0.5) * 2.0, 0.04), 1.0)
	var half := short / 2.0
	var reach := half * HALF / (HALF - MARGIN)
	var all := rect.grow(reach - half)
	if is_equal_approx(rect.size.x, rect.size.y):
		canvas.draw_texture_rect(picture, all, false, color)
		return
	var flat := rect.size.x > rect.size.y
	var end := Vector2(reach, all.size.y) if flat else Vector2(all.size.x, reach)
	var way := Vector2(reach, 0) if flat else Vector2(0, reach)
	var piece := Vector2(HALF, SIZE) if flat else Vector2(SIZE, HALF)
	var far := Vector2(HALF, 0) if flat else Vector2(0, HALF)
	var thin := Vector2(2, SIZE) if flat else Vector2(SIZE, 2)
	canvas.draw_texture_rect_region(picture, Rect2(all.position, end), Rect2(Vector2.ZERO, piece), color)
	canvas.draw_texture_rect_region(picture, Rect2(all.position + way, all.size - way * 2.0), Rect2(far - far / HALF, thin), color)
	canvas.draw_texture_rect_region(picture, Rect2(all.end - end, end), Rect2(far, piece), color)


static func _draw(canvas: CanvasItem, picture: Texture2D, at: Vector2, radius: float, color: Color) -> void:
	var reach := radius * HALF / (HALF - MARGIN)
	canvas.draw_texture_rect(picture, Rect2(at.x - reach, at.y - reach, reach * 2.0, reach * 2.0), false, color)


static func _picture(corner: float, thick: float) -> Texture2D:
	var key := Vector2(corner, thick)
	if _made.has(key):
		return _made[key]
	var far := HALF - MARGIN
	var bend := far * corner
	# One quarter is worked out and mirrored, so a new shape costs no visible pause.
	var part := int(HALF)
	var quarter := Image.create_empty(part, part, false, Image.FORMAT_RGBA8)
	for y in part:
		for x in part:
			var off := (Vector2(x + 0.5, y + 0.5) - Vector2(HALF, HALF)).abs() - Vector2(far - bend, far - bend)
			# Distance to the edge, negative inside.
			var edge := off.max(Vector2.ZERO).length() + minf(maxf(off.x, off.y), 0.0) - bend
			var alpha := clampf(0.5 - edge, 0.0, 1.0)
			if thick < 1.0:
				alpha = minf(alpha, clampf(edge + far * thick + 0.5, 0.0, 1.0))
			quarter.set_pixel(x, y, Color(1, 1, 1, alpha))
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var whole := Rect2i(0, 0, part, part)
	image.blit_rect(quarter, whole, Vector2i.ZERO)
	quarter.flip_x()
	image.blit_rect(quarter, whole, Vector2i(part, 0))
	quarter.flip_y()
	image.blit_rect(quarter, whole, Vector2i(part, part))
	quarter.flip_x()
	image.blit_rect(quarter, whole, Vector2i(0, part))
	image.generate_mipmaps()
	_made[key] = ImageTexture.create_from_image(image)
	return _made[key]
