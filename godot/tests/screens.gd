extends SceneTree
## Shows the app on many screens, from a small phone to a very wide one, checks
## that nothing sticks out, and saves one strip of pictures for each screen.
##   godot --path godot --position -4000,0 -s tests/screens.gd -- --out=C:/some/dir [phone fold ...]

const SCREENS := {
	"small_phone": Vector2i(360, 640), "long_phone": Vector2i(400, 940), "fold": Vector2i(700, 800),
	"tablet": Vector2i(720, 960), "tablet_flat": Vector2i(1100, 800), "laptop": Vector2i(1280, 720),
	"first_window": Vector2i(1060, 884), "very_wide": Vector2i(1680, 720), "least": Vector2i(360, 600),
}

const Row := preload("res://shared/row.gd")

var out := ""
var bad := 0


func _init() -> void:
	go()


func say(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FAIL  ", what)


func outside(node: Node, view: Rect2, found: Array) -> Array:
	if node is Control and node.is_visible_in_tree() and (node is Button or node is Label or node is PanelContainer):
		var box: Rect2 = node.get_global_rect()
		if box.position.x < view.position.x - 1.0 or box.end.x > view.end.x + 1.0:
			found.append("%s %s" % [node.accessibility_name if node is Button else node.text if node is Label else node.name, box])
	if node.get_script() == Row:
		return found  # its cards are meant to go on past the edge
	for child in node.get_children():
		outside(child, view, found)
	return found


func picture() -> Image:
	OS.low_processor_usage_mode = false  # or it waits for something to change
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func go() -> void:
	await process_frame
	load("res://shared/save.gd").path = "user://screens_test.cfg"
	var settings = load("res://shared/settings.gd")
	settings.path = "user://screens_settings.cfg"
	settings.load_once()
	settings.effects = false
	var names: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		else:
			names.append(arg)
	if names.is_empty():
		names = SCREENS.keys()
	var Night = load("res://shared/night.gd")
	for name: String in names:
		root.size = SCREENS[name]
		var main = load("res://main.tscn").instantiate()
		root.add_child(main)
		await process_frame
		await process_frame
		var view: Rect2 = root.get_visible_rect()
		var shots: Array[Image] = [await picture()]
		# The strip of tabs is meant to go on past the edge.
		main._menu._tab_scroll.hide()
		var stick := outside(main._menu, view, [])
		say(stick.is_empty(), "%s: home sticks out: %s" % [name, stick])
		main._menu._tab_scroll.show()
		main._menu.open_group("Classics", main._menu._play)
		shots.append(await picture())
		main._menu._tab_scroll.hide()
		stick = outside(main._menu._page, view, [])
		say(stick.is_empty(), "%s: group page sticks out: %s" % [name, stick])
		main._menu._tab_scroll.show()
		main._menu.go_back()
		main._menu._open_settings()
		shots.append(await picture())
		var tray: Rect2 = main._menu._settings._tray.get_global_rect()
		say(view.encloses(tray), "%s: settings %s in %s" % [name, tray, view])
		main._menu.close_settings()
		main.open_night()
		Night.begin(10, 5)
		Night.game = "not_me"
		main._night.show_step(main._night.Step.NEXT)
		shots.append(await picture())
		stick = outside(main._night, view, [])
		say(stick.is_empty(), "%s: party night sticks out: %s" % [name, stick])
		say(main._night._list.size.y <= view.size.y + 1.0, "%s: party night fits" % name)
		Night.played.assign(["a", "b", "c", "d", "e"])
		main._night.show_step(main._night.Step.END)
		say(main._night._list.size.y <= view.size.y + 1.0, "%s: its end fits, %d of %d" % [name, main._night._list.size.y, view.size.y])
		main._night.go_back()
		main.open_game("chess")
		await process_frame
		view = root.get_visible_rect()
		shots.append(await picture())
		main._game.hud.pause()
		shots.append(await picture())
		tray = main._game.hud._panel._tray.get_global_rect()
		say(view.encloses(tray), "%s: pause %s in %s" % [name, tray, view])
		main.close_game()
		main.free()
		if out != "":
			_strip(shots, name)
		print("seen  %s %s" % [name, SCREENS[name]])
	for file in ["user://screens_test.cfg", "user://screens_settings.cfg"]:
		DirAccess.remove_absolute(file)
	print("SCREENS OK" if bad == 0 else "%d PROBLEMS" % bad)
	quit(mini(bad, 1))


func _strip(shots: Array[Image], name: String) -> void:
	var one := shots[0].get_size()
	var strip := Image.create_empty((one.x + 8) * shots.size(), one.y, false, Image.FORMAT_RGB8)
	strip.fill(Color(0, 0, 1))
	for i in shots.size():
		shots[i].convert(Image.FORMAT_RGB8)
		strip.blit_rect(shots[i], Rect2i(Vector2i.ZERO, one), Vector2i(i * (one.x + 8), 0))
	strip.save_png("%s/screen_%s.png" % [out, name])
