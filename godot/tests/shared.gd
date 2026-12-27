extends RefCounted
## Checks for the shared code.

const Tilt := preload("res://shared/tilt.gd")
const Ui := preload("res://shared/ui.gd")
const Sfx := preload("res://shared/sfx.gd")
const Save := preload("res://shared/save.gd")
const Desk := preload("res://shared/desk.gd")
const Night := preload("res://shared/night.gd")
const Registry := preload("res://games/registry.gd")


func run(t: RefCounted) -> void:
	_tilt(t)
	_lost_touch(t)
	_line_ends(t)
	_pick(t)
	_night(t)
	_desk(t)
	t.check(Save.best("x") == 0, "no score yet")
	t.check(Save.submit("x", 5) == 5, "first score is kept")
	t.check(Save.submit("x", 3) == 5, "a lower score does not replace it")
	t.check(Save.best("x") == 5, "best is read back")
	t.check(Sfx.nearest_note(1.0) == 0, "no pitch change keeps the base note")
	t.check(Sfx.nearest_note(1.06) in Sfx.SCALE, "a small rise stays on the scale")
	t.check(Sfx.nearest_note(2.0) == 12, "double pitch is an octave")
	t.check(Ui.sentence("TAP TO SWAP") == "Tap to swap", "capitals are softened")
	t.check(Ui.sentence("3.7 SECONDS") == "3.7 seconds", "numbers are kept")
	t.check(Ui.sentence("CHAIN x3") == "Chain x3", "mostly capitals are softened")
	t.check(Ui.name_case("HOLE 1 OF 9") == "Hole 1 of 9", "small words stay small")
	t.check(Ui.name_case("BLOCK DROP") == "Block Drop", "names keep their capitals")
	var seen := {}
	for entry in Registry.LIST:
		t.check(not seen.has(entry[0]), "%s is listed once" % entry[0])
		seen[entry[0]] = true
		if entry[0] in Registry.LIVE:
			t.check(entry[2] in Registry.CALM, "%s needs its place in LIVE" % entry[0])
		t.check(Registry.GROUPS.has(entry[2]), "%s has a known category" % entry[0])
		t.check(entry[1].length() <= 12, "%s fits its card" % entry[1])
		t.check(ResourceLoader.exists(Registry.script_path(entry[0])), "%s has a script" % entry[0])


func _desk(t: RefCounted) -> void:
	for free: Rect2i in [Rect2i(0, 0, 3200, 1904), Rect2i(0, 0, 1920, 1040), Rect2i(0, 0, 1366, 728), Rect2i(0, 25, 1440, 815),
			Rect2i(0, 0, 3440, 1400), Rect2i(-1080, 0, 1080, 1880)]:
		var place := Desk.first_place(free)
		t.check(free.encloses(place) and place.position.y - free.position.y >= 32, "the window fits a screen of %s: %s" % [free.size, place])
		t.check(place.size.y > free.size.y * 0.8, "and is no toy on %s" % free.size)
		var small := Desk.least(free.size, 192)
		t.check(small.x <= place.size.x and small.y <= place.size.y, "the least size is less than that")
		t.check(Desk.can_use(place, [free]), "the same place again")
		t.check(not Desk.can_use(Rect2i(place.position + Vector2i(9000, 0), place.size), [free]), "not on a screen that is gone")
	t.check(not Desk.can_use(Rect2i(), [Rect2i(0, 0, 1920, 1040)]), "nothing kept yet")


func _night(t: RefCounted) -> void:
	for people in range(Night.FEWEST, Night.MOST + 1):
		var games := Registry.night_games(people)
		t.check(games.size() >= Night.LENGTHS[-1] * 2, "%d people have games for a long night: %d" % [people, games.size()])
		var used: Array = []
		var last := ""
		for number in games.size():
			var id := Registry.night_pick(people, used, last)
			t.check(id not in used, "no game twice in a night")
			used.append(id)
			last = id
		t.check(Registry.night_pick(people, used, last) != last, "goes on when all were played")
	Night.begin(3, 3)
	Night.rank([4, 9, 9, 12])
	t.check(Night.winners == [1, 2], "the best people win, not the computer")
	Night.rank([4, 9, 9, 1], true)
	t.check(Night.winners == [0], "or those with the fewest")
	Night.won([3])
	t.check(Night.winners.is_empty(), "a computer wins nothing")
	Night.game = "not_me"
	Night.count([1, 2])
	Night.game = "ludo"
	Night.store()
	Night.begin(5, 7)
	Night.restore()
	t.check(Night.wins == [0, 1, 1] and Night.people == 3 and Night.rounds == 3, "a night is kept")
	t.check(Night.game == "ludo" and Night.played == ["not_me"] and not Night.over(), "with its games")
	t.check(Night.headline() == "Square and Triangle share the night", "equals share it")
	Night.going = false
	Night.store()
	Night.restore()
	t.check(not Night.going, "until it is over")


## A 5 degree lean must read as 5 degrees however the phone is held.
func _tilt(t: RefCounted) -> void:
	var small := deg_to_rad(5)
	for degrees in [0, 45, 75, 90, 135, 180]:
		var pitch := deg_to_rad(degrees)
		var rest := Vector3(0, -sin(pitch), -cos(pitch))
		var side := rest * cos(small) + Vector3.RIGHT * sin(small)
		var forward := Vector3(0, -sin(pitch + small), -cos(pitch + small))
		t.check(Tilt.lean(rest, side).is_equal_approx(Vector2(small, 0)), "right lean at %d" % degrees)
		t.check(Tilt.lean(rest, forward).is_equal_approx(Vector2(0, small)), "down lean at %d" % degrees)
	for x in [-1.0, 1.0]:
		var rest := Vector3(x, 0, 0)
		var down := Vector3(x * cos(small), -sin(small), 0)
		var right := Vector3(x * cos(small), 0, x * sin(small))
		t.check(Tilt.lean(rest, down).is_equal_approx(Vector2(0, small)), "down lean on side %d" % x)
		t.check(Tilt.lean(rest, right).is_equal_approx(Vector2(small, 0)), "right lean on side %d" % x)
	t.check(Tilt.lean(Vector3.DOWN, Vector3.DOWN) == Vector2.ZERO, "no lean at rest")


## A phone can lose the end of a touch and use the same finger number again.
func _lost_touch(t: RefCounted) -> void:
	var game: Node = t.open("tongue_out")
	var seats: Node = game.seats
	seats.human.assign([true, true, true, true])
	seats.start()
	var box: Rect2 = game.hud.area()
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = true
	touch.position = box.position + box.size * Vector2(0.1, 0.9)
	seats._unhandled_input(touch)
	t.check(seats.held == ([true, false, false, false] as Array[bool]), "a touch holds its corner")
	touch.position = box.position + box.size * Vector2(0.9, 0.1)
	seats._unhandled_input(touch)
	t.check(seats.held == ([false, false, true, false] as Array[bool]), "the corner of a lost touch is let go, %s" % [seats.held])
	touch.pressed = false
	seats._unhandled_input(touch)
	t.check(not seats.held.has(true), "a finger lifted lets go")
	game.free()


## Git on Windows may end lines with "\r\n": games must read their lists either way.
func _line_ends(t: RefCounted) -> void:
	for entry in Registry.LIST:
		var folder := "res://games/%s/" % entry[0]
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd") and not file in ["test.gd", "generate.gd"]:
				for line in FileAccess.get_file_as_string(folder + file).split("\n"):
					if line.contains(".txt\").split("):
						t.check(false, "%s%s cleans line ends before it splits" % [folder, file])


## "Pick for me" always finds three games that fit, whatever is asked.
func _pick(t: RefCounted) -> void:
	for id: String in Registry.MEDIUM + Registry.LONG:
		t.check(id in Registry.ids(), "%s has a length and is listed" % id)
	for people in range(1, 6):
		for long in [-1, 0, 1, 2]:
			var games := Registry.pick(people, long, {})
			t.check(games.size() == 3, "three games for %d, length %d" % [people, long])
			for item in games:
				var fits: Array = Registry.players(item)
				t.check(fits[0] <= people and people <= fits[1], "%s fits %d people" % [item[0], people])
			var right := Registry.LIST.filter(func(item: Array) -> bool:
				var fits := Registry.players(item)
				return fits[0] <= people and people <= fits[1] and Registry.length(item) == long).size()
			if long >= 0:
				var close := games.filter(func(item: Array) -> bool: return Registry.length(item) == long).size()
				t.check(close == mini(3, right), "the length asked for comes first, %d people, length %d" % [people, long])
	var known := {}
	for id in Registry.ids():
		known[id] = 1
	known.erase("fold_flat")
	t.check(Registry.pick(1, 0, known)[0][0] == "fold_flat", "a game not played yet comes first")
