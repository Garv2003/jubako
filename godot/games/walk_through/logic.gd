extends RefCounted
## The rules of Walk It Through. Orders are letters: S step, J jump over one
## square, L and R quarter turns. A plan is a list of lines; each line has up to
## six orders and is done one to six times. The plan ends when the last lamp is
## lit, and at the first step to where nobody can stand.

const WAYS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const LONG := 6
const TIMES := 6


## {wide, high, tiles, at, way, lamps}
static func read(text: String) -> Dictionary:
	var rows := text.split("/")
	var place := {"wide": rows[0].length(), "high": rows.size(), "tiles": "".join(rows), "lamps": []}
	for i in place.tiles.length():
		var way := ">v<^".find(place.tiles[i])
		if way >= 0:
			place.at = i
			place.way = way
		elif place.tiles[i] == "o":
			place.lamps.append(i)
	return place


## "JR3,S2" as [[orders, times], ...]
static func plan(text: String) -> Array:
	return Array(text.split(",", false)).map(func(line: String) -> Array: return [line.left(-1), int(line.right(1))])


static func write(lines: Array) -> String:
	return ",".join(lines.filter(func(line: Array) -> bool: return line[0] != "").map(func(line: Array) -> String: return "%s%d" % line))


static func cost(lines: Array) -> int:
	var count := 0
	for line: Array in lines:
		count += line[0].length()
	return count


## Where an order leads: [square, way], with square -1 for a wrong step.
static func act(place: Dictionary, at: int, way: int, order: String) -> Array:
	if order == "L":
		return [at, (way + 3) % 4]
	if order == "R":
		return [at, (way + 1) % 4]
	var to: Vector2i = Vector2i(at % place.wide, at / place.wide) + WAYS[way] * (2 if order == "J" else 1)
	if to.x < 0 or to.y < 0 or to.x >= place.wide or to.y >= place.high:
		return [-1, way]
	var square: int = to.y * place.wide + to.x
	return [-1 if place.tiles[square] in "_#" else square, way]


## Plays a plan at once: "won", "wrong" or "dark" when lamps are left.
static func play(place: Dictionary, lines: Array) -> String:
	var at: int = place.at
	var way: int = place.way
	var left: Array = place.lamps.duplicate()
	for line: Array in lines:
		for time: int in line[1]:
			for order: String in line[0]:
				var next := act(place, at, way, order)
				if next[0] < 0:
					return "wrong"
				at = next[0]
				way = next[1]
				left.erase(at)
				if left.is_empty():
					return "won"
	return "dark"


## A floor and its plan turned one of eight ways, as Kit.turned() does.
static func turned(text: String, steps: String, how: int) -> Array:
	var rows := Array(text.split("/"))
	var arrows := {">": ">", "v": "v", "<": "<", "^": "^"}
	if how & 1:
		rows = rows.map(func(row: String) -> String: return row.reverse())
		arrows = {">": "<", "v": "v", "<": ">", "^": "^"}
	if how & 2:
		rows.reverse()
		for from: String in arrows:
			arrows[from] = {">": ">", "v": "^", "<": "<", "^": "v"}[arrows[from]]
	if how & 4:
		var flat := []
		for x in rows[0].length():
			var line := ""
			for row: String in rows:
				line += row[x]
			flat.append(line)
		rows = flat
		for from: String in arrows:
			arrows[from] = {">": "v", "v": ">", "<": "^", "^": "<"}[arrows[from]]
	var out := ""
	for letter in "/".join(rows):
		out += arrows.get(letter, letter)
	# In a mirror left is right.
	if (how & 1) + (how >> 1 & 1) + (how >> 2 & 1) & 1:
		steps = steps.replace("L", "x").replace("R", "L").replace("x", "R")
	return [out, steps]
