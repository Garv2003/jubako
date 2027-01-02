extends SubViewport
## Takes a picture of a sculpted thing, lit from the upper left, on nothing.

func _init(cell: Vector2i) -> void:
	size = cell * 2
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.14
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -42, 0)
	sun.light_energy = 0.66
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 8.0
	add_child(sun)


## `box` is what is seen, in hundredths of two units and with y down, as in a
## game. With `turned` the back of the thing is at the camera.
func take(mesh: Mesh, box: Rect2, turned: bool, fade := 0.0, tint := Color.WHITE, turn := 0.0) -> Image:
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = box.size.y / 200.0
	eye.position = Vector3(box.get_center().x, -box.get_center().y, 800.0) / 200.0
	add_child(eye)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.rotation.y = (PI if turned else 0.0) + turn
	var look := ShaderMaterial.new()
	look.shader = preload("res://shared/people/person.gdshader")
	look.set_shader_parameter("edge", 0.12)
	look.set_shader_parameter("tint", tint)
	node.material_override = look
	add_child(node)
	for k in 4:
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	var shot := get_texture().get_image()
	shot.convert(Image.FORMAT_RGBA8)
	shot.resize(size.x / 2, size.y / 2, Image.INTERPOLATE_LANCZOS)
	# The lowest part goes away softly, as a sleeve has no end.
	var from := int(shot.get_height() * (1.0 - fade))
	for y in range(from, shot.get_height()):
		for x in shot.get_width():
			var ink := shot.get_pixel(x, y)
			ink.a *= 1.0 - float(y - from) / (shot.get_height() - from)
			shot.set_pixel(x, y, ink)
	node.free()
	eye.free()
	return shot


## Two pictures of a thing with parts in the colour of a game: the whole, and over
## it only those parts, in white, to be drawn in that colour.
func take_two(mesh: Mesh, box: Rect2, turn := 0.0) -> Array[Image]:
	var whole := await take(mesh, box, true, 0.0, Color.WHITE, turn)
	var dark := await take(mesh, box, true, 0.0, Color.BLACK, turn)
	var parts := Image.create_empty(whole.get_width(), whole.get_height(), false, Image.FORMAT_RGBA8)
	for y in whole.get_height():
		for x in whole.get_width():
			var a := whole.get_pixel(x, y)
			var less := a.r - dark.get_pixel(x, y).r
			if less > 0.02:
				parts.set_pixel(x, y, Color(a.r, a.r, a.r, a.a * clampf(less / maxf(a.r, 0.01) * 1.4, 0.0, 1.0)))
	return [whole, parts]
