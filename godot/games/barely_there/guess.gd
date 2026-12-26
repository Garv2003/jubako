extends RefCounted
## What one player who is not a person believes: where the other one may be, and
## where it stands itself, which it can lose count of. It knows only what the
## screen has shown. The computer and the simulated people of the tests use it.

const Room := preload("res://games/barely_there/room.gd")
const WAYS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var ponder := 0.3  # seconds between decisions
var sure := 0.25  # chance of a hit that is worth a throw
var muddle := 0.05  # chance to lose count at every step
var blur := 0.1  # how much luck is in the choice of a way

var me := Vector2i.ZERO  # where it thinks it stands
var maybe := PackedFloat32Array()  # for every tile, that the other one is there
var wait := 0.0
var steps := 0  # still to go the same way
var way := Vector2i.ZERO


func begin(at: Vector2i, other: Vector2i) -> void:
	me = at
	saw(other)
	wait = 0.7
	steps = 0


func saw(at: Vector2i) -> void:
	maybe.resize(Room.WIDE * Room.TALL)
	maybe.fill(0.0)
	maybe[at.y * Room.WIDE + at.x] = 1.0


## Time for one step has passed: the other one may have taken it.
func spread(room: Room) -> void:
	var now := PackedFloat32Array()
	now.resize(maybe.size())
	for i in maybe.size():
		var share := maybe[i]
		if share < 0.0005:
			continue
		var at := Vector2i(i % Room.WIDE, i / Room.WIDE)
		now[i] += share * 0.4
		for by in WAYS:
			var to := at + by if room.is_free(at + by) else at
			now[to.y * Room.WIDE + to.x] += share * 0.15
	maybe = now


## The other one is surely not in this column.
func not_in(column: int) -> void:
	for y in Room.TALL:
		maybe[y * Room.WIDE + column] = 0.0
	_even()


func _even() -> void:
	var sum := 0.0
	for share in maybe:
		sum += share
	if sum < 0.02:
		maybe.fill(1.0 / maybe.size())
		return
	for i in maybe.size():
		maybe[i] /= sum


## A throw from here this way: the chance that it meets the other one.
func chance(room: Room, from: Vector2i, by: Vector2i) -> float:
	var sum := 0.0
	var at := from + by
	while room.is_free(at):
		sum += maybe[at.y * Room.WIDE + at.x]
		at += by
	return sum


## Which way to step next: towards a likely throw, and out of a straight line
## if the other one has just seen this one.
func choose(room: Room, rng: RandomNumberGenerator, known: bool) -> Vector2i:
	var best := Vector2i.ZERO
	var most := -INF
	for by in WAYS:
		var to := me + by
		if not room.is_free(to):
			continue
		var value := chance(room, to, by) + rng.randf() * blur
		# Nearer is better, up to a point.
		for i in maybe.size():
			if maybe[i] > 0.02:
				var far := absi(i % Room.WIDE - to.x) + absi(i / Room.WIDE - to.y)
				value -= maybe[i] * absf(far - 3.0) * 0.05
		if known:
			for back in WAYS:
				value -= chance(room, to, back) * 0.6
		if value > most:
			most = value
			best = by
	return best
