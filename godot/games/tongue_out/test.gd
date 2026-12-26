extends "res://tests/trial.gd"

const Game := preload("res://games/tongue_out/tongue_out.gd")


func _init() -> void:
	id = "tongue_out"


func run(t: RefCounted) -> void:
	dt = 1.0 / 30
	var good: Dictionary = many(t, 5)
	t.check(good.share[0] >= 0.2, "a careful person wins often, %s" % good)
	t.check(good.longest < 66.0, "a minute, %s" % good)
	for way in ["mad", "hold", "idle"]:
		var bad: Dictionary = many(t, 1, way)
		t.check(bad.share[0] <= 0.1, "%s does not win, %s" % [way, bad])
	many(t, 1, "good", ["10", "24", "50", "24"])

	var game: Node = t.open(id, 4)
	fingers(t, game)
	_clear(game)
	_put(game, 0, Vector2(-0.3, 0.3))
	for seat: int in [0, 0]:
		game.seats._press(seat)
	for i in 300:
		game.advance(t.DT)
		_still(game)
		if game.carried[0] > 0 and game.seats.held[0]:
			game.seats._release(0)
			t.check(game.seats.points[0] == 0, "a catch counts when it is home")
	t.check(game.seats.points[0] == 1, "one fly, one point, %s" % [game.seats.points])

	# From both ends at once: nobody is the first.
	_clear(game)
	_put(game, 0, Vector2.ZERO)
	for seat: int in [2, 0]:
		game.seats._press(seat)
	for i in 200:
		game.advance(t.DT)
		_still(game)
		if game.carried[0] > 0:
			game.seats._release(0)
			game.seats._release(2)
	t.check(game.seats.points[0] == 2 and game.seats.points[2] == 1, "in the same frame both have it, %s" % [game.seats.points])

	_clear(game)
	_put(game, 0, Vector2(-0.4, 0.4))
	_put(game, Game.FLIES + 1, Vector2(-0.1, 0.1))
	game.seats._press(0)
	for i in 60:
		game.advance(t.DT)
		_still(game)
	t.check(game.hiccup[0] > 0.0 and game.carried[0] == 0 and game.seats.points[0] == 2, "a wasp costs the catch")
	game.seats._release(0)
	game.seats._press(0)
	t.check(game.does[0] != Game.OUT, "nobody stretches with hiccups")
	game.seats._release(0)

	# A tongue whose finger was lost comes back by itself.
	_clear(game)
	game.seats._press(3)
	for i in 60 * 4:
		game.advance(t.DT)
	t.check(game.does[3] == Game.REST and game.reach[3] == 0.0, "a lost finger does not block a frog")

	# The same finger comes down in another corner, and the old one is let go.
	game.seats._release(3)
	for corner: int in [1, 3]:
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.position = game.seats.corner(corner)
		touch.pressed = true
		game.seats._unhandled_input(touch)
		game._unhandled_input(touch)
	t.check(game.seats.held == [false, false, false, true], "a lost release is made good, %s" % [game.seats.held])
	var second := InputEventScreenTouch.new()
	second.index = 1
	second.position = game.seats.corner(3)
	second.pressed = true
	game.seats._unhandled_input(second)
	game._unhandled_input(second)
	second.pressed = false
	game.seats._unhandled_input(second)
	t.check(game.seats.held[3], "two fingers on one corner: one may go")
	game.seats._notification(Node.NOTIFICATION_PAUSED)
	t.check(game.seats.held.count(true) == 0, "a pause lets go of everything")
	game.free()


var _spots := {}


func _clear(game: Node) -> void:
	_spots.clear()
	game.clock = 1.0
	for seat in 4:
		game.turn[seat] = 0.0
		game.does[seat] = Game.REST
		game.reach[seat] = 0.0
		game.hiccup[seat] = 0.0
		game.carried[seat] = 0
	for i in game.kinds.size():
		game.age[i] = -1000.0


func _put(game: Node, i: int, spot: Vector2) -> void:
	_spots[i] = spot
	game.at[i] = spot
	game.by[i] = Vector2.ZERO
	game.age[i] = 9.0


## Keeps what was put there where it is, until it is caught.
func _still(game: Node) -> void:
	for i: int in _spots:
		if game.age[i] > 1.0:
			game.at[i] = _spots[i]
			game.by[i] = Vector2.ZERO
		else:
			game.age[i] = -1000.0


func pose(game: Node) -> void:
	for i in 60 * 40:
		step(game)
		if game.clock > 12.0 and game.does.count(Game.REST) <= 1 and game.carried.max() > 0:
			break
