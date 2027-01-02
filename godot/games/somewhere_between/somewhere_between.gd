extends Node2D
## Somewhere Between: a line runs between two opposites. One person sees where
## the steps are hidden and names one thing that belongs there. The others put
## pins on the line; then the steps rise and show who came close.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Pass := preload("res://shared/pass.gd")
const Page := preload("res://shared/page.gd")
const Shapes := preload("res://shared/shapes.gd")
const Marks := preload("res://shared/marks.gd")
const Evening := preload("res://shared/evening.gd")
const Pairs := preload("res://games/somewhere_between/pairs.gd")

const TEAMS_FROM := 6
const REACH := [17.0, 10.0, 4.0]  # half widths of the three steps, of 100
const APART := 5.0  # pins stand at least this far from each other
const EDGE := 8.0  # the middle of the steps keeps this far from the ends
const RISE := 0.8
const RIVALS := 1  # points for the rivals when their pin is closer

enum Phase { NONE, SECRET, PIN, RISE, POINTS }

var rng := RandomNumberGenerator.new()
var phase := Phase.NONE
var ends: Array = ["", ""]
var target := 50.0
var pins: Array = []  # [who, or the team, and where], in the order they were put
var at := 50.0  # the pin that is being moved
var order: Array[int] = []
var turn := 0

var hud := Hud.new()
var pass_round := Pass.new()
var _fair := Evening.Fair.new()
var _deck: Evening.Deck
var _time := 0.0
var _gains := {}
var _finger := -1


func _ready() -> void:
	hud.setup(self, "somewhere_between", "IN BETWEEN", "WHERE DOES IT BELONG?")
	Shapes.prepare(self)
	pass_round.setup(hud, "One sees a secret spot on a line\nand names a thing that belongs there\nThe others pin where that might be", 3, TEAMS_FROM)
	pass_round.started.connect(_begin)
	pass_round.opened.connect(_opened)
	_deck = Evening.Deck.new("opposites", Pairs.LIST, rng)
	get_viewport().size_changed.connect(queue_redraw)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	ends = ["", ""]
	pins.clear()
	_go(Phase.NONE)
	pass_round.lobby()


func _go(to: Phase) -> void:
	phase = to
	_time = 0.0
	_finger = -1
	queue_redraw()


func rounds() -> int:
	return 3 if pass_round.people == 3 else (2 if pass_round.people <= 5 else 1)


func private() -> bool:
	return phase == Phase.SECRET


func _begin() -> void:
	order = Evening.turns(pass_round.people, pass_round.teams, rounds())
	_fair.begin(pass_round, 2 if pass_round.teams else pass_round.people)
	turn = 0
	_next_turn()


func _next_turn() -> void:
	ends = _deck.next()
	target = rng.randf_range(EDGE, 100.0 - EDGE)
	pins.clear()
	_go(Phase.SECRET)
	pass_round.hand(order[turn])


func _opened() -> void:
	hud.message.text = "Name one thing"
	pass_round.offer("Think of a thing that belongs on the steps", [["Other opposites", again], ["Hide it, I have one", _hide, Ui.Kind.ACCENT]])
	queue_redraw()


## Other opposites with the same hidden spot, so nobody fishes for an easy one.
func again() -> void:
	ends = _deck.next()
	_opened()


func _hide() -> void:
	_go(Phase.PIN)
	_ask()
	if turn == 0:
		hud.show_hint("Player %d: say your thing aloud, no numbers" % (order[turn] + 1))


## Who puts pins, in turn: everybody else, or first the team and then the rivals.
func pinners() -> Array:
	if pass_round.teams:
		return [Pass.team_of(order[turn]), 1 - Pass.team_of(order[turn])]
	return range(1, pass_round.people).map(func(i: int) -> int: return (order[turn] + i) % pass_round.people)


func _ask() -> void:
	at = free_spot(50.0)
	var who: int = pinners()[pins.size()]
	var list := [["Pin it here", put, Ui.Kind.ACCENT]]
	if not pins.is_empty():
		list.append(["Take the last pin back", undo])
	hud.message.text = Pass.TEAMS[who] if pass_round.teams else "Player %d" % (who + 1)
	var line := "Slide your pin along the line"
	if pass_round.teams:
		line = "Talk it over, then slide the pin" if pins.is_empty() else "Rivals: %d point if you are closer" % RIVALS
	pass_round.offer(line, list)
	queue_redraw()


## The nearest place that keeps clear of the other pins.
func free_spot(wanted: float) -> float:
	wanted = clampf(wanted, 0.0, 100.0)
	var best := -1000.0
	var tries: Array[float] = [wanted]
	for pin: Array in pins:
		tries.append(pin[1] - APART)
		tries.append(pin[1] + APART)
	for spot in tries:
		if spot < 0.0 or spot > 100.0 or absf(spot - wanted) >= absf(best - wanted):
			continue
		if pins.all(func(pin: Array) -> bool: return absf(pin[1] - spot) >= APART - 0.01):
			best = spot
	return best


func move(to: float) -> void:
	var spot := free_spot(to)
	if phase != Phase.PIN or is_equal_approx(spot, at):
		return
	if int(spot / 5.0) != int(at / 5.0):
		hud.play("tick", 0.8 + spot * 0.008)
	at = spot
	queue_redraw()


func put() -> void:
	pins.append([pinners()[pins.size()], at])
	hud.play("hit", 1.2)
	if pins.size() < pinners().size():
		_go(Phase.PIN)
		_ask()
		return
	_go(Phase.RISE)
	hud.message.text = "And it is..."
	pass_round.offer("", [])
	hud.play("whoosh", 0.8)


func undo() -> void:
	if not pins.is_empty() and phase == Phase.PIN:
		var last: float = pins.pop_back()[1]
		_ask()
		move(last)


static func points_for(distance: float) -> int:
	var points := 0
	for reach: float in REACH:
		points += int(distance <= reach)
	return points


func _score() -> void:
	_gains = {}
	if pass_round.teams:
		_gains[pins[0][0]] = points_for(absf(pins[0][1] - target))
		if absf(pins[1][1] - target) < absf(pins[0][1] - target):
			_gains[pins[1][0]] = RIVALS
	else:
		var best := 0
		for pin: Array in pins:
			_gains[pin[0]] = points_for(absf(pin[1] - target))
			best = maxi(best, _gains[pin[0]])
		# A good clue is worth as much as the best pin.
		_gains[order[turn]] = best
	var all := 0
	for who: int in _gains:
		pass_round.score(who, _gains[who])
		all += _gains[who]
	_fair.turn_done(pass_round)
	_deck.keep()
	turn += 1
	_go(Phase.POINTS)
	hud.play("great" if all > 0 else "bad")
	hud.message.text = "Close!" if all > 0 else "Far off"
	if turn == order.size():
		pass_round.offer("", [["See who won", pass_round.finish, Ui.Kind.ACCENT]])
	else:
		pass_round.offer("Turn %d of %d. Only full rounds count" % [turn + 1, order.size()],
			[["End here", stop], ["Player %d" % (order[turn] + 1), _next_turn, Ui.Kind.ACCENT]], 2)


func stop() -> void:
	_fair.stop(pass_round)


func advance(delta: float) -> void:
	if hud.is_open():
		return
	pass_round.advance(delta)
	if phase == Phase.RISE:
		_time += delta
		queue_redraw()
		if _time >= RISE:
			_score()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))


func refresh() -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if phase != Phase.PIN or pass_round.covering or hud.is_open():
		return
	if event is InputEventScreenTouch:
		if event.pressed and _finger < 0 and _stage().grow(20).has_point(event.position):
			_finger = event.index
			move(_value(event.position.x))
		elif not event.pressed and event.index == _finger:
			_finger = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		move(_value(event.position.x))
	else:
		for way in [["ui_left", -1.0], ["ui_right", 1.0]]:
			if event.is_action_pressed(way[0], true):
				_step(way[1])
				get_viewport().set_input_as_handled()


## One step with the keys, over a pin that is in the way.
func _step(way: float) -> void:
	var before := at
	move(at + way)
	if is_equal_approx(before, at) or (at - before) * way < 0.0:
		at = before
		for pin: Array in pins:
			if absf(pin[1] - before) < APART + 1.0 and (pin[1] - before) * way > 0.0:
				move(pin[1] + way * APART)
				if (at - before) * way < 0.0:
					at = before
	queue_redraw()


func _stage() -> Rect2:
	return Page.stage(hud, 2)


func _x(value: float) -> float:
	var room: Rect2 = hud.area()
	return room.position.x + 30.0 + (room.size.x - 60.0) * value / 100.0


func _value(x: float) -> float:
	var room: Rect2 = hud.area()
	return (x - room.position.x - 30.0) / (room.size.x - 60.0) * 100.0


func _draw() -> void:
	if pass_round.covering or pass_round.waiting or phase == Phase.NONE:
		return
	var room := _stage()
	var ends_top := room.position.y + 20.0
	var y := room.position.y + room.size.y * 0.66
	if phase == Phase.POINTS:
		y = room.position.y + 408.0
	# The two opposites, each over its end of the line.
	var wide := room.size.x / 2.0 - 16.0
	for side in 2:
		var box := Rect2(room.position.x + side * (wide + 32.0), ends_top, wide, 130)
		Shapes.bar(self, box, 24.0, Color.WHITE)
		if side == 0:
			Shapes.bar(self, box.grow(-5), 20.0, Color.BLACK)
		Evening.large(self, box.get_center(), ends[side], box.size - Vector2(30, 24), Color.WHITE if side == 0 else Color.BLACK, 56)
	if phase == Phase.SECRET:
		_steps(y, 1.0)
	elif phase == Phase.RISE:
		_steps(y, smoothstep(0.0, 1.0, _time / RISE))
	elif phase == Phase.POINTS:
		_steps(y, 1.0)
	_line(y)
	# First every needle and then every head, so that no needle crosses a head.
	for head in [false, true]:
		for i in pins.size():
			_pin(y, pins[i][1], pins[i][0], false, i, head)
		if phase == Phase.PIN and pins.size() < pinners().size():
			_pin(y, at, pinners()[pins.size()], true, pins.size(), head)
	if phase == Phase.POINTS:
		var top := y + 140.0
		var rest := Page.stage(hud, 1)
		Evening.board(self, Rect2(rest.position.x, top, rest.size.x, rest.end.y - top), pass_round, _gains)


## Hollow at the left end, solid at the right, with a small mark at every tenth.
func _line(y: float) -> void:
	draw_rect(Rect2(_x(0), y - 5, _x(100) - _x(0), 10), Color.WHITE)
	for i in 11:
		draw_rect(Rect2(_x(i * 10) - 2, y - (20 if i % 5 == 0 else 13), 4, 40 if i % 5 == 0 else 26), Color.WHITE)


## Three steps under the line, the deepest one worth most.
func _steps(y: float, grown: float) -> void:
	var marks := []
	for i in 3:
		var left := maxf(_x(target - REACH[i]), _x(0))
		var right := minf(_x(target + REACH[i]), _x(100))
		var deep := (i + 1) * 44.0 * grown
		draw_rect(Rect2(left, y, right - left, deep), Ui.ACCENT)
		draw_rect(Rect2(left + 4, y, right - left - 8, maxf(0.0, deep - 4)), Color.BLACK if i < 2 else Ui.ACCENT)
		if grown > 0.95:
			# Each number stands where its step can be seen, on both sides if there is room.
			for side in ([0.0] if i == 2 else [-1.0, 1.0]):
				var spot: float = target + side * (REACH[i] + REACH[mini(i + 1, 2)]) / 2.0
				if spot > 2.0 and spot < 98.0:
					marks.append([Vector2(_x(spot), y + i * 44.0 + 24.0), i])
	for mark: Array in marks:
		Page.words(self, mark[0], str(mark[1] + 1), 32, Color.BLACK if mark[1] == 2 else Color.WHITE)


## How high each pin stands, the moving one last: heads that would touch go
## above each other. Pins keep apart, so three floors are always enough.
func _floors() -> Array[int]:
	var spots := pins.map(func(pin: Array) -> float: return _x(pin[1]))
	if phase == Phase.PIN:
		spots.append(_x(at))
	var wide := 110.0 if pass_round.teams else 78.0
	var floors: Array[int] = []
	floors.resize(spots.size())
	var by_place := range(spots.size())
	by_place.sort_custom(func(a: int, b: int) -> bool: return spots[a] < spots[b])
	var ends_of := [-1000.0, -1000.0, -1000.0]
	for i: int in by_place:
		for level in 3:
			if spots[i] - ends_of[level] >= wide or level == 2:
				floors[i] = level
				ends_of[level] = spots[i]
				break
	return floors


## A pin with the sign of its owner.
func _pin(y: float, value: float, who: int, mine: bool, place: int, top: bool) -> void:
	var tall := 40.0 + 72.0 * _floors()[place]
	var x := _x(value)
	var ink := Ui.ACCENT if mine else Color.WHITE
	if not top:
		draw_rect(Rect2(x - 3, y - tall, 6, tall + 14), ink)
		return
	var head := Vector2(x, y - tall - 26)
	if pass_round.teams:
		var name := "Odd" if who == 0 else "Even"
		var box := Rect2(clampf(x - 52, 4, get_viewport_rect().size.x - 108), head.y - 28, 104, 56)
		Shapes.bar(self, box, 16.0, ink)
		if who == 1:
			Shapes.bar(self, box.grow(-5), 12.0, Color.BLACK)
		Page.words(self, box.get_center(), name, 34, Color.BLACK if who == 0 else ink)
	else:
		Shapes.disc(self, head, 36.0, ink)
		Shapes.disc(self, head, 32.0, Color.BLACK)
		Marks.draw(self, who, head, 17.0, ink)
	if mine:
		for side in [-1.0, 1.0]:
			var tip := Vector2(x + side * 44.0, y + 48.0)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-side * 24, -17), tip + Vector2(-side * 24, 17)]), ink)
