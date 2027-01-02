extends Node2D
## Three of Me: walk, stand on plates, then rewind. The earlier self does it all
## again while the next one does something else. One of them has to reach the
## door. Time only goes on when somebody takes a turn.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/three_of_me/logic.gd")

const HINTS := ["Stand on the plate, then rewind", "Rewind: your first self does it again", "Tap a square to walk there", "Two plates, two gates", "Tap Wait to let the others go first"]
const STEP := 0.15  # seconds for a turn
const BACK := 0.45  # seconds for a rewind
const PAD := 100.0
const ROW := 38.0  # height of a line of the plan
const SWIPE := 44.0
const HOLD := 0.4  # until Wait repeats
const GREY := Color(0.5, 0.5, 0.5)

static var _list: PackedStringArray

var level := 1
var room := {}
var answer: PackedStringArray = []  # the walks of the shortest way
var par := 2
var most := 3
var past: PackedStringArray = []  # walks of the earlier selves
var earlier: Array = []  # and the squares they are on
var walk := ""
var here := 0
var won := false
var hinted := 0

var hud := Hud.new()

var _trail: Array = []  # [past, walk]
var _orders := ""  # turns still to be taken
var _shown := {}  # what a hint proposes
var _from: Array = []  # where everybody slides from, in squares
var _slide := 1.0
var _slow := STEP
var _bump := 1.0
var _bump_way := Vector2.ZERO
var _finger := -1
var _start := Vector2.ZERO
var _pad := -1
var _held := 0.0
var _pads: Array[Rect2] = [Rect2(), Rect2()]
var _unit := 80.0
var _corner := Vector2.ZERO
var _plan := Rect2()
var _seen := Rect2()
var _moving := true
var _floor := Node2D.new()
var _kit := Kit.new()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/three_of_me/rooms.txt").replace("\r", "").split("\n", false)
	return _list


## [room, walks] of a level.
static func chamber(number: int) -> Array:
	var found := Kit.pick(number, list().size())
	var bits := list()[found[0]].split(" ")
	return Logic.turned(bits[0], bits[1].split(","), found[1])


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_floor)
	_floor.show_behind_parent = true
	_floor.draw.connect(_draw_floor)
	add_child(_floor)
	hud.setup(self, "three_of_me", "THREE OF ME", HINTS[0])
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("three_of_me") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var made := chamber(level)
	room = Logic.read(made[0])
	answer = made[1]
	par = answer.size()
	most = par + 1
	won = false
	hinted = 0
	_trail.clear()
	_finger = -1
	_pad = -1
	_bump = 1.0
	_put(PackedStringArray(), "")
	_from = _places()
	_slide = 1.0
	_seen = Rect2()
	_kit.reset()
	hud.title.text = "ROOM %d" % level
	_tell()


## Everybody's square: earlier selves first, then the present one.
func _places() -> Array:
	return Logic.standing(earlier, walk.length()) + [here]


func _put(new_past: PackedStringArray, new_walk: String) -> void:
	past = new_past.duplicate()
	earlier = []
	for letters in past:
		earlier.append(Logic.walk(room, earlier, letters))
	walk = new_walk
	here = Logic.walk(room, earlier, walk)[-1]
	_orders = ""
	_shown = {}
	_moving = true


## Slides everybody from where they were. A new self comes out of the last one.
func _glide(before: Array, slow: float) -> void:
	_from = before
	while _from.size() < earlier.size() + 1:
		_from.append(_from[-1])
	_slide = 0.0
	_slow = slow
	_moving = true


func _tell() -> void:
	hud.message.text = "Turn %d" % walk.length()
	hud.show_hint(HINTS[level - 1] if level <= HINTS.size() else "Three stars: only %d of you" % par, 9999.0)


# --- Moves ---

func steps(letter: String) -> bool:
	if won:
		return false
	var to := Logic.next(room, here, letter)
	if to < 0 or to != here and Logic.shut(room, to, _places()):
		_bump = 0.0
		_bump_way = Vector2(Logic.STEPS[letter])
		_orders = ""
		_moving = true
		hud.play("hit" if to >= 0 else "tick", 0.8)
		if to >= 0:
			hud.show_hint("This gate needs somebody on its plate", 5.0)
		return false
	var before := _places()
	var gates := _open_gates()
	walk += letter
	here = to
	_shown = {}
	_glide(before, STEP)
	hud.message.text = "Turn %d" % walk.length()
	if here == room.door:
		won = true
		_orders = ""
		_pad = -1
		hud.show_hint("", 0.0)
		hud.message.text = "Out you go"
		hud.burst(_corner + _middle(here) * _unit, Ui.ACCENT, 16)
		_kit.celebrate(rating())
		return true
	var now := _open_gates()
	hud.play("good" if now > gates else "bad" if now < gates else "tap", 1.15 if now > gates else 1.4 if now < gates else 1.0 if letter != "W" else 0.75)
	hud.buzz(6)
	return true


func _open_gates() -> int:
	var count := 0
	var places := _places()
	for kind in 3:
		if not room.plates[kind].is_empty():
			count += int(Logic.pressed(room, kind, places) == room.plates[kind].size())
	return count


## One order of the player, which may take several turns.
func order(letters: String) -> void:
	if won or letters == "":
		return
	_rush()
	var kept := [past.duplicate(), walk]
	if not steps(letters[0]):
		return
	_trail.append(kept)
	_orders = letters.substr(1)


## Takes the turns that are still to come at once.
func _rush() -> void:
	while _orders != "" and not won:
		var letter := _orders[0]
		_orders = _orders.substr(1)
		steps(letter)


## Walks to a square, if no gate is in the way.
func go(square: int) -> void:
	if won:
		return
	_rush()
	if square == here:
		order("W")
		return
	var found := Logic.way(room, earlier, here, walk.length(), square, false)
	if found == "-" or found == "":
		hud.play("hit", 0.8)
		hud.show_hint("No open way there", 3.0)
		return
	order(found)


func can_rewind() -> bool:
	return not won and walk.rstrip("W") != ""


## The present self becomes an earlier one. With nobody left to come, the last
## one only begins its walk again.
func rewind() -> void:
	_rush()
	if not can_rewind():
		return
	_trail.append([past.duplicate(), walk])
	var before := _places()
	var kept := past.duplicate()
	if past.size() + 1 < most:
		kept.append(walk.rstrip("W"))
	_put(kept, "")
	_glide(before, BACK)
	hud.play("whoosh", 0.8)
	hud.buzz(20)
	_tell()


func undo() -> void:
	if won or _trail.is_empty():
		return
	var before := _places()
	var kept: Array = _trail.pop_back()
	_put(kept[0], kept[1])
	before.resize(mini(before.size(), earlier.size() + 1))
	_glide(before, STEP)
	hud.play("tick", 0.7)
	_tell()


func clear() -> void:
	if won or past.is_empty() and walk == "":
		return
	_trail.append([past.duplicate(), walk])
	_put(PackedStringArray(), "")
	_glide(_places(), STEP)
	hud.play("whoosh", 0.7)
	_tell()


## The first press shows the next thing to do, the second does it.
func hint() -> void:
	if won:
		return
	_rush()
	if _shown.is_empty():
		hinted += 1
		_shown = advice()
		hud.play("tick", 1.3)
		hud.show_hint(_shown.text, 9999.0)
		_moving = true
		return
	match _shown.what:
		"go":
			order(_shown.letters)
		"rewind":
			rewind()
		_:
			_trail.append([past.duplicate(), walk])
			var before := _places()
			_put(past.slice(0, _shown.keep), "")
			before.resize(earlier.size() + 1)
			_glide(before, BACK)
			hud.play("whoosh", 0.7)
			_tell()


func advice() -> Dictionary:
	var rest := Logic.way(room, earlier, here, walk.length(), room.door, true)
	if rest == "-":
		for i in past.size():
			if i >= par - 1 or past[i] != answer[i]:
				return {"what": "drop", "keep": i, "text": "Number %d does not help. Take it back" % (i + 1)}
		var wanted := answer[past.size()]
		if wanted.begins_with(walk):
			rest = wanted.substr(walk.length())
		elif walk.begins_with(wanted) and walk.rstrip("W") == wanted:
			rest = ""
		else:
			return {"what": "drop", "keep": past.size(), "text": "Begin this walk again"}
	if rest == "":
		return {"what": "rewind", "text": "Now rewind"}
	var count := 1
	while count < rest.length() and rest[count] == rest[0]:
		count += 1
	var text := "Wait %d turn%s" % [count, "" if count == 1 else "s"]
	if rest[0] != "W":
		text = "Go %d %s" % [count, {"L": "left", "R": "right", "U": "up", "D": "down"}[rest[0]]]
	return {"what": "go", "letters": rest.left(count), "text": text}


func rating() -> int:
	return 1 if hinted > 2 else 3 if hinted == 0 and past.size() < par else 2


func _finish() -> void:
	var detail := "Done with %d of you" % (past.size() + 1)
	if _kit.stars < 3:
		detail = "Three stars: %d of you, no hints" % par
	hud.cleared(level, Kit.verdict(_kit.stars), detail)


func advance(delta: float) -> void:
	if _slide < 1.0:
		_slide = minf(1.0, _slide + delta / _slow)
		_moving = true
	if _bump < 1.0:
		_bump = minf(1.0, _bump + delta / 0.18)
		_moving = true
	if _slide >= 1.0 and not won:
		if _orders != "":
			var letter := _orders[0]
			_orders = _orders.substr(1)
			steps(letter)
		elif _pad == 0:
			_held += delta
			if _held >= HOLD:
				_held = HOLD - 0.02
				steps("W")
	_kit.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var area := hud.area()
	if area != _seen:
		_seen = area
		_moving = true
		_floor.queue_redraw()
		var space := _kit.place(area)
		var wide := minf(space.size.x, 700.0)
		var left := space.get_center().x - wide / 2.0
		_pads[0] = Rect2(left, space.end.y - PAD, wide * 0.36, PAD)
		_pads[1] = Rect2(left + wide * 0.36 + 14.0, space.end.y - PAD, wide * 0.64 - 14.0, PAD)
		space = space.grow_side(SIDE_BOTTOM, -PAD - 18.0)
		_plan = Rect2(left, space.position.y - 6.0, wide, ROW * most)
		space = space.grow_side(SIDE_TOP, -ROW * most - 10.0)
		_unit = floorf(minf(minf(space.size.x / room.wide, space.size.y / room.high), 124.0))
		_corner = (space.get_center() - Vector2(room.wide, room.high) * _unit / 2.0).round()
	if _moving:
		_moving = false
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1:
			_finger = event.index
			_start = event.position
			_pad = 0 if _pads[0].has_point(_start) else 1 if _pads[1].has_point(_start) else -1
			_held = 0.0
			_moving = true
			if _pad == 0:
				order("W")
		elif not event.pressed and event.index == _finger:
			_finger = -1
			var by: Vector2 = event.position - _start
			var pad := _pad
			_pad = -1
			_moving = true
			if pad == 1 and _pads[1].has_point(event.position):
				rewind()
			elif pad >= 0:
				return
			elif by.length() > SWIPE:
				order("LR"[int(by.x > 0.0)] if absf(by.x) > absf(by.y) else "UD"[int(by.y > 0.0)])
			else:
				var at := Vector2i(((_start - _corner) / _unit).floor())
				if Rect2i(0, 0, room.wide, room.high).has_point(at) and room.tiles[at.y * room.wide + at.x] != "#":
					go(at.y * room.wide + at.x)
	elif _kit.key(event):
		pass
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_E]:
		rewind()
	elif event.is_action_pressed("ui_accept", true):
		order("W")
	else:
		var way := Kit.way(event)
		if way != Vector2i.ZERO:
			order(Logic.STEPS.find_key(way))


# --- Drawing ---

## The middle of a square, in squares.
func _middle(square: int) -> Vector2:
	return Vector2(square % int(room.wide), square / int(room.wide)) + Vector2(0.5, 0.5)


## Floor and walls, drawn once for a room.
func _draw_floor() -> void:
	for layer in 3:
		for square: int in room.tiles.length():
			if room.tiles[square] == "#":
				continue
			var at := _corner + _middle(square) * _unit
			var half := Vector2(_unit, _unit) / 2.0
			if layer == 0:
				_floor.draw_rect(Rect2(at - half, half * 2.0).grow(9.0), Color(0.72, 0.72, 0.72))
			elif layer == 1:
				_floor.draw_rect(Rect2(at - half, half * 2.0), Color.BLACK)
			else:
				var odd := (square % int(room.wide) + square / int(room.wide)) % 2
				Shapes.tile(_floor, at, _unit - 5.0, 0.12, Color(0.15, 0.15, 0.15) if odd else Color(0.2, 0.2, 0.2))


func _solid(x: int, y: int) -> bool:
	return x < 0 or y < 0 or x >= room.wide or y >= room.high or room.tiles[y * room.wide + x] == "#"


func _draw() -> void:
	var places := _places()
	for i: int in room.tiles.length():
		var tile: String = room.tiles[i]
		var at := _corner + _middle(i) * _unit
		if tile == "E":
			_draw_door(at)
		elif "abc".contains(tile):
			_draw_plate(at, "abc".find(tile), i in places)
		elif "ABC".contains(tile):
			_draw_gate(at, i, "ABC".find(tile), places)
		elif tile == "S":
			Shapes.ring(self, at, _unit * 0.34, 0.1, GREY)
	if not won:
		for i in earlier.size():
			_draw_way(i)
	var spots := []
	for i in places.size():
		var from: Vector2 = _middle(_from[mini(i, _from.size() - 1)])
		spots.append(_corner + from.lerp(_middle(places[i]), smoothstep(0.0, 1.0, _slide)) * _unit)
	# Those who share a square stand side by side.
	for i in places.size():
		var alike := places.count(places[i])
		if alike > 1:
			var before := places.slice(0, i).count(places[i])
			spots[i] += Vector2((before - (alike - 1) / 2.0) * _unit * 0.3, (before % 2) * _unit * 0.08)
	if _bump < 1.0:
		spots[-1] += _bump_way * sin(_bump * PI) * _unit * 0.16
	for i in places.size():
		_draw_self(spots[i], i)
	if not won:
		for i in earlier.size():
			_draw_next(spots[i], i)
	if not _shown.is_empty() and _shown.what == "go":
		_draw_proposal(spots[-1])
	_draw_plan()
	if not won:
		_draw_pads()


## A sign for each letter: they differ by shape.
func _sign(at: Vector2, kind: int, r: float, ink: Color) -> void:
	match kind:
		0:
			Shapes.disc(self, at, r, ink)
		1:
			Kit.three(self, at + Vector2(0, -r * 1.15), at + Vector2(r * 1.15, r * 0.85), at + Vector2(-r * 1.15, r * 0.85), ink)
		2:
			draw_rect(Rect2(at - Vector2(r, r) * 0.88, Vector2(r, r) * 1.76), ink)


func _draw_plate(at: Vector2, kind: int, down: bool) -> void:
	var side := _unit * (0.74 if down else 0.82)
	Shapes.tile(self, at, side, 0.2, Color.WHITE if down else GREY)
	Shapes.tile(self, at, side - 10.0, 0.18, Color.WHITE if down else Color(0.06, 0.06, 0.06))
	_sign(at, kind, _unit * 0.22, Color.BLACK if down else Color.WHITE)


## Bars while it is shut, only its posts when open. It shows a sign for each
## plate it waits for: hollow ones are still to be pressed.
func _draw_gate(at: Vector2, square: int, kind: int, places: Array) -> void:
	var open := not Logic.shut(room, square, places)
	var x := square % int(room.wide)
	var y := square / int(room.wide)
	# Bars stand across the way.
	var flat := not _solid(x - 1, y) and not _solid(x + 1, y)
	draw_set_transform(at, PI / 2.0 if flat else 0.0)
	var half := _unit / 2.0
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(side * (half - 6.0) - 6.0, -half * 0.7, 12, half * 1.4), Color.WHITE)
	if not open:
		for i in 4:
			draw_rect(Rect2(-half * 0.63 + i * half * 0.42 - 5.0, -half * 0.7, 10, half * 1.4), Color.WHITE)
		for line: float in [-0.5, 0.5]:
			draw_rect(Rect2(-half + 8.0, line * half - 4.0, _unit - 16.0, 8), Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	var count: int = room.plates[kind].size()
	var done := Logic.pressed(room, kind, places)
	var r := _unit * (0.12 if count > 1 else 0.15)
	if not open:
		Shapes.bar(self, Rect2(at - Vector2(r * 1.7 * count, r * 1.75), Vector2(r * 3.4 * count, r * 3.5)), r, Color.BLACK)
	for i in count:
		var spot := at + Vector2((i - (count - 1) / 2.0) * r * 3.1, r * 0.1)
		_sign(spot, kind, r, GREY if open else Color.WHITE)
		if i >= done and count > 1:
			_sign(spot + Vector2(0, r * 0.12 if kind == 1 else 0.0), kind, r * 0.55, Color.BLACK)


func _draw_door(at: Vector2) -> void:
	var u := _unit
	Shapes.bar(self, Rect2(at + Vector2(-0.35, -0.43) * u, Vector2(0.7, 0.86) * u), u * 0.24, Ui.ACCENT)
	Shapes.bar(self, Rect2(at + Vector2(-0.28, -0.36) * u, Vector2(0.56, 0.78) * u), u * 0.2, Color.BLACK)
	Shapes.bar(self, Rect2(at + Vector2(-0.23, -0.31) * u, Vector2(0.46, 0.7) * u), u * 0.17, Ui.ACCENT)
	Shapes.disc(self, at + Vector2(0.13, 0.06) * u, u * 0.055, Color.BLACK)


## The rest of an earlier walk as dots.
func _draw_way(i: int) -> void:
	var spots: PackedInt32Array = earlier[i]
	for turn in range(walk.length() + 1, spots.size()):
		if spots[turn] != spots[turn - 1]:
			var a := _corner + _middle(spots[turn - 1]) * _unit
			var b := _corner + _middle(spots[turn]) * _unit
			var aside := Vector2((i - 1) * 7.0, (i - 1) * 7.0)
			for part: float in [0.25, 0.5, 0.75, 1.0]:
				Shapes.disc(self, a.lerp(b, part) + aside, 3.6, Color(0.66, 0.66, 0.66))


## What an earlier self does next: an arrow, a clock for waiting, or nothing
## more once its walk is over.
func _draw_next(at: Vector2, i: int) -> void:
	if _slide < 1.0 and _slow == BACK:
		return
	var turn := walk.length()
	if turn >= past[i].length():
		return
	var letter := past[i][turn]
	if letter == "W":
		_draw_clock(at + Vector2(_unit * 0.27, -_unit * 0.3), 15.0, _waits(past[i], turn))
		return
	var way := Vector2(Logic.STEPS[letter])
	_arrow(at + way * _unit * 0.46, way, _unit * 0.24, Color.WHITE)


static func _waits(letters: String, from: int) -> int:
	var count := 0
	while from + count < letters.length() and letters[from + count] == "W":
		count += 1
	return count


func _draw_clock(at: Vector2, r: float, left: int, ink := Color.WHITE) -> void:
	Shapes.disc(self, at, r + 4.0, Color.BLACK)
	Shapes.disc(self, at, r, ink)
	if left > 1:
		Kit.write(self, at, str(left), int(r * 1.45), Color.BLACK)
	else:
		draw_line(at, at + Vector2(0, -r * 0.62), Color.BLACK, 3.0)
		draw_line(at, at + Vector2(r * 0.5, 0), Color.BLACK, 3.0)


## A fat arrowhead with a black edge.
func _arrow(at: Vector2, way: Vector2, r: float, ink: Color) -> void:
	var out := way.orthogonal()
	Kit.three(self, at + way * (r + 7.0), at - way * (r * 0.7 + 5.0) + out * (r + 8.0), at - way * (r * 0.7 + 5.0) - out * (r + 8.0), Color.BLACK)
	Kit.three(self, at + way * r, at - way * r * 0.6 + out * r * 0.9, at - way * r * 0.6 - out * r * 0.9, ink)


## A round fellow. Earlier selves are white and wear their number; the present
## one is bright and has a face.
func _draw_self(at: Vector2, i: int) -> void:
	var me := i == earlier.size()
	var ink := Ui.ACCENT if me else Color.WHITE
	var u := minf(_unit, 100.0) * (0.9 if me else 0.84)
	var body := Rect2(at + Vector2(-0.25, -0.04) * u, Vector2(0.5, 0.4) * u)
	Shapes.bar(self, body.grow(5.0), 0.2 * u, Color.BLACK)
	Shapes.disc(self, at + Vector2(0, -0.16) * u, 0.23 * u + 5.0, Color.BLACK)
	Shapes.bar(self, body, 0.18 * u, ink)
	Shapes.disc(self, at + Vector2(0, -0.16) * u, 0.23 * u, ink)
	if me:
		Kit.face(self, at + Vector2(0, -0.13) * u, 0.23 * u, 1.0 if won else 0.3, Color.BLACK)
		return
	if walk.length() >= past[i].length():
		# Its walk is over: it dozes.
		for side: float in [-0.09, 0.09]:
			draw_line(at + Vector2(side - 0.05, -0.16) * u, at + Vector2(side + 0.05, -0.16) * u, Color.BLACK, 3.5)
	else:
		for side: float in [-0.09, 0.09]:
			Shapes.disc(self, at + Vector2(side, -0.18) * u, 0.035 * u, Color.BLACK)
	Kit.write(self, at + Vector2(0, 0.17) * u, str(i + 1), int(0.34 * u), Color.BLACK)


func _draw_proposal(at: Vector2) -> void:
	var letters: String = _shown.letters
	if letters[0] == "W":
		_draw_clock(at + Vector2(_unit * 0.3, -_unit * 0.36), 20.0, letters.length(), Ui.ACCENT)
		return
	var way := Vector2(Logic.STEPS[letters[0]])
	for i in letters.length():
		_arrow(at + way * _unit * (i + 1.0), way, _unit * 0.2, Ui.ACCENT)


## A line for each self: its number, and what it does from now on. Lines of
## selves still to come stay empty.
func _draw_plan() -> void:
	for i in most:
		var y := _plan.position.y + (i + 0.5) * ROW
		var at := Vector2(_plan.position.x + 18.0, y)
		var me := i == earlier.size()
		var ink := Ui.ACCENT if me else Color.WHITE if i < earlier.size() else Ui.DIM
		Shapes.disc(self, at, 16.0, ink)
		if i > earlier.size():
			Shapes.disc(self, at, 12.0, Color.BLACK)
		if i >= par:
			# One more than needed: it costs a star.
			Kit.star(self, at, 11.0, Color.BLACK if i <= earlier.size() else Ui.DIM)
			draw_line(at + Vector2(-13, 13), at + Vector2(13, -13), ink if i > earlier.size() else Color.BLACK, 4.0)
		else:
			Kit.write(self, at, str(i + 1), 24, Color.BLACK if i <= earlier.size() else Color(0.6, 0.6, 0.6))
		if i > earlier.size():
			continue
		var letters := walk if me else past[i].substr(walk.length())
		var room_for := int((_plan.size.x - 60.0) / 32.0)
		if me:
			letters = letters.right(room_for)
		for k in mini(letters.length(), room_for):
			_draw_letter(Vector2(_plan.position.x + 62.0 + k * 32.0, y), letters[k], 14.0 if k == 0 and not me else 10.0, ink if me else Color.WHITE if k == 0 else Color(0.62, 0.62, 0.62))
		if not me and letters.length() < room_for:
			# Here it stays from then on.
			var x := _plan.position.x + 52.0 + letters.length() * 32.0
			draw_rect(Rect2(x, y - 3.0, _plan.end.x - x, 6.0), Color(0.3, 0.3, 0.3))


func _draw_letter(at: Vector2, letter: String, r: float, ink: Color) -> void:
	if letter == "W":
		Shapes.disc(self, at, r * 0.42, ink)
		return
	var way := Vector2(Logic.STEPS[letter])
	var out := way.orthogonal()
	Kit.three(self, at + way * r, at - way * r * 0.7 + out * r, at - way * r * 0.7 - out * r, ink)


func _draw_pads() -> void:
	var last := past.size() + 1 >= most
	for i in 2:
		var box := _pads[i]
		var asked: bool = not _shown.is_empty() and (_shown.what == "rewind" and i == 1)
		var can := i == 0 or can_rewind()
		var ink := Color.WHITE if can else Ui.DIM
		var full := i == 1 and can and not last or asked
		Shapes.bar(self, box, 26.0, Ui.ACCENT if full else ink)
		if not full:
			Shapes.bar(self, box.grow(-4.0), 22.0, Ui.DIM if _pad == i and can else Color.BLACK)
		elif _pad == i:
			Shapes.bar(self, box.grow(-6.0), 20.0, Color.WHITE)
		if full:
			ink = Color.BLACK
		var middle := box.get_center()
		if i == 0:
			Kit.write(self, middle + Vector2(22, 0), "Wait", 36, ink)
			Shapes.disc(self, middle - Vector2(52, 0), 21.0, ink)
			draw_line(middle - Vector2(52, 0), middle - Vector2(52, 13), Color.BLACK, 4.0)
			draw_line(middle - Vector2(52, 0), middle - Vector2(42, 0), Color.BLACK, 4.0)
		else:
			var text := "Walk again" if last else "Rewind"
			Kit.write(self, middle + Vector2(30, 0), text, 38, ink)
			for k in 2:
				var tip := middle + Vector2((-138.0 if last else -112.0) + k * 24.0, 0)
				Kit.three(self, tip, tip + Vector2(25, -18), tip + Vector2(25, 18), ink)
