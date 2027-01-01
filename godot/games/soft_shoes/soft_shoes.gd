extends Node2D
## Soft Shoes: slip past the night guards, take the cakes and leave by the door.
## Small steps are silent, big ones are heard, and a meow draws guards near by.
## Whoever is seen goes back to the start and drops the last cake.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Figures := preload("res://shared/figures.gd")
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
const NOTICE := 0.5  # seconds in view until a guard is sure
const LISTEN := 2.4  # how long a guard looks where a noise was
const MEOW := 1.2  # seconds between two
const CLOSE := 0.4  # nearly seen this much, getting away is cheered
const BACK := 0.8  # seconds before the room starts again
const RAYS := 13
const HELP := 4  # from this try on the game offers to show a way,
const PASS := 6  # and from this one to go on to the next room
const SLOW := 100.0  # seconds in a room that count as much as HELP tries
const PLACES := ["Garden", "Gallery", "Library", "Kitchen", "Cellar"]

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
var spent := 0.0  # seconds in this room, all tries together
var helped := false  # the way is being shown
var lead := PackedInt32Array()  # squares to walk now; empty means wait

var last_cake := -1
var hud := Hud.new()
var _peak := PackedFloat32Array()  # how nearly each guard had seen you
var _since := 9.0  # the last meow
var _word := "Yum"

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
var _cell := Vector2i(-1, -1)
var _crack := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _hid := false
var _looks: Array = []  # [guard] -> what it watches, beat by beat
var _guide := PackedInt32Array()
var _guide_for := []  # the cakes and rounds the guide was worked out for
var _think := 0.0
var _show_way := Ui.button("Show a way", Ui.Kind.OUTLINE)
var _skip := Ui.button("Next room", Ui.Kind.OUTLINE)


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
	_stick.tapped.connect(meow)
	get_viewport().size_changed.connect(_floor.queue_redraw)
	get_viewport().size_changed.connect(_buttons, CONNECT_DEFERRED)
	hud.setup(self, "soft_shoes", "SOFT SHOES", "Drag a little to walk softly")
	for one: Array in [[_show_way, show_way], [_skip, skip]]:
		one[0].focus_mode = Control.FOCUS_NONE
		one[0].custom_minimum_size = Vector2(200, 96)
		one[0].hide()
		one[0].pressed.connect(one[1])
		add_child(one[0])
	hud.next.connect(func() -> void: deal(level + 1))
	deal(Save.best("soft_shoes") + 1)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	room = room_for(level)
	tries = 1
	spent = 0.0
	helped = false
	_looks.clear()
	hud.title.text = "Room %d, %s" % [level, PLACES[place()].to_lower()]
	hud.show_hint(_first_words(), 9.0)
	_begin()


## Each room looks like another part of the house.
func place() -> int:
	return (level - 1) % PLACES.size()


func _first_words() -> String:
	if level <= 3:
		return ["Drag a little to walk softly", "A long pull runs, and guards hear it", "The cakes are optional. All three: 3 stars"][level - 1]
	if level in [4, 7]:
		return "Tap to meow. Guards near you look there"
	# What is new in the first dozen rooms where it turns up.
	if level <= 40:
		if Room.CREAK in room.marks and level > 20:
			return "Cracked boards creak, even under soft steps"
		if range(room.guards.size()).any(room.sleeps) and level % 2 == 0:
			return "Someone sleeps. A noise would wake them"
		if Room.RUG in room.marks and level > 14 and level % 2 == 1:
			return "On a rug you may run, nobody hears it"
		if Room.BUSH in room.marks:
			return "Nobody sees you inside a bush"
	return "One cake opens the door"


## Offered to whoever has been seen a few times, or has looked on for long.
func offers_way() -> bool:
	return not done and not helped and (tries >= HELP or spent > SLOW)


func offers_skip() -> bool:
	return not done and (tries >= PASS or spent > SLOW * 2.0)


## Spots lead unseen to one cake and to the door. The other cakes, and their
## stars, stay the player's own business.
func show_way() -> void:
	if not offers_way():
		return
	helped = true
	_guide_for = []
	hud.play("good")
	_buttons()


## On to the next room, without a star.
func skip() -> void:
	if not offers_skip():
		return
	Save.submit("soft_shoes", level)
	hud.play("whoosh")
	deal(level + 1)


func _buttons() -> void:
	var shown: Array[Button] = []
	for one: Array in [[_show_way, offers_way()], [_skip, offers_skip()]]:
		one[0].visible = one[1]
		if one[1]:
			shown.append(one[0])
	var area := hud.area()
	var wide := minf(area.size.x, 660.0)
	for i in shown.size():
		shown[i].size = Vector2(wide / 2.0 - 8.0, 96)
		shown[i].position = Vector2(area.get_center().x + (i - shown.size() / 2.0) * (wide / 2.0 + 8.0), area.end.y + 6.0)
	if not shown.is_empty():
		hud.show_hint("", 0.0)


## Words at the bottom, unless the buttons are there.
func _say(text: String, seconds: float) -> void:
	if not _show_way.visible and not _skip.visible:
		hud.show_hint(text, seconds)


## `kept` cakes stay yours after being seen.
func _begin(kept: Array[bool] = [false, false, false]) -> void:
	pos = Room.middle(room.start)
	moving = 0.0
	loud = false
	done = false
	back = 0.0
	taken = kept
	last_cake = -1
	_since = 9.0
	var many := room.guards.size()
	_peak.resize(many)
	_peak.fill(0.0)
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
	_cell = room.start
	_hid = false
	_guide_for = []
	lead.clear()
	hud.message.text = "%d of 3 cakes" % cakes()
	_buttons()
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
	_since += delta
	for i in range(_ripples.size() - 1, -1, -1):
		_ripples[i].age += delta
		if _ripples[i].age > 0.5:
			_ripples.remove_at(i)
	if done:
		return
	_study()
	spent += delta
	if offers_way() != _show_way.visible or offers_skip() != _skip.visible:
		_buttons()
	if back > 0.0:
		back -= delta
		if back <= 0.0:
			tries += 1
			var kept := taken.duplicate()
			if last_cake >= 0:
				kept[last_cake] = false
			var lost := last_cake >= 0
			_begin(kept)
			_say("You dropped one cake. The others are safe" if lost and cakes() > 0 else "Take your time. You may wait as long as you like", 4.0)
		return
	_move(delta, steer)
	if helped:
		_find_way(delta)
	for i in clocks.size():
		_guard(i, delta)
		if back > 0.0:
			return
	for i in room.cakes.size():
		if not taken[i] and pos.distance_to(Room.middle(room.cakes[i])) < 36.0:
			taken[i] = true
			last_cake = i
			_word = "Yum"
			_pop = 0.0
			_pop_at = Room.middle(room.cakes[i])
			hud.score("%d of 3 cakes" % cakes())
			hud.play("good", 0.9 + cakes() * 0.15)
			hud.buzz(15)
			hud.burst(to_screen(_pop_at), Ui.ACCENT, 10)
			_floor.queue_redraw()
			_cakes.queue_redraw()
			if cakes() == 1:
				_say("The door is open. Or go for more", 4.0)
	if pos.distance_to(Room.middle(room.door)) < 34.0:
		if cakes() > 0:
			done = true
			_buttons()
			hud.burst(to_screen(pos), Ui.ACCENT, 20)
			hud.cleared(level, "%d star%s" % [cakes(), "" if cakes() == 1 else "s"], ("All three cakes, and nobody saw" if tries == 1 else "All three cakes") if cakes() == 3 else "%d of 3 cakes. More of them, more stars" % cakes())
		elif hud.hint.modulate.a < 0.1:
			_say("One cake opens the door", 2.0)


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
	cell = Vector2i(pos / Room.SIDE)
	var under := room.mark_at(pos)
	if cell != _cell:
		_cell = cell
		if under == Room.CREAK:
			hud.play("hit", 1.4)
			_sound()
	if (under == Room.BUSH) != _hid:
		_hid = not _hid
		hud.play("tick", 0.6)
		_cakes.queue_redraw()
	_step -= delta * (1.0 if loud else 0.55)
	if _step <= 0.0:
		_step = STEP
		if loud and under != Room.RUG:
			hud.play("tap", 0.75)
			_sound()
		else:
			_ripples.append({"at": pos, "age": 0.0, "loud": false})


## Draws the eyes of the guards near by to this very spot.
func meow() -> void:
	if done or back > 0.0 or _since < MEOW or hud.is_open():
		return
	_since = 0.0
	_pop = 0.0
	_pop_at = pos
	_word = "Meow"
	hud.play("whoosh", 1.6)
	hud.buzz(10)
	_sound()


## A noise where the player is: guards near by look there, and sleepers wake.
func _sound() -> void:
	_ripples.append({"at": pos, "age": 0.0, "loud": true})
	for i in clocks.size():
		var here := room.where(i, clocks[i])
		if Vector2(here.x, here.y).distance_to(pos) < HEARD:
			if heard[i] <= 0.0:
				hud.play("tick", 0.7)
			heard[i] = LISTEN
			noise[i] = pos


func is_asleep(guard: int) -> bool:
	return room.sleeps(guard) and heard[guard] <= 0.0


## Works out what every guard watches, a little in each frame, before anybody
## can ask for the way.
func _study() -> void:
	if tries < 2 and spent < SLOW / 2.0 or _looks.size() == clocks.size() and (_looks.is_empty() or _looks[-1].size() == Room.BEATS):
		return
	if _looks.is_empty() or _looks[-1].size() == Room.BEATS:
		_looks.append([])
	_looks[-1].append(room.look(_looks.size() - 1, _looks[-1].size()))


## The next squares of the silent way from here and now.
func _find_way(delta: float) -> void:
	_think -= delta
	if _think > 0.0 or _looks.size() < clocks.size() or not _looks.is_empty() and _looks[-1].size() < Room.BEATS:
		return
	_think = 0.1
	var beats := PackedInt32Array()
	for i in clocks.size():
		if heard[i] > 0.0:
			lead.clear()
			return
		beats.append(roundi(clocks[i] / Room.BEAT))
	var later := PackedInt32Array()
	for beat in beats:
		later.append(posmod(beat - beats[0], Room.BEATS))
	if _guide_for != [taken, later]:
		_guide_for = [taken.duplicate(), later]
		_guide = room.guide(room.watched(_looks, later), taken)
	var many := room.walls.size()
	var cell := int(pos.y / Room.SIDE) * Room.SIZE.x + int(pos.x / Room.SIDE)
	var beat := beats[0] % Room.BEATS if beats else 0
	var have := mini(cakes(), 1)
	lead.clear()
	var home := cell
	for i in 9:
		var to := _guide[cell + many * (beat % Room.BEATS + Room.BEATS * have)]
		if to < 0 or to == cell:
			break
		lead.append(to)
		if Vector2i(to % Room.SIZE.x, to / Room.SIZE.x) in room.cakes:
			break
		cell = to
		beat += 1
	# Wait in the middle of a square: at its edge one may still be seen.
	if lead.is_empty() and _guide[home + many * (beat % Room.BEATS + Room.BEATS * have)] == home and pos.distance_to(Room.middle(Vector2i(home % Room.SIZE.x, home / Room.SIZE.x))) > 11.0:
		lead.append(home)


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
	elif not _hid and not is_asleep(i) and room.sees(here, pos):
		if sure[i] <= 0.0:
			hud.play("tick", 1.5)
		# Near eyes are quick, far ones take their time.
		sure[i] += delta / NOTICE * lerpf(1.7, 0.6, clampf((far - 60.0) / (Room.RANGE - 60.0), 0.0, 1.0))
		_peak[i] = maxf(_peak[i], sure[i])
	else:
		sure[i] = maxf(0.0, sure[i] - delta * 1.2)
		if sure[i] <= 0.0:
			if _peak[i] > CLOSE:
				_pop = 0.0
				_pop_at = pos
				_word = "Phew"
				hud.play("good", 1.3)
				hud.burst(to_screen(pos), Ui.ACCENT, 6)
			_peak[i] = 0.0
	if sure[i] >= 1.0:
		_finder = i
		back = BACK
		hud.play("bad")
		hud.buzz(40)
		hud.shake(6)
		_say("Seen! Back to the start", 3.0)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_H:
			show_way()
		elif event.keycode == KEY_N:
			skip()


func _process(delta: float) -> void:
	delta = minf(delta, 0.033)
	_stick.read(delta)
	var steer := _stick.value
	# Keys walk softly; Shift runs and Space meows.
	if not _stick.held:
		steer = steer.limit_length(1.0) * (1.0 if Input.is_key_pressed(KEY_SHIFT) else 0.5)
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
	_draw_ground()
	# Walls: each place builds them of something else, always with a light edge
	# wherever the floor begins.
	for i in room.walls.size():
		if room.walls[i]:
			var cell := Vector2i(i % Room.SIZE.x, i / Room.SIZE.x)
			_draw_wall(cell, Vector2(cell) * Room.SIDE)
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


## Faint enough to stay behind everything that matters.
func _draw_ground() -> void:
	var ink := Color(0.1, 0.1, 0.1)
	match place():
		0:  # tufts of grass
			for i in 60:
				var at := Vector2(20 + (i * 397) % 620, 20 + (i * i * 37 + i * 211) % 920)
				for lean: float in [-5.0, 0.0, 5.0]:
					_floor.draw_line(at, at + Vector2(lean, -11.0 if lean == 0.0 else -8.0), Color(0.2, 0.2, 0.2), 2.0)
		1:  # large tiles set on edge
			for c in range(-840, 660, 120):
				var low := minf(FIELD.y, FIELD.x - c)
				_floor.draw_line(Vector2(maxf(0.0, c), maxf(0.0, -c)), Vector2(c + low, low), ink, 3.0)
			for c in range(120, 1620, 120):
				var high := maxf(0.0, c - FIELD.x)
				_floor.draw_line(Vector2(c - high, high), Vector2(maxf(0.0, c - FIELD.y), minf(FIELD.y, c)), ink, 3.0)
		2:  # long boards
			for x in range(1, 22):
				_floor.draw_line(Vector2(x * 30.0, 0), Vector2(x * 30.0, FIELD.y), ink, 2.0)
				_floor.draw_line(Vector2(x * 30.0, (x * 367) % 900), Vector2(x * 30.0 + 30.0, (x * 367) % 900), ink, 2.0)
		3:  # small squares, light and dark
			for y in 16:
				for x in 11:
					if (x + y) % 2:
						_floor.draw_rect(Rect2(x * 60.0, y * 60.0, 60.0, 60.0), Color(0.075, 0.075, 0.075))
		4:  # rows of stones
			for y in 24:
				_floor.draw_line(Vector2(0, y * 40.0), Vector2(FIELD.x, y * 40.0), ink, 2.0)
				for x in 9:
					var at := Vector2(x * 80.0 + (40.0 if y % 2 else 5.0), y * 40.0)
					_floor.draw_line(at, at + Vector2(0, 40), ink, 2.0)


func _draw_wall(cell: Vector2i, corner: Vector2) -> void:
	var whole := Rect2(corner, Vector2(Room.SIDE, Room.SIDE))
	var odd := (cell.x * 7 + cell.y * 13) % 5
	match place():
		0:  # hedges with leaves
			_floor.draw_rect(whole, Color(0.13, 0.13, 0.13))
			for i in 5:
				Shapes.disc(_floor, corner + Vector2(12 + (i * 23 + odd * 9) % 38, 12 + (i * 31 + odd * 5) % 38), 5.5, Color(0.3, 0.3, 0.3))
		1:  # white blocks with a picture or a bowl on each
			_floor.draw_rect(whole, Color(0.24, 0.24, 0.24))
			if odd % 2:
				_floor.draw_rect(whole.grow(-14.0), Color(0.62, 0.62, 0.62))
				_floor.draw_rect(whole.grow(-19.0), Color(0.1, 0.1, 0.1))
				Kit.three(_floor, corner + Vector2(21, 40), corner + Vector2(39, 40), corner + Vector2(31, 25), Color(0.5, 0.5, 0.5))
			else:
				Shapes.disc(_floor, whole.get_center(), 14.0, Color(0.55, 0.55, 0.55))
				Shapes.disc(_floor, whole.get_center(), 9.0, Color(0.16, 0.16, 0.16))
		2:  # shelves of books
			_floor.draw_rect(whole, Color(0.1, 0.1, 0.1))
			for row in 2:
				for i in 6:
					var high := 17.0 + (i * 5 + odd * 3 + row * 2) % 7
					var tone := 0.24 + 0.1 * ((i * 3 + odd + row) % 4)
					_floor.draw_rect(Rect2(corner + Vector2(4 + i * 9, 28 + row * 28 - high), Vector2(7, high)), Color(tone, tone, tone))
		3:  # worktops with a stove, a sink or a board
			_floor.draw_rect(whole, Color(0.4, 0.4, 0.4))
			if odd < 2:
				Shapes.disc(_floor, whole.get_center(), 17.0, Color(0.08, 0.08, 0.08))
				Shapes.disc(_floor, whole.get_center(), 11.0, Color(0.4, 0.4, 0.4))
				Shapes.disc(_floor, whole.get_center(), 6.0, Color(0.08, 0.08, 0.08))
			elif odd == 2:
				Shapes.bar(_floor, whole.grow(-12.0), 8.0, Color(0.14, 0.14, 0.14))
				Shapes.disc(_floor, whole.get_center(), 4.0, Color(0.6, 0.6, 0.6))
		4:  # barrels from above
			_floor.draw_rect(whole, Color(0.08, 0.08, 0.08))
			Shapes.disc(_floor, whole.get_center(), 24.0, Color(0.46, 0.46, 0.46))
			Shapes.disc(_floor, whole.get_center(), 19.0, Color(0.2, 0.2, 0.2))
			for i in 3:
				_floor.draw_line(whole.get_center() + Vector2(-9 + i * 9, -15), whole.get_center() + Vector2(-9 + i * 9, 15), Color(0.4, 0.4, 0.4), 2.0)


## Rugs with fringes, and boards with a crack, over the light of the guards.
func _draw_marks() -> void:
	for i in room.marks.size():
		if room.marks[i] < Room.RUG:
			continue
		var corner := Vector2(i % Room.SIZE.x, i / Room.SIZE.x) * Room.SIDE
		if room.marks[i] == Room.RUG:
			draw_rect(Rect2(corner + Vector2(0, 8), Vector2(Room.SIDE, 44)), Color(0.2, 0.2, 0.2))
			for k in 3:
				draw_line(corner + Vector2(k * 20.0, 42), corner + Vector2(k * 20.0 + 10.0, 18), Color(0.62, 0.62, 0.62), 4.0)
				draw_line(corner + Vector2(k * 20.0 + 10.0, 18), corner + Vector2(k * 20.0 + 20.0, 42), Color(0.62, 0.62, 0.62), 4.0)
			for y: float in [8.0, 52.0]:
				draw_line(corner + Vector2(0, y), corner + Vector2(Room.SIDE, y), Color(0.62, 0.62, 0.62), 3.0)
		else:
			draw_rect(Rect2(corner + Vector2(4, 6), Vector2(52, 48)), Color(0.1, 0.1, 0.1))
			for y: float in [6.0, 30.0, 54.0]:
				draw_line(corner + Vector2(4, y), corner + Vector2(56, y), Color(0.75, 0.75, 0.75), 3.0)
			_crack[0] = corner + Vector2(14, 6)
			_crack[1] = corner + Vector2(25, 20)
			_crack[2] = corner + Vector2(20, 32)
			_crack[3] = corner + Vector2(38, 42)
			_crack[4] = corner + Vector2(34, 54)
			draw_polyline(_crack, Color.WHITE, 5.0)


## Spots along the way, a ring where it ends for now, or a sign to wait.
func _draw_way() -> void:
	if not helped or back > 0.0:
		return
	if lead.is_empty():
		Shapes.disc(self, pos + Vector2(0, -46), 21.0, Color.BLACK)
		for side: float in [-7.0, 7.0]:
			Shapes.bar(self, Rect2(pos + Vector2(side - 4.0, -57), Vector2(8, 22)), 3.0, Color.WHITE)
		return
	var from := pos
	for i in lead.size():
		var to := Room.middle(Vector2i(lead[i] % Room.SIZE.x, lead[i] / Room.SIZE.x))
		for spot: Vector2 in [from.lerp(to, 0.5), to]:
			if spot.distance_to(pos) > 24.0:
				Shapes.disc(self, spot, 9.0, Color.BLACK)
				Shapes.disc(self, spot, 6.0, Color.WHITE)
		from = to
	Shapes.disc(self, from, 19.0, Color.BLACK)
	Shapes.ring(self, from, 16.0, 0.3, Color.WHITE)


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	var field := hud.fit(FIELD)
	var at := field.position + pos * field.size.x / FIELD.x
	return [PackedVector2Array([at + Vector2(0, -60), at + Vector2(0, -170)])]


func _draw() -> void:
	_place(self)
	_draw_views()
	_draw_marks()
	_draw_way()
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
		Kit.write(self, _pop_at + Vector2(0, -34.0 - _pop * 40.0), _word, 32, Color.WHITE)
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
			_corners[first + k + 1] = from + way * (0.0 if is_asleep(i) else room.ray(from, way, Room.RANGE))
			_inks[first + k + 1] = Color(bright, bright, bright)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _order, _corners, _inks)
	for i in clocks.size():
		if is_asleep(i):
			continue
		var first := i * (RAYS + 1)
		draw_line(_corners[first], _corners[first + 1], Color(0.7, 0.7, 0.7), 3.0)
		draw_line(_corners[first], _corners[first + RAYS], Color(0.7, 0.7, 0.7), 3.0)


func _draw_guard(i: int) -> void:
	var here := view(i)
	var at := Vector2(here.x, here.y)
	Figures.guard(self, at, 72.0, here.z, is_asleep(i))
	if is_asleep(i):
		# The letters everybody knows from comics.
		for k in 3:
			var part := fposmod(_time * 0.45 + k / 3.0, 1.0)
			var middle := at + Vector2(24.0 + part * 20.0, -22.0 - part * 34.0)
			Shapes.disc(self, middle, 7.0 + part * 9.0, Color.BLACK)
			Kit.write(self, middle, "z", 18 + int(part * 3.0) * 8, Color.WHITE)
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
	for i in room.marks.size():
		if room.marks[i] == Room.BUSH:
			var at := Room.middle(Vector2i(i % Room.SIZE.x, i / Room.SIZE.x))
			for ring: Array in [[3.0, Color.WHITE], [0.0, Color(0.2, 0.2, 0.2)]]:
				for k in 7:
					Shapes.disc(_cakes, at + Vector2.from_angle(TAU * k / 7.0) * 17.0, 11.0 + ring[0], ring[1])
				Shapes.disc(_cakes, at, 18.0, ring[1])
			for k in 6:
				var leaf := at + Vector2.from_angle(TAU * k / 6.0 + 0.3) * 17.0
				_cakes.draw_line(leaf, leaf + Vector2(5, -6), Color(0.55, 0.55, 0.55), 3.0)
			if _hid and Vector2i(i % Room.SIZE.x, i / Room.SIZE.x) == _cell:
				# Only the eyes look out.
				Shapes.bar(_cakes, Rect2(at + Vector2(-17, -9), Vector2(34, 18)), 9.0, Color.BLACK)
				for side: float in [-8.0, 8.0]:
					Shapes.disc(_cakes, at + Vector2(side, 0), 6.0, Ui.ACCENT)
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
	Figures.cat(self, pos, ME * 3.4, _way, Ui.ACCENT, bob)
