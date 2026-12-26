extends Node2D
## Soft Shoes: slip past the night guards, take the cakes and leave by the door.
## Small steps are silent, big ones are heard. Whoever is seen starts the room
## again, and nothing else is lost.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Save := preload("res://shared/save.gd")
const Shapes := preload("res://shared/shapes.gd")
const Kit := preload("res://shared/level_kit.gd")
const Stars := preload("res://shared/star_row.gd")
const Stick := preload("res://shared/walk_stick.gd")
const Room := preload("res://games/soft_shoes/room.gd")

const FIELD := Vector2(660, 960)
const SOFT := 120.0  # speed that nobody hears
const LOUD := 235.0
const LIMIT := 0.62  # of the pull: more than this is loud
const ME := 17.0
const HEARD := 200.0  # how far a loud step carries
const STEP := 0.27  # seconds between loud steps
const NOTICE := 0.42  # seconds in view until a guard is sure
const LISTEN := 2.4  # how long a guard looks where a noise was
const BACK := 1.1  # seconds before the room starts again
const RAYS := 13

static var _list: PackedStringArray

var level := 1
var room: Room
var pos := Vector2.ZERO
var loud := false
var moving := 0.0  # speed now
var taken: Array[bool] = []
var clocks := PackedFloat32Array()  # each guard's place in its round
var heard := PackedFloat32Array()  # seconds each still looks for a noise
var noise := PackedVector2Array()  # where it was
var sure := PackedFloat32Array()  # 0 to 1: how nearly each guard has seen you
var turned := PackedFloat32Array()  # where each really looks, as an angle
var tries := 1
var back := 0.0
var done := false

var hud := Hud.new()

var _stick := Stick.new()
var _floor := Node2D.new()
var _cakes := Node2D.new()  # above the light of the guards, drawn only when one is taken
var _step := 0.0
var _ripples: Array[Dictionary] = []
var _time := 0.0
var _way := Vector2.UP
var _pop := 1.0
var _pop_at := Vector2.ZERO
var _finder := -1
var _corners := PackedVector2Array()
var _inks := PackedColorArray()
var _order := PackedInt32Array()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/soft_shoes/rooms.txt").replace("\r", "").split("\n", false)
	return _list


## Rooms never run out: after the last one the later half comes back mirrored.
static func room_for(number: int) -> Room:
	var found := Kit.pick(number, list().size())
	return Room.new(list()[found[0]], found[1] & 3)


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_floor)
	_floor.show_behind_parent = true
	_floor.draw.connect(_draw_floor)
	add_child(_floor)
	Shapes.prepare(_cakes)
	_cakes.draw.connect(_draw_cakes)
	add_child(_cakes)
	get_viewport().size_changed.connect(_cakes.queue_redraw)
	add_child(_stick)
	get_viewport().size_changed.connect(_floor.queue_redraw)
	hud.setup(self, "soft_shoes", "SOFT SHOES", "Drag a little to walk softly")
	hud.next.connect(func() -> void: deal(level + 1))
	deal(Save.best("soft_shoes") + 1)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	room = room_for(level)
	tries = 1
	hud.title.text = "ROOM %d" % level
	hud.show_hint({1: "Drag a little to walk softly", 2: "A long pull runs, and guards hear it", 3: "The cakes are optional. All three: 3 stars"}.get(level, "One cake opens the door"), 9.0)
	_begin()


func _begin() -> void:
	pos = Room.middle(room.start)
	moving = 0.0
	loud = false
	done = false
	back = 0.0
	taken = [false, false, false]
	var many := room.guards.size()
	for row in [clocks, heard, sure, turned, noise]:
		row.resize(many)
		row.fill(Vector2.ZERO if row is PackedVector2Array else 0.0)
	clocks.fill(0.0)
	heard.fill(0.0)
	sure.fill(0.0)
	noise.fill(Vector2.ZERO)
	turned.resize(many)
	for i in many:
		turned[i] = room.where(i, 0.0).z
	_ripples.clear()
	_step = 0.0
	_pop = 1.0
	_finder = -1
	_way = Vector2.UP
	_stick.let_go()
	_corners.resize(many * (RAYS + 1))
	_inks.resize(many * (RAYS + 1))
	_order.resize(many * (RAYS - 1) * 3)
	var at := 0
	for i in many:
		var first := i * (RAYS + 1)
		for k in RAYS - 1:
			_order[at] = first
			_order[at + 1] = first + k + 1
			_order[at + 2] = first + k + 2
			at += 3
	hud.message.text = "0 of 3 cakes"
	_floor.queue_redraw()
	_cakes.queue_redraw()


func cakes() -> int:
	return taken.count(true)


## A guard as it really stands: its round, or turned towards a noise.
func view(guard: int) -> Vector3:
	var here := room.where(guard, clocks[guard])
	here.z = turned[guard]
	return here


func advance(delta: float, steer: Vector2) -> void:
	_time += delta
	_pop += delta
	for i in range(_ripples.size() - 1, -1, -1):
		_ripples[i].age += delta
		if _ripples[i].age > 0.5:
			_ripples.remove_at(i)
	if done:
		return
	if back > 0.0:
		back -= delta
		if back <= 0.0:
			tries += 1
			_begin()
			hud.show_hint("Take your time. You may wait as long as you like", 4.0)
		return
	_move(delta, steer)
	for i in clocks.size():
		_guard(i, delta)
		if back > 0.0:
			return
	for i in room.cakes.size():
		if not taken[i] and pos.distance_to(Room.middle(room.cakes[i])) < 36.0:
			taken[i] = true
			_pop = 0.0
			_pop_at = Room.middle(room.cakes[i])
			hud.score("%d of 3 cakes" % cakes())
			hud.play("good", 0.9 + cakes() * 0.15)
			hud.buzz(15)
			hud.burst(to_screen(_pop_at), Ui.ACCENT, 10)
			_floor.queue_redraw()
			_cakes.queue_redraw()
			if cakes() == 1:
				hud.show_hint("The door is open. Or go for more", 4.0)
	if pos.distance_to(Room.middle(room.door)) < 34.0:
		if cakes() > 0:
			done = true
			hud.burst(to_screen(pos), Ui.ACCENT, 20)
			hud.cleared(level, "%d star%s" % [cakes(), "" if cakes() == 1 else "s"], "All three cakes, and nobody saw" if cakes() == 3 else "%d of 3 cakes. More of them, more stars" % cakes())
		elif hud.hint.modulate.a < 0.1:
			hud.show_hint("One cake opens the door", 2.0)


func _move(delta: float, steer: Vector2) -> void:
	var pull := minf(1.0, steer.length())
	# A little slack, so nobody starts to run by a hair.
	loud = pull > (LIMIT - 0.06 if loud else LIMIT)
	var speed := LOUD if loud else SOFT * minf(1.0, pull / 0.42)
	moving = lerpf(moving, speed if pull > 0.02 else 0.0, 1.0 - exp(-delta * 25.0))
	if pull > 0.02:
		_way = steer / steer.length()
	if moving < 2.0:
		return
	pos += _way * moving * delta
	pos = pos.clamp(Vector2(ME, ME), FIELD - Vector2(ME, ME))
	var cell := Vector2i(pos / Room.SIDE)
	for y in range(cell.y - 1, cell.y + 2):
		for x in range(cell.x - 1, cell.x + 2):
			var other := Vector2i(x, y)
			if x < 0 or y < 0 or x >= Room.SIZE.x or y >= Room.SIZE.y or not room.is_wall(other):
				continue
			var corner := Vector2(other) * Room.SIDE
			var by := pos - pos.clamp(corner, corner + Vector2(Room.SIDE, Room.SIDE))
			var far := by.length()
			if far < ME and far > 0.001:
				pos += by / far * (ME - far)
	_step -= delta * (1.0 if loud else 0.55)
	if _step <= 0.0:
		_step = STEP
		if loud:
			hud.play("tap", 0.75)
			_ripples.append({"at": pos, "age": 0.0, "loud": true})
			for i in clocks.size():
				var here := room.where(i, clocks[i])
				if Vector2(here.x, here.y).distance_to(pos) < HEARD:
					if heard[i] <= 0.0:
						hud.play("tick", 0.7)
					heard[i] = LISTEN
					noise[i] = pos
		else:
			_ripples.append({"at": pos, "age": 0.0, "loud": false})


func _guard(i: int, delta: float) -> void:
	# While it listens it stands still, and goes on with its round afterwards.
	var wanted: float
	if heard[i] > 0.0:
		heard[i] -= delta
		var from := room.where(i, clocks[i])
		wanted = (noise[i] - Vector2(from.x, from.y)).angle()
	else:
		clocks[i] += delta
		wanted = room.where(i, clocks[i]).z
	var off := angle_difference(turned[i], wanted)
	turned[i] += clampf(off, -7.0 * delta, 7.0 * delta)
	var here := view(i)
	var far := Vector2(here.x, here.y).distance_to(pos)
	if far < 36.0:
		sure[i] = 1.0
	elif room.sees(here, pos):
		if sure[i] <= 0.0:
			hud.play("tick", 1.5)
		sure[i] += delta / NOTICE * (1.6 if far < 110.0 else 1.0)
	else:
		sure[i] = maxf(0.0, sure[i] - delta * 1.2)
	if sure[i] >= 1.0:
		_finder = i
		back = BACK
		hud.play("bad")
		hud.buzz(40)
		hud.shake(6)
		hud.show_hint("Seen! The room starts again", 3.0)


func _process(delta: float) -> void:
	delta = minf(delta, 0.033)
	_stick.read(delta)
	var steer := _stick.value
	# Keys walk softly; Shift or Space runs.
	if not _stick.held:
		steer = steer.limit_length(1.0) * (1.0 if Input.is_key_pressed(KEY_SHIFT) or Input.is_action_pressed("ui_accept") else 0.5)
	advance(delta, steer)
	refresh()


func refresh() -> void:
	if not done:
		queue_redraw()


func to_screen(at: Vector2) -> Vector2:
	var field := hud.fit(FIELD)
	return field.position + at * field.size.x / FIELD.x


# --- Drawing --------------------------------------------------------------------

func _place(canvas: Node2D) -> void:
	var field := hud.fit(FIELD)
	var by := field.size.x / FIELD.x
	canvas.draw_set_transform(field.position, 0.0, Vector2(by, by))


func _draw_floor() -> void:
	Stars.row(_floor, Stars.corner(self, hud), cakes())
	_place(_floor)
	_floor.draw_rect(Rect2(Vector2.ZERO, FIELD).grow(5.0), Color(0.6, 0.6, 0.6), false, 5.0)
	# Hedges: a dark block with a light edge wherever the floor begins.
	for i in room.walls.size():
		if room.walls[i]:
			var cell := Vector2i(i % Room.SIZE.x, i / Room.SIZE.x)
			var corner := Vector2(cell) * Room.SIDE
			_floor.draw_rect(Rect2(corner, Vector2(Room.SIDE, Room.SIDE)), Color(0.13, 0.13, 0.13))
			for way: Vector2i in Room.WAYS:
				var beside := cell + way
				if not (Rect2i(Vector2i.ZERO, Room.SIZE).has_point(beside) and room.is_wall(beside)):
					var middle := Room.middle(cell) + Vector2(way) * 28.0
					var along := Vector2(way.y, way.x).abs() * 30.0
					_floor.draw_line(middle - along, middle + along, Color(0.78, 0.78, 0.78), 4.0)
	# The door: shut with a bar until there is a cake.
	var at := Room.middle(room.door)
	var open := cakes() > 0
	Shapes.bar(_floor, Rect2(at - Vector2(23, 27), Vector2(46, 54)), 14.0, Ui.ACCENT if open else Color(0.6, 0.6, 0.6))
	Shapes.bar(_floor, Rect2(at - Vector2(16, 20), Vector2(32, 47)), 9.0, Color.BLACK)
	if open:
		Kit.three(_floor, at + Vector2(-9, 3), at + Vector2(9, 3), at + Vector2(0, -10), Ui.ACCENT)
		Shapes.bar(_floor, Rect2(at + Vector2(-3, 2), Vector2(6, 12)), 2.0, Ui.ACCENT)
	else:
		Shapes.bar(_floor, Rect2(at + Vector2(-20, -3), Vector2(40, 8)), 3.0, Color(0.6, 0.6, 0.6))


func _draw() -> void:
	_place(self)
	_draw_views()
	for ripple in _ripples:
		var part: float = ripple.age / 0.5
		if ripple.loud:
			draw_arc(ripple.at, 20.0 + part * (HEARD - 20.0), 0.0, TAU, 40, Color(1, 1, 1, 0.75 * (1.0 - part)), 4.0)
		else:
			Shapes.ring(self, ripple.at, 14.0 + part * 14.0, 0.15, Color(1, 1, 1, 0.5 * (1.0 - part)))
	for i in clocks.size():
		_draw_guard(i)
	_draw_me()
	if _pop < 0.7:
		Kit.write(self, _pop_at + Vector2(0, -34.0 - _pop * 40.0), "Yum", 32, Color.WHITE)
	if _stick.held:
		draw_set_transform(Vector2.ZERO)
		var tone := Color(1, 1, 1, 0.5)
		draw_arc(_stick.from, Stick.REACH * LIMIT, 0.0, TAU, 32, tone, 3.0)
		draw_arc(_stick.from, Stick.REACH, 0.0, TAU, 36, Color(1, 1, 1, 0.25), 3.0)
		Shapes.disc(self, _stick.from + (_stick.at - _stick.from).limit_length(Stick.REACH), 13.0, tone)


## All views are one mesh: a fan of rays for each guard, stopped by hedges.
func _draw_views() -> void:
	if clocks.is_empty():
		return
	for i in clocks.size():
		var here := view(i)
		var from := Vector2(here.x, here.y)
		var first := i * (RAYS + 1)
		var bright := 0.36 + 0.24 * sure[i]
		_corners[first] = from
		_inks[first] = Color(bright + 0.16, bright + 0.16, bright + 0.16)
		for k in RAYS:
			var way := Vector2.from_angle(here.z + (float(k) / (RAYS - 1) - 0.5) * 2.0 * Room.HALF)
			_corners[first + k + 1] = from + way * room.ray(from, way, Room.RANGE)
			_inks[first + k + 1] = Color(bright, bright, bright)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _order, _corners, _inks)
	for i in clocks.size():
		var first := i * (RAYS + 1)
		draw_line(_corners[first], _corners[first + 1], Color(0.7, 0.7, 0.7), 3.0)
		draw_line(_corners[first], _corners[first + RAYS], Color(0.7, 0.7, 0.7), 3.0)


func _draw_guard(i: int) -> void:
	var here := view(i)
	var at := Vector2(here.x, here.y)
	var ahead := Vector2.from_angle(here.z)
	Shapes.disc(self, at, 27.0, Color.BLACK)
	Shapes.disc(self, at, 23.0, Color.WHITE)
	# Seen from above: two eyes in front, and a cap with its peak over them.
	var side := ahead.orthogonal()
	for turn: float in [-1.0, 1.0]:
		Shapes.disc(self, at + ahead * 14.0 + side * turn * 8.5, 5.0, Color.BLACK)
	Shapes.disc(self, at - ahead * 5.0, 15.5, Color.BLACK)
	Shapes.disc(self, at - ahead * 5.0, 11.5, Color.WHITE)
	Kit.four(self, at + side * 13.0 - ahead * 1.0, at + side * 9.0 + ahead * 8.0, at - side * 9.0 + ahead * 8.0, at - side * 13.0 - ahead * 1.0, Color.BLACK)
	Shapes.disc(self, at - ahead * 6.0, 3.5, Color.BLACK)
	var over := at + Vector2(0, -46)
	if sure[i] > 0.0 or i == _finder:
		var full := 1.0 if i == _finder else clampf(sure[i], 0.0, 1.0)
		Shapes.disc(self, over, 20.0, Color.BLACK)
		draw_arc(over, 17.0, -PI / 2.0, -PI / 2.0 + TAU * full, 24, Color.WHITE, 5.0)
		Shapes.bar(self, Rect2(over + Vector2(-2.5, -10), Vector2(5, 12)), 2.5, Color.WHITE)
		Shapes.disc(self, over + Vector2(0, 7), 3.0, Color.WHITE)
	elif heard[i] > 0.0:
		Shapes.disc(self, over, 20.0, Color.BLACK)
		Kit.write(self, over, "?", 36, Color.WHITE)


func _draw_cakes() -> void:
	_place(_cakes)
	for i in room.cakes.size():
		if not taken[i]:
			var at := Room.middle(room.cakes[i])
			Shapes.bar(_cakes, Rect2(at + Vector2(-23, -8), Vector2(46, 28)), 7.0, Color.BLACK)
			Shapes.bar(_cakes, Rect2(at + Vector2(-20, -5), Vector2(40, 22)), 5.0, Color.WHITE)
			_cakes.draw_rect(Rect2(at + Vector2(-20, 4), Vector2(40, 5)), Color.BLACK)
			Shapes.disc(_cakes, at + Vector2(0, -11), 10.0, Color.BLACK)
			Shapes.disc(_cakes, at + Vector2(0, -11), 7.5, Ui.ACCENT)


func _draw_me() -> void:
	var bob := sin(_time * (22.0 if loud else 11.0)) * minf(1.0, moving / SOFT)
	var side := _way.orthogonal()
	for turn: float in [-1.0, 1.0]:
		Shapes.disc(self, pos + side * turn * 9.0 + _way * turn * bob * 11.0, 9.5, Color.BLACK)
		Shapes.disc(self, pos + side * turn * 9.0 + _way * turn * bob * 11.0, 7.0, Color.WHITE)
	Shapes.disc(self, pos, ME + 3.0, Color.BLACK)
	Shapes.disc(self, pos, ME, Ui.ACCENT)
	for turn: float in [-1.0, 1.0]:
		Shapes.disc(self, pos + _way * 7.0 + side * turn * 6.0, 3.6, Color.BLACK)
