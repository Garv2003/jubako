extends Node2D
## Gear Up: drag cogs of three sizes onto pegs until the motor turns the bell
## the way its arrow shows. Cogs that meet turn each other the other way round,
## so a ring of three jams.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Kit := preload("res://shared/level_kit.gd")
const Save := preload("res://shared/save.gd")
const Works := preload("res://games/gear_up/works.gd")
const Cogs := preload("res://games/gear_up/cogs.gd")

const SPEED := 11.0  # modules a second that every tooth moves
const TRAY := 30.0  # height of the tray in modules
const BETWEEN := 2.0
const STACKS := [15.0, 41.0, 73.0]  # middles of the three heaps in the tray
const NONE := -1
const BACK := -2  # a heap in the tray is BACK - size
const DRAG := 14.0  # a finger that moved less has tapped
const REACH := 10.0  # modules from which a cog jumps to a peg
const PRIZE := 2.3  # seconds the bells ring
const REST := 50.0  # without a touch the motor rests, which spares the battery

var level := 1
var board := {}
var on := PackedInt32Array()  # the cog on each peg, or -1
var train := {}
var won := false
var hints := 0

var hud := Hud.new()

var _turns := PackedFloat64Array()
var _pick := NONE  # what is in the hand: a peg, or a heap
var _finger := -1
var _drag := false
var _from := Vector2.ZERO
var _at := Vector2.INF  # the finger
var _trail: Array[PackedInt32Array] = []
var _pace := 1.0
var _jam := 0.0  # seconds of shaking left
var _no := 0.0  # the same for a cog that does not fit
var _ending := -1.0
var _idle := 0.0
var _time := 0.0
var _new := -1  # the peg that got a cog last
var _new_for := 0.0
var _cursor := BACK
var _show_cursor := false
var _seen := Rect2()
var _plate := Rect2()
var _tray := Rect2()
var _unit := 7.0
var _changed := true
var _kit := Kit.new()
var _ground := Node2D.new()  # plates, screws and pegs: drawn once


func _ready() -> void:
	Cogs.prepare()
	Shapes.prepare(self)
	Shapes.prepare(_ground)
	_ground.show_behind_parent = true
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	hud.setup(self, "gear_up", "GEAR UP", "Drag the cog onto the peg")
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", restart, KEY_R]])
	add_child(_kit)
	deal(Save.best("gear_up") + 1)
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	board = Works.make(level)
	on.resize(board.at.size())
	on.fill(-1)
	_turns.resize(on.size())
	_turns.fill(0.0)
	_trail.clear()
	won = false
	hints = 0
	_ending = -1.0
	_jam = 0.0
	_new = -1
	_cursor = BACK
	_idle = 0.0
	_let_go()
	hud.message.text = "Box %d" % level
	hud.show_hint(_words(), 999.0)
	_settle()
	_pace = 1.0
	_ground.queue_redraw()


func _words() -> String:
	var asked := Works.plan(level)
	match level:
		1:
			return "Drag the cog onto the peg"
		2:
			return "Cogs that meet turn opposite ways"
		3, 4:
			return "Turn the bell the way its arrow shows"
		6:
			return "Nothing fits on a crossed peg"
		8:
			return "One cog is too many"
		10, 11:
			return "Ring both bells"
	return "Ring both bells" if asked.second >= 0 else ""


# --- Rules ----------------------------------------------------------------------

func in_tray(size: int) -> int:
	return board.tray[size] - on.count(size)


## The size of the cog at a peg or in a heap, or -1.
func cog(spot: int) -> int:
	if spot >= 0:
		return on[spot]
	return BACK - spot if spot <= BACK and in_tray(BACK - spot) > 0 else -1


## Puts the cog from `from` on a peg, or back in the tray with NONE. One that
## was there goes to the tray. False when it does not fit.
func move(from: int, peg: int) -> bool:
	var size := cog(from)
	if won or size < 0 or from == peg or from < 0 and peg < 0:
		return false
	var after := on.duplicate()
	if from >= 0:
		after[from] = -1
	if peg >= 0:
		after[peg] = -1
		var why := Works.refusal(board, after, peg, size)
		if why != "":
			_no = 0.35
			hud.play("hit", 0.7)
			hud.buzz(20)
			hud.show_hint(why, 3.0)
			return false
		after[peg] = size
		_new = peg
		_new_for = 0.25
	_trail.append(on.duplicate())
	on = after
	hud.buzz(14)
	hud.play("tap", 1.3 - size * 0.25)
	_judge()
	return true


## What the cogs do now, in sound and words.
func _judge() -> void:
	var before := _right()
	_settle()
	if not train.jams.is_empty():
		_jam = 0.6
		hud.play("hit", 0.8)
		hud.buzz(40)
		hud.show_hint("Jammed! These cogs push against each other", 999.0)
		return
	if Works.solved(board, train):
		won = true
		_ending = PRIZE
		_let_go()
		hud.buzz(40)
		hud.show_hint("", 0.0)
		return
	var wrong := false
	for i in on.size():
		wrong = wrong or board.want[i] != 0 and train.ways[i] == -board.want[i]
	if wrong:
		hud.play("bad", 1.2)
		hud.show_hint("Wrong way round! One cog more or less", 999.0)
	elif _right() > before:
		hud.play("good", 1.2)
		hud.show_hint("One bell rings. Now the other", 999.0)
	else:
		hud.show_hint(_words() if level in [2, 3, 4] else "", 999.0)


func _right() -> int:
	var count := 0
	for i in on.size():
		count += int(board.want[i] != 0 and train.ways[i] == board.want[i] and train.jams.is_empty())
	return count


## Works out the train and turns every cog by less than a tooth, so that all mesh.
func _settle(without := NONE) -> void:
	var now := on
	if without >= 0:
		now = on.duplicate()
		now[without] = -1
	var was: PackedInt32Array = train.get("ways", PackedInt32Array())
	train = Works.run(board, now)
	if train.ways != was:
		_pace = 0.0
	for i: int in train.order:
		var from: int = train.from[i]
		if from >= 0:
			_turns[i] = Works.meshed(board.at[from], board.at[i], Works.TEETH[Works.size_at(board, now, from)], _turns[from], Works.TEETH[Works.size_at(board, now, i)], _turns[i])
	_changed = true


func undo() -> void:
	if won:
		return
	_let_go()
	if _trail.is_empty():
		hud.play("tick", 0.7)
		return
	on = _trail.pop_back()
	_new = -1
	hud.play("tick", 0.8)
	hud.show_hint("", 0.0)
	_settle()


## The next thing that has to be done for the kept answer: [from, peg].
func _next_step() -> Array:
	for peg in on.size():
		var size: int = board.answer[peg]
		if size < 0 or on[peg] == size:
			continue
		# First whatever is in the way goes, and then the cog comes from the tray,
		# or from a peg where it does not belong.
		var clear := on.duplicate()
		clear[peg] = -1
		for other in on.size():
			if on[other] >= 0 and on[other] != board.answer[other] and other != peg:
				clear[other] = -1
				if Works.refusal(board, on, peg, size) != "" and Works.refusal(board, clear, peg, size) == "":
					return [other, NONE]
				clear[other] = on[other]
		if in_tray(size) > 0:
			if Works.refusal(board, clear, peg, size) == "":
				return [BACK - size, peg]
		for other in on.size():
			if on[other] >= 0 and on[other] != board.answer[other] and (on[other] == size or in_tray(size) > 0):
				return [other, NONE]
	for peg in on.size():
		if on[peg] >= 0 and board.answer[peg] < 0:
			return [peg, NONE]
	return []


## Does one thing of the answer. It costs nothing.
func hint() -> void:
	if won:
		return
	_let_go()
	var next := _next_step()
	if next.is_empty():
		return
	hints += 1
	_idle = 0.0
	move(next[0], next[1])
	if not won and train.jams.is_empty():
		hud.show_hint("This one belongs there" if next[1] >= 0 else "That one was in the way", 4.0)


## A tap on a cog takes it in the hand, a tap on a peg puts it there.
func tap(spot: int) -> void:
	if won:
		return
	if spot >= 0 and board.kind[spot] != Works.PEG:
		hud.play("tick", 0.7)
		hud.show_hint(["", "The motor turns by itself", "The arrow shows which way it must turn", "Nothing fits on a crossed peg"][board.kind[spot]], 4.0)
		return
	if _pick == NONE or spot < 0 and _pick < 0:
		if cog(spot) < 0:
			hud.play("tick", 0.7)
			hud.show_hint("Take a cog from the tray first" if spot >= 0 else "None of this size are left", 4.0)
			return
		_pick = NONE if _pick == spot else spot
		hud.play("tick", 1.2 if _pick != NONE else 0.9)
		if _pick != NONE:
			hud.show_hint("Now tap a peg", 4.0)
	elif spot == _pick:
		_pick = NONE
		hud.play("tick", 0.9)
	elif move(_pick, maxi(spot, NONE)):
		_pick = NONE
	_changed = true


func _let_go() -> void:
	_pick = NONE
	_finger = -1
	_drag = false
	_changed = true


func advance(delta: float) -> void:
	_time += delta
	_idle += delta
	_pace = move_toward(_pace, 1.0 if _idle < REST else 0.0, delta * 2.5)
	if _jam > 0.0 or _no > 0.0 or _new_for > 0.0:
		_jam = maxf(0.0, _jam - delta)
		_no = maxf(0.0, _no - delta)
		_new_for = maxf(0.0, _new_for - delta)
		_changed = true
	if _pace > 0.0 and train.jams.is_empty():
		_changed = true
		var ways: PackedInt32Array = train.ways
		var step := delta * SPEED * _pace
		for i in ways.size():
			if ways[i] != 0:
				var size := Works.size_at(board, on, i)
				if size >= 0:
					_turns[i] = wrapf(_turns[i] + ways[i] * step / Works.RADIUS[size], -PI, PI)
	if _ending > 0.0:
		var before := PRIZE - _ending
		_ending -= delta
		_changed = true
		for ring: float in [0.2, 0.65, 1.1, 1.55]:
			if before < ring and PRIZE - _ending >= ring:
				hud.play("great" if ring > 1.5 else "good", 1.3 if fmod(ring * 10.0, 9.0) > 3.0 else 1.6)
				for i in on.size():
					if board.want[i] != 0:
						hud.burst(_place(i), Ui.ACCENT, 7)
		if _ending <= 0.0:
			var used := on.size() - on.count(-1)
			hud.cleared(level, "DING DONG", "%d cog%s turn%s the bell%s" % [used, "" if used == 1 else "s", "s" if used == 1 else "", "s" if board.kind.count(Works.BELL) > 1 else ""])


# --- Input ----------------------------------------------------------------------

func _notification(what: int) -> void:
	# No finger stays on the glass.
	if what == NOTIFICATION_PAUSED and _finger >= 0:
		_let_go()
		_settle()


func resumed() -> void:
	if _finger >= 0:
		_let_go()
		_settle()
	_ground.queue_redraw()
	_changed = true


## What a finger at this place means, or NONE.
func _spot_at(at: Vector2) -> int:
	if _tray.has_point(at):
		var x := (at.x - _tray.position.x) / _unit
		return BACK - (0 if x < 26.0 else 1 if x < 54.0 else 2)
	var best := NONE
	var least := INF
	for i in on.size():
		var size := Works.size_at(board, on, i)
		var far := _place(i).distance_to(at)
		var most := maxf(52.0, Works.RADIUS[size] * _unit + 6.0 if size >= 0 else 0.0)
		if far < most and far / most < least:
			least = far / most
			best = i
	return best


## The peg a dragged cog would go to.
func _target() -> int:
	var size := cog(_pick)
	var best := NONE
	var least := REACH * _unit
	for i in on.size():
		if board.kind[i] != Works.PEG:
			continue
		var far := minf(_place(i).distance_to(_hand()), _place(i).distance_to(_at) + 10.0)
		# The one it came from does not catch it again at once.
		if far < least and not (i == _pick and _at.distance_to(_from) > 60.0 and far > 50.0):
			least = far
			best = i
	return best if size >= 0 else NONE


## Where a dragged cog is: above the finger, so it can be seen.
func _hand() -> Vector2:
	return _at - Vector2(0, 62.0 * clampf(_at.distance_to(_from) / 60.0, 0.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventKey:
		_idle = 0.0
	if _kit.key(event):
		return
	if event is InputEventScreenTouch:
		_show_cursor = false
		_changed = true
		if event.pressed:
			if _finger >= 0 or won:
				return
			var spot := _spot_at(event.position)
			if spot == NONE:
				if _pick != NONE:
					_pick = NONE
					hud.play("tick", 0.9)
				return
			_finger = event.index
			_from = event.position
			_at = event.position
			# A cog can be dragged at once. A tap is known when the finger lifts.
			_held = spot
		elif event.index == _finger:
			_at = event.position
			if _drag:
				_drop()
			else:
				_finger = -1
				tap(_held)
		return
	if event is InputEventScreenDrag:
		if event.index != _finger or won:
			return
		_at = event.position
		_changed = true
		if not _drag and _at.distance_to(_from) > DRAG and cog(_held) >= 0 and (_held < 0 or board.kind[_held] == Works.PEG):
			_drag = true
			_pick = _held
			hud.play("tick", 1.2)
			_settle(_pick)
		return
	if _finger >= 0 or won:
		return
	if event.is_action_pressed("ui_accept"):
		_show_cursor = true
		tap(_cursor)
		return
	var way := Kit.way(event)
	if way != Vector2i.ZERO:
		_show_cursor = true
		_changed = true
		_go(Vector2(way))


var _held := NONE  # what the finger went down on


func _drop() -> void:
	var from := _pick
	var peg := _target()
	_let_go()
	if peg == from:
		_settle()
		hud.play("tick", 0.9)
	elif peg >= 0:
		if not move(from, peg):
			_settle()
	elif from >= 0:
		move(from, NONE)  # dropped anywhere else, it goes back to the tray
	else:
		_settle()
		hud.play("tick", 0.8)


## The cursor goes to the nearest thing on that side.
func _go(way: Vector2) -> void:
	var here := _middle(_cursor)
	var best := _cursor
	var least := INF
	for spot in range(BACK - 2, on.size()):
		if spot == NONE or spot == _cursor:
			continue
		var gap := _middle(spot) - here
		var along := gap.dot(way)
		if along < 8.0:
			continue
		var cost := along + 2.2 * absf(gap.dot(way.orthogonal()))
		if cost < least:
			least = cost
			best = spot
	_cursor = best
	hud.play("tick", 1.0)


# --- Drawing --------------------------------------------------------------------

func refresh() -> void:
	var room := hud.area()
	if room != _seen:
		_seen = room
		room = _kit.place(room)
		_unit = minf(room.size.x / Works.WIDE, room.size.y / (Works.HIGH + TRAY + BETWEEN))
		var size := Vector2(Works.WIDE, Works.HIGH + TRAY + BETWEEN) * _unit
		var corner := room.get_center() - size / 2.0
		_plate = Rect2(corner, Vector2(Works.WIDE, Works.HIGH) * _unit)
		_tray = Rect2(corner + Vector2(0, (Works.HIGH + BETWEEN) * _unit), Vector2(Works.WIDE, TRAY) * _unit)
		_ground.queue_redraw()
		_changed = true
	if _changed:
		_changed = false
		queue_redraw()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func _place(i: int) -> Vector2:
	return _plate.position + board.at[i] * _unit


func _heap(size: int) -> Vector2:
	return _tray.position + Vector2(STACKS[size], TRAY / 2.0) * _unit


func _middle(spot: int) -> Vector2:
	return _place(spot) if spot >= 0 else _heap(BACK - spot)


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	var next := _next_step()
	if next.is_empty():
		return []
	return [PackedVector2Array([_middle(next[0]), _middle(next[1]) if next[1] >= 0 else _heap(on[next[0]])])]


func _draw_ground() -> void:
	for rect: Rect2 in [_plate, _tray]:
		Shapes.bar(_ground, rect, 26.0, Color(0.36, 0.36, 0.36))
		Shapes.bar(_ground, rect.grow(-3.0), 24.0, Color(0.1, 0.1, 0.1) if rect == _plate else Color(0.055, 0.055, 0.055))
	for x: float in [_plate.position.x + 19.0, _plate.end.x - 19.0]:
		for y: float in [_plate.position.y + 19.0, _plate.end.y - 19.0]:
			Shapes.disc(_ground, Vector2(x, y), 8.0, Color(0.3, 0.3, 0.3))
			_ground.draw_line(Vector2(x - 5, y - 4), Vector2(x + 5, y + 4), Color(0.1, 0.1, 0.1), 2.5, true)
	for size in 3:  # a hollow for each size
		Shapes.ring(_ground, _heap(size), (Works.RADIUS[size] + 1.0) * _unit, 0.05, Color(0.25, 0.25, 0.25))
	for i in on.size():
		var at := _place(i)
		if board.kind[i] == Works.PEG:
			Shapes.disc(_ground, at, 3.0 * _unit, Color(0.3, 0.3, 0.3))
			Shapes.disc(_ground, at, 2.5 * _unit, Color(0.14, 0.14, 0.14))
			Shapes.sphere(_ground, at, 1.7 * _unit, Color(0.95, 0.95, 0.95))
		elif board.kind[i] == Works.BLOCKED:
			Shapes.disc(_ground, at, 3.4 * _unit, Color(0.42, 0.42, 0.42))
			Shapes.disc(_ground, at, 2.9 * _unit, Color(0.16, 0.16, 0.16))
			for way: float in [1.0, -1.0]:
				var arm := Vector2(1.5, 1.5 * way) * _unit
				_ground.draw_line(at - arm, at + arm, Color(0.8, 0.8, 0.8), 6.0, true)


func _draw() -> void:
	var lifted := _pick if _drag else NONE
	var jammed: bool = not train.jams.is_empty()
	var ways: PackedInt32Array = train.ways
	# Shadows first, so that none falls on a neighbour.
	for i in on.size():
		var size := Works.size_at(board, on, i)
		if size >= 0 and i != lifted:
			Cogs.shadow(self, size, _place(i), _turns[i], _unit)
	for i in on.size():
		var size := Works.size_at(board, on, i)
		if size < 0 or i == lifted:
			continue
		var at := _place(i)
		var turn := _turns[i]
		if jammed and ways[i] != 0 and _jam > 0.0:
			turn += sin(_jam * 70.0) * 0.16 / Works.RADIUS[size]
		if i == _pick:
			_glow(at, size)
		var big := _unit * (1.0 + sin(_new_for / 0.25 * PI) * 0.07 if i == _new else 1.0)
		var ink := Color(0.52, 0.52, 0.52) if board.kind[i] == Works.MOTOR else Color(0.72, 0.72, 0.72) if board.kind[i] == Works.BELL else Color.WHITE
		Cogs.draw(self, size, at, turn, big, ink)
		match board.kind[i]:
			Works.MOTOR:
				_draw_motor(at, turn)
			Works.BELL:
				_draw_bell(i, at)
			_:
				Cogs.axle(self, at, _unit)
	for pair: Vector2i in train.jams:
		_draw_clash(_contact(pair.x, pair.y))
	_draw_tray(lifted)
	if _pick != NONE:
		_draw_choice()
	if _show_cursor:
		var size := Works.size_at(board, on, _cursor) if _cursor >= 0 else BACK - _cursor
		var r: float = (Works.RADIUS[size] + 1.8 if size >= 0 else 4.6) * _unit
		draw_arc(_middle(_cursor), r, 0.0, TAU, 64, Color.BLACK, 13.0, true)
		draw_arc(_middle(_cursor), r, 0.0, TAU, 64, Ui.ACCENT, 6.0, true)


func _glow(at: Vector2, size: int) -> void:
	Shapes.disc(self, at, (Works.RADIUS[size] + 2.6) * _unit, Color.BLACK)
	Shapes.disc(self, at, (Works.RADIUS[size] + 2.0) * _unit, Ui.ACCENT)


func _contact(a: int, b: int) -> Vector2:
	var far: float = Works.RADIUS[Works.size_at(board, on, a)]
	return _place(a).move_toward(_place(b), far * _unit)


## A star of sparks where two cogs push against each other.
func _draw_clash(at: Vector2) -> void:
	var r := 40.0 + sin(_jam * 40.0) * 6.0
	for edge: float in [8.0, 0.0]:
		for i in 8:
			var way := Vector2.from_angle(i * TAU / 8 + 0.2)
			var side := way.orthogonal() * (r * 0.3 + edge)
			Kit.three(self, at - side, at + side, at + way * (r * (1.0 if i % 2 else 0.72) + edge * 1.6), Color.BLACK if edge > 0.0 else Color.WHITE)
	Kit.write(self, at, "!", 34, Color.BLACK)


func _draw_tray(lifted: int) -> void:
	for size in 3:
		var at := _heap(size)
		var count := in_tray(size) - int(lifted == BACK - size)
		if count < 1:
			continue
		if _pick == BACK - size and not _drag:
			_glow(at, size)
		for i in range(mini(count, 2) - 1, -1, -1):
			var off := Vector2(-1.1, -0.15) * i * _unit
			Cogs.shadow(self, size, at + off, 0.2 + i * 0.3, _unit, 0.7)
			Cogs.draw(self, size, at + off, 0.2 + i * 0.3, _unit, Color.WHITE if i == 0 else Color(0.5, 0.5, 0.5))
		Shapes.disc(self, at, 1.5 * _unit, Color(0.05, 0.05, 0.05))
		if count > 1:
			var badge: Vector2 = at + Vector2.from_angle(0.75) * (Works.RADIUS[size] + 1.0) * _unit
			Shapes.disc(self, badge, 25.0, Color.BLACK)
			Shapes.disc(self, badge, 22.0, Color.WHITE)
			Kit.write(self, badge, str(count), 32, Color.BLACK)


## Rings on the pegs that take the cog in the hand, and the cog itself.
func _draw_choice() -> void:
	var size := cog(_pick)
	if size < 0:
		return
	var after := on.duplicate()
	if _pick >= 0:
		after[_pick] = -1
	var target := _target() if _drag else NONE
	for i in on.size():
		if board.kind[i] != Works.PEG or i == _pick or on[i] >= 0 and i != target:
			continue
		var there := after[i]
		after[i] = -1
		var fits := Works.refusal(board, after, i, size) == ""
		after[i] = there
		var at := _place(i)
		if fits and i != target:
			Shapes.ring(self, at, (3.9 + 0.35 * sin(_time * 5.0)) * _unit, 0.2, Ui.ACCENT)
		elif i == target and not fits:
			Shapes.ring(self, at, (Works.RADIUS[size] + 1.0) * _unit, 0.1, Color(0.7, 0.7, 0.7))
			for way: float in [1.0, -1.0]:
				var arm := Vector2(2.6, 2.6 * way) * _unit
				draw_line(at - arm, at + arm, Color.BLACK, 17.0, true)
				draw_line(at - arm, at + arm, Color.WHITE, 9.0, true)
		elif i == target:
			Cogs.shadow(self, size, at, 0.0, _unit)
			Cogs.draw(self, size, at, _fit_turn(i, size), _unit, Color.WHITE, Ui.ACCENT)
			Cogs.axle(self, at, _unit)
			return
	if _drag:
		var at := _hand()
		if _no > 0.0:
			at.x += sin(_no * 50.0) * 6.0
		Cogs.shadow(self, size, at, 0.2, _unit * 1.05, 2.4)
		Cogs.draw(self, size, at, 0.2, _unit * 1.05, Color.WHITE, Ui.ACCENT)
		Shapes.disc(self, at, 1.5 * _unit, Color(0.05, 0.05, 0.05))


## How a cog stands that is held over a peg, with its teeth in the gaps.
func _fit_turn(peg: int, size: int) -> float:
	for i in on.size():
		var other := Works.size_at(board, on, i)
		if i != peg and i != _pick and other >= 0 and absf(board.at[i].distance_to(board.at[peg]) - Works.RADIUS[size] - Works.RADIUS[other]) < Works.TOUCH:
			return Works.meshed(board.at[i], board.at[peg], Works.TEETH[other], _turns[i], Works.TEETH[size], 0.2)
	return 0.2


func _draw_motor(at: Vector2, turn: float) -> void:
	Shapes.disc(self, at, 6.6 * _unit, Color(0.05, 0.05, 0.05))
	Cogs.arrow(self, at, 5.1 * _unit, board.motor, Color.WHITE)
	# A crank that goes round with it.
	var arm := Vector2.from_angle(turn) * 2.4 * _unit
	draw_line(at - arm * 0.3, at + arm, Color(0.75, 0.75, 0.75), 1.5 * _unit, true)
	Shapes.sphere(self, at + arm, 1.15 * _unit, Color.WHITE)


func _draw_bell(i: int, at: Vector2) -> void:
	var right: bool = train.ways[i] == board.want[i] and train.jams.is_empty()
	var wrong: bool = train.ways[i] == -board.want[i] and train.jams.is_empty()
	Shapes.disc(self, at, 10.3 * _unit, Color(0.05, 0.05, 0.05))
	Cogs.arrow(self, at, 8.4 * _unit, board.want[i], Ui.ACCENT if right else Color.WHITE)
	var swing := sin(_time * 14.0) * 0.38 if right else 0.0
	Cogs.bell(self, at + Vector2(0, -4.4 * _unit), swing, _unit, Color(0.42, 0.42, 0.42) if wrong else Ui.ACCENT)
	if wrong:  # crossed out while it turns the wrong way
		var middle := at + Vector2(0, 0.6) * _unit
		for way: float in [1.0, -1.0]:
			var arm := Vector2(3.6, 3.6 * way) * _unit
			draw_line(middle - arm, middle + arm, Color.BLACK, 18.0, true)
			draw_line(middle - arm, middle + arm, Color.WHITE, 9.0, true)
