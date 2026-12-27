extends SceneTree
## Makes rooms.txt from the pieces below. From godot/, one after the other:
##   godot --headless --path . -s games/soft_shoes/generate.gd -- --seconds=60 --seed=1
##   godot --headless --path . -s games/soft_shoes/generate.gd -- --try --seconds=90
##   godot --headless --path . -s games/soft_shoes/generate.gd -- --pick
## The first finds rooms: each is played silently in Room.plan() by way of all
## three cakes, and thrown away without such a way. The second lets newcomers of
## 10 and 24 play them. The third puts them in order, from easy to hard, so that
## neighbours differ. Finds are kept in user://, so the first two can be run
## several times. Delete the pool afterwards.

const Room := preload("res://games/soft_shoes/room.gd")
const POOL := "user://soft_shoes_pool.txt"
const ROOMS := 72
const CHILD := 32  # up to here somebody of 10 passes too

## Eleven squares by three. a to A and b to B are rounds, 1 looks left and right,
## 2 up and down, 3 down and left, 4 down and right, z sleeps, c is a place for a
## cake, h a bush, r a rug and k a board that creaks.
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
	["..h..#..h..", "a......A..c", "..h..#..h.."],
	["###.h.h.###", "c..a...A..c", "###.h.h.###"],
	["#..hhh..#..", "#.a...A.#.c", "#..h.h..#.."],
	["..##.z.##..", "..c#...#c..", "..........."],
	["#rrrrrrrrr#", "#r.a...A.r#", "#rrrcrcrrr#"],
	["##.##.##.##", "c..h.1.h..c", "##.##.##.##"],
	["..k..#..k..", ".c#..z..#c.", "..#..k..#.."],
	["rrrr#.#rrrr", "a.....A...c", "rrrr#.#rrrr"],
	["#.#kkk#.#.#", "..a....A..c", "#.#h#h#.#.#"],
	["...........", ".z.c#.#c.z.", "...k...k..."],
	["h.##...##.h", ".a..h..A...", "h.##.c.##.h"],
	["c.k.....k.c", "##..#1#..##", "...h...h..."],
	["#########..", ".c.a....A..", "..h..####.."],
	["..#c.h.c#..", "..#..2..#..", "..........."],
	["k.k.k.k.k.k", ".c...h...c.", "..a....A..."],
	["...#rrr#...", ".c.#rzr#.c.", "...rrrrr..."],
	["####h.h####", "c...a..A..c", "####h.h####"],
	["..c.....c..", ".#h#.4.#h#.", "..........."],
	["a.#.....#.b", "..#c.h.c#..", "A.#.....#.B"],
	["...h...h...", "#3#..c..#4#", "..........."],
	[".rrrr.rrrr.", ".#a#rrr#b#.", ".#A#.c.#B#."],
	["#.h#.z.#h.#", "..c.....c..", "#.k#.k.#k.#"],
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
	_run()


func _run() -> void:
	await process_frame
	var seconds := 60.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--seconds="):
			seconds = float(arg.trim_prefix("--seconds="))
		elif arg.begins_with("--seed="):
			rng.seed = int(arg.trim_prefix("--seed="))
	# Room text -> [guards, risk, pieces, trouble at 24, trouble at 10], where the
	# last two are -1 until the room is tried and 99 if somebody got stuck.
	var pool: Dictionary = {}
	if FileAccess.file_exists(POOL):
		pool = str_to_var(FileAccess.get_file_as_string(POOL))
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	if "--try" in args:
		_try(pool, until)
	elif "--pick" in args:
		_pick(pool)
	else:
		_find(pool, until, rng)
	FileAccess.open(POOL, FileAccess.WRITE).store_string(var_to_str(pool))
	quit()


func _find(pool: Dictionary, until: int, rng: RandomNumberGenerator) -> void:
	var tried := 0
	var kept := 0
	while Time.get_ticks_msec() < until:
		var room := _make(rng)
		if room == null or room.guards.is_empty() or room.guards.size() > 5:
			continue
		tried += 1
		var way := room.plan()
		# Too short a way is dull, and a room without a wait asks for no care.
		if way.is_empty() or way.size() < 34 and room.guards.size() > 1 or way.size() > 130:
			continue
		var waits := 0
		for i in way.size() - 1:
			waits += int(way[i] == way[i + 1])
		if waits < 2 and room.guards.size() > 1:
			continue
		kept += 1
		pool[room.text()] = [room.guards.size(), room.risk, _used, -1.0, -1.0]
	print("%d tried, %d kept, %d in the pool" % [tried, kept, pool.size()])


## Two kinds of newcomers of 24 and of 10 go for one cake: some only glance, some
## watch and think. A room where anybody of 24 needs three minutes or more than
## five tries is not used.
func _try(pool: Dictionary, until: int) -> void:
	load("res://shared/save.gd").path = "user://better_test.cfg"
	var Game: GDScript = load("res://games/soft_shoes/soft_shoes.gd")
	var t: RefCounted = load("res://tests/kit.gd").new()
	t.tree = self
	var kept: PackedStringArray = Game.list()
	var game: Node = t.open("soft_shoes")
	var tried := 0
	var order := pool.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return hash(a) < hash(b))
	for text: String in order:
		if Time.get_ticks_msec() > until:
			break
		if pool[text][3] >= 0.0:
			continue
		Game._list = PackedStringArray([text])
		tried += 1
		for who: Array in [["24", 3], ["10", 4]]:
			var pain := 0.0
			for number in 4:
				var bot: RefCounted = load("res://games/soft_shoes/test.gd").new()
				bot.person = load("res://tests/person.gd").new(who[0], number * 7 + 3)
				bot.take = 1
				bot.glances = number < 3
				game.deal(1)
				var played := 0.0
				while played < 140.0 and not game.done and game.tries <= 5:
					bot.step(game)
					played += 1.0 / 60
				if not game.done:
					pain = 99.0
					break
				pain += (played / 25.0 + game.tries - 1) / 4.0
			pool[text][who[1]] = pain
			if pain == 99.0:
				if who[0] == "24":
					pool[text][4] = 99.0
				break
	Game._list = kept
	game.free()
	var good := pool.values().filter(func(one: Array) -> bool: return one[3] >= 0.0 and one[3] < 99.0)
	var easy := good.filter(func(one: Array) -> bool: return one[4] < 99.0)
	print("%d tried now, %d of %d are fit for 24, %d for 10 too" % [tried, good.size(), pool.size(), easy.size()])


## Trouble rises evenly, new things come one by one, and no piece is seen again
## within three rooms.
func _pick(pool: Dictionary) -> void:
	var good := []
	for text: String in pool:
		var one: Array = pool[text]
		if one[3] >= 0.0 and one[3] < 99.0:
			# More guards look harder, whoever plays.
			good.append([one[3] * 0.6 + (minf(one[4], 6.0) * 0.4) + one[0] * 0.45 + one[1] * 0.04, one[4] < 99.0, one[2], text, one[0]])
	good.sort()
	var lines := FIRST.duplicate()
	var recent := []
	var marks := []
	print(good.size(), " to choose from, trouble ", good[0][0], " to ", good[-1][0])
	for level in range(FIRST.size() + 1, ROOMS + 1):
		var wanted := (good.size() - 1) * pow((level - 4) / float(ROOMS - 4), 0.85)
		var best := -1
		var least := INF
		for i in good.size():
			if good[i].is_empty():
				continue
			var map: String = good[i][3].get_slice("|", 0)
			var far := absf(i - wanted)
			if level <= CHILD and not good[i][1]:
				continue
			# Bushes from room 4, sleepers from 9, rugs from 14, boards from 21.
			if "z" in good[i][3].get_slice("|", 1) and level < 9 or "r" in map and level < 14 or "k" in map and level < 21:
				continue
			if level in [4, 5, 6] and not "h" in map or level in [10, 12] and not "z" in good[i][3].get_slice("|", 1) or level in [15, 17] and not "r" in map or level in [21, 23] and not "k" in map:
				far += 500.0
			for piece in good[i][2]:
				for k in recent.size():
					if piece in recent[k]:
						far += good.size() * (0.25 if k == recent.size() - 1 else 0.1)
			if far < least:
				least = far
				best = i
		var room: Array = good[best]
		lines.append(room[3])
		recent.append(room[2])
		if recent.size() > 3:
			recent.pop_front()
		marks.append(snappedf(room[0], 0.1))
		good[best] = []
	print("trouble by room: ", marks)
	for line: String in lines:
		assert(not Room.new(line).plan().is_empty())
	FileAccess.open("res://games/soft_shoes/rooms.txt", FileAccess.WRITE).store_string("\n".join(lines) + "\n")


var _used := []


func _make(rng: RandomNumberGenerator) -> Room:
	var room := Room.new()
	var quiet := rng.randi_range(0, 3)
	var used := []
	_used = []
	for band in 4:
		var plain := band < quiet and rng.randf() < 0.8
		var list: Array = OPEN if plain else PIECES
		var number := rng.randi_range(0, list.size() - 1)
		if [plain, number] in used:
			return null
		used.append([plain, number])
		if not plain:
			_used.append(number)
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
				"h", "r", "k":
					room.marks[at.y * Room.SIZE.x + at.x] = {"h": Room.BUSH, "r": Room.RUG, "k": Room.CREAK}[sign]
				"z":
					room.guards.append([at, 1])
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
			# A bush would hide the guard who walks through it.
			var step := (to - from).sign()
			var at := from
			while at != to + step:
				room.marks[at.y * Room.SIZE.x + at.x] = Room.BARE
				at += step
