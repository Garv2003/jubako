extends SceneTree
## Plays games in the real app, leaves them, opens them again and compares the
## two pictures. Pairs that differ are written to the folder: look at them, as a
## game may have moved on by two frames.
##   godot --path godot --disable-vsync --position -4000,0 -s tests/carry_on.gd -- <folder> [ids | --part=1/6] [--steps=420]

const Save := preload("res://shared/save.gd")
const Settings := preload("res://shared/settings.gd")
const Going := preload("res://shared/going.gd")
const Registry := preload("res://games/registry.gd")
func _init() -> void: _run()
func _snap() -> Image:
	for i in 3: await process_frame
	RenderingServer.force_draw(false)
	return root.get_texture().get_image()
func _run() -> void:
	await process_frame
	root.size = Vector2i(360, 640)
	var args := OS.get_cmdline_user_args()
	Save.path = "user://g%d.cfg" % OS.get_process_id()
	Settings.path = "user://gs%d.cfg" % OS.get_process_id()
	Settings.effects = false
	var main: Node = load("res://main.gd").new()
	root.add_child(main)
	for i in 100: await process_frame
	await create_timer(1.5).timeout
	Settings.effects = false
	main._menu._scroll.scroll_vertical = 0
	var slow := 0
	var ids := Array(args.slice(1)).filter(func(word: String) -> bool: return not word.begins_with("--"))
	var steps := 420
	for word in args:
		if word.begins_with("--steps="):
			steps = int(word.trim_prefix("--steps="))
		if word.begins_with("--part="):
			var part := word.trim_prefix("--part=").split("/")
			for i in Registry.ids().size():
				if i % int(part[1]) == int(part[0]) - 1:
					ids.append(Registry.ids()[i])
	for id in ids:
		main.open_game(id)
		var bot: RefCounted = load(Registry.test_path(id)).new()
		main._game.set_process(false)
		var began := Time.get_ticks_msec()
		for i in steps:
			if main._game.hud.is_open() or Time.get_ticks_msec() - began > 500: break
			bot.step(main._game)
		if main._game.hud.is_open():
			main._game.hud._close_panel(true); main._game.hud._remember("retry"); main._game.hud.retry.emit()
			for i in 30:
				if not main._game.hud.is_open(): bot.step(main._game)
		if main._game.hud.is_open():
			print("OVER %s" % id); main.close_game(); await process_frame; continue
		if "pass_round" in main._game: main._game.pass_round.hold(false)
		main._game.hud._lasted = 9.0
		main._game.hud._fx.hide()
		main._game.hud._ghost.stop()
		main._game.set_process(true)
		for i in 2: await process_frame
		main._game.process_mode = Node.PROCESS_MODE_DISABLED
		var a: Image = await _snap()
		var t := Time.get_ticks_usec()
		main._game.process_mode = Node.PROCESS_MODE_INHERIT
		main._game.hud.pause()
		slow = maxi(slow, Time.get_ticks_usec() - t)
		if not Going.has(id): print("NOT KEPT %s" % id)
		main.close_game()
		await process_frame
		if id == ids[0]: (await _snap()).save_png(args[0] + "/home.png")
		main.open_game(id)
		for i in 4: await process_frame
		if not main._game.hud.is_open(): print("NOT WAITING %s" % id); main.close_game(); await process_frame; continue
		if id == ids[0]: (await _snap()).save_png(args[0] + "/carry.png")
		main._game.hud._fx.hide()
		main._game.hud._panel.hide()
		for sheet in main._game.hud.get_children():
			if sheet == main._game.hud._panel: sheet.visible = false
		var b: Image = await _snap()
		a.resize(90, 160, Image.INTERPOLATE_BILINEAR); b.resize(90, 160, Image.INTERPOLATE_BILINEAR)
		var off := 0
		for y in range(0, 160): for x in 90:
			var p := a.get_pixel(x, y); var q := b.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.45: off += 1
		if off > 70:
			var two := Image.create(180, 160, false, a.get_format())
			two.blit_rect(a, Rect2i(0, 0, 90, 160), Vector2i.ZERO); two.blit_rect(b, Rect2i(0, 0, 90, 160), Vector2i(90, 0))
			two.save_png(args[0] + "/" + id + ".png")
			print("LOOKS %s %d" % [id, off])
		main.close_game()
		Going.forget(id)
		await process_frame
	print("DONE slowest pause %.1f ms" % (slow / 1000.0))
	Save.wipe(); DirAccess.remove_absolute(Settings.path)
	quit()
