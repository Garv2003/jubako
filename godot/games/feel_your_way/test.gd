extends RefCounted

const Game := preload("res://games/feel_your_way/feel_your_way.gd")
const Cave := preload("res://games/feel_your_way/cave.gd")

## Seconds a person keeps a wall in mind once it is dark again. A guess.
const MIND := {"10": 5.0, "20": 14.0, "24": 14.0, "50": 8.0}

## Set by tests/ages.gd to play with human limits.
var person: RefCounted
var rings := true
var _next := Vector2i(-1, -1)
var _wait := 0.0
var _room := -1
var _slip := 0.0
var _seen := {}  # where sleepers lie


## Only uses walls it has seen; any other side is taken for open.
func step(game: Node) -> void:
	_wait -= 1.0 / 60
	_slip -= 1.0 / 60
	if _room != game.room:
		_room = game.room
		_seen.clear()
		_next = Vector2i(-1, -1)
		_wait = 0.4
	var here: Vector2i = game.cell_of(game.pos)
	if _wait <= 0.0:
		_wait = 0.12 if person == null else person.limits.track + 0.05
		if person and person.slips():
			_slip = 1.2  # forgets about the sleepers
		_think(game, here)
	var steer := Vector2.ZERO
	if _next.x >= 0:
		steer = ((game.centre(_next) - game.pos) / (game.side * 0.25)).limit_length(1.0)
		# Round the corner by the middle of the cell.
		var off: Vector2 = game.centre(here) - game.pos
		var way := Vector2(_next - here)
		if way != Vector2.ZERO and absf(off.dot(way.orthogonal())) > game.side * 0.1:
			steer = (steer * 0.4 + off / (game.side * 0.25)).limit_length(1.0)
		if person:
			# The slower the eyes, the gentler the hand.
			var aim: Vector2 = game.centre(_next)
			if way != Vector2.ZERO and absf(off.dot(way.orthogonal())) > game.side * 0.2:
				aim = game.centre(here) + way * game.side * 0.25
			steer = (aim - game.pos) * person.pace() * 1.5 / Game.SPEED
	if person:
		steer = person.steer(steer)
	game.advance(1.0 / 60, steer)


func _knows(game: Node, wall: int) -> bool:
	if not game.known[wall]:
		return false
	return person == null or game.traces() or game.time - game.lit[wall] < game.glow() + MIND[person.age]


func _think(game: Node, here: Vector2i) -> void:
	var cave: Cave = game.cave
	var danger := {}
	if _slip <= 0.0:
		for thing in game.things:
			var far: float = game.spot(thing).distance_to(game.pos)
			if thing.state != Game.ASLEEP:
				danger[thing.cell] = true
				danger[thing.to] = true
				if thing.state == Game.WALKING or thing.state == Game.HOMING:
					# Grown-ups see one step farther ahead where it is going.
					var at: Vector2i = thing.to
					for ahead in 1 if person and person.age in ["10", "50"] else 2:
						for way in 4:
							if cave.is_open(at, way) and thing.far[cave.index(at + Cave.WAYS[way])] < thing.far[cave.index(at)]:
								at += Cave.WAYS[way]
								danger[at] = true
								break
			if far < game.side * 1.7 or thing.lit > 0.0:
				_seen[thing.home] = true
		danger.merge(_seen)
	var goal: Vector2i = cave.gem if game.has_gem and game._gem_lit > 0.0 else cave.door
	if here == goal:
		_next = goal
		return
	var way := _path(game, here, goal, danger)
	if way.is_empty():
		way = _path(game, here, cave.door, danger)
	if way.is_empty():
		# Shut in: away from whoever is nearest.
		var best := here
		var most := -1.0
		for turn in 4:
			if cave.is_open(here, turn):
				var to: Vector2i = here + Cave.WAYS[turn]
				var room := 0.0 if to in danger else 1.0
				for thing in game.things:
					if thing.state != Game.ASLEEP:
						room += minf(4.0, game.spot(thing).distance_to(game.centre(to)) / game.side)
				if room > most:
					most = room
					best = to
		_next = best if here in danger or most > 0.0 else here
		return
	_next = way[0]
	# A ring when the next steps are in the dark.
	var unsure := 0
	var at := here
	for i in mini(4, way.size()):
		for turn in 4:
			var wall := cave.wall_at(at, turn)
			if wall >= 0 and not _knows(game, wall):
				unsure += 1
		at = way[i]
	var awake: int = game.things.filter(func(thing: Dictionary) -> bool: return thing.state != Game.ASLEEP).size()
	if rings and unsure >= (3 if game.used < 2 else 4) and awake == 0 and game._since > 1.2:
		game.ring()


## Cells from here to there past what is known, empty if there is no way.
func _path(game: Node, from: Vector2i, to: Vector2i, danger: Dictionary) -> Array[Vector2i]:
	var cave: Cave = game.cave
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	var at := 0
	while at < queue.size() and not came.has(to):
		var here := queue[at]
		at += 1
		for turn in 4:
			var next: Vector2i = here + Cave.WAYS[turn]
			if not cave.inside(next) or came.has(next) or danger.has(next):
				continue
			var wall := cave.wall_at(here, turn)
			if wall >= 0 and _knows(game, wall):
				continue
			came[next] = here
			queue.append(next)
	var way: Array[Vector2i] = []
	if came.has(to):
		while to != from:
			way.push_front(to)
			to = came[to]
	return way


func pose(game: Node) -> void:
	for i in 7:
		game._next_room(i % 2 == 0, 0.5)
	game.rng.seed = 3
	for frame in 60 * 4:
		step(game)
	game.ring()
	for frame in 40:
		game.advance(1.0 / 60, Vector2.ZERO)


func run(t: RefCounted) -> void:
	_news(t)
	var rng := RandomNumberGenerator.new()
	var fewest := 99
	var slow := 0
	for number in 80:
		rng.seed = number
		var room := number % 40 + 1
		var began := Time.get_ticks_usec()
		var cave := Cave.new(room, rng, number % 2 == 0, rng.randf())
		slow = maxi(slow, Time.get_ticks_usec() - began)
		var far := cave.steps_to(cave.door, cave.homes)
		t.check(far[cave.index(cave.start)] < 999, "room %d has a way past all sleepers" % room)
		t.check(cave.gem.x < 0 or far[cave.index(cave.gem)] < 999, "room %d has a way to the gem" % room)
		if room > 20:
			fewest = mini(fewest, cave.homes.size())
	t.check(fewest >= 5, "late rooms have many sleepers, %d" % fewest)
	print("      slowest room %.1f ms" % (slow / 1000.0))
	var rooms: Array[int] = []
	for number in 3:
		var game: Node = t.play("feel_your_way", number, 45.0)
		rooms.append(game.room)
		game.free()
	rooms.sort()
	t.check(rooms[1] >= 5, "the bot passes four rooms, got %s" % [rooms])

	# Ringing on the spot brings them all.
	var lost := 0
	for number in 3:
		var game: Node = t.open("feel_your_way", number)
		for i in 5:
			game._next_room(false, 0.5)
		for frame in 60 * 40:
			if frame % 60 == 0:
				game.ring()
			game.advance(t.DT, Vector2.ZERO)
		lost += int(game.over)
		game.free()
	t.check(lost >= 2, "ringing without moving loses, %d of 3" % lost)

	var game: Node = t.open("feel_your_way", 5)
	t.check(game.things.is_empty(), "the first room is empty")
	game._next_room(false, 0.5)
	var thing: Dictionary = game.things[0]
	var before: int = game.worth()
	game.pos = game.centre(thing.cell) + Vector2(0, game.side * 1.2)
	var rang: Vector2i = game.cell_of(game.pos)
	game.ring()
	t.check(game.worth() == before - 1, "a ring costs a point")
	for frame in 30:
		game._spread(t.DT)
	t.check(thing.state == Game.WAKING and thing.goal == rang, "a ring wakes it, and it goes to look there")
	game.pos = game.centre(game.cave.start)
	for frame in 60 * 30:
		game._walk(thing, t.DT)
	t.check(thing.state == Game.ASLEEP and thing.cell == thing.home, "it goes home to sleep")
	# Walls hold, even against somebody who pushes at them.
	for frame in 600:
		game.safe = 9.0
		game.advance(t.DT, Vector2.from_angle(frame * 0.05))
		var at: Vector2 = game.pos - game.origin
		if at.x < 0.0 or at.y < 0.0 or at.x > game.cave.size.x * game.side or at.y > game.cave.size.y * game.side:
			t.check(false, "nobody leaves through a wall")
			break
	game.free()


## Gems, treats and other extras.
func _news(t: RefCounted) -> void:
	var game: Node = t.open("feel_your_way", 6)
	game._next_room(false, 0.5)
	game.safe = 0.0
	var thing: Dictionary = game.things[0]
	thing.state = Game.LOOKING
	thing.wait = 9.0
	for turn in 2:
		game.pos = game.spot(thing) + Vector2(game.side * 0.6, 0)
		game._passed(thing)
		game.pos = game.spot(thing) + Vector2(game.side * 3.0, 0)
		game._passed(thing)
	t.check(game.score == 1, "a narrow escape pays, once for each sleeper")
	game.free()


## For the menu picture.
func hero(game: Node) -> Vector2:
	return game.to_screen(game.pos)
