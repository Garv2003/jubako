extends RefCounted
## The rules of Three of Me. A walk is a text with a letter for each turn: L, R,
## U and D are steps, W is a turn of waiting. A gate is open while somebody
## stands on every plate of its letter. It is asked before the step, so a gate
## that is seen open can be walked through.

const STEPS := {"L": Vector2i.LEFT, "R": Vector2i.RIGHT, "U": Vector2i.UP, "D": Vector2i.DOWN}


## {wide, high, tiles, start, door, plates: [[squares] of a, b, c]}
static func read(text: String) -> Dictionary:
	var rows := text.split("/")
	var room := {"wide": rows[0].length(), "high": rows.size(), "tiles": "".join(rows), "plates": [[], [], []]}
	room.start = room.tiles.find("S")
	room.door = room.tiles.find("E")
	for i in room.tiles.length():
		var kind := "abc".find(room.tiles[i])
		if kind >= 0:
			room.plates[kind].append(i)
	return room


## The room and its walks turned one of eight ways, as Kit.turned() does.
static func turned(text: String, walks: PackedStringArray, how: int) -> Array:
	var rows := Array(text.split("/"))
	var ways := {"L": "L", "R": "R", "U": "U", "D": "D", "W": "W"}
	if how & 1:
		rows = rows.map(func(row: String) -> String: return row.reverse())
		ways.L = "R"
		ways.R = "L"
	if how & 2:
		rows.reverse()
		ways.U = "D"
		ways.D = "U"
	if how & 4:
		var flat := []
		for x in rows[0].length():
			var line := ""
			for row: String in rows:
				line += row[x]
			flat.append(line)
		rows = flat
		for from: String in ways:
			ways[from] = {"L": "U", "U": "L", "R": "D", "D": "R", "W": "W"}[ways[from]]
	var out := PackedStringArray()
	for walk in walks:
		var line := ""
		for letter in walk:
			line += ways[letter]
		out.append(line)
	return ["/".join(rows), out]


## Where somebody goes with one letter, or -1 for a wall or the edge.
static func next(room: Dictionary, from: int, letter: String) -> int:
	if letter == "W":
		return from
	var at: Vector2i = Vector2i(from % room.wide, from / room.wide) + STEPS[letter]
	if at.x < 0 or at.y < 0 or at.x >= room.wide or at.y >= room.high:
		return -1
	var to: int = at.y * room.wide + at.x
	return -1 if room.tiles[to] == "#" else to


## How many plates of a letter are pressed.
static func pressed(room: Dictionary, kind: int, standing: Array) -> int:
	var count := 0
	for plate: int in room.plates[kind]:
		count += int(plate in standing)
	return count


static func shut(room: Dictionary, square: int, standing: Array) -> bool:
	var kind := "ABC".find(room.tiles[square])
	return kind >= 0 and pressed(room, kind, standing) < room.plates[kind].size()


## Where an earlier self is at a turn. After its walk it stays.
static func at_turn(spots: PackedInt32Array, turn: int) -> int:
	return spots[mini(turn, spots.size() - 1)]


## The squares of a walk with the earlier selves about, or an empty list when a
## step is not possible.
static func walk(room: Dictionary, earlier: Array, letters: String) -> PackedInt32Array:
	var spots := PackedInt32Array([room.start])
	for turn in letters.length():
		var here := spots[-1]
		var to := next(room, here, letters[turn])
		if to < 0 or to != here and shut(room, to, standing(earlier, turn) + [here]):
			return PackedInt32Array()
		spots.append(to)
	return spots


static func standing(earlier: Array, turn: int) -> Array:
	return earlier.map(func(spots: PackedInt32Array) -> int: return at_turn(spots, turn))


## The shortest way to `goal` for the present self alone, or "-" for none. Only
## if `patient` does it wait or come by the same square twice.
static func way(room: Dictionary, earlier: Array, from: int, turn: int, goal: int, patient: bool) -> String:
	if from == goal:
		return ""
	var last := turn
	for spots: PackedInt32Array in earlier:
		last = maxi(last, spots.size() - 1)
	var line := [[from, turn, ""]]
	var seen := {Vector2i(from, turn if patient else 0): true}
	var i := 0
	while i < line.size():
		var here: Array = line[i]
		i += 1
		var others := standing(earlier, here[1]) + [here[0]]
		# When everybody stands still the turn no longer matters.
		var after := mini(here[1] + 1, last + 1)
		for letter in "LRUDW" if patient else "LRUD":
			var to := next(room, here[0], letter)
			var name := Vector2i(to, after if patient else 0)
			if to < 0 or seen.has(name) or to != here[0] and shut(room, to, others):
				continue
			if to == goal:
				return here[2] + letter
			if to == room.door:
				continue
			seen[name] = true
			line.append([to, after, here[2] + letter])
	return "-"
