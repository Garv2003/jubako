extends RefCounted
## Light on a board of squares: how it runs, and how a level is built backwards
## from its answer. Ways count clockwise: 0 up, 1 right, 2 down, 3 left.

enum { EMPTY, TORCH, WALL, LAMP, MIRROR, DOUBLE, GLASS }
const WAYS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const MOST := 250  # steps the search for the shortest answer may take


static func turnable(what: int) -> bool:
	return what >= MIRROR


## How many taps until a piece looks the same again.
static func faces(what: int) -> int:
	return 4 if what == MIRROR else 2


static func beside(at: int, way: int, size: Vector2i) -> int:
	var to: Vector2i = Vector2i(at % size.x, at / size.x) + WAYS[way]
	return to.y * size.x + to.x if Rect2i(Vector2i.ZERO, size).has_point(to) else -1


## Where light going `way` leaves a piece. A mirror with one good side throws it
## round the corner it looks into, and its back stops light. One with two sides
## always bends it, and glass bends half and lets half through.
static func leave(what: int, turn: int, way: int) -> Array[int]:
	var from := (way + 2) % 4
	if what == MIRROR:
		if from == turn:
			return [(turn + 1) % 4]
		if from == (turn + 1) % 4:
			return [turn]
		return []
	var bent := from ^ 1 if turn % 2 == 0 else 3 - from
	if what == GLASS:
		return [way, bent]
	return [bent]


## Follows all the light. Gives {rays: [[square, way, steps, what ends it]], lit:
## {lamp: how far from the torch}, met: turnable pieces in the order of the light}.
## What ends a ray is EMPTY at the edge of the board.
static func trace(size: Vector2i, kind: PackedByteArray, turns: PackedByteArray, torch: int, way: int) -> Dictionary:
	var rays := []
	var lit := {}
	var met: Array[int] = []
	var seen := {}
	var heads := [[torch, way, 0]]
	var next := 0
	while next < heads.size():
		var from: int = heads[next][0]
		var go: int = heads[next][1]
		var far: int = heads[next][2]
		next += 1
		if seen.has(from * 4 + go):
			continue
		seen[from * 4 + go] = true
		var at := from
		var steps := 0
		var end := EMPTY
		while true:
			at = beside(at, go, size)
			if at < 0:
				break
			steps += 1
			var what := kind[at]
			if what == LAMP:
				if not lit.has(at):
					lit[at] = far + steps
			elif what != EMPTY:
				end = what
				if turnable(what):
					if not at in met:
						met.append(at)
					var out := leave(what, turns[at], go)
					if out.is_empty():
						end = WALL
					for to in out:
						heads.append([at, to, far + steps])
				break
		rays.append([from, go, steps, end])
	return {"rays": rays, "lit": lit, "met": met}


# ---- Building ----

## What a level holds: new things come one at a time, and every fifth level is a
## little easier than its neighbours.
static func plan(level: int) -> Dictionary:
	var first := [
		[4, 5, 1, 0, 0, 0, 0, 0], [4, 5, 2, 0, 0, 0, 0, 0], [5, 6, 3, 1, 0, 0, 0, 0],
		[5, 6, 3, 1, 2, 0, 0, 0], [5, 6, 4, 1, 2, 0, 0, 0], [5, 6, 3, 1, 1, 3, 0, 0],
		[5, 7, 4, 1, 3, 3, 0, 0], [5, 7, 5, 2, 3, 3, 0, 0], [5, 6, 3, 1, 1, 2, 2, 0],
		[5, 7, 5, 2, 2, 3, 2, 0], [6, 7, 5, 2, 4, 3, 2, 0], [5, 6, 3, 1, 1, 2, 0, 1],
		[6, 7, 5, 2, 3, 3, 0, 1], [6, 7, 5, 2, 4, 4, 2, 1]]
	var row: Array
	if level <= first.size():
		row = first[level - 1]
	else:
		var hard := clampf((level - first.size()) / 50.0, 0.0, 1.0)
		if level % 5 == 0:
			hard *= 0.5
		row = [6 if hard < 0.5 else 7, 7 if hard < 0.15 else 8 if hard < 0.7 else 9,
			int(lerpf(6, 11, hard)), int(lerpf(2, 4, hard)), int(lerpf(4, 9, hard)),
			int(lerpf(4, 7, hard)), 1 + level % 3, [1, 0, 1, 2][level % 4] if hard > 0.25 else level % 2]
	return {"size": Vector2i(row[0], row[1]), "bends": row[2], "lamps": row[3], "decoys": row[4],
		"walls": row[5], "doubles": row[6], "glass": row[7]}


## The same level every time for the same number. Out of a few boards it keeps
## the one where the fewest ways of turning light every lamp.
static func make(level: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = level * 7919 + 17
	var wanted := plan(level)
	var best := {}
	var tries := 0
	var good := 0
	while good < 3 and (tries < 260 or best.is_empty()):
		tries += 1
		var made := _try(rng, wanted)
		if made.is_empty():
			continue
		good += 1
		var found := _search(made)
		made.worth = found.ends * 1.0 / maxi(1, found.answers)
		if not found.best.is_empty():
			made.goal = found.cost
			for at: int in found.best:
				made.answer[at] = found.best[at]
		if best.is_empty() or made.worth > best.worth:
			best = made
	return best


static func _try(rng: RandomNumberGenerator, wanted: Dictionary) -> Dictionary:
	var size: Vector2i = wanted.size
	var kind := PackedByteArray()
	kind.resize(size.x * size.y)
	var answer := kind.duplicate()
	var used := kind.duplicate()  # squares the light needs free
	var torch := 0
	var way := rng.randi_range(0, 3)
	if way % 2 == 0:
		torch = rng.randi_range(0, size.x - 1) + (size.y - 1 if way == 0 else 0) * size.x
	else:
		torch = (size.x - 1 if way == 3 else 0) + rng.randi_range(0, size.y - 1) * size.x
	kind[torch] = TORCH
	used[torch] = 1
	var left := {DOUBLE: wanted.doubles, GLASS: wanted.glass}
	var bends: int = wanted.bends
	var path: Array[int] = []  # the pieces that bend it
	var along: Array[int] = []  # free squares it crosses, where a lamp can stand
	var heads := [[torch, way]]
	var lamps: Array[int] = []
	while not heads.is_empty():
		# The newest light goes on first, so that one part grows long.
		var head: Array = heads.pop_back()
		var at: int = head[0]
		var go: int = head[1]
		var line: Array[int] = []
		var spots: Array[int] = []  # places in `line` nothing crosses yet
		var through := -1
		while true:
			at = beside(at, go, size)
			if at < 0:
				break
			if kind[at] == DOUBLE:
				through = at
				break
			if kind[at] != EMPTY:
				break
			if not used[at]:
				spots.append(line.size())
			line.append(at)
		if bends > 0 and through >= 0 and rng.randf() < 0.75:
			# The other side of a mirror that is already there.
			for cell in line:
				used[cell] = 1
				along.append(cell)
			heads.append([through, leave(DOUBLE, answer[through], go)[0]])
			bends -= 1
			continue
		if spots.is_empty():
			return {}
		var pick: int = spots[rng.randi_range(mini(1, spots.size() - 1), spots.size() - 1)]
		var here := line[pick]
		for i in pick:
			if not used[line[i]]:
				along.append(line[i])
			used[line[i]] = 1
		used[here] = 1
		if bends <= 0:
			kind[here] = LAMP
			lamps.append(here)
			continue
		bends -= 1
		var what := MIRROR
		if left[GLASS] > 0 and (path.size() > 0 or bends == 0) and rng.randf() < 0.5:
			what = GLASS
		elif left[DOUBLE] > 0 and rng.randf() < 0.6:
			what = DOUBLE
		if what != MIRROR:
			left[what] -= 1
		kind[here] = what
		path.append(here)
		# The side with more room is likelier.
		var side := 1 if rng.randf() * (_room(here, (go + 1) % 4, size) + _room(here, (go + 3) % 4, size)) < _room(here, (go + 1) % 4, size) else 3
		var out := (go + side) % 4
		var from := (go + 2) % 4
		if what == MIRROR:
			answer[here] = from if (from + 1) % 4 == out else out
		else:
			answer[here] = 0 if from ^ 1 == out else 1
		if what == GLASS:
			heads.append([here, go])
		heads.append([here, out])
	if left[DOUBLE] > 0 or left[GLASS] > 0:
		return {}
	var free := along.filter(func(cell: int) -> bool: return kind[cell] == EMPTY)
	for i in wanted.lamps:
		if free.is_empty():
			return {}
		var cell: int = free.pop_at(rng.randi_range(0, free.size() - 1))
		kind[cell] = LAMP
		lamps.append(cell)
	var turns := answer.duplicate()
	var goal := 0
	for i in path.size():
		var cell := path[i]
		if i == 0 or rng.randf() < 0.8:
			var off := rng.randi_range(1, faces(kind[cell]) - 1)
			turns[cell] = (answer[cell] + off) % faces(kind[cell])
			goal += faces(kind[cell]) - off
	# Mirrors that lead astray stand in line with the real ones.
	var near := []
	var rest := []
	for cell in kind.size():
		if kind[cell] == EMPTY and not used[cell]:
			var lined := path.any(func(other: int) -> bool: return other % size.x == cell % size.x or other / size.x == cell / size.x)
			(near if lined else rest).append(cell)
	for i in wanted.decoys + wanted.walls:
		var from: Array = rest if near.is_empty() or i >= wanted.decoys and not rest.is_empty() and rng.randf() < 0.5 else near
		if from.is_empty():
			break
		var cell: int = from.pop_at(rng.randi_range(0, from.size() - 1))
		if i < wanted.decoys:
			kind[cell] = DOUBLE if wanted.doubles > 0 and rng.randf() < 0.3 else MIRROR
			turns[cell] = rng.randi_range(0, faces(kind[cell]) - 1)
			answer[cell] = turns[cell]
		else:
			kind[cell] = WALL
	if trace(size, kind, answer, torch, way).lit.size() < lamps.size() or trace(size, kind, turns, torch, way).lit.size() * 2 > lamps.size():
		return {}
	return {"size": size, "kind": kind, "turns": turns, "answer": answer, "torch": torch, "way": way, "lamps": lamps, "goal": goal, "worth": 0.0}


static func _room(at: int, way: int, size: Vector2i) -> int:
	return [at / size.x, size.x - 1 - at % size.x, size.y - 1 - at / size.x, at % size.x][way]


## Tries each way to turn the pieces the light comes to: how many of them light
## every lamp, and which needs the fewest taps.
static func _search(made: Dictionary) -> Dictionary:
	var found := {"cost": made.goal, "best": {}, "ends": 0, "answers": 0, "steps": 0}
	_follow(made, found, {}, [[made.torch, made.way]], 0, {}, 0)
	return found


## `chosen` is how the pieces met so far are turned.
static func _follow(made: Dictionary, found: Dictionary, chosen: Dictionary, heads: Array, next: int, lit: Dictionary, spent: int) -> void:
	found.steps += 1
	if found.steps > MOST:
		return
	var size: Vector2i = made.size
	var kind: PackedByteArray = made.kind
	while next < heads.size() and next < 30:
		var at: int = heads[next][0]
		var go: int = heads[next][1]
		next += 1
		while true:
			at = beside(at, go, size)
			if at < 0:
				break
			var what := kind[at]
			if what == EMPTY:
				continue
			if what == LAMP:
				lit[at] = true
				continue
			if not turnable(what):
				break
			if chosen.has(at):
				for out in leave(what, chosen[at], go):
					heads.append([at, out])
				break
			var around := faces(what)
			for turn in around:
				var out := leave(what, turn, go)
				if out.is_empty():
					continue
				chosen[at] = turn
				var more := heads.duplicate()
				for to in out:
					more.append([at, to])
				_follow(made, found, chosen, more, next, lit.duplicate(), spent + posmod(turn - made.turns[at], around))
				chosen.erase(at)
			return
	found.ends += 1
	if lit.size() == made.lamps.size():
		found.answers += 1
		if spent < found.cost:
			found.cost = spent
			found.best = chosen.duplicate()
