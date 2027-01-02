extends SceneTree
## Takes the picture behind the home screen: the sky, the mountains and the castle
## of the games, going down into black. A picture costs a weak phone nothing, the
## real sky does. Needs a window:
##   godot --path godot --position -4000,0 -s tools/home_sky.gd

const Place := preload("res://shared/stage/place.gd")
const SIZE := Vector2i(1800, 780)


func _initialize() -> void:
	await process_frame
	load("res://shared/ui.gd").ACCENT = Color("ffc83d")
	var box := SubViewport.new()
	box.size = SIZE
	box.own_world_3d = true
	box.msaa_3d = Viewport.MSAA_4X
	box.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(box)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color.BLACK
	box.add_child(world)
	var eye := Camera3D.new()
	eye.fov = 46.0
	eye.far = 900.0
	eye.position = Vector3(0, 6, 0)
	eye.rotation_degrees.x = 15.5
	box.add_child(eye)
	box.add_child(Place.sky(Vector3(-0.16, 0.44, -1.0), 300.0, 1.1))
	var peaks := Place.mountains(95.0, 220.0, 46.0, 170.0, 0.15)
	peaks.material_override.set_shader_parameter("bright", 0.8)
	peaks.position.y = -4.0
	box.add_child(peaks)
	var keep := Place.castle(0)
	keep.position = Vector3(19.0, 2.0, -80.0)
	keep.rotation.y = -0.3
	box.add_child(keep)
	var mist := Place.mist(260.0, 0.8, Color(0.20, 0.20, 0.20))
	mist.position.y = -6.0
	box.add_child(mist)
	for i in 30:
		await process_frame
	RenderingServer.force_draw(false)
	var shot := box.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	for y in SIZE.y:
		var left := smoothstep(1.0, 0.62, float(y) / SIZE.y)
		if left >= 1.0:
			continue
		for x in SIZE.x:
			shot.set_pixel(x, y, shot.get_pixel(x, y) * Color(left, left, left))
	shot.save_png("res://assets/home_sky.png")
	quit()
