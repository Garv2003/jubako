extends RefCounted

const Level := preload("res://games/maze/level.gd")
const Marble := preload("res://games/maze/physics.gd")
const Maze := preload("res://games/maze/maze.gd")

## Set by tests/ages.gd to play with human limits; null plays perfectly.
var person: RefCounted
var _path: Array[Vector2] = []
var _for := -1


## Follows the shortest pit-free path.
func step(game: Node) -> void:
	if _for != game.level_index:
		_for = game.level_index
		_path = _route(game._level)
	if _path.size() > 1 and game.marble.pos.distance_to(_path[0]) < 0.45:
		_path.pop_front()
	# A person brakes: aim for a gentle speed towards the next corner.
	var way: Vector2 = (_path[0] - game.marble.pos).normalized() * 0.5
	if person:
		way = person.steer((way * 6.0 - game.marble.vel) * 0.18)
	game.advance(1.0 / 60, way)


## Every level must be finished inside par, without a fall or the marble sinking
## into a wall.
func run(t: RefCounted) -> void:
	_news(t)
	var sources := Level.load_all()
	t.check(sources.size() == 100, "100 levels")
	for source in sources:
		var level := Level.new(source)
		var result := _solve(level)
		t.check(result.ended == "won", "%s: %s" % [level.id, result.ended])
		t.check(result.seconds <= level.par, "%s: %.1fs is over par %.1f" % [level.id, result.seconds, level.par])
		t.check(result.overlap < 0.02, "%s: sank %.3f into a wall" % [level.id, result.overlap])

	var game: Node = t.play("maze", 1, 30.0)
	t.check(game.phase == Maze.Phase.WON, "the bot wins through the real game loop")
	game.free()


func _solve(level: Level) -> Dictionary:
	var route := _route(level)
	var marble := Marble.new()
	marble.pos = level.start
	var overlap := 0.0
	var next := 0
	for frame in 120 * 60:
		var target := route[mini(next, route.size() - 1)]
		marble.step_frame(level.walls, (target - marble.pos).normalized() * 0.55, 1.0 / 60)
		for wall in level.walls:
			var gap := marble.pos.distance_to(marble.pos.clamp(wall.position, wall.end))
			overlap = maxf(overlap, Marble.RADIUS - gap)
		if marble.pos.distance_to(target) < 0.45:
			next += 1
		var ended := "won" if level.won(marble.pos) else "fell" if level.fell(marble.pos) else ""
		if ended != "":
			return {"ended": ended, "seconds": (frame + 1) / 60.0, "overlap": overlap}
	return {"ended": "timed out", "seconds": 120.0, "overlap": overlap}


## Shortest pit-free path, as cell centres.
func _route(level: Level) -> Array[Vector2]:
	var from := Vector2i(level.start)
	var goal := Vector2i(level.goal)
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty() and not came.has(goal):
		var at: Vector2i = queue.pop_front()
		for way in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var to: Vector2i = at + way
			if not came.has(to) and level.grid[to.y][to.x] not in ["#", "O"]:
				came[to] = at
				queue.append(to)
	var route: Array[Vector2] = [level.goal]
	if came.has(goal):
		var at: Vector2i = came[goal]
		while at != from:
			route.push_front(Vector2(at) + Vector2(0.5, 0.5))
			at = came[at]
	return route


## Gems, treats and other extras.
func _news(t: RefCounted) -> void:
	var gems := 0
	for source in Level.load_all():
		var level := Level.new(source)
		var gem := Maze.gem_spot(level)
		if gem == Vector2.INF:
			continue
		gems += 1
		t.check(level.grid[int(gem.y)][int(gem.x)] not in ["#", "O", "S", "G"], "%s: the gem lies on free floor" % level.id)
	t.check(gems > 90, "nearly every level has a gem, %d" % gems)
	var game: Node = t.open("maze", 1)
	game.start_level(24)
	game.phase = Maze.Phase.PLAYING
	game._run = 9.0
	game.marble.pos = game.gem
	game.advance(t.DT, Vector2.ZERO)
	t.check(game.gem == Vector2.INF and game._run < 7.1, "a gem takes two seconds off")
	game.marble.pos = game._level.goal
	for frame in 60:
		game.advance(t.DT, Vector2.ZERO)
	t.check(game.phase == Maze.Phase.WON and game.hud.is_open(), "the level ends after the marble has rolled in")
	game.free()


## For the menu picture.
func hero(game: Node) -> Vector2:
	return game._stage.project(game._ball.position)
