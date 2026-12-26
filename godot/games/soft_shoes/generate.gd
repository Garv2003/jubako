extends SceneTree
## Makes rooms.txt from the pieces below. From godot/:
##   godot --headless --path . -s games/soft_shoes/generate.gd -- --seconds=80 --seed=1
## Every room is played silently in Room.plan() by way of all three cakes; rooms
## without such a way are thrown away. Finds go to a pool in user://, so it can be
## run several times. Delete the pool afterwards.

const Room := preload("res://games/soft_shoes/room.gd")
const POOL := "user://soft_shoes_pool.txt"
## Guards, how many such rooms, and up to which share of the pool, from easy to
## hard.
const PLAN := [[1, 2, 0.2], [2, 11, 0.5], [3, 16, 0.6], [4, 18, 0.8], [5, 14, 1.0]]

## Eleven squares by three. a to A and b to B are rounds, 1 looks left and right,
## 2 up and down, 3 down and left, 4 down and right, c is a place for a cake.
const PIECES := [
	["..#.....#..", "..a..c..A..", "..#.....#.."],
	["###.....###", "c..a...A..c", "###.....###"],
	["....###....", ".c.2###..c.", "....###...."],
	["###....c###", "..a.....A..", "###...#####"],
	[".#.#.#.#.#.", "..a.....A..", ".#c#.#.#c#."],
	["c#a.....#c.", ".#.###.#...", "...###A...."],
	["....#c#....", ".a..#.#..b.", ".A.......B."],
	["##.c.#.c.##", ".....1.....", "##...#...##"],
	["..#######..", "...........", "c.a....A..c"],
	["##.##.##.##", "a......A..c", "##.##.##.##"],
	["..c#...#c..", ".###.4.###.", "..........."],
	["#...c#c...#", "#.##.#.##.#", ".a.......A."],
	["..#a#...#c.", "..#.#.#.#..", ".c..A.#...."],
	["####...####", "c...3......", "####...####"],
	[".a....A....", ".#########.", "c.b....B..c"],
	["..##.c.##..", "a.....A....", "..##...##.."],
	["c..#...#..c", "...#.2.#...", "..........."],
]
## The first three were drawn by hand: a round to walk past, one to wait for, and
## somebody who stands and looks.
const FIRST := [
	".....D.................##..c..##..............##...##.............##..###..##...........#..##.##..#c............##...##..............##..c..##............................S.....|3,7,7,7,4",
	".D.....................##.....##............c.#.#.#.#...............#.#.#.#.c.............#.#.#.#...............#.#.#.#.................###........c..........................S.|5,4,5,10,0",
	"........D...............##..c##.............##..###..##...........c...........##.....##.............##.....##................#.#...c.............#.....#...............S........|5,8,x,0,2,0",
]
const OPEN := [["...........", "..##.c.##..", "..........."], ["...........", ".#.#...#.#.", "...c...c..."], ["##.......##", "c....#....c", "##.......##"]]


func _init() -> void:
	var seconds := 60.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			seconds = float(arg.trim_prefix("--seconds="))
		elif arg == "--order":
			_order()
			return
		elif arg.begins_with("--seed="):
			rng.seed = int(arg.trim_prefix("--seed="))
	var pool := {}
	for line in FileAccess.get_file_as_string(POOL).split("\n", false):
		pool[line] = true
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	var tried := 0
	var kept := 0
	while Time.get_ticks_msec() < until:
		var room := _make(rng)
		if room == null or room.guards.is_empty() or room.guards.size() > 5:
			continue
		tried += 1
		var way := room.plan()
		# Too short a way is dull, and a room without a wait asks for no care.
		if way.is_empty() or way.size() < 34 and room.guards.size() > 1 or way.size() > 150:
			continue
		var waits := 0
		for i in way.size() - 1:
			waits += int(way[i] == way[i + 1])
		if waits < 2 and room.guards.size() > 1:
			continue
		kept += 1
		pool["%d %d %s" % [room.guards.size(), int(room.risk * 10.0), room.text()]] = true
	print("%d tried, %d kept, %d in the pool" % [tried, kept, pool.size()])
	FileAccess.open(POOL, FileAccess.WRITE).store_string("\n".join(pool.keys()) + "\n")
	_write(pool.keys())
	quit()


## Run once more with --order after the last search: players of 10 and 24 who
## see a room for the first time go for one cake, and rooms that they find hard
## move back.
func _order() -> void:
	await process_frame
	load("res://shared/save.gd").path = "user://nerve_test.cfg"
	var t: RefCounted = load("res://tests/kit.gd").new()
	t.tree = self
	var lines := FileAccess.get_file_as_string("res://games/soft_shoes/rooms.txt").split("\n", false)
	var game: Node = t.open("soft_shoes")
	var rows := []
	for i in range(FIRST.size(), lines.size()):
		var pain := 0.0
		for age: String in ["10", "24"]:
			var bot: RefCounted = load("res://games/soft_shoes/test.gd").new()
			bot.person = load("res://tests/person.gd").new(age, i)
			bot.take = 1
			game.deal(i + 1)
			var played := 0.0
			while played < 60.0 and not game.done:
				bot.step(game)
				played += 1.0 / 60
			pain += played / 20.0 + game.tries * 0.5 + (0.0 if game.done else 4.0)
		rows.append([i, pain, lines[i]])
	game.free()
	var ranks := rows.duplicate()
	ranks.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	var keys := []
	for row: Array in rows:
		keys.append([ranks.find(row) * 0.65 + row[0] * 0.35, row[1], row[2]])
	keys.sort()
	var text := "\n".join(FIRST) + "\n"
	for key: Array in keys:
		text += key[2] + "\n"
	print("trouble by room: ", keys.map(func(key: Array) -> float: return snappedf(key[1], 0.1)))
	FileAccess.open("res://games/soft_shoes/rooms.txt", FileAccess.WRITE).store_string(text)
	quit()


func _make(rng: RandomNumberGenerator) -> Room:
	var room := Room.new()
	var quiet := rng.randi_range(0, 3)
	var used := []
	for band in 4:
		var plain := band < quiet and rng.randf() < 0.8
		var list: Array = OPEN if plain else PIECES
		var number := rng.randi_range(0, list.size() - 1)
		if [plain, number] in used:
			return null
		used.append([plain, number])
		_put(room, list[number], 1 + band * 3, rng.randf() < 0.5, rng)
	for x in [2, 3, 7, 8]:
		if rng.randf() < 0.5:
			room.walls[14 * Room.SIZE.x + x] = 1
	room.start = Vector2i(rng.randi_range(1, 9), 15)
	room.door = Vector2i(rng.randi_range(1, 9), 0)
	while room.cakes.size() > 3:
		room.cakes.remove_at(rng.randi_range(0, room.cakes.size() - 1))
	return room if room.cakes.size() == 3 else null


func _put(room: Room, piece: Array, top: int, flip: bool, rng: RandomNumberGenerator) -> void:
	var ends := {}
	for y in 3:
		for x in Room.SIZE.x:
			var at := Vector2i(Room.SIZE.x - 1 - x if flip else x, top + y)
			var sign: String = piece[y][x]
			match sign:
				"#":
					room.walls[at.y * Room.SIZE.x + at.x] = 1
				"c":
					room.cakes.append(at)
				"a", "A", "b", "B":
					ends[sign] = at
				"1", "2", "3", "4":
					var looks: Array = {"1": [0, 2], "2": [1, 3], "3": [1, 2], "4": [1, 0]}[sign]
					if flip:
						looks = looks.map(func(way: int) -> int: return (way + 2) % 4 if way % 2 == 0 else way)
					room.guards.append([at, looks[0], looks[1], rng.randi_range(0, 7) * 4])
	for sign: String in ["a", "b"]:
		if ends.has(sign):
			var to: Vector2i = ends[sign.to_upper()]
			var from: Vector2i = ends[sign]
			if from.x != to.x and from.y != to.y:
				# Written corner to corner by mistake: walk along the row only.
				to = Vector2i(from.x, to.y)
			room.guards.append([from, to, rng.randi_range(0, 7) * 4])


func _write(pool: Array) -> void:
	var text := "\n".join(FIRST) + "\n"
	for line: String in FIRST:
		assert(not Room.new(line).plan().is_empty())
		print("drawn by hand: ", Room.new(line).plan().size(), " steps")
	var seen := {}
	for row: Array in PLAN:
		var fit := []
		for line: String in pool:
			var part := line.split(" ")
			if int(part[0]) == row[0]:
				fit.append([int(part[1]), part[2]])
		fit.sort()
		print(row[0], " guards: ", fit.size(), " in the pool")
		for i in mini(row[1], fit.size()):
			var at := int((fit.size() - 1) * lerpf(0.0, row[2], i / maxf(1.0, row[1] - 1.0)))
			while seen.has(at * 10 + row[0]) and at < fit.size() - 1:
				at += 1
			seen[at * 10 + row[0]] = true
			text += fit[at][1] + "\n"
	FileAccess.open("res://games/soft_shoes/rooms.txt", FileAccess.WRITE).store_string(text)
