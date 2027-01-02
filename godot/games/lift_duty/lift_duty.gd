extends Node2D
## Lift Duty: tap a floor and the lift goes there. Guests show the floor they
## want and wait only so long. A lift that was once full counts double until it
## is empty, and guests who get off together are worth more each.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Place := preload("res://shared/stage/place.gd")
## Six guests with a plate for the number, then a tall hat. From tools/fans.gd.
const Guests := preload("res://games/lift_duty/guests.png")
const CELL := 192.0
const TALL := 0.64  # a guest's picture on the screen

const ROOM := 3  # guests in the lift
const QUEUE := 5  # guests on one floor
const MOST := 7
const OPENS := [14, 36, 66]  # guests brought home before each new floor
const LIVES := 3
const FAST := 3.1  # floors a second
const PULL := 7.5
const STEP_OUT := 0.13  # seconds for one guest through the door
const HURRY := 0.5  # share of the patience a guest in a hurry has
const SMILE := 0.62  # with this share of the patience left a guest still smiles
const HALL := 66.0  # between two guests in a queue

var rng := RandomNumberGenerator.new()
var hud := Hud.new()
var score := 0
var over := false
var floors := 4
var at := 0.0  # where the lift is, in floors from the ground
var speed := 0.0
var stops: Array[int] = []
var open := true
var full := false  # counts double
var lives := LIVES
var home := 0  # guests brought where they wanted
var time := 0.0
var waiting: Array = []  # per floor a list of guests {goal, left, all, hurry, x}
var inside: Array = []
var cursor := 0
var show_cursor := false

var _next := 0.0
var _door := 0.0
var _together := 0
var _until_hurry := 7
var _until_party := 26.0
var _leaving: Array = []  # seen walking off {floor, x, hurry, goal, cross}
var _signs: Array = []  # points shown for a moment {floor, text, left}
var _tapped := false
var _grown := 1.0  # the newest floor rises
var _font: Font
var _wall: ImageTexture  # the grain of old plaster


func _ready() -> void:
	hud.setup(self, "lift_duty", "LIFT DUTY", "TAP A FLOOR TO SEND THE LIFT")
	Shapes.prepare(self)
	_font = hud.title.get_theme_font(&"font")
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_wall = Place.tone(preload("res://shared/stage/powder.png"))
	restart()
	Scenes.set_up(self)


func restart() -> void:
	score = 0
	over = false
	floors = 4
	at = 0.0
	speed = 0.0
	stops.clear()
	open = true
	full = false
	lives = LIVES
	home = 0
	time = 0.0
	waiting.clear()
	for i in MOST:
		waiting.append([])
	inside.clear()
	cursor = 0
	_next = 2.5
	_until_party = 26.0
	_door = 0.0
	_together = 0
	_until_hurry = 7
	_leaving.clear()
	_signs.clear()
	_tapped = false
	_grown = 1.0
	_arrive(2, 0)
	_arrive(1, 3)
	_arrive(3, 0)
	for list: Array in waiting:
		for guest in list:
			guest.x = 40.0
	hud.score(0)
	hud.show_hint("TAP A FLOOR TO SEND THE LIFT", 9999.0)
	refresh()


## Seconds between two guests.
func spacing() -> float:
	return maxf(0.6, 2.3 / (1.0 + time / 300.0))


func patience() -> float:
	return maxf(11.0, 18.0 - time * 0.03)


func _arrive(floor_now: int, goal: int, hurry := false) -> void:
	var left := patience() * (HURRY if hurry else 1.0)
	waiting[floor_now].append({"goal": goal, "left": left, "all": left, "hurry": hurry, "x": 430.0, "who": [1, 3][goal % 2] if hurry else (goal * 5 + floor_now + home + waiting[floor_now].size()) % 6})


## Many guests start at the ground floor, as in a real hotel.
func _somebody() -> void:
	var from := 0 if rng.randf() < 0.34 else rng.randi_range(0, floors - 1)
	for i in floors:
		if waiting[from].size() < QUEUE:
			break
		from = (from + 1) % floors
	if waiting[from].size() >= QUEUE:
		return
	var goal := 0 if from > 0 and rng.randf() < 0.25 else rng.randi_range(0, floors - 2)
	if goal >= from and not (goal == 0 and from > 0):
		goal += 1
	_until_hurry -= 1
	var hurry := _until_hurry <= 0
	if hurry:
		_until_hurry = rng.randi_range(6, 9)
		hud.play("whoosh", 1.3)
	_arrive(from, goal, hurry)
	# Later on, friends come along to the same place.
	if time > 45.0 and rng.randf() < 0.25 and waiting[from].size() < QUEUE:
		_arrive(from, goal)
	hud.play("tick", 0.7 + from * 0.06)


## Friends come in from the street together and want the same floor: a full lift
## for whoever is quick, and a full queue for whoever is not.
func _party() -> void:
	var goal := rng.randi_range(1, floors - 1)
	for i in 3:
		if waiting[0].size() < QUEUE:
			_arrive(0, goal)
			waiting[0][-1].x += i * HALL
	hud.play("whoosh", 1.1)
	hud.show_hint("Three friends arrive", 3.0)


## Sends the lift. A floor already planned is taken off the plan again, but not
## the one the lift is driving to.
func call_to(number: int) -> void:
	if over or number < 0 or number >= floors:
		return
	_tapped = true
	var planned := stops.find(number)
	if planned > 0:
		stops.remove_at(planned)
		hud.play("tick", 0.6)
		return
	if planned == 0 or stops.is_empty() and absf(at - number) < 0.01:
		return
	stops.append(number)
	hud.play("tap", 0.9 + number * 0.07)
	hud.buzz()


func advance(delta: float) -> void:
	if over:
		return
	time += delta
	_grown = minf(1.0, _grown + delta * 1.6)
	_next -= delta
	if _next <= 0.0:
		_next = spacing() * rng.randf_range(0.7, 1.3)
		_somebody()
	_until_party -= delta
	if _until_party <= 0.0:
		_until_party = rng.randf_range(24.0, 30.0)
		_party()
	_walk(delta)
	_run_lift(delta)
	for number in floors:
		for i in range(waiting[number].size() - 1, -1, -1):
			var guest: Dictionary = waiting[number][i]
			var before: float = guest.left
			guest.left -= delta
			if before > 4.0 and guest.left <= 4.0:
				hud.play("tick", 1.5)
			if guest.left <= 0.0:
				_give_up(number, i)
				if over:
					return


func _walk(delta: float) -> void:
	for number in floors:
		for i in waiting[number].size():
			var guest: Dictionary = waiting[number][i]
			guest.x = move_toward(guest.x, 40.0 + i * HALL, 700.0 * delta)
	for i in range(_leaving.size() - 1, -1, -1):
		_leaving[i].x += delta * 420.0
		if _leaving[i].x > 460.0:
			_leaving.remove_at(i)
	for i in range(_signs.size() - 1, -1, -1):
		_signs[i].left -= delta
		if _signs[i].left <= 0.0:
			_signs.remove_at(i)


func _run_lift(delta: float) -> void:
	if open:
		_door -= delta
		if _door > 0.0 or _serve(roundi(at)):
			return
		if stops.is_empty():
			return
		if stops[0] == roundi(at):
			stops.pop_front()
			return
		open = false
		_together = 0
		hud.play("whoosh", 0.7)
	if stops.is_empty():
		stops.append(roundi(at))
	var gap := stops[0] - at
	var want := signf(gap) * minf(FAST, sqrt(2.0 * PULL * absf(gap)))
	speed = move_toward(speed, want, PULL * 1.5 * delta)
	if absf(gap) <= absf(speed) * delta + 0.012:
		at = stops.pop_front()
		speed = 0.0
		open = true
		_door = 0.12
		_together = 0
		return
	at += speed * delta


## One guest out or in. False when nobody wants to move.
func _serve(here: int) -> bool:
	for i in inside.size():
		if inside[i].goal == here:
			_let_out(i, here)
			_door = STEP_OUT
			return true
	if inside.size() < ROOM and not waiting[here].is_empty():
		var guest: Dictionary = waiting[here].pop_front()
		inside.append(guest)
		_door = STEP_OUT
		hud.play("tap", 0.8 + inside.size() * 0.12)
		if inside.size() == ROOM and not full:
			full = true
			hud.play("good", 0.8)
			_say(here, "Full lift x2")
		return true
	return false


func _let_out(i: int, here: int) -> void:
	var guest: Dictionary = inside[i]
	inside.remove_at(i)
	_together += 1
	home += 1
	var got := _together
	if guest.hurry:
		got += 4
	if smiles(guest):
		got += 2
	if full:
		got *= 2
	score += got
	hud.score(score)
	_leaving.append({"floor": here, "x": 10.0, "hurry": guest.hurry, "goal": guest.goal, "cross": false, "smile": smiles(guest), "who": guest.get("who", 1)})
	_say(here, "+%d" % got)
	hud.play("great" if got >= 8 else "good", 0.9 + _together * 0.12)
	hud.buzz(15)
	if got >= 8:
		hud.burst(_place(here) + Vector2(_hall() + 20.0, -_high() * 0.5), Ui.ACCENT, 6 + got * 2)
	if home == 1:
		hud.show_hint("Fill the lift: every guest counts double", 7.0)
	elif home == 6:
		hud.show_hint("Guests who still smile are worth more", 6.0)
	if inside.is_empty():
		full = false
	var open_now := 4
	for need: int in OPENS:
		open_now += int(home >= need)
	if open_now > floors:
		floors = open_now
		_grown = 0.0
		hud.play("great", 1.2)
		if lives < LIVES:
			lives += 1
			hud.show_hint("New floor, and one mistake forgiven", 4.0)
		else:
			hud.show_hint("A new floor opens", 4.0)


## A guest fetched soon goes on smiling and is worth more.
func smiles(guest: Dictionary) -> bool:
	return guest.left > guest.all * SMILE


func _say(number: int, text: String) -> void:
	for i in range(_signs.size() - 1, -1, -1):
		if _signs[i].floor == number:
			_signs.remove_at(i)
	_signs.append({"floor": number, "text": text, "left": 0.9})


func _give_up(number: int, i: int) -> void:
	var guest: Dictionary = waiting[number][i]
	waiting[number].remove_at(i)
	_leaving.append({"floor": number, "x": guest.x, "hurry": guest.hurry, "goal": guest.goal, "cross": true, "smile": false, "who": guest.get("who", 1)})
	lives -= 1
	hud.play("hit", 0.8)
	hud.shake(10)
	hud.buzz(40)
	if lives <= 0:
		over = true
		hud.finish(score)
		return
	hud.show_hint("Too slow! That guest took the stairs. %d left" % lives, 4.0)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		show_cursor = false
		if event.pressed:
			call_to(floor_at(event.position))
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode >= KEY_1 and event.keycode < KEY_1 + MOST:
		show_cursor = true
		cursor = mini(event.keycode - KEY_1, floors - 1)
		call_to(event.keycode - KEY_1)
	elif event.is_action_pressed("ui_accept"):
		show_cursor = true
		call_to(cursor)
	elif event.is_action_pressed("ui_up", true):
		show_cursor = true
		cursor = mini(cursor + 1, floors - 1)
	elif event.is_action_pressed("ui_down", true):
		show_cursor = true
		cursor = maxi(cursor - 1, 0)


func floor_at(point: Vector2) -> int:
	var number := floori((hud.area().end.y - point.y) / _high())
	return number if number >= 0 and number < floors else -1


func _high() -> float:
	return minf(hud.area().size.y / (MOST + 0.4), 140.0)


## Left end of a floor's ground line.
func _place(number: float) -> Vector2:
	var room := hud.area()
	return Vector2(room.get_center().x - _wide() / 2.0, room.end.y - number * _high())


func _wide() -> float:
	return minf(hud.area().size.x, 720.0)


## Where the hall starts, right of the shaft.
func _hall() -> float:
	return 304.0


func _draw() -> void:
	var high := _high()
	var wide := _wide()
	var ground := _place(0)
	var top := floors - (1.0 - _grown)
	var roof := _place(top).y
	# The house: a line under every floor, the shaft, a roof.
	_plane(Rect2(ground.x + 92.0, roof, 204.0, ground.y - roof), Color(0.19, 0.19, 0.20), Color(0.11, 0.11, 0.12))
	for side: float in [104.0, 284.0]:
		# The rails of the lift, with a light edge.
		draw_rect(Rect2(ground.x + side - 4.0, roof, 8.0, ground.y - roof), Color(0.09, 0.09, 0.10))
		draw_rect(Rect2(ground.x + side - 4.0, roof, 2.0, ground.y - roof), Color(0.42, 0.42, 0.43))
	for side: float in [-5.0, 5.0]:
		draw_line(Vector2(ground.x + 194.0 + side, roof), Vector2(ground.x + 194.0 + side, _place(at).y - high), Color(0.60, 0.60, 0.60), 2.5)
	for number in floors:
		if number < floors - 1 or _grown >= 1.0:
			_draw_floor(_place(number), wide, high)
	# The roof: a ledge with its shadow, and the wheel that turns the ropes.
	draw_rect(Rect2(ground.x + 84.0, roof, wide - 84.0, 9.0), Color(0, 0, 0, 0.45))
	_plane(Rect2(ground.x + 76.0, roof - 15.0, wide - 72.0, 17.0), Color(0.72, 0.72, 0.73), Color(0.42, 0.42, 0.43))
	draw_rect(Rect2(ground.x + 76.0, roof - 16.0, wide - 72.0, 3.0), Color(0.86, 0.88, 0.92))
	Shapes.sphere(self, Vector2(ground.x + 194.0, roof - 24.0), 15.0, Color(0.7, 0.7, 0.72))
	draw_line(Vector2(ground.x + 194.0, roof - 24.0), Vector2(ground.x + 194.0, roof - 24.0) + Vector2.from_angle(at * 5.0) * 11.0, Color(0.1, 0.1, 0.1), 3.0)
	_draw_numbers(high)
	_draw_lift(high)
	for number in floors:
		for i in range(waiting[number].size() - 1, -1, -1):
			var guest: Dictionary = waiting[number][i]
			var feet := _place(number) + Vector2(_hall() + guest.x, -3.0)
			if guest.left < 4.0:
				feet.x += sin(guest.left * 34.0) * 3.0
			_person(feet, guest.goal, guest.hurry, smiles(guest), guest.get("who", 1))
			_draw_patience(feet, guest)
	for one in _leaving:
		var feet := _place(one.floor) + Vector2(_hall() + one.x, -3.0 - absf(sin(one.x * 0.06)) * 8.0)
		_person(feet, -1 if not one.cross else one.goal, one.hurry, one.smile, one.get("who", 1))
	for sign in _signs:
		var long: bool = sign.text.length() > 4
		var spot: Vector2 = _place(sign.floor) + Vector2(_hall() + 6.0, -high * 0.5 - (0.9 - sign.left) * 26.0)
		draw_string_outline(_font, spot, sign.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36 if long else 48, 14, Color.BLACK)
		draw_string(_font, spot, sign.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36 if long else 48, Ui.ACCENT)
	for i in LIVES:
		var spot := Vector2(ground.x + wide - 22.0 - i * 46.0, hud.area().position.y - 14.0)
		if i < lives:
			draw_texture_rect_region(Guests, Rect2(spot - Vector2(26, 26), Vector2(52, 52)), Rect2([0, 4, 5][i] * CELL + 52.0, 6, 96, 96))
		else:
			Shapes.ring(self, spot, 16.0, 0.2, Ui.DIM)
	if show_cursor:
		draw_rect(Rect2(_place(cursor).x - 6.0, _place(cursor + 1).y + 4.0, wide + 12.0, high - 8.0), Ui.ACCENT, false, 6.0)
	elif not _tapped:
		# Where the first tap should go.
		var beat := 0.5 + 0.5 * sin(time * 5.0)
		draw_rect(Rect2(_place(1).x - 6.0, _place(2).y + 6.0, wide + 12.0, high - 12.0).grow(-beat * 5.0), Ui.ACCENT, false, 7.0)


## Solid when somebody in the lift wants to go there. Dots count the plan.
func _draw_numbers(high: float) -> void:
	for number in floors:
		if number == floors - 1 and _grown < 1.0:
			continue
		var middle := _place(number) + Vector2(40.0, -high / 2.0)
		var wanted := false
		for guest in inside:
			wanted = wanted or guest.goal == number
		var planned := stops.find(number)
		if planned >= 0:
			Shapes.tile(self, middle, 88.0, 0.2, Ui.ACCENT)
			Shapes.tile(self, middle, 76.0, 0.18, Color.BLACK)
		if wanted:
			Shapes.tile(self, middle, 68.0, 0.18, Color.WHITE)
		draw_string(_font, middle + Vector2(-34, 14), str(number + 1), HORIZONTAL_ALIGNMENT_CENTER, 68, 44, Color.BLACK if wanted else Color.WHITE)
		for i in mini(planned + 1, 5):
			Shapes.disc(self, middle + Vector2((i - planned / 2.0) * 13.0, 52.0), 5.0, Ui.ACCENT)


func _draw_lift(high: float) -> void:
	var foot := _place(at)
	var box := Rect2(foot.x + 96.0, foot.y - high + 10.0, 196.0, high - 12.0)
	var within := box.grow(-(12.0 if full else 7.0))
	draw_rect(box, Ui.ACCENT)
	draw_rect(Rect2(box.position, Vector2(box.size.x, 2.5)), Ui.ACCENT.lightened(0.45))
	# Panels of dark wood, a lamp under the ceiling and its light on the floor.
	draw_polygon(_corners(within), PackedColorArray([Color(0.20, 0.17, 0.15), Color(0.20, 0.17, 0.15), Color(0.08, 0.07, 0.06), Color(0.08, 0.07, 0.06)]))
	for i in range(1, 4):
		var x := within.position.x + within.size.x * i / 4.0
		draw_line(Vector2(x, within.position.y), Vector2(x, within.end.y), Color(0, 0, 0, 0.5), 2.0)
	draw_polygon(PackedVector2Array([within.position + Vector2(64, 4), within.position + Vector2(within.size.x - 64.0, 4), within.end - Vector2(14, 0), Vector2(within.position.x + 14.0, within.end.y)]), PackedColorArray([Color(1.0, 0.85, 0.6, 0.30), Color(1.0, 0.85, 0.6, 0.30), Color(1.0, 0.85, 0.6, 0.0), Color(1.0, 0.85, 0.6, 0.0)]))
	draw_rect(Rect2(within.get_center().x - 32.0, within.position.y, 64.0, 5.0), Color(1.0, 0.92, 0.75))
	if open:
		draw_rect(Rect2(box.end.x - 13.0, box.position.y + 22.0, 13.0, box.size.y - 32.0), Color.BLACK)
	for i in ROOM:
		var feet := Vector2(box.position.x + 38.0 + i * 60.0, box.end.y - 9.0)
		if i < inside.size():
			_person(feet, inside[i].goal, inside[i].hurry, smiles(inside[i]), inside[i].get("who", 1))
		else:
			Shapes.disc(self, feet - Vector2(0, 8), 5.0, Color(0.5, 0.5, 0.5))


## A bar over the head runs out from both ends.
func _draw_patience(feet: Vector2, guest: Dictionary) -> void:
	var share: float = guest.left / guest.all
	var spot := feet - Vector2(0, 130 if guest.hurry else 119)
	draw_line(spot - Vector2(25, 0), spot + Vector2(25, 0), Color(0.3, 0.3, 0.3), 8.0)
	if guest.left > 4.0 or fmod(guest.left, 0.4) > 0.16:
		draw_line(spot - Vector2(25 * share, 0), spot + Vector2(25 * share, 0), Color.WHITE, 8.0)


## A guest holds up the number of the floor, and wears a tall hat when in a hurry.
func _person(feet: Vector2, goal: int, hurry: bool, smile: bool, who: int) -> void:
	var ink := Color.WHITE if smile else Color(0.70, 0.70, 0.70)
	Shapes.bar(self, Rect2(feet.x - 30.0, feet.y - 5.0, 60.0, 9.0), 4.5, Color(0, 0, 0, 0.5))
	draw_texture_rect_region(Guests, Rect2(feet - Vector2(98, 181) * TALL, Vector2.ONE * CELL * TALL), Rect2(who * CELL, 0, CELL, CELL), ink)
	if hurry:
		var small := TALL * 0.80
		draw_texture_rect_region(Guests, Rect2(feet + Vector2(0, -140) * TALL - Vector2(96, 112) * small, Vector2.ONE * CELL * small), Rect2(6 * CELL, 0, CELL, CELL), ink)
	if goal >= 0:
		draw_string(_font, feet + Vector2(-26, -14), str(goal + 1), HORIZONTAL_ALIGNMENT_CENTER, 54, 38, Color.BLACK)


## A hall: papered wall, a wooden rail, a door, a lamp, a carpet on the floor.
func _draw_floor(line: Vector2, wide: float, high: float) -> void:
	var wall := Rect2(line.x + 296.0, line.y - high, wide - 296.0, high)
	_plane(wall, Color(0.25, 0.25, 0.26), Color(0.38, 0.38, 0.39))
	for i in int(wall.size.x / 26.0):
		draw_rect(Rect2(wall.position.x + 10.0 + i * 26.0, wall.position.y, 9.0, high - 44.0), Color(1, 1, 1, 0.035))
	_plane(Rect2(wall.position.x, line.y - 42.0, wall.size.x, 42.0), Color(0.26, 0.24, 0.23), Color(0.15, 0.14, 0.13))
	draw_rect(Rect2(wall.position.x, line.y - 45.0, wall.size.x, 4.0), Color(0.33, 0.32, 0.31))
	draw_rect(Rect2(wall.position.x, wall.position.y, wall.size.x, 12.0), Color(0, 0, 0, 0.35))
	# The lamp between the lift and the door, and its light on the wall.
	var lamp := Vector2(wall.position.x + wall.size.x * 0.56, line.y - high * 0.74)
	Shapes.puff(self, lamp, 62.0, Color(1.0, 0.82, 0.52, 0.16))
	Shapes.sphere(self, lamp, 9.0, Color(1.25, 1.12, 0.86))
	draw_rect(Rect2(lamp.x - 4.0, lamp.y + 7.0, 8.0, 5.0), Color(0.12, 0.12, 0.12))
	# The door, its two panels and a knob.
	var door := Rect2(line.x + wide - 56.0, line.y - 100.0, 50.0, 98.0)
	draw_rect(door.grow(4.0), Color(0.10, 0.10, 0.10))
	draw_polygon(_corners(door), PackedColorArray([Color(0.40, 0.38, 0.36), Color(0.27, 0.26, 0.25), Color(0.19, 0.18, 0.17), Color(0.30, 0.28, 0.27)]))
	for part: Rect2 in [Rect2(8, 9, 34, 36), Rect2(8, 54, 34, 34)]:
		part.position += door.position
		draw_rect(part, Color(0, 0, 0, 0.35))
		draw_rect(Rect2(part.position + Vector2(2, 3), part.size - Vector2(2, 3)), Color(0.30, 0.29, 0.28))
	Shapes.sphere(self, door.position + Vector2(8, 50), 4.5, Color(0.95, 0.92, 0.85))
	# The slab of the floor.
	draw_rect(Rect2(line.x + 296.0, line.y - 2.0, wide - 296.0, 7.0), Color(0.62, 0.62, 0.63))
	draw_rect(Rect2(line.x + 296.0, line.y + 3.0, wide - 296.0, 3.0), Color(0.14, 0.14, 0.14))


func _corners(box: Rect2) -> PackedVector2Array:
	return PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])


## A piece of wall with the grain of plaster, from one tone at its top to another.
func _plane(box: Rect2, top: Color, low: Color) -> void:
	var at_wall := PackedVector2Array()
	for corner in _corners(box):
		at_wall.append(corner / 260.0)
	draw_polygon(_corners(box), PackedColorArray([top, top, low, low]), at_wall, _wall)
