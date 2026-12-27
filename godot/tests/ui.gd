extends SceneTree
## Checks the home screen and pop-ups in the running app: buttons big enough to
## hit and named for screen readers, focus kept inside pop-ups, and what Escape
## or Android back does. Needs a window; --out= also saves pictures.
##   godot --path godot -s tests/ui.gd -- --out=C:/some/dir
## In two parts for a slow computer: --only=home, --only=night

var out := ""
var only := ""
var bad := 0


func _init() -> void:
	go()


func say(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	bad += int(not ok)


func shot(name: String) -> void:
	await create_timer(0.5).timeout
	if out == "":
		return
	OS.low_processor_usage_mode = false  # or it waits for something to change
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/ui_" + name + ".png")


func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await process_frame


func small(node: Node, found: Array) -> Array:
	if node is Button and node.is_visible_in_tree():
		if node.size.y < 95.0 or node.size.x < 95.0:
			found.append("%s %s" % [node.accessibility_name if node.text == "" else node.text, node.size])
		if node.text == "" and node.accessibility_name == "":
			found.append("no name")
	for child in node.get_children():
		small(child, found)
	return found


func press(main: Node, text: String) -> void:
	for button: Button in main._night.find_children("*", "Button", true, false):
		if button.text == text and not button.is_queued_for_deletion():
			button.pressed.emit()
			await process_frame
			return
	say(false, "a button that says %s" % text)


## A whole party night of three games, the last one after coming back to it.
func night(main: Node) -> void:
	var Night: GDScript = load("res://shared/night.gd")
	root.size = Vector2i(405, 720)
	main._menu._party.pressed.emit()
	await process_frame
	say(main._night != null and not main._menu.visible, "the band leads to a party night")
	await shot("night_start")
	for i in 6:
		main._night.change(1)
	await shot("night_ten")
	say(main._night._list.size.y <= main._night._scroll.size.y + 1.0, "ten people fit without scrolling, %d of %d" % [main._night._list.size.y, main._night._scroll.size.y])
	say(small(main._night, []).is_empty(), "party night buttons %s" % [small(main._night, [])])
	for i in 6:
		main._night.change(-1)
	await press(main, "3")
	await press(main, "Start the night")
	say(Night.people == 4 and Night.rounds == 3 and Night.game != "", "four people, three games")
	await shot("night_next")
	say(main._night._list.size.y <= main._night._scroll.size.y + 1.0, "the next game fits, %d of %d" % [main._night._list.size.y, main._night._scroll.size.y])
	var first: String = Night.game
	await press(main, "Another game")
	say(Night.game != first, "another game is another game")
	Night.game = "not_me"
	await press(main, "Play")
	say(main._game != null and Night.on and main._game.seats.human.count(true) == 4, "the game knows who plays")
	main._game.hud.pause()
	await shot("night_pause")
	main._game.hud._panel_wait = 0.0
	main._game.hud._choose(main._game.hud.back.emit)
	await process_frame
	say(main._game == null and Night.played.is_empty() and main._night.step == main._night.Step.NEXT, "a game left early does not count")
	for round in 3:
		Night.game = ["not_me", "one_line_each", "you_cut"][round]
		await press(main, "Play")
		main._game.hud.won([2] if round != 1 else [0, 2])
		main._game.hud.finish_match("Triangle wins", "9 points")
		await create_timer(1.6).timeout
		if round == 0:
			await shot("night_over")
		await key(KEY_ESCAPE)
		await process_frame
		say(main._night.step == main._night.Step.WHO_WON and 2 in main._night.picked, "asks who won, with the winner marked")
		if round == 0:
			main._night.mark(1)
			await shot("night_who")
			say(small(main._night, []).is_empty(), "winner buttons %s" % [small(main._night, [])])
			main._night.mark(1)
		await press(main, "Count it")
		if round == 0:
			main._night.go_back()
			await process_frame
			say(main._night == null and main._menu.visible and main._menu._party_line.text == "1 of 3 games played", "the night waits at home: %s" % main._menu._party_line.text)
			main._menu._scroll.scroll_vertical = 0
			await shot("night_home")
			Night.going = false
			Night.restore()
			main._menu._party.pressed.emit()
			await process_frame
	say(main._night.step == main._night.Step.END and Night.wins == [1, 0, 3, 0], "the end, won %s" % [Night.wins])
	say(Night.headline() == "Triangle wins the night", Night.headline())
	await shot("night_end")
	root.size = Vector2i(1280, 720)
	await shot("night_wide")
	root.size = Vector2i(405, 720)
	await key(KEY_ESCAPE)
	await process_frame
	say(main._night == null and not Night.going and not Night.on, "home again, and the night is over")
	main.open_game("not_me")
	say(main._game.seats.human.count(true) == 1, "a game from home is as before")
	main.close_game()


func go() -> void:
	await process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
		else:
			out = arg.trim_prefix("--out=")
	load("res://shared/save.gd").path = "user://ui_test.cfg"
	load("res://shared/save.gd").submit("two_step", 31)
	var settings = load("res://shared/settings.gd")
	settings.path = "user://ui_settings.cfg"
	settings.load_once()
	settings.last_game = "two_step"
	settings.favourites = []
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	OS.low_processor_usage_mode = false
	root.size = Vector2i(405, 900)
	await create_timer(0.8).timeout
	if only != "night":
		await home(main, settings)
	if only != "home":
		await night(main)
	DirAccess.remove_absolute("user://ui_settings.cfg")
	DirAccess.remove_absolute("user://ui_test.cfg")
	print("UI OK" if bad == 0 else "%d PROBLEMS" % bad)
	quit(mini(bad, 1))


func home(main: Node, settings: GDScript) -> void:
	await shot("home")
	say(not main._menu._tabs["Favourites"].visible, "no Favourites tab before there is one")
	main._menu._scroll.scroll_vertical = 900
	await shot("rows")
	var more: Button = main._menu._parts["Cards"].more
	more.pressed.emit()
	await shot("group")
	var all: int = main._menu._games("Cards").size()
	say(main._menu._page.visible and main._menu._page_grid.get_child_count() == all, "All opens a page with all %d" % all)
	say(small(main._menu, []).is_empty(), "group page buttons %s" % [small(main._menu, [])])
	main._menu._tabs["Think"].pressed.emit()
	await process_frame
	say(main._menu._now == "Think" and main._menu._page_name.text == "Think", "a tab changes the page")
	main.open_game("two_step")
	await process_frame
	main.close_game()
	say(main._menu._now == "Think" and main._menu._page.visible, "a game leads back to the page")
	await key(KEY_ESCAPE)
	await create_timer(0.4).timeout
	say(main._menu._now == "" and not main._menu._page.visible and main._menu._scroll.visible, "Escape closes the page")
	say(root.gui_get_focus_owner() == more, "focus goes back to All")
	say(main._menu._scroll.scroll_vertical > 0, "home stays where it was")
	main._menu._scroll.scroll_vertical = 0
	say(small(main._menu, []).is_empty(), "home buttons big enough and named %s" % [small(main._menu, [])])
	main._menu._open_settings()
	await shot("settings")
	say(small(main._menu._settings, []).is_empty(), "settings buttons %s" % [small(main._menu._settings, [])])
	for i in 12:
		await key(KEY_TAB)
		await process_frame
	say(main._menu._settings.is_ancestor_of(root.gui_get_focus_owner()), "Tab stays inside settings")
	await key(KEY_ESCAPE)
	say(main._menu._settings == null, "Escape closes settings")
	say(root.gui_get_focus_owner() == main._menu._options, "focus goes back to Settings")
	main._menu._open_picker(main._menu._play)
	await shot("pick")
	say(small(main._menu._settings, []).is_empty(), "Pick for me buttons %s" % [small(main._menu._settings, [])])
	say(main._menu._picks.get_child_count() == 3, "three games to pick from")
	await key(KEY_ESCAPE)
	say(main._menu._settings == null, "Escape closes Pick for me")
	root.size = Vector2i(1280, 720)
	await shot("wide")
	main._menu.open_group("Steer", main._menu._play)
	await shot("group_wide")
	main._menu.go_back()
	await create_timer(0.4).timeout
	root.size = Vector2i(405, 720)
	main.open_game("two_step")
	OS.low_processor_usage_mode = false
	await shot("game")
	say(small(main._game, []).is_empty(), "pause button %s" % [small(main._game, [])])
	await key(KEY_ESCAPE)
	say(main._game.hud.is_open() and paused, "Escape pauses")
	await shot("pause")
	say(small(main._game.hud._panel, []).is_empty(), "pause pop-up %s" % [small(main._game.hud._panel, [])])
	var heart: Button = main._game.hud._panel.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.accessibility_name == "Add to favourites")[0]
	heart.pressed.emit()
	say("two_step" in settings.favourites, "the heart keeps a favourite")
	await shot("heart")
	await key(KEY_ESCAPE)
	say(not main._game.hud.is_open() and not paused, "Escape again goes on playing")
	main._game.hud.finish(24)
	await create_timer(1.2).timeout
	await key(KEY_ESCAPE)
	await process_frame
	say(main._game == null, "Escape after the end leads to the menu")
	say(main._menu._parts["Favourites"].tray.visible and main._menu._bests["Favourites"].has("two_step"), "the favourite has its place at home")
	await shot("liked")
