extends SceneTree
## Takes the pictures of the two castles of Hill and Wind, whole and broken.
## Needs a window:
##   godot --path godot --position -4000,0 -s tools/castles.gd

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
