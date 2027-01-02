extends SceneTree
## Takes the pictures of the two castles of Hill and Wind, whole and broken.
## With `houses` instead the stations of Short Lines. Needs a window:
##   godot --path godot --position -4000,0 -s tools/castles.gd [-- houses]

const Mason := preload("res://shared/stage/mason.gd")
const CELL := 320


func _initialize() -> void:
	await process_frame
	var photo := SubViewport.new()
	photo.size = Vector2i(CELL, CELL) * 3
	photo.transparent_bg = true
	photo.own_world_3d = true
	photo.msaa_3d = Viewport.MSAA_4X
	photo.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(photo)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 29.0
	photo.add_child(eye)
	eye.look_at_from_position(Vector3(0, 22.5, 60), Vector3(0, 12.7, 0))
	if "houses" in OS.get_cmdline_user_args():
		await _houses(photo, eye)
		quit()
		return
	var sheet := Image.create_empty(CELL * 4, CELL * 4, false, Image.FORMAT_RGBA8)
	for which in 2:
		for hits in 4:
			var node := MeshInstance3D.new()
			node.mesh = Mason.castle(which, hits)
			node.rotation.y = 0.2 if which == 0 else -0.2
			photo.add_child(node)
			for layer in 2:
				var look := Mason.paint(Color.WHITE)
				look.set_shader_parameter("only", layer + 1)
				look.set_shader_parameter("bright", 1.25)
				node.material_override = look
				for k in 3:
					await process_frame
				RenderingServer.force_draw(false)
				var shot := photo.get_texture().get_image()
				shot.convert(Image.FORMAT_RGBA8)
				shot.resize(CELL, CELL, Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(shot, Rect2i(0, 0, CELL, CELL), Vector2i(hits * CELL, (which + layer * 2) * CELL))
			node.free()
	sheet.fix_alpha_edges()
	sheet.save_png("res://games/hill_and_wind/castles.png")
	quit()


## Four small stations with a pale round board for the sign on the gable.
func _houses(photo: SubViewport, eye: Camera3D) -> void:
	var cell := 192
	eye.size = 10.6
	eye.look_at_from_position(Vector3(-9, 27, 44), Vector3(0, 3.1, 0.6))
	var sheet := Image.create_empty(cell * 4, cell, false, Image.FORMAT_RGBA8)
	for i in 4:
		var it := Mason.new(11 + i)
		it.house(Vector3.ZERO, [Vector3(5.6, 3.6, 5.4), Vector3(5.2, 4.2, 5.0), Vector3(6.0, 3.3, 5.4), Vector3(5.4, 3.8, 6.0)][i], 0.0, i % 2 == 0)
		# A platform in front, two benches on it.
		it.box(Vector3(0, 0.12, 3.9), Vector3(7.4, 0.24, 2.4), Mason.STONE)
		for side: float in [-2.4, 2.4]:
			it.box(Vector3(side, 0.55, 4.0), Vector3(1.3, 0.14, 0.5), Mason.WOOD)
			it.box(Vector3(side, 0.35, 4.0), Vector3(0.9, 0.4, 0.3), Mason.DARK)
		var node := MeshInstance3D.new()
		node.mesh = it.mesh()
		var look := Mason.paint(Color.WHITE)
		look.set_shader_parameter("bright", 0.95)
		node.material_override = look
		photo.add_child(node)
		for k in 3:
			await process_frame
		RenderingServer.force_draw(false)
		var shot := photo.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		shot.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(shot, Rect2i(0, 0, cell, cell), Vector2i(i * cell, 0))
		node.free()
	sheet.fix_alpha_edges()
	sheet.save_png("res://games/short_lines/houses.png")
