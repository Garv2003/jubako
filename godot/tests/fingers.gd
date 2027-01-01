extends SceneTree
## Opens games through the real app and plays them from outside, with touches,
## swipes and a tilted phone only. Says which games print errors, which do not
## react, and which do not pause or close. Needs a real display:
##   godot --path godot --position -4000,0 -s tests/fingers.gd -- --out=C:/some/dir sinkhole
## Saves one sheet: each game at the start and after the playing.

const SIZE := Vector2i(720, 1280)
const SMALL := Vector2i(240, 427)
const PLAY := 6.0  # seconds of touching per game


class Ear extends Logger:
	var heard: PackedStringArray = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, kind: int, _traces: Array[ScriptBacktrace]) -> void:
		if kind != ERROR_TYPE_WARNING:
			heard.append("%s:%d %s %s %s" % [file.get_file(), line, function, code, rationale])


var _ear := Ear.new()
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_run()


func _run() -> void:
	OS.add_logger(_ear)
	var me := OS.get_process_id()
	var Save: GDScript = load("res://shared/save.gd")
	var Settings: GDScript = load("res://shared/settings.gd")
	Save.path = "user://fingers_%d.cfg" % me
	Settings.path = "user://fingers_set_%d.cfg" % me
	var out := ""
	var ids: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		else:
			ids.append(arg)
	await process_frame
	root.size = SIZE
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await create_timer(2.0).timeout
	root.size = SIZE
	var sheet := Image.create(SMALL.x * ids.size(), SMALL.y * 2, false, Image.FORMAT_RGB8)
	for i in ids.size():
		await _play(main, ids[i], sheet, i)
	if out != "":
		sheet.save_png(out.path_join(ids[0] + ".png"))
	for path in [Save.path, Settings.path]:
		DirAccess.remove_absolute(path)
	quit()


func _play(main: Node, id: String, sheet: Image, column: int) -> void:
	_rng.seed = hash(id)
	_ear.heard.clear()
	Input.set_gravity(Vector3(0, -6.9, -6.9))
	main.open_game(id)
	await create_timer(1.3).timeout
	var hud := _hud()
	var wrong: PackedStringArray = []
	var before := await _picture()
	sheet.blit_rect(before, Rect2i(Vector2i.ZERO, SMALL), Vector2i(column * SMALL.x, 0))
	var still := await _idle()
	var reacted := 0
	var tries := 0
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < PLAY * 1000.0:
		var old := await _picture()
		await _touch(tries)
		tries += 1
		if _differs(old, await _picture()) > 0.0008:
			reacted += 1
	var after := await _picture()
	sheet.blit_rect(after, Rect2i(Vector2i.ZERO, SMALL), Vector2i(column * SMALL.x, SMALL.y))
	if reacted == 0:
		wrong.append("NOTHING HAPPENS")
	# A tap on Menu after the end closes the game, and frees its hud.
	if is_instance_valid(hud):
		if not hud.is_open():
			hud.pause()
			await create_timer(0.3).timeout
			if not hud.is_open():
				wrong.append("DOES NOT PAUSE")
	paused = false
	main.close_game()
	await create_timer(0.5).timeout
	if _hud() != null:
		wrong.append("DOES NOT CLOSE")
	for line in _ear.heard.slice(0, 3):
		wrong.append("ERROR " + line)
	print("GAME %s moves_alone=%.3f reacted=%d/%d %s" % [id, still, reacted, tries, " | ".join(wrong) if wrong else "ok"])


## The game's hud, wherever the app keeps the game.
func _hud() -> Node:
	for node in root.find_children("*", "CanvasLayer", true, false):
		if node.has_method("is_open") and node.has_method("finish_match") and not node.is_queued_for_deletion():
			return node
	return null


func _picture() -> Image:
	await process_frame
	RenderingServer.force_draw(false)  # a calm game draws nothing while it waits
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.resize(SMALL.x, SMALL.y, Image.INTERPOLATE_BILINEAR)
	return image


## How much of the screen moves when nobody touches it.
func _idle() -> float:
	var one := await _picture()
	await create_timer(0.3).timeout
	return _differs(one, await _picture())


## Share of sampled points that changed.
func _differs(one: Image, two: Image) -> float:
	var a := one.get_data()
	var b := two.get_data()
	var changed := 0
	for i in range(0, a.size(), 9):
		if absi(a[i] - b[i]) > 24:
			changed += 1
	return changed / (a.size() / 9.0)


## One thing a hand does: mostly taps, some swipes, a hold, a tilt.
func _touch(number: int) -> void:
	var at := Vector2(_rng.randf_range(70, 650), _rng.randf_range(260, 1200))
	match number % 5:
		0, 1:
			_press(at, true)
			await create_timer(0.06).timeout
			_press(at, false)
		2, 3:
			var to := at + Vector2.from_angle(_rng.randi_range(0, 3) * PI / 2.0) * 260.0
			_press(at, true)
			for step in 8:
				var drag := InputEventScreenDrag.new()
				drag.position = at.lerp(to, (step + 1) / 8.0)
				drag.relative = (to - at) / 8.0
				Input.parse_input_event(drag)
				await process_frame
			_press(to, false)
		4:
			var lean := _rng.randf_range(-0.4, 0.4)
			Input.set_gravity(Vector3(0, -6.9, -6.9).rotated(Vector3.BACK, lean))
			_press(at, true)
			await create_timer(0.35).timeout
			_press(at, false)
	await create_timer(0.12).timeout


func _press(at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = down
	Input.parse_input_event(event)
