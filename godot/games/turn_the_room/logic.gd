extends RefCounted
## How things fall when the room is turned. A room is rows split by "/":
## "#" wall, "." nothing, "K" key, "D" door, "C" crate, "A" cat. The door is a
## hole in the back wall: a key that falls past it is gone through, but a crate
## or a cat in front of it is in the way.
##
## `turns` counts quarter turns to the right. Things then fall towards DOWN of
## the screen, which is WAYS[turns] in the room's own directions.

const WAYS := [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT]
const MOST := 500  # places a room may have to be searched


## {side, walls, door, things, keys, kinds}: `things` are squares, keys first.
static func read(text: String) -> Dictionary:
	var rows := text.split("/")
	var side := rows.size()
	var walls := PackedByteArray()
	var door := -1
	var keys := PackedInt32Array()
	var others := PackedInt32Array()
	var kinds := ""
	for i in side * side:
		var letter := rows[i / side][i % side]
		walls.append(int(letter == "#"))
		if letter == "D":
			door = i
		elif letter == "K":
			keys.append(i)
		elif letter in "CA":
			others.append(i)
			kinds += letter
	return {"side": side, "walls": walls, "door": door, "things": keys + others, "keys": keys.size(), "kinds": "K".repeat(keys.size()) + kinds}


## Where everything lies after it fell. A key that got out is at -1.
static func fall(room: Dictionary, things: PackedInt32Array, turns: int) -> PackedInt32Array:
	var side: int = room.side
	var way: Vector2i = WAYS[turns]
	var step := way.x + way.y * side
	var taken: PackedByteArray = room.walls.duplicate()
	var order := []
	for i in things.size():
		if things[i] >= 0:
			taken[things[i]] = 1
			# What lies lowest falls first.
			order.append([-(things[i] % side * way.x + things[i] / side * way.y), i])
	order.sort()
	var after := things.duplicate()
	for pair: Array in order:
		var i: int = pair[1]
		var at := things[i]
		taken[at] = 0
		var free := side - 1 - (at % side if way.x > 0 else at / side) if way.x + way.y > 0 else (at % side if way.x < 0 else at / side)
		while free > 0 and not taken[at + step]:
			at += step
			free -= 1
			if at == room.door and i < room.keys:
				at = -1
				break
		after[i] = at
		if at >= 0:
			taken[at] = 1
	return after


static func out(room: Dictionary, things: PackedInt32Array) -> bool:
	for i: int in room.keys:
		if things[i] >= 0:
			return false
	return true


static func _name(room: Dictionary, things: PackedInt32Array, turns: int) -> PackedInt32Array:
	var keys := things.slice(0, room.keys)
	var others := things.slice(room.keys)
	keys.sort()
	others.sort()
	return keys + others + PackedInt32Array([turns])


## The shortest way out as "L" and "R". {way, found, places, dead}: `places` is
## how many different ways the room can lie, up to where the way was found or,
## with `all`, altogether.
static func solve(room: Dictionary, things: PackedInt32Array, turns: int, all := false) -> Dictionary:
	var line := [[things, turns, ""]]
	var seen := {_name(room, things, turns): true}
	var way := ""
	var found := false
	var i := 0
	while i < line.size() and seen.size() < MOST:
		var here: Array = line[i]
		i += 1
		for turn: int in [1, 3]:
			var on: int = (here[1] + turn) % 4
			var next := fall(room, here[0], on)
			var path: String = here[2] + ("R" if turn == 1 else "L")
			if out(room, next):
				if not found:
					found = true
					way = path
					if not all:
						return {"way": way, "found": true, "places": seen.size()}
				continue
			var name := _name(room, next, on)
			if not seen.has(name):
				seen[name] = true
				line.append([next, on, path])
	return {"way": way, "found": found, "places": seen.size()}
