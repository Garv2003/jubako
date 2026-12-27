extends SceneTree
## Every game of a party night, opened as the night opens it: it must start with
## the right people, offer only to go on, and say who won. Games are played by
## their bots for a while; which ones came to an end is printed.
##   godot --headless --path godot -s tests/night.gd -- --people=4 --part=1/2 [ids]

const Kit := preload("res://tests/kit.gd")
const Registry := preload("res://games/registry.gd")
const Night := preload("res://shared/night.gd")
const Save := preload("res://shared/save.gd")
const PassBot := preload("res://tests/pass_bot.gd")

const LONGEST := 3500  # milliseconds for one game
var bad := 0


func _init() -> void:
	go()


func say(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FAIL  ", what)


func go() -> void:
	await process_frame
	Save.path = "user://night_%d.cfg" % OS.get_process_id()
	var people := 4
	var part := PackedStringArray(["1", "1"])
	var only: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--people="):
			people = int(arg.trim_prefix("--people="))
		elif arg.begins_with("--part="):
			part = arg.trim_prefix("--part=").split("/")
		else:
			only.append(arg)
	var t := Kit.new()
	t.tree = self
	var over: Array[String] = []
	var open: Array[String] = []
	var games := Registry.night_games(people)
	for i in games.size():
		if i % int(part[1]) != int(part[0]) - 1 or not only.is_empty() and games[i][0] not in only:
			continue
		var id: String = games[i][0]
		Night.begin(people, 5)
		Night.game = id
		Night.enter()
		var game := t.open(id, 5)
		_look(game, id, people)
		_play(game, id, people)
		if game.hud.is_open():
			over.append("%s %s" % [id, Night.winners.map(func(who: int) -> int: return who + 1)])
			say(Night.ended, "%s: the end is seen" % id)
			# Only on a race track can a computer be the only winner.
			say(not Night.winners.is_empty() or id == "snakes_ladders", "%s: says who won" % id)
			var words: Array = game.hud._panel.find_children("*", "Button", true, false).map(func(one: Button) -> String: return one.text).filter(func(one: String) -> bool: return one != "")
			say(words == ["Go on"], "%s: only one way on, %s" % [id, words])
		else:
			open.append(id)
			game.hud.pause()
			say(not Night.ended, "%s: a pause is no end" % id)
			game.hud._close_panel(true)
		game.free()
		await process_frame
	Night.on = false
	DirAccess.remove_absolute(Save.path)
	print("%d people. Ended: %s" % [people, ", ".join(over)])
	print("Not played to the end: %s" % ", ".join(open))
	print("NIGHT OK" if bad == 0 else "%d PROBLEMS" % bad)
	quit(mini(bad, 1))


func _look(game: Node, id: String, people: int) -> void:
	if "pass_round" in game:
		say(game.pass_round.people == people and game.pass_round.choices.size() == 1, "%s: %d people pass it round" % [id, people])
	elif "seats" in game:
		if game.seats is Control:
			say(game.seats.human.count(true) == people, "%s: %d corners taken" % [id, people])
			game.seats._press(3)
			say(game.seats.human.count(true) == people, "%s: nobody leaves by a tap" % id)
	if "people" in game and game.people is Control:
		say(game.people.people == people and game.people.choices.size() == 1, "%s: %d people at the table" % [id, people])
	if "duel" in game:
		say(game.duel.two and not game.duel._switch.visible, "%s: two people" % id)
	if "duo" in game:
		say(game.duo and not game._choices[0].visible, "%s: two people at the board" % id)
	if id == "bingo":
		say(game.here == people, "bingo: %d tickets" % people)


func _play(game: Node, id: String, people: int) -> void:
	var bot: RefCounted = load(Registry.test_path(id)).new()
	if not bot.has_method("step"):
		return
	if "pass_round" in game and "bot" in bot:
		if bot.bot == null:
			bot.bot = PassBot.new()
		bot.bot.people = people
	if "many" in bot and bot.many is int:
		bot.many = people
	var began := Time.get_ticks_msec()
	while not game.hud.is_open() and Time.get_ticks_msec() - began < LONGEST:
		bot.step(game)
