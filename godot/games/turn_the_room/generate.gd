extends SceneTree
## Makes rooms.txt, one room and its shortest way per line. From godot/:
##   godot --headless --path . -s games/turn_the_room/generate.gd -- --seconds=80
## Run it again to go on improving the rooms already there.

const Logic := preload("res://games/turn_the_room/logic.gd")
const FILE := "res://games/turn_the_room/rooms.txt"
const LEVELS := 80
const THREADS := 2

var _until := 0
var _best: Array = []


func _init() -> void:
	var seconds := 60.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			seconds = float(arg.trim_prefix("--seconds="))
	_until = Time.get_ticks_msec() + int(seconds * 1000)
	var old := FileAccess.get_file_as_string(FILE).split("\n", false)
	for i in LEVELS:
		_best.append([INF, ""])
		if i < old.size():
			_best[i] = [_cost(i + 1, old[i].get_slice(" ", 0)), old[i]]
	var group := WorkerThreadPool.add_group_task(_search, THREADS, THREADS)
	WorkerThreadPool.wait_for_group_task_completion(group)
	var text := ""
	var costs := []
	var pars := []
	for each in _best:
		text += each[1] + "\n"
		costs.append(snappedf(each[0], 0.1))
		pars.append(each[1].get_slice(" ", 1).length())
	print(costs)
	print(pars)
	FileAccess.open(FILE, FileAccess.WRITE).store_string(text)
	quit()


## [side, turns, crates and cats, keys]
static func plan(level: int) -> Array:
	if level <= 5:
		return [[4, 1, 0, 1], [4, 2, 0, 1], [5, 2, 1, 1], [5, 3, 1, 1], [5, 3, 2, 1]][level - 1]
	var t := (level - 6) / float(LEVELS - 6)
	var par := 3 + int(pow(t, 0.8) * 8.0)
	if level % 5 == 0:
		par = maxi(3, par - 2)  # a breather
	var two := level > 18 and level % 4 == 2
	return [5 if level < 16 else 6 if level < 42 else 7, par, 1 + int(t * 2.0) if two else 2 + int(t * 2.99), 2 if two else 1]


## Lower is better. A good room needs all its turns, both ways, has wrong ways
## to go, and could not be done like this without its crates.
func _cost(level: int, text: String) -> float:
	var wanted := plan(level)
	var room := Logic.read(text)
	if room.side != wanted[0] or room.keys != wanted[3] or room.things.size() != wanted[2] + wanted[3]:
		return INF
	var found := Logic.solve(room, room.things, 0, true)
	if not found.found or found.places >= Logic.MOST or absi(found.way.length() - wanted[1]) > wanted[3]:
		return INF
	var cost := absf(found.way.length() - wanted[1]) * 4.0
	var changes := 0
	for i in range(1, found.way.length()):
		changes += int(found.way[i] != found.way[i - 1])
	if found.way.length() > 2:
		cost += absf(changes / (found.way.length() - 1.0) - 0.5) * 3.0
	if level > 5:
		cost += maxf(0.0, 3.0 - found.places / float(found.way.length() * 2.0))
	if wanted[2] > 0:
		var bare := room.duplicate()
		bare.things = room.things.slice(0, room.keys)
		var alone := Logic.solve(bare, bare.things, 0)
		if alone.found and alone.way == found.way:
			cost += 3.0
		elif alone.found and alone.way.length() < found.way.length():
			cost -= 1.0
	return cost


func _search(index: int) -> void:
	var rng := RandomNumberGenerator.new()
	var level := index * LEVELS / THREADS
	while Time.get_ticks_msec() < _until:
		level = level % LEVELS + 1
		if level % THREADS != index or _best[level - 1][0] < -0.4:
			continue
		var text := _random(rng, level)
		if text == "":
			continue
		var cost := _cost(level, text)
		if cost < _best[level - 1][0] and not _best.any(func(each: Array) -> bool: return each[1].get_slice(" ", 0) == text):
			var room := Logic.read(text)
			_best[level - 1] = [cost, text + " " + Logic.solve(room, room.things, 0).way]


## Things lie where they fell, and the door goes where the key first comes by
## after the wanted number of turns.
func _random(rng: RandomNumberGenerator, level: int) -> String:
	var wanted := plan(level)
	var side: int = wanted[0]
	var tiles := ".".repeat(side * side).split("")
	for i in int(side * side * rng.randf_range(0.1, 0.3)):
		tiles[rng.randi_range(0, side * side - 1)] = "#"
	var letters := "K".repeat(wanted[3])
	for i in wanted[2]:
		letters += "A" if (i + level) % 3 == 0 else "C"
	var free := []
	for i in tiles.size():
		if tiles[i] == ".":
			free.append(i)
	if free.size() < letters.length() + 4:
		return ""
	for letter in letters:
		var pick := rng.randi_range(0, free.size() - 1)
		tiles[free[pick]] = letter
		free.remove_at(pick)
	var room := Logic.read(_rows(tiles, side))
	var lying := Logic.fall(room, room.things, 0)
	for i in tiles.size():
		if tiles[i] != "#":
			tiles[i] = "."
	for i in lying.size():
		tiles[lying[i]] = room.kinds[i]
	room = Logic.read(_rows(tiles, side))
	# Walk through all the ways it can lie and note where the key comes by.
	var first := {}
	var line := [[room.things, 0, 0]]
	var seen := {Logic._name(room, room.things, 0): true}
	var i := 0
	while i < line.size() and seen.size() < Logic.MOST:
		var here: Array = line[i]
		i += 1
		if here[2] > wanted[1]:
			break
		for turn: int in [1, 3]:
			var on: int = (here[1] + turn) % 4
			var next := Logic.fall(room, here[0], on)
			var way: Vector2i = Logic.WAYS[on]
			var at: int = here[0][0]
			while at != next[0]:
				at += way.x + way.y * side
				if not first.has(at):
					first[at] = here[2] + 1
			var name := Logic._name(room, next, on)
			if not seen.has(name):
				seen[name] = true
				line.append([next, on, here[2] + 1])
	var doors := first.keys().filter(func(cell: int) -> bool: return tiles[cell] == "." and first[cell] >= wanted[1] - (3 if wanted[3] > 1 else 0) and first[cell] <= wanted[1])
	if doors.is_empty():
		return ""
	tiles[doors[rng.randi_range(0, doors.size() - 1)]] = "D"
	return _rows(tiles, side)


static func _rows(tiles: PackedStringArray, side: int) -> String:
	var rows := []
	for y in side:
		rows.append("".join(tiles.slice(y * side, y * side + side)))
	return "/".join(rows)
