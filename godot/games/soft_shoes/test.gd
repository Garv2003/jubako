extends RefCounted

const Save := preload("res://shared/save.gd")
const Game := preload("res://games/soft_shoes/soft_shoes.gd")
const Room := preload("res://games/soft_shoes/room.gd")

## Set to play like somebody who sees the room for the first time. They watch the
## guards, think a few steps ahead and guess the time a little wrong.
var person: RefCounted
## A weaker kind of newcomer, who only looks one moment ahead, goes straight for
## the nearest cake and never learns a guard's round.
var glances := false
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


## What a person can do: how many half seconds they think ahead once they have
## watched the guards for a while, and how far out they guess a guard's round.
const WIT := {"10": [4, 0.5], "20": [8, 0.3], "24": [8, 0.3], "50": [6, 0.35]}

static var _known := {}  # room text -> what each guard watches

var _next := Vector2i(-1, -1)
var _look := 0.0
var _slip := 0.0
var _rows: Array = []
var _shy := PackedFloat32Array()  # how often each square is watched
var _goal := -1  # a cake, or 3 for the door
var _far := PackedFloat32Array()  # from every square to the goal
var _closest := INF
var _stuck := 0.0
var _rng := RandomNumberGenerator.new()


func _guess(game: Node) -> void:
	if _for != game.room:
		_for = game.room
		_rng.seed = hash([person.age, game.level])
		_meet(game.room)
		_goal = -1
	_look -= 1.0 / 60
	_slip -= 1.0 / 60
	_stuck += 1.0 / 60
	var here := Vector2i(game.pos / Room.SIDE)
	if _look <= 0.0:
		_look = person.limits.track + 0.1
		if person.slips():
			_slip = 0.7  # walks on without looking
		_next = _glance(game, here) if glances else _choose(game, here)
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
func _in_view(game: Node, at: Vector2i, ahead: float) -> bool:
	for guard: int in game.clocks.size():
		var asleep: bool = game.is_asleep(guard)
		for part: float in [0.0, 0.5, 1.0]:
			var view: Vector3 = game.room.where(guard, game.clocks[guard] + part * ahead)
			var by := Room.middle(at)
			if by.distance_to(Vector2(view.x, view.y)) < 75.0:
				return true
			if not asleep and game.room.mark_at(by) != Room.BUSH and game.room.sees(view, by, 0.15):
				return true
	return false


func _glance(game: Node, here: Vector2i) -> Vector2i:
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
			if _slip > 0.0 or not _in_view(game, cell, ahead):
				return cell
			break
		for way: Vector2i in Room.WAYS:
			var to := cell + way
			if not game.room.is_wall(to) and game.room.mark_at(Room.middle(to)) != Room.CREAK and not came.has(to) and (to != game.room.door or game.cakes() >= take):
				came[to] = cell
				queue.append(to)
	if not _in_view(game, here, ahead):
		return here
	for way: Vector2i in Room.WAYS:
		if not game.room.is_wall(here + way) and not _in_view(game, here + way, ahead + 0.6) and here + way != game.room.door:
			return here + way
	return here


func _meet(room: Room) -> void:
	var name := room.text()
	if not _known.has(name):
		_known[name] = range(room.guards.size()).map(room.looks)
	_rows = _known[name]
	_shy.resize(room.walls.size())
	_shy.fill(0.0)
	for row in room.watched(_rows):
		for i in row.size():
			_shy[i] += float(row[i]) / Room.BEATS


## How far it is to the goal, when squares that are often watched count more.
func _measure(room: Room, caution: float) -> void:
	var to: Vector2i = room.door if _goal == 3 else room.cakes[_goal]
	_far.resize(room.walls.size())
	_far.fill(INF)
	_far[to.y * Room.SIZE.x + to.x] = 0.0
	var open: Array[Vector2i] = [to]
	while not open.is_empty():
		var cell: Vector2i = open.pop_front()
		var i := cell.y * Room.SIZE.x + cell.x
		var cost := _far[i] + 1.0 + _shy[i] * caution
		for way: Vector2i in Room.WAYS:
			var other := cell + way
			var k := other.y * Room.SIZE.x + other.x
			if not room.is_wall(other) and room.marks[k] != Room.CREAK and other != room.door and cost < _far[k] - 0.001:
				_far[k] = cost
				open.append(other)
	_closest = INF
	_stuck = 0.0


## Goes for the cake that looks nearest. Whoever gets no further for a while
## tries another cake, or another way round.
func _aim(game: Node, here: Vector2i) -> void:
	var wants_door: bool = game.cakes() >= take
	var lost: bool = _goal < 0 or _tries != game.tries or _goal < 3 and (game.taken[_goal] or wants_door)
	if not lost and _stuck < 14.0:
		return
	var caution := 3.0 if _tries != game.tries or _stuck < 14.0 else _rng.randf_range(0.0, 8.0)
	_tries = game.tries
	var last := _goal if _stuck >= 14.0 else -1
	var best := -1
	var least := INF
	for i in 4:
		if i < 3 and (wants_door or game.taken[i]) or i == 3 and not wants_door:
			continue
		_goal = i
		_measure(game.room, caution)
		var far := _far[here.y * Room.SIZE.x + here.x] + (30.0 if i == last else 0.0) + _rng.randf() * 4.0
		if far < least:
			least = far
			best = i
	_goal = maxi(best, 0)
	_measure(game.room, caution)


func _choose(game: Node, here: Vector2i) -> Vector2i:
	_aim(game, here)
	var room: Room = game.room
	var wide := Room.SIZE.x
	var first := here.y * wide + here.x
	if _slip > 0.0:
		for way: Vector2i in Room.WAYS:
			if not room.is_wall(here + way) and _far[first + way.x + way.y * wide] < _far[first]:
				return here + way
	# Until they have seen a whole round they only trust what they see now.
	var deep: int = WIT[person.age][0] if game.spent > 9.0 else 3
	var beats := []
	for i in _rows.size():
		beats.append(roundi(game.clocks[i] / Room.BEAT + _rng.randfn() * WIT[person.age][1]))
	var seen := func(cell: int, step: int) -> bool:
		for i in _rows.size():
			if _rows[i][posmod(beats[i] + (0 if game.heard[i] > 0.0 else step), Room.BEATS)][cell]:
				return true
		return false
	# Every square that can be reached unseen in so many half seconds, with the
	# first step of the way there.
	var now := {first: first}
	var best := first
	var least := INF
	for step in deep:
		var later := {}
		for cell: int in now:
			for way: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
				var to := Vector2i(cell % wide, cell / wide) + way
				var k := to.y * wide + to.x
				if room.is_wall(to) or _far[k] == INF or later.has(k) or seen.call(k, step) and step > 0 or seen.call(k, step + 1):
					continue
				later[k] = k if step == 0 else now[cell]
				if _far[k] == 0.0:
					return Vector2i(later[k] % wide, later[k] / wide)
		if later.is_empty():
			break
		now = later
		if step == deep - 1:
			for cell: int in now:
				var worth := _far[cell] + _shy[cell] * 1.5
				if worth < least:
					least = worth
					best = now[cell]
	if least == INF:
		# Nowhere is safe for long: away to the square that is watched least.
		for cell: int in now:
			if _shy[cell] < least:
				least = _shy[cell]
				best = now[cell]
	elif least < _closest - 0.9:
		_closest = least
		_stuck = 0.0
	return Vector2i(best % wide, best / wide)


func pose(game: Node) -> void:
	game.deal(17)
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
	_news(t)
	var many := Game.list().size()
	t.check(many >= 60, "there are 60 rooms or more, got %d" % many)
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
	_things(t, game)
	_help(t, game)
	game.free()


## Bushes, rugs, creaking boards and sleepers, in a room made for them.
func _things(t: RefCounted, game: Node) -> void:
	var rows := ["....D......", "...........", "ccc........", "...........", "...........", "...........", "...h.......", "...........", ".rrr...k...", "...........", "...........", "...........", "...........", "...........", "...........", "S.........."]
	game.room = Room.new("".join(rows) + "|3,3,x,1,1,0;8,8,z,1")
	game._begin()
	t.check(game.room.text() == "".join(rows) + "|3,3,x,1,1,0;8,8,z,1", "a room is written as it was read")
	game.pos = Room.middle(Vector2i(3, 5))
	for frame in 10:
		game.advance(t.DT, Vector2.ZERO)
	t.check(game.sure[0] > 0.0, "in the open one is seen")
	game._begin()
	game.pos = Room.middle(Vector2i(3, 6)) + Vector2(0, 5)
	for frame in 90:
		game.advance(t.DT, Vector2(0.05, 0) if frame % 2 else Vector2(-0.05, 0))
	t.check(game._hid and game.sure[0] <= 0.0 and game.back <= 0.0, "but not in a bush")
	game._begin()
	game.pos = Room.middle(Vector2i(7, 9))
	for frame in 40:
		game.advance(t.DT, Vector2.ZERO)
	t.check(game.is_asleep(1) and game.back <= 0.0, "a sleeper sees nothing")
	game._begin()
	game.pos = Room.middle(Vector2i(2, 8))
	for frame in 40:
		game._move(t.DT, Vector2(1, 0) if frame % 2 else Vector2(-1, 0))
	t.check(game.heard[0] <= 0.0 and game.heard[1] <= 0.0, "a rug swallows loud steps")
	game.pos = Room.middle(Vector2i(6, 8))
	for frame in 60:
		game._move(t.DT, Vector2(0.4, 0))
	t.check(game.heard[1] > 0.0 and not game.is_asleep(1), "a cracked board wakes a sleeper")


func _help(t: RefCounted, game: Node) -> void:
	game.deal(12)
	t.check(not game.offers_way() and not game.offers_skip(), "nobody is helped at once")
	game.tries = 4
	game.advance(t.DT, Vector2.ZERO)
	t.check(game._show_way.visible and not game._skip.visible, "the fourth try offers the way")
	for frame in 170:
		game._study()
	game.show_way()
	var frames := 0
	while frames < 60 * 60 and not game.done and game.back <= 0.0:
		frames += 1
		var steer := Vector2.ZERO
		if not game.lead.is_empty():
			var to := Room.middle(Vector2i(game.lead[0] % Room.SIZE.x, game.lead[0] / Room.SIZE.x))
			steer = ((to - game.pos) / 12.0).limit_length(1.0) * 0.42
		game.advance(t.DT, steer)
	t.check(game.done and game.cakes() >= 1, "the spots lead out unseen, with a cake")
	game.hud._close_panel(true)
	game.deal(200)
	game.skip()
	t.check(game.level == 200, "no skipping at once")
	game.tries = 6
	game.advance(t.DT, Vector2.ZERO)
	t.check(game._skip.visible, "the sixth try offers the next room")
	game.skip()
	t.check(game.level == 201 and Save.best("soft_shoes") == 200 and game.tries == 1, "and that opens it")


## Gems, treats and other extras.
func _news(t: RefCounted) -> void:
	var game: Node = t.open("soft_shoes", 1)
	game.deal(7)
	var here: Vector3 = game.view(0)
	game.pos = Vector2(here.x, here.y) + Vector2(0, 150)
	game.meow()
	t.check(game.heard[0] > 0.0 and game.noise[0] == game.pos, "a meow draws a guard's eyes")
	game.taken.assign([true, false, true])
	game.last_cake = 2
	game.back = 0.01
	game.advance(t.DT, Vector2.ZERO)
	t.check(game.taken == [true, false, false] and game.tries == 2, "being seen costs only the last cake")
	game.free()


## For the menu picture.
func hero(game: Node) -> Vector2:
	return game.to_screen(game.pos)
