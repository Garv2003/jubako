extends RefCounted

const Game := preload("res://games/soft_shoes/soft_shoes.gd")
const Room := preload("res://games/soft_shoes/room.gd")

## Set to play like somebody who sees the room for the first time: goes for the
## nearest cake, looks a moment ahead, and steps out of a view that comes near.
var person: RefCounted
var want := 7
var take := 3  # cakes a person goes for
var _way: Array[Vector2i] = []
var _for: Room
var _time := 0.0
var _tries := 0


## Walks the silent way that Room.plan() found, square by square in time.
func step(game: Node) -> void:
	if person:
		_guess(game)
		return
	if _for != game.room or _tries != game.tries:
		_for = game.room
		_tries = game.tries
		_time = 0.0
		_way = game.room.plan(want)
	if game.back <= 0.0:
		_time += 1.0 / 60
	if _way.is_empty():
		game.advance(1.0 / 60, Vector2.ZERO)
		return
	var beat := mini(int(_time / Room.BEAT), _way.size() - 1)
	var part := clampf(_time / Room.BEAT - beat, 0.0, 1.0)
	var to := Room.middle(_way[beat]).lerp(Room.middle(_way[mini(beat + 1, _way.size() - 1)]), part)
	var gap: Vector2 = to - game.pos
	var steer := (gap / 12.0).limit_length(1.0) * 0.42
	game.advance(1.0 / 60, steer)


var _next := Vector2i(-1, -1)
var _look := 0.0
var _slip := 0.0


func _guess(game: Node) -> void:
	_look -= 1.0 / 60
	_slip -= 1.0 / 60
	var here := Vector2i(game.pos / Room.SIDE)
	if _look <= 0.0:
		_look = person.limits.track + 0.1
		if person.slips():
			_slip = 0.7  # walks on without looking
		_next = _choose(game, here)
	var steer := Vector2.ZERO
	if _next.x >= 0 and game.back <= 0.0:
		var gap: Vector2 = Room.middle(_next) - game.pos
		var off: Vector2 = Room.middle(here) - game.pos
		var way := Vector2(_next - here)
		if way != Vector2.ZERO and absf(off.dot(way.orthogonal())) > 9.0:
			gap = off + way * 8.0
		steer = (gap / 24.0).limit_length(1.0) * 0.42
	game.advance(1.0 / 60, person.steer(steer / 0.42) * 0.42)


## Squares in view now or a moment from now.
func _watched(game: Node, at: Vector2i, ahead: float) -> bool:
	for guard: int in game.clocks.size():
		for part: float in [0.0, 0.5, 1.0]:
			var view: Vector3 = game.room.where(guard, game.clocks[guard] + part * ahead)
			var from := Vector2(view.x, view.y)
			var by := Room.middle(at)
			if by.distance_to(from) < 75.0 or game.room.sees(view, by, 0.15):
				return true
	return false


func _choose(game: Node, here: Vector2i) -> Vector2i:
	var ahead: float = {"10": 0.7, "20": 1.4, "24": 1.4, "50": 1.2}[person.age] if _slip <= 0.0 else 0.0
	var came := {here: here}
	var queue: Array[Vector2i] = [here]
	var at := 0
	while at < queue.size():
		var cell := queue[at]
		at += 1
		var found: bool = cell == game.room.door and game.cakes() >= take
		for i in 3:
			found = found or cell == game.room.cakes[i] and not game.taken[i]
		if found:
			while came[cell] != here:
				cell = came[cell]
			if _slip > 0.0 or not _watched(game, cell, ahead):
				return cell
			break
		for way: Vector2i in Room.WAYS:
			var to := cell + way
			if not game.room.is_wall(to) and not came.has(to) and (to != game.room.door or game.cakes() >= take):
				came[to] = cell
				queue.append(to)
	if not _watched(game, here, ahead):
		return here
	for way: Vector2i in Room.WAYS:
		if not game.room.is_wall(here + way) and not _watched(game, here + way, ahead + 0.6) and here + way != game.room.door:
			return here + way
	return here


func pose(game: Node) -> void:
	game.deal(14)
	for frame in 60 * 9:
		step(game)


## Plays a room from its first to its last step. True if nobody saw anything and
## all the cakes wanted are taken.
func clean(t: RefCounted, level: int, cakes := 7) -> bool:
	var game: Node = t.open("soft_shoes")
	game.deal(level)
	want = cakes
	_for = null
	for frame in 60 * 100:
		step(game)
		if game.done or game.tries > 1:
			break
	var good: bool = game.done and game.tries == 1 and (cakes != 7 or game.cakes() >= take)
	game.free()
	return good


func run(t: RefCounted) -> void:
	var many := Game.list().size()
	t.check(many >= 60, "there are 60 rooms, got %d" % many)
	for level in range(1, many + 1):
		var room := Game.room_for(level)
		t.check(room.cakes.size() == 3 and room.start != room.door, "room %d is whole" % level)
		for guard in room.guards.size():
			for part in 32:
				var at := room.where(guard, part * 0.5)
				if room.is_wall(Vector2i(Vector2(at.x, at.y) / Room.SIDE)):
					t.check(false, "guard %d of room %d walks in the open" % [guard, level])
					break
	# Every room was played by generate.gd; a few are played here for real.
	for level in [1, 40, many + 5]:
		t.check(clean(t, level), "room %d can be left with three cakes, unseen" % level)

	var game: Node = t.open("soft_shoes")
	game.deal(2)
	var view: Vector3 = game.view(0)
	t.check(game.cakes() == 0, "a room begins without cakes")
	game.pos = Vector2(view.x, view.y) + Vector2.from_angle(view.z) * 60.0
	for frame in 30:
		if game.back <= 0.0:
			game.advance(t.DT, Vector2.ZERO)
	t.check(game.back > 0.0, "standing in front of a guard is seen")
	for frame in 80:
		game.advance(t.DT, Vector2.ZERO)
	t.check(game.tries == 2 and game.pos == Room.middle(game.room.start), "and only the room starts again")
	var guard: Vector3 = game.view(0)
	game.pos = Vector2(guard.x, guard.y) - Vector2.from_angle(guard.z) * 100.0
	for frame in 20:
		game._move(t.DT, Vector2(0.4, 0.0) if frame % 2 else Vector2(-0.4, 0.0))
	t.check(game.heard[0] <= 0.0, "soft steps are silent")
	for frame in 20:
		game._move(t.DT, Vector2(1, 0) if frame % 2 else Vector2(-1, 0))
	t.check(game.heard[0] > 0.0, "loud ones are heard")
	game._begin()
	game.pos = Room.middle(game.room.door)
	game.advance(t.DT, Vector2.ZERO)
	t.check(not game.done, "no cake, no door")
	game.free()
