extends SceneTree
## Plays together with two copies of the app on this computer. Run it without
## words: it starts the guest by itself.
##   godot --headless --path godot -s tests/together.gd [-- --out=<folder> ids]
## With --out and a window, pictures of the screens are saved.

const Kit := preload("res://tests/kit.gd")
const Room := preload("res://shared/room.gd")
const Save := preload("res://shared/save.gd")
const Settings := preload("res://shared/settings.gd")
const Resume := preload("res://shared/resume.gd")
const Countdown := preload("res://shared/countdown.gd")
const Registry := preload("res://games/registry.gd")

const TEST_PORT := 24700

var bad := 0
var main: Node
var guest := false
var out := ""
var ids: Array[String] = []


func _init() -> void:
	_run()


func say(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
	if not ok or not guest:
		print("%s %s%s" % ["ok   " if ok else "FAIL ", "guest: " if guest else "", what])


## Waits for something to become true, at most this many seconds.
func until(what: Callable, seconds := 8.0) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await process_frame
	return false


func _snap(name: String) -> void:
	if out != "":
		for i in 4:
			await process_frame
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png(out.path_join("%s%s.png" % ["guest_" if guest else "", name]))


func _run() -> void:
	await process_frame
	root.size = Vector2i(450, 900)
	var me := OS.get_process_id()
	Save.path = "user://together_%d.cfg" % me
	Settings.path = "user://together_settings_%d.cfg" % me
	load("res://shared/sheet.gd").hurry = true
	load("res://shared/ghost.gd").wanted = false
	for word in OS.get_cmdline_user_args():
		if word == "--guest":
			guest = true
		elif word.begins_with("--out="):
			out = word.trim_prefix("--out=")
		else:
			ids.append(word)
	if ids.is_empty():
		ids.assign(["stack", "ski_line", "maze", "one_more_room", "knife_edge", "word_search"])
	Room.only_here = true
	main = load("res://main.gd").new()
	root.add_child(main)
	await create_timer(3.0).timeout
	Settings.effects = false
	Countdown.hurry = true
	main.open_together()
	main._together.room.port = TEST_PORT
	if guest:
		await _guest()
	else:
		await _host()
	Save.wipe()
	DirAccess.remove_absolute(Settings.path)
	if not guest:
		print("TOGETHER OK" if bad == 0 else "TOGETHER FAILED %d" % bad)
	quit(mini(bad, 1))


func _host() -> void:
	_codes()
	_rubbish()
	var page: Node = main._together
	var room: Node = page.room
	await _snap("start")
	page.open_room()
	say(room.hosting and room.people.size() == 1, "a room is open")
	await _snap("room_alone")
	var words := ["--path", ProjectSettings.globalize_path("res://"), "-s", "tests/together.gd", "--", "--guest"]
	if out == "":
		words.push_front("--headless")
	else:
		words = ["--position", "-4000,0"] + words + ["--out=" + out]
	var pid := OS.create_process(OS.get_executable_path(), PackedStringArray(words + ids))
	say(await until(func() -> bool: return room.people.size() == 2, 25.0), "the guest has found the room")
	await _snap("room")
	for id in ids:
		page.pick(id)
		if id == ids[0]:
			await _snap("next")
		page.play()
		say(main._game != null and Room.racing and room.playing, "%s: begins" % id)
		if main._game == null:
			break
		say(not paused, "%s: moves after the countdown" % id)
		var sent := hash(var_to_str(Resume.take(main._game).get("vars")))
		root.set_meta("sent", sent)
		_play(id)
		if main._game.hud.is_open():
			var buttons: Array = main._game.hud._panel.find_children("*", "Button", true, false).map(func(one: Button) -> String: return one.text).filter(func(one: String) -> bool: return one != "")
			say(buttons == ["Go on"], "%s: one way on, %s" % [id, buttons])
		main.close_game()
		if id == ids[0]:
			await _snap("waiting")
		say(await until(func() -> bool: return not room.playing, 20.0), "%s: the round ends" % id)
		say(room.people.values().all(func(one: Dictionary) -> bool: return one.state == "done"), "%s: both are done" % id)
		print("      ", room.people.values().map(func(one: Dictionary) -> Array: return one.points), " won by ", room.winners)
		if id == ids[0]:
			await _snap("result")
		await create_timer(0.4).timeout
	say(room.people.values().any(func(one: Dictionary) -> bool: return one.wins > 0), "wins are counted")
	# The guest loses the line by itself, and comes back to its seat.
	say(await until(func() -> bool: return room.people.values().any(func(one: Dictionary) -> bool: return one.state == "gone"), 10.0), "a lost phone is seen")
	say(await until(func() -> bool: return room.people.size() == 2 and room.people.values().all(func(one: Dictionary) -> bool: return one.state != "gone"), 12.0), "and has its seat again")
	page.go_back()
	say(not room.hosting and page.step == page.Step.START, "the room is closed")
	say(await until(func() -> bool: return not OS.is_process_running(pid), 12.0), "the guest goes home")
	say(OS.get_process_exit_code(pid) == 0, "and had no trouble")
	page.go_back()
	await process_frame
	say(main._together == null and main._menu.visible, "home again")
	if OS.is_process_running(pid):
		OS.kill(pid)


func _guest() -> void:
	var page: Node = main._together
	var room: Node = page.room
	page.look()
	say(await until(func() -> bool: return not room.rooms.is_empty()), "sees the room")
	await _snap("look")
	page._typed = ""
	for address: String in room.rooms:
		page.enter(address, room.rooms[address].port)
	say(await until(func() -> bool: return page.step == page.Step.ROOM), "is in")
	for id in ids:
		say(await until(func() -> bool: return main._game != null, 30.0), "%s opens" % id)
		if main._game == null:
			break
		say(main._game.hud.id == id, "%s is the right game" % id)
		await _snap("game_" + id)
		for i in 20:
			await process_frame
		if not main._game.hud.is_open():
			_play(id)
		main.close_game()
		say(await until(func() -> bool: return not room.playing, 20.0), "%s: the round ends" % id)
		if id == ids[0]:
			await _snap("result")
	await create_timer(1.0).timeout
	room._peer.close()
	room._peer = null
	room._lost_for = 0.1
	say(await until(func() -> bool: return room._lost_for == 0.0), "is back after a lost line")
	say(await until(func() -> bool: return page.step == page.Step.START, 25.0), "hears that the room is closed")
	await _snap("closed")


func _play(id: String) -> void:
	var bot: RefCounted = load(Registry.test_path(id)).new()
	main._game.set_process(false)
	var began := Time.get_ticks_msec()
	while not main._game.hud.is_open() and Time.get_ticks_msec() - began < 1500:
		bot.step(main._game)


func _codes() -> void:
	say(Room.places("192.168.1.20") == ["192.168.1.20"], "a whole address is a code")
	say(Room.places("20") == ["127.0.0.20"], "its last number too")
	for wrong in ["", "0", "255", "8.8.8.", "...", "300.1.1.1"]:
		say(Room.places(wrong).is_empty(), "'%s' is no code" % wrong)
	say(Room.near("10.20.3.4") and Room.near("172.20.10.2") and Room.near("192.168.43.1"), "hotspots are near")
	say(not Room.near("8.8.8.8") and not Room.near("172.33.0.1") and not Room.near("192.0.0.2") and not Room.near("fe80::1"), "the internet is not")


## What a stranger may send.
func _rubbish() -> void:
	var room: Node = Room.new()
	root.add_child(room)
	for what in [["room"], ["room", 1, 2, 3, 4, 5, 6], ["room", {"a": 1}, "", 0, false, [], 1], ["room", {1: {"mark": 99}}, "", 0, false, [], 1],
			["go"], ["go", "nothing", 1, PackedByteArray()], ["go", "chess", 1, PackedByteArray()],
			["no", "what", ""], ["hi", 1, 2], ["end"], ["live", "x"], ["%s", 1]]:
		room._told(what)
		room._heard(5, what)
	say(room.people.is_empty() and room.me == 0, "rubbish changes nothing")
	room.free()
	# A start that calls functions of the engine, or makes things outside the games.
	var bad_call := Resume.Writer.new()
	bad_call._made[0] = self
	say(not (bad_call.value({"m": {"r": 0}, "f": "quit", "b": {"a": 1, "v": []}}, null, "x") as Callable).is_valid(), "no function of the engine can be called")
	say(load("res://shared/class_names.gd").script_of("res://main.gd") == null and load("res://shared/class_names.gd").script_of("res://games/../main.gd") == null, "only games are made")
