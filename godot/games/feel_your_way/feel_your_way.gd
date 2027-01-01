extends Node2D
## Feel Your Way: a dark room and a lit door. A tap sends out a ring that shows
## the walls it passes, and wakes the sleepers it passes. They walk to where the
## ring was made, so do not stay there. Slipping past one that is awake pays, and
## the gem lights up the whole room.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Figures := preload("res://shared/figures.gd")
const Shapes := preload("res://shared/shapes.gd")
const Stick := preload("res://shared/walk_stick.gd")
const Cave := preload("res://games/feel_your_way/cave.gd")

enum { ASLEEP, WAKING, WALKING, LOOKING, HOMING }

const FIELD := Vector2(660, 960)
const ROOM := Vector2(660, 1010)  # with the row of rings under it
const SPEED := 265.0
const RING_SPEED := 560.0
const REACH := 440.0  # how far a ring goes
const GAP := 0.45  # seconds between rings
const ME := 0.17  # radius in cells
const THEM := 0.2
const TOUCH := 0.31  # between the two middles, less than drawn
const QUIET := 5  # a room pays this much more, less one for every ring
const GEM := 3
const SPARES := 1
const WAKE := 0.7  # seconds from hearing to walking
const LOOK := 1.6

var rng := RandomNumberGenerator.new()
var score := 0
var room := 0
var over := false
var spares := SPARES
var pos := Vector2.ZERO  # in field units
var vel := Vector2.ZERO
var side := 100.0  # of a cell
var origin := Vector2.ZERO  # corner of the room
var cave: Cave
var rings: Array[Dictionary] = []  # {at, wide}
var used := 0  # rings in this room
var lit := PackedFloat32Array()  # when each wall was last lit
var known := PackedByteArray()  # walls seen at least once
var things: Array[Dictionary] = []  # the sleepers
var has_gem := false
var safe := 0.0
var time := 0.0

var steps: Array = []  # [place, age]: where sleepers that walk set their feet
var hud := Hud.new()

var _stick := Stick.new()
var _since := 9.0  # last ring
var _points := PackedVector2Array()
var _inks := PackedColorArray()
var _gem_lit := -9.0
var _near := PackedInt32Array()  # walls round the cell the walker is in
var _near_cell := Vector2i(-1, -1)
var _bump := 0.0
var _hit := 1.0
var _enter := 0.0
var _told := {}


func _ready() -> void:
	Shapes.prepare(self)
	add_child(_stick)
	_stick.tapped.connect(ring)
	hud.setup(self, "feel_your_way", "FEEL A WAY", "Tap to light up the walls")
	restart()


func restart() -> void:
	score = 0
	room = 0
	over = false
	spares = SPARES
	time = 0.0
	_hit = 1.0
	_told.clear()
	_stick.let_go()
	hud.score(0)
	_next_room(false, 0.5)


func _next_room(from_top: bool, column: float) -> void:
	room += 1
	cave = Cave.new(room, rng, from_top, column)
	side = minf(FIELD.x / cave.size.x, FIELD.y / cave.size.y)
	origin = (FIELD - Vector2(cave.size) * side) / 2.0
	pos = centre(cave.start)
	vel = Vector2.ZERO
	rings.clear()
	used = 0
	var many := cave.ends.size() / 2
	lit.resize(many)
	lit.fill(-99.0)
	known.resize(many)
	known.fill(0)
	_points.resize(many * 2)
	_inks.resize(many)
	for i in many:
		var a := cave.ends[i * 2]
		var b := cave.ends[i * 2 + 1]
		var longer := (b - a) * 4.0 / side
		_points[i * 2] = origin + (a - longer) * side
		_points[i * 2 + 1] = origin + (b + longer) * side
	_near_cell = Vector2i(-1, -1)
	things.clear()
	steps.clear()
	for home in cave.homes:
		things.append({"home": home, "cell": home, "to": home, "part": 0.0, "state": ASLEEP, "wait": 0.0, "goal": home, "far": PackedInt32Array(), "lit": -99.0, "near": false, "paid": false, "foot": 0.0})
	has_gem = cave.gem.x >= 0
	_gem_lit = -99.0
	safe = 0.6
	_enter = 0.0
	_since = 9.0
	match room:
		1:
			hud.show_hint("Tap: a ring shows the walls", 99.0)
		2:
			hud.show_hint("Rings wake sleepers. They come to look", 7.0)
		3:
			hud.show_hint("Fewer rings pay more. Find the gem", 6.0)
		_:
			hud.show_hint("Room %d" % room, 2.0)


func centre(cell: Vector2i) -> Vector2:
	return origin + (Vector2(cell) + Vector2(0.5, 0.5)) * side


func cell_of(at: Vector2) -> Vector2i:
	return Vector2i((at - origin) / side).clamp(Vector2i.ZERO, cave.size - Vector2i.ONE)


## How long walls stay lit. In the first rooms a trace of them stays for good.
func glow() -> float:
	return lerpf(6.0, 3.4, clampf((room - 1) / 14.0, 0.0, 1.0))


func traces() -> bool:
	return room <= 4


func pace() -> float:
	return minf(105.0 + 7.0 * room, 215.0)


func worth() -> int:
	return maxi(0, QUIET - used)


func ring() -> void:
	if over or _since < GAP or hud.is_open():
		return
	_since = 0.0
	used += 1
	rings.append({"at": pos, "wide": 0.0})
	hud.play("whoosh", 1.3)
	hud.buzz(10)
	if room == 1 and used == 1:
		hud.show_hint("Drag to walk to the lit door", 99.0)


func advance(delta: float, steer: Vector2) -> void:
	_hit += delta
	time += delta
	if over:
		return
	_since += delta
	for i in range(steps.size() - 1, -1, -1):
		steps[i][1] += delta
		if steps[i][1] > 0.7:
			steps.remove_at(i)
	_enter += delta
	_bump = maxf(0.0, _bump - delta)
	safe = maxf(0.0, safe - delta)
	vel = vel.lerp(steer.limit_length(1.0) * SPEED, 1.0 - exp(-delta * 16.0))
	pos += vel * delta
	_walls()
	_spread(delta)
	for thing in things:
		_walk(thing, delta)
		_passed(thing)
		if thing.state in [WALKING, HOMING]:
			thing.foot -= delta
			if thing.foot <= 0.0:
				thing.foot = 0.34
				steps.append([spot(thing), 0.0])
		if _close(thing):
			_caught(thing)
			if over:
				return
	if has_gem and pos.distance_to(centre(cave.gem)) < side * 0.4:
		has_gem = false
		score += GEM
		hud.score(score)
		hud.play("good", 1.3)
		hud.burst(to_screen(pos), Ui.ACCENT, 10)
		hud.show_hint("A gem: +%d, and light" % GEM, 2.0)
		lit.fill(time + 1.5)
		known.fill(1)
	if pos.distance_to(centre(cave.door)) < side * 0.36:
		_leave()


## Pushes the walker out of the walls round its cell. A wall that is touched is
## felt, and shows for a moment.
func _walls() -> void:
	var cell := cell_of(pos)
	if cell != _near_cell:
		_near_cell = cell
		_near.clear()
		for y in range(maxi(0, cell.y - 1), mini(cave.size.y, cell.y + 2)):
			for x in range(maxi(0, cell.x - 1), mini(cave.size.x, cell.x + 2)):
				for way in 4:
					var wall := cave.wall_at(Vector2i(x, y), way)
					if wall >= 0 and wall not in _near:
						_near.append(wall)
	var wide := ME * side + 3.0
	for wall in _near:
		var near := Geometry2D.get_closest_point_to_segment(pos, _points[wall * 2], _points[wall * 2 + 1])
		var by := pos - near
		var far := by.length()
		if far >= wide or far < 0.001:
			continue
		var normal := by / far
		pos = near + normal * wide
		var into := vel.dot(normal)
		if into < 0.0:
			vel -= normal * into
			if into < -110.0 and _bump <= 0.0:
				hud.play("tick", 0.6)
				_bump = 0.25
		known[wall] = 1
		lit[wall] = maxf(lit[wall], time - glow() * 0.55)


func _spread(delta: float) -> void:
	for i in range(rings.size() - 1, -1, -1):
		var one := rings[i]
		var before: float = one.wide
		one.wide += RING_SPEED * delta
		for wall in lit.size():
			var far: float = (_points[wall * 2] + _points[wall * 2 + 1]).distance_to(one.at * 2.0) / 2.0
			if far >= before and far < one.wide or before == 0.0 and far < 1.0:
				lit[wall] = time
				known[wall] = 1
		if has_gem:
			var far := centre(cave.gem).distance_to(one.at)
			if far >= before and far < one.wide:
				_gem_lit = time
		for thing in things:
			var far := spot(thing).distance_to(one.at)
			if far >= before and far < one.wide:
				_hear(thing, one.at)
		if one.wide > REACH:
			rings.remove_at(i)


func spot(thing: Dictionary) -> Vector2:
	return centre(thing.cell).lerp(centre(thing.to), thing.part)


func _hear(thing: Dictionary, at: Vector2) -> void:
	thing.lit = time
	thing.goal = cell_of(at)
	thing.far = cave.steps_to(thing.goal)
	if thing.state == ASLEEP:
		thing.state = WAKING
		thing.wait = WAKE
		hud.play("tap", 0.6)
		if not _told.has("wake"):
			_told.wake = true
			hud.show_hint("It heard you. Go somewhere else", 4.0)
	elif thing.state != WAKING:
		thing.state = WALKING


func _walk(thing: Dictionary, delta: float) -> void:
	match thing.state:
		ASLEEP:
			# Stepping on one wakes it, with time to get away.
			if spot(thing).distance_to(pos) < TOUCH * side:
				_hear(thing, pos)
		WAKING:
			thing.wait -= delta
			if thing.wait <= 0.0:
				thing.state = WALKING
		LOOKING:
			thing.wait -= delta
			if thing.wait <= 0.0:
				thing.state = HOMING
				thing.goal = thing.home
				thing.far = cave.steps_to(thing.home)
		WALKING, HOMING:
			if thing.cell == thing.to:
				if thing.cell == thing.goal:
					if thing.state == HOMING:
						thing.state = ASLEEP
					else:
						thing.state = LOOKING
						thing.wait = LOOK
					return
				for way in 4:
					if cave.is_open(thing.cell, way):
						var next: Vector2i = thing.cell + Cave.WAYS[way]
						if thing.far[cave.index(next)] < thing.far[cave.index(thing.to)]:
							thing.to = next
				if thing.to == thing.cell:
					return
			thing.part += pace() * (0.8 if thing.state == HOMING else 1.0) * delta / side
			if thing.part >= 1.0:
				thing.part = 0.0
				thing.cell = thing.to
				if spot(thing).distance_to(pos) < side * 4.0:
					hud.play("tick", 0.5)  # its steps; the eyes show the same


func _close(thing: Dictionary) -> bool:
	return safe <= 0.0 and thing.state not in [ASLEEP, WAKING] and spot(thing).distance_to(pos) < TOUCH * side


## Once in a room, each of them pays for a narrow escape.
func _passed(thing: Dictionary) -> void:
	if thing.paid or thing.state in [ASLEEP, WAKING]:
		thing.near = false
		return
	var far := spot(thing).distance_to(pos)
	if far < side * 0.95 and safe <= 0.0:
		thing.near = true
	elif thing.near and far > side * 1.5:
		thing.paid = true
		score += 1
		hud.score(score)
		hud.play("good", 1.3)
		hud.burst(to_screen(pos), Ui.ACCENT, 8)
		hud.show_hint("Close! +1", 1.5)


func _caught(_thing: Dictionary) -> void:
	_hit = 0.0
	hud.shake(8)
	hud.buzz(50)
	if spares <= 0:
		over = true
		for i in lit.size():
			lit[i] = time  # the whole room can be seen at the end
			known[i] = 1
		hud.finish(score)
		return
	spares -= 1
	safe = 2.2
	hud.play("hit", 0.8)
	hud.show_hint("Boo! It lets you go this once", 3.5)
	for thing in things:
		if thing.state != ASLEEP:
			thing.state = HOMING
			thing.goal = thing.home
			thing.far = cave.steps_to(thing.home)


func _leave() -> void:
	var paid := 1 + worth()
	score += paid
	hud.score(score)
	hud.play("great" if worth() >= 3 else "good", 0.9 + (room % 6) * 0.1)
	hud.buzz(20)
	hud.burst(to_screen(centre(cave.door)), Ui.ACCENT, 16)
	var column := (cave.door.x + 0.5) / cave.size.x
	_next_room(cave.door.y == 0, column)
	var note := "Room %d: +%d" % [room - 1, paid]
	if (room - 1) % 5 == 0 and spares < SPARES:
		spares += 1
		note += " and your spare is back"
	if room > 3:
		hud.show_hint(note, 2.5)


func _process(delta: float) -> void:
	delta = minf(delta, 0.033)
	_stick.read(delta)
	advance(delta, _stick.value)
	refresh()


func refresh() -> void:
	if not over or _hit < 1.0:
		queue_redraw()


func to_screen(at: Vector2) -> Vector2:
	var field := hud.fit(ROOM)
	return field.position + at * field.size.x / FIELD.x


# --- Drawing --------------------------------------------------------------------

## For the hand in shared/ghost.gd.
func show_how() -> Array:
	var at := to_screen(pos)
	return [at, PackedVector2Array([at, at + Vector2(0, -150)])]


func _draw() -> void:
	var field := hud.fit(ROOM)
	var by := field.size.x / FIELD.x
	draw_set_transform(field.position, 0.0, Vector2(by, by))
	for one in rings:
		var left: float = 1.0 - one.wide / REACH
		draw_arc(one.at, maxf(4.0, one.wide), 0.0, TAU, 56, Color(1, 1, 1, 0.25 + 0.6 * left), 5.0)
	# Footsteps can be seen in the dark, so nobody needs the sound.
	for foot: Array in steps:
		draw_arc(foot[0], side * (0.12 + foot[1] * 0.45), 0.0, TAU, 24, Color(1, 1, 1, 0.7 * (1.0 - foot[1] / 0.7)), 3.0)
	_draw_door()
	_draw_walls()
	if has_gem:
		var bright := clampf((glow() - time + _gem_lit) / glow() * 1.5, 0.0, 1.0)
		if centre(cave.gem).distance_to(pos) < side * 1.3:
			bright = maxf(bright, 0.75)
		elif _gem_lit > 0.0:
			bright = maxf(bright, 0.4)
		if bright > 0.0:
			_gem(centre(cave.gem), side * 0.17, Color(Ui.ACCENT, bright))
	for thing in things:
		_draw_thing(thing)
	_draw_me()
	# What the room still pays: a small ring for every ring not yet made.
	for i in QUIET:
		var full := i < worth()
		Shapes.ring(self, Vector2(330.0 + (i - 2) * 44.0, ROOM.y - 20.0), 15.0, 0.25 if full else 0.15, Color.WHITE if full else Ui.DIM)
		if full:
			Shapes.disc(self, Vector2(330.0 + (i - 2) * 44.0, ROOM.y - 20.0), 5.0, Color.WHITE)
	if spares > 0:
		_figure(Vector2(34, ROOM.y - 20.0), 15.0, Vector2.ZERO)


func _draw_walls() -> void:
	var long := glow()
	var rest := 0.36 if traces() else 0.0
	var feel := side * 0.8
	for i in lit.size():
		var bright := clampf((long - time + lit[i]) / long * 1.6, 0.0, 1.0)
		if known[i]:
			bright = maxf(bright, rest)
		if bright < 0.45:
			# Walls at arm's length can always be made out.
			var near := Geometry2D.get_closest_point_to_segment(pos, _points[i * 2], _points[i * 2 + 1]).distance_to(pos)
			if near < feel:
				bright = maxf(bright, 0.45)
		_inks[i] = Color(bright, bright, bright)
	draw_multiline_colors(_points, _inks, 8.0)


func _draw_door() -> void:
	var at := centre(cave.door)
	var beat := 1.0 + 0.05 * sin(time * 4.0)
	var half := side * 0.27 * beat
	Shapes.bar(self, Rect2(at - Vector2(half, half * 1.15), Vector2(half * 2.0, half * 2.3)), half * 0.6, Ui.ACCENT)
	Shapes.bar(self, Rect2(at - Vector2(half * 0.68, half * 0.8), Vector2(half * 1.36, half * 1.95)), half * 0.42, Color.BLACK)
	Shapes.disc(self, at + Vector2(half * 0.32, half * 0.15), half * 0.14, Ui.ACCENT)


func _gem(at: Vector2, wide: float, tone: Color) -> void:
	draw_primitive(PackedVector2Array([at + Vector2(0, -wide * 1.2), at + Vector2(wide, 0), at + Vector2(0, wide * 1.2), at + Vector2(-wide, 0)]), PackedColorArray([tone, tone, tone, tone]), PackedVector2Array())
	draw_line(at + Vector2(-wide * 0.6, -wide * 0.1), at + Vector2(wide * 0.6, -wide * 0.1), Color.BLACK, 4.0)


## Round and shaggy. Asleep it can only be seen when near or lit; awake its eyes
## shine wherever it is.
func _draw_thing(thing: Dictionary) -> void:
	var at := spot(thing)
	var wide := THEM * side * 1.25
	var bright := clampf((glow() - time + thing.lit) / glow() * 1.5, 0.0, 1.0)
	var asleep: bool = thing.state == ASLEEP
	var close := at.distance_to(pos) < side * 1.7
	bright = maxf(bright, 0.0 if asleep and not close else 0.55)
	if bright <= 0.02:
		return
	var tone := Color(bright, bright, bright)
	for i in 9:
		var way := Vector2.from_angle(TAU * i / 9.0 + 0.2)
		Shapes.disc(self, at + way * wide * 0.82, wide * 0.3, tone)
	Shapes.disc(self, at, wide * 0.92, tone)
	Shapes.disc(self, at, wide * 0.78, Color.BLACK)
	var ahead := Vector2.ZERO
	if thing.to != thing.cell:
		ahead = Vector2(thing.to - thing.cell) * wide * 0.2
	elif thing.state == LOOKING:
		ahead = Vector2(sin(thing.wait * 6.0) * wide * 0.3, 0)
	for way: float in [-1.0, 1.0]:
		var eye := at + Vector2(way * wide * 0.34, -wide * 0.05) + ahead
		if asleep:
			draw_line(eye - Vector2(wide * 0.2, 0), eye + Vector2(wide * 0.2, 0), tone, 4.0)
		else:
			var open: float = 1.0 if thing.state != WAKING else 1.0 - thing.wait / WAKE
			Shapes.disc(self, eye, wide * 0.27 * maxf(0.3, open), Color.WHITE)
			Shapes.disc(self, eye + ahead * 0.4, wide * 0.11, Color.BLACK)
	if asleep:
		var up := fposmod(time * 0.6 + thing.home.x * 0.37, 1.0)
		Shapes.ring(self, at + Vector2(wide * 0.8, -wide * (0.7 + up * 0.7)), 4.0 + up * 6.0, 0.3, Color(tone, 1.0 - up))
	elif thing.state == WALKING and thing.goal == cell_of(pos):
		# A mark over its head: it is coming to where you are standing.
		Shapes.bar(self, Rect2(at + Vector2(-4, -wide - 34.0), Vector2(8, 19)), 4.0, Color.WHITE)
		Shapes.disc(self, at + Vector2(0, -wide - 7.0), 4.5, Color.WHITE)


func _draw_me() -> void:
	if safe > 0.0 and _enter > 0.7:
		Shapes.ring(self, pos, ME * side + 13.0, 0.1, Color.WHITE)
	_figure(pos, ME * side, vel / SPEED)
	if _hit < 0.5:
		Shapes.ring(self, pos, 30.0 + _hit * 240.0, 0.1, Color(1, 1, 1, 1.0 - _hit * 2.0))


func _figure(at: Vector2, wide: float, way: Vector2) -> void:
	Figures.explorer(self, at, wide * 2.9, way, Ui.ACCENT, sin(time * 13.0) * minf(1.0, way.length()))
