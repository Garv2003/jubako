extends SceneTree
## Keeps every game in the middle, opens it again and plays both copies on with
## the same bot. Both must stay the same to the last number.
##   godot --headless --path godot -s tests/resume.gd -- [ids] [--part=1/4] [--why]

const Kit := preload("res://tests/kit.gd")
const Registry := preload("res://games/registry.gd")
const Resume := preload("res://shared/resume.gd")
const Hud := preload("res://shared/hud.gd")
const Going := preload("res://shared/going.gd")
const Save := preload("res://shared/save.gd")

const ON := 240  # frames both copies play on
## Depends on the clock, or on how long the computer could think.
const CLOCK := ["slowest", "mind"]
const MS := 700  # longest a bot may play before


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.size = Vector2i(720, 1280)
	await process_frame
	Save.path = "user://resume_%d.cfg" % OS.get_process_id()
	var ids: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			var part := arg.trim_prefix("--part=").split("/")
			for i in Registry.ids().size():
				if i % int(part[1]) == int(part[0]) - 1:
					ids.append(Registry.ids()[i])
		elif not arg.begins_with("--"):
			ids.append(arg)
	if ids.is_empty():
		ids = Registry.ids()
	var t := Kit.new()
	t.tree = self
	var bad := _files(t)
	for id in ids:
		var wrong := _race(id) if id in Registry.RACE else ""
		for again in [false, true]:
			if wrong == "":
				wrong = _check(t, id, again)
				if wrong != "" and again:
					wrong = "after another go: " + wrong
		if wrong != "":
			bad += 1
		print("%s %s %s" % ["FAIL" if wrong else "ok  ", id, wrong])
		await process_frame
	Save.wipe()
	print("RESUME %s, %d games, %d wrong" % ["OK" if bad == 0 else "FAILED", ids.size(), bad])
	quit(1 if bad else 0)


## Files that are damaged, from another version, or cut off.
func _files(t: Kit) -> int:
	var bad := 0
	Going.on = true
	var path := Going.folder() + "stack.sav"
	for harm in ["none", "byte", "short", "version", "other"]:
		var game: Node = t.open("stack", 5)
		Going.keep(game)
		game.free()
		var bytes := FileAccess.get_file_as_bytes(path)
		if harm == "byte":
			bytes[bytes.size() / 2] ^= 1
		if harm == "short":
			bytes.resize(bytes.size() / 2)
		if harm == "version":
			ProjectSettings.set_setting("application/config/version", "other")
		if harm in ["byte", "short"]:
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_buffer(bytes)
			file.close()
		if harm == "other":
			DirAccess.rename_absolute(path, Going.folder() + "chess.sav")
		var back := Going.pull("chess" if harm == "other" else "stack")
		if back.is_empty() == (harm == "none") or Going.has("stack") or Going.has("chess"):
			bad += 1
			print("FAIL a kept file, harm: %s" % harm)
	DirAccess.remove_absolute(Going.folder())
	Going.on = false
	# Scores live through a broken file.
	Save.submit("stack", 7)
	Save.submit("stack", 9)
	var scores := FileAccess.open(Save.path, FileAccess.WRITE)
	scores.store_string("[best\nstack=")
	scores.close()
	if Save.best("stack") != 7 or Save.submit("chess", 2) != 2 or Save.best("stack") != 7:
		bad += 1
		print("FAIL scores are lost with a broken file")
	return bad


## The start of a game from a phone that is further, on one that never played it.
func _race(id: String) -> String:
	Save.wipe()
	Save.submit(id, 7)
	var one: Node = load(Registry.script_path(id)).new()
	root.add_child(one)
	var kept: Dictionary = bytes_to_var(var_to_bytes(Resume.take(one)))
	Save.wipe()
	Save.pretend = {id: 7}
	Hud.start_random = kept.deal.get("random", [])
	var two: Node = load(Registry.script_path(id)).new()
	root.add_child(two)
	var wrong := Resume.put(two, kept)
	Save.pretend = {}
	if wrong == "":
		wrong = _differ(one, two)
	one.free()
	two.free()
	return "" if wrong == "" else "from another phone: " + wrong


func _check(t: Kit, id: String, again: bool) -> String:
	Save.wipe()
	var one: Node = t.open(id, 5)
	var bot: RefCounted = load(Registry.test_path(id)).new()
	if again:
		_play(one, bot, 60)
		one.hud._close_panel(true)
		one.hud._remember("retry")
		one.hud.retry.emit()
	_play(one, bot, 400)
	if one.hud.is_open():  # over before it could be kept: try a shorter go
		one.hud._close_panel(true)
		one.hud._remember("retry")
		one.hud.retry.emit()
		_play(one, bot, 40)
	if one.hud.is_open():
		one.free()
		return "always over at once"
	if "pass_round" in one:  # no finger stays on the glass
		one.pass_round.hold(false)
	var kept := Resume.take(one)
	if kept.why != "":
		one.free()
		return kept.why
	var bytes := var_to_bytes(kept)
	var back: Dictionary = bytes_to_var(bytes)
	Hud.start_random = back.deal.get("random", [])
	var two: Node = load(Registry.script_path(id)).new()
	root.add_child(two)
	two.set_process(false)
	var wrong := Resume.put(two, back)
	if wrong == "":
		wrong = _differ(one, two)
	if wrong == "":
		var other: RefCounted = load(Registry.test_path(id)).new()
		var same: RefCounted = load(Registry.test_path(id)).new()
		# The bots start afresh in both, so only the games can differ.
		for pair: Array in [[one, same], [two, other]]:
			seed(7)
			_same_dice(pair[1])
			if "bot" in pair[1]:
				_same_dice(pair[1].bot)
			_play(pair[0], pair[1], ON, 99999)
		if not "mind" in one:
			wrong = _differ(one, two)
		if wrong != "":
			wrong = "later " + wrong
	one.free()
	two.free()
	return wrong


func _same_dice(bot: RefCounted) -> void:
	for about in bot.get_property_list():
		if bot.get(about.name) is RandomNumberGenerator:
			bot.get(about.name).seed = 7


func _play(game: Node, bot: RefCounted, frames: int, most := MS) -> void:
	var began := Time.get_ticks_msec()
	for i in frames:
		if game.hud.is_open() or Time.get_ticks_msec() - began > most:
			return
		bot.step(game)


## Without how things look, which games set anew in every frame. tests/carry_on.gd
## compares that in pictures.
func _bare(what: Variant) -> Variant:
	if what is Array:
		return what.map(_bare)
	if not what is Dictionary:
		return what
	if what.has("k"):
		return {"k": what.k}
	var found := {}
	for key: Variant in what:
		if not key is String or key != "l":
			found[key] = _bare(what[key])
	return found


func _differ(one: Node, two: Node) -> String:
	var a := Resume.take(one)
	var b := Resume.take(two)
	for name: String in a.vars:
		if name in CLOCK or name == "_moving" and a.id in ["shove", "see_three"]:  # only asks to be drawn again
			continue
		var x := var_to_str(_bare(a.vars[name]))
		var y := var_to_str(_bare(b.vars.get(name)))
		if x != y:
			if "--why" in OS.get_cmdline_user_args():
				for i in mini(x.length(), y.length()):
					if x[i] != y[i]:
						print("   %s\n   %s" % [x.substr(maxi(0, i - 90), 140).replace("\n", " "), y.substr(maxi(0, i - 90), 140).replace("\n", " ")])
						break
			return "%s is different" % name
	return ""
