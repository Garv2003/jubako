extends SubViewport
## Takes pictures of things made by models.gd, for flat games: real materials,
## one big window of light at the upper left, soft shadows. Only used by the
## tools that make the pictures, never while playing.

var _holder := Node3D.new()
var _eye := Camera3D.new()
var _cell := Vector2i.ONE


func _init(cell: Vector2i, pitch := 10.0, high := 2.2) -> void:
	_cell = cell
	size = cell * 4
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var world := WorldEnvironment.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0, 0, 0, 0)
	air.sky = Sky.new()
	air.sky.sky_material = PanoramaSkyMaterial.new()
	air.sky.sky_material.panorama = _room()
	air.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	air.ambient_light_energy = 0.34
	air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	world.environment = air
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44, -40, 0)
	sun.light_energy = 0.66
	sun.shadow_enabled = true
	sun.shadow_blur = 2.2
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 12.0
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 145, 0)
	rim.light_energy = 0.35
	add_child(rim)
	_eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	_eye.size = high
	_eye.rotation_degrees.x = -pitch
	_eye.near = 0.1
	_eye.far = 12.0
	add_child(_eye)
	add_child(_holder)


## What shiny things mirror: a dark room with a window.
func _room() -> ImageTexture:
	var image := Image.create_empty(256, 128, false, Image.FORMAT_RGBF)
	for y in 128:
		for x in 256:
			var tone := lerpf(0.75, 0.10, smoothstep(0.2, 0.9, y / 128.0))
			# Ahead of the thing, towards the camera, to the left and up.
			var u := (x + 0.5) / 256.0
			var v := (y + 0.5) / 128.0
			if absf(u - 0.08) < 0.055 and absf(v - 0.30) < 0.13:
				tone = 4.5 if absf(u - 0.08) > 0.004 and absf(v - 0.30) > 0.006 else 0.5
			if absf(u - 0.80) < 0.03 and absf(v - 0.42) < 0.2:
				tone = 1.6
			image.set_pixel(x, y, Color(tone, tone, tone))
	return ImageTexture.create_from_image(image)


## The picture of a thing that stands on y = 0, with `middle` in the middle.
func take(thing: Node3D, middle := 1.0) -> Image:
	_holder.add_child(thing)
	_eye.position = Vector3(0, middle, 0) + _eye.basis.z * 6.0
	for k in 3:
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	var shot := get_texture().get_image()
	shot.convert(Image.FORMAT_RGBA8)
	shot.resize(_cell.x, _cell.y, Image.INTERPOLATE_LANCZOS)
	_holder.remove_child(thing)
	return shot


## The whole in greys, and over it only the parts in the colour of the game, in
## grey too, to be drawn in that colour.
func take_two(thing: Node3D, middle := 1.0) -> Array[Image]:
	var paints := []
	for node in thing.find_children("*", "MeshInstance3D", true, false):
		if node.material_override.has_meta("accent") and not paints.has(node.material_override):
			paints.append(node.material_override)
	var whole := await take(thing, middle)
	_grey(whole)
	var parts := Image.create_empty(_cell.x, _cell.y, false, Image.FORMAT_RGBA8)
	if paints.is_empty():
		return [whole, parts]
	for paint: StandardMaterial3D in paints:
		paint.set_meta("was", paint.albedo_color)
		paint.albedo_color = Color.BLACK
	var dark := await take(thing, middle)
	for paint: StandardMaterial3D in paints:
		paint.albedo_color = paint.get_meta("was")
	_grey(dark)
	for y in _cell.y:
		for x in _cell.x:
			var a := whole.get_pixel(x, y)
			var less := a.r - dark.get_pixel(x, y).r
			if less > 0.012:
				parts.set_pixel(x, y, Color(a.r, a.r, a.r, a.a * clampf(less / maxf(a.r, 0.01) * 1.9, 0.0, 1.0)))
	return [whole, parts]


static func _grey(image: Image) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var ink := image.get_pixel(x, y)
			var tone := ink.r * 0.3 + ink.g * 0.59 + ink.b * 0.11
			image.set_pixel(x, y, Color(tone, tone, tone, ink.a))


## A soft shadow on the board a thing stands on, laid under its picture.
func stand(shot: Image, half: float, middle: float, flat := 0.17, deep := 0.62) -> void:
	var unit := _cell.y / _eye.size
	var at := Vector2(_cell.x / 2.0 + half * unit * 0.10, _cell.y / 2.0 + middle * cos(_eye.rotation.x) * unit)
	var r := Vector2(half * 1.02, half * flat + 0.05) * unit
	for y in _cell.y:
		for x in _cell.x:
			var far := ((Vector2(x + 0.5, y + 0.5) - at) / r).length()
			var dark := deep * smoothstep(1.25, 0.35, far)
			if dark > 0.0:
				var ink := shot.get_pixel(x, y)
				var a := ink.a + dark * (1.0 - ink.a)
				shot.set_pixel(x, y, Color(ink.r * ink.a / a, ink.g * ink.a / a, ink.b * ink.a / a, a))
