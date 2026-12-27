extends SceneTree
## Drags on the home screen, sent like a real mouse and a real finger, each on a
## card not touched before. Sideways moves the row, up moves the list, and
## neither opens a game. Needs a window.
##   godot --path godot --position -4000,0 -s tests/drag.gd

var bad := 0


func _init() -> void:
	go()


func px(at: Vector2) -> Vector2:
	return root.get_final_transform() * at


func drag(finger: bool, from: Vector2, by: Vector2) -> void:
	for i in 14:
		var e: InputEvent
		var at := px(from + by * clampf((i - 1) / 11.0, 0, 1))
		if i in [0, 13]:
			e = InputEventScreenTouch.new() if finger else InputEventMouseButton.new()
			e.pressed = i == 0
			if not finger:
				e.button_index = MOUSE_BUTTON_LEFT
				e.global_position = at
		else:
			e = InputEventScreenDrag.new() if finger else InputEventMouseMotion.new()
			e.relative = px(by / 11.0) - px(Vector2.ZERO)
			if not finger:
				e.button_mask = MOUSE_BUTTON_MASK_LEFT
				e.global_position = at
		e.position = at
		Input.parse_input_event(e)
		await process_frame


func go() -> void:
	await process_frame
	load("res://shared/save.gd").path = "user://drag_test.cfg"
	var settings = load("res://shared/settings.gd")
	settings.path = "user://drag_settings.cfg"
	settings.load_once()
	settings.effects = false
	root.size = Vector2i(405, 900)
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	OS.low_processor_usage_mode = false
	await create_timer(0.5).timeout
	var m = main._menu
	for finger in [false, true]:
		for group in ["Classics", "Steer", "Tap"]:
			var part = m._parts[group]
			var row = part.grid.get_parent()
			m._scroll.scroll_vertical = int(part.tray.position.y) - 300
			for i in 3:
				await process_frame
			var at: Vector2 = row.get_global_rect().position + Vector2(400, 120)
			var v = m._scroll.scroll_vertical
			await drag(finger, at, Vector2(-260, 6))
			var h = row.scroll_horizontal
			var v1 = m._scroll.scroll_vertical
			await create_timer(0.9).timeout
			var h1 = row.scroll_horizontal
			await drag(finger, row.get_global_rect().position + Vector2(200, 200), Vector2(8, -200))
			var ok: bool = h > 200 and v1 == v and m._scroll.scroll_vertical - v1 > 150 and row.scroll_horizontal == h1 and main._game == null
			bad += int(not ok)
			print("ok    " if ok else "FAIL  ", "finger " if finger else "mouse  ", group)
			await create_timer(0.9).timeout
			row.scroll_horizontal = 0
	DirAccess.remove_absolute("user://drag_test.cfg")
	DirAccess.remove_absolute("user://drag_settings.cfg")
	print("DRAG OK" if bad == 0 else "%d PROBLEMS" % bad)
	quit(mini(bad, 1))
