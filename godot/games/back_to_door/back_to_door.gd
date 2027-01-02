extends Node3D
## Back to the Door: follow the cat through a house of corridors, seen through
## your own eyes, to fetch a lamp. Then the lights go out and you must find the
## way back before the lamp burns down. Every step burns oil, time does not.
## Chalk arrows help, but each one you keep is worth a point.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const House := preload("res://games/back_to_door/house.gd")

enum { IN, CHOOSE, FADE, OUT, HOME, LOST }

const CHALK := 3
const LIVES := 2
const NEAR := 2  # points
const DEEP := 6
const PAD := 300.0  # height kept for the buttons
const TURN := 0.24  # seconds
const WALK := 0.3
const FADING := 1.3
const BACK := 0.95  # the eye is this far behind the middle of its cell
const EYE := 1.2
const REST := 0.05

var rng := RandomNumberGenerator.new()
var hud := Hud.new()
var score := 0
var over := false
var level := 1
var lives := LIVES
var phase := IN
var house: House
var cell := Vector2i.ZERO
var face := 0
var chalk := CHALK
var marks := {}  # cell -> way back
var worth := 0  # of the lamp in hand
var oil := 0
var oil_full := 1
var walked: Array[Vector2i] = []  # on the way out

var _to := Vector2i.ZERO  # the cell being walked to
var _from_yaw := 0.0
var _turning := 0.0  # 1 to 0
var _walking := 0.0  # 1 to 0
var _cat := 0  # place on the route where the cat waits
var _came := 0  # way of the last step
var _left_near := false  # the player went on for the big lamp
var _time := 0.0
var _home := {}  # for every cell the next one towards the door
var _drawn: Array = []
var _placed: Array = []
var _camera := Camera3D.new()
var _world := WorldEnvironment.new()
var _walls := MeshInstance3D.new()
var _cat_side := MeshInstance3D.new()
var _cat_back := MeshInstance3D.new()
var _cat_was := Vector3.ZERO
var _lamps: Array[MeshInstance3D] = []
var _arrows: Array[MeshInstance3D] = []
var _over := Node2D.new()
var _font: Font


func _ready() -> void:
	_world.environment = Environment.new()
	_world.environment.background_mode = Environment.BG_COLOR
	_world.environment.background_color = Color.BLACK
	_world.environment.fog_enabled = true
	_world.environment.fog_mode = Environment.FOG_MODE_DEPTH
	_world.environment.fog_light_color = Color.BLACK
	_world.environment.fog_sky_affect = 0.0
	add_child(_world)
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	add_child(_camera)
	var paint := Ui.paint(Color.WHITE)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	for flames in [1, 3]:
		var lamp := MeshInstance3D.new()
		lamp.mesh = House.lantern(flames, Ui.ACCENT)
		_lamps.append(lamp)
	var arrow := House.chalk(Ui.ACCENT)
	for i in CHALK:
		var mark := MeshInstance3D.new()
		mark.mesh = arrow
		_arrows.append(mark)
	for node: MeshInstance3D in [_walls] + _lamps + _arrows:
		node.material_override = paint
		add_child(node)
	for cat: Array in [[_cat_side, 0], [_cat_back, 2]]:
		cat[0].mesh = House.cat()
		cat[0].material_override = House.cat_paint(cat[1])
		add_child(cat[0])
	Shapes.prepare(_over)
	_over.draw.connect(_draw_over)
	add_child(_over)
	hud.setup(self, "back_to_door", "BACK TO DOOR", "Follow the cat. Remember the way back")
	_font = hud.title.get_theme_font(&"font")
	restart()
	Scenes.set_up(self)


func restart() -> void:
	score = 0
	over = false
	level = 1
	lives = LIVES
	hud.score(0)
	_deal()


static func forks_at(number: int) -> int:
	return mini(2 + number * 2 / 3, 9)


## The pieces of an unfinished game.
func resumed() -> void:
	_walls.mesh = house.build(Ui.ACCENT)


func _deal() -> void:
	house = House.new(rng, forks_at(level), maxf(0.4, 1.0 - level * 0.07))
	_walls.mesh = house.build(Ui.ACCENT)
	_home = house.steps_from(house.route[0])
	cell = house.route[0]
	_to = cell
	face = House.way_between(house.route[0], house.route[1])
	_came = face
	_from_yaw = 0.0
	_turning = 0.0
	_walking = 0.0
	_cat = 0
	chalk = CHALK
	marks.clear()
	worth = 0
	_left_near = false
	walked.clear()
	phase = IN
	_time = 0.0
	_placed.clear()
	hud.show_hint("Follow the cat. Remember the way back", 9999.0)


func still() -> bool:
	return _turning <= 0.0 and _walking <= 0.0


## The way from this cell that leads to the door.
func way_home(from: Vector2i) -> int:
	return House.way_between(from, _home[from])


## The way the cat shows, or -1 away from it.
func way_in() -> int:
	return House.way_between(cell, house.route[_cat + 1]) if cell == house.route[_cat] and _cat + 1 < house.route.size() else -1


## The near lamp was left where it stands.
func _passed() -> bool:
	return _cat > house.near or _left_near


## Whether the walker stops in a cell instead of going straight on.
func _is_stop(at: Vector2i) -> bool:
	if house.ways(at).size() != 2:
		return true
	return phase == IN and (at == house.route[house.near] and worth == 0 and not _passed() or at == house.route[-1])


## Walks one of the four ways to the next place with a choice.
func go(way: int) -> void:
	if over or not phase in [IN, OUT] or not still() or not house.is_open(cell, way):
		return
	hud.play("tap", 0.9)
	hud.buzz()
	if phase == IN and way == way_in():
		_cat += 1
		while not _is_stop(house.route[_cat]):
			_cat += 1
	_set_off(way)


## `turn` is seen from the walker: 0 ahead, 1 right, 2 back, 3 left.
func go_side(turn: int) -> void:
	go((face + turn) % 4)


func _set_off(way: int) -> void:
	if way != face:
		_from_yaw = _yaw(face)
		_turning = 1.0
	face = way
	_came = way
	_to = cell + House.WAYS[way]
	_walking = 1.0


## Draws an arrow that points back where you came from, or wipes it off.
func mark() -> void:
	if over or phase != IN or not still() or house.ways(cell).size() < 3:
		return
	if marks.has(cell):
		marks.erase(cell)
		chalk += 1
		hud.play("tick", 0.7)
	elif chalk > 0:
		marks[cell] = way_home(cell)
		chalk -= 1
		hud.play("good", 0.8)
		hud.show_hint("This arrow points to the door", 5.0)
	_placed.clear()


## At the near lamp: take it, or go on for the big one.
func choose(take: bool) -> void:
	if over or phase != CHOOSE:
		return
	if take:
		_take(NEAR)
	else:
		_left_near = true
		phase = IN
		hud.play("whoosh")
		hud.show_hint("Follow the cat to the big lamp", 6.0)


func _take(points: int) -> void:
	worth = points
	phase = FADE
	_time = 0.0
	var far := _distance(cell)
	oil = far + maxi(4, ceili(far * maxf(0.3, 0.75 - level * 0.05)))
	oil_full = oil
	walked = [cell]
	hud.play("great" if points == DEEP else "good")
	hud.buzz(25)
	hud.show_hint("The light goes out. Find the door", 9999.0)


func _distance(from: Vector2i) -> int:
	var count := 0
	while _home[from] != from:
		from = _home[from]
		count += 1
	return count


func advance(delta: float) -> void:
	if over:
		return
	_time += delta
	match phase:
		FADE:
			if _time >= FADING:
				phase = OUT
				_time = 0.0
				hud.show_hint("Find the door before the lamp is empty", 9999.0)
			return
		LOST:
			if _time >= 2.5 and _time - delta < 2.5:
				hud.show_hint("Tap to go on", 9999.0)
		HOME:
			if _time >= 2.2:
				level += 1
				_deal()
			return
		IN, OUT:
			if _turning > 0.0:
				_turning -= delta / TURN
				return
			if _walking > 0.0:
				_walking -= delta / WALK
				if _walking <= 0.0:
					_walking = 0.0
					cell = _to
					_arrive()


func _arrive() -> void:
	if phase == OUT:
		walked.append(cell)
		oil -= 1
		if cell == house.route[0]:
			_come_home()
			return
		if oil <= 0:
			_burn_out()
			return
		hud.play("tick", 0.6 if oil > 4 else 1.3)
	elif phase == IN:
		hud.play("tick", 0.6)
		if cell == house.route[-1]:
			_take(DEEP)
			return
		if cell == house.route[house.near] and not _passed():
			phase = CHOOSE
			hud.show_hint("Take this lamp, or go deeper", 9999.0)
			return
	if not _is_stop(cell):
		for way in house.ways(cell):
			if way != (_came + 2) % 4:
				_set_off(way)
				return


func _come_home() -> void:
	phase = HOME
	_time = 0.0
	var got := worth + chalk
	score += got
	hud.score(score)
	hud.play("great", 1.2)
	hud.buzz(30)
	hud.burst(_view().get_center(), Ui.ACCENT, 10 + got * 2)
	hud.show_hint("Home: lamp %d, chalk kept %d" % [worth, chalk], 9999.0)


func _burn_out() -> void:
	lives -= 1
	phase = LOST
	_time = 0.0
	hud.play("hit", 0.7)
	hud.shake(8)
	hud.buzz(50)
	hud.show_hint("The lamp burned down. This was the way", 9999.0)


## Leaves the plan of the house.
func go_on() -> void:
	if over or phase != LOST or _time < 0.6:
		return
	if lives <= 0:
		over = true
		hud.finish(score)
		return
	_deal()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if phase == LOST:
				go_on()
				return
			for button in buttons():
				if button[1].grow(4.0).has_point(event.position):
					_press(button[0])
					return
	elif event.is_action_pressed("ui_accept"):
		if phase == LOST:
			go_on()
		elif phase == CHOOSE:
			choose(true)
		else:
			mark()
	else:
		for pair in [["ui_up", 0], ["ui_right", 1], ["ui_down", 2], ["ui_left", 3]]:
			if event.is_action_pressed(pair[0]):
				if phase == LOST:
					go_on()
				elif phase == CHOOSE:
					if pair[1] in [1, 3]:
						choose(pair[1] == 3)
				else:
					go_side(pair[1])


func _press(what: String) -> void:
	match what:
		"ahead": go_side(0)
		"right": go_side(1)
		"back": go_side(2)
		"left": go_side(3)
		"mark": mark()
		"take": choose(true)
		"deeper": choose(false)


## The window into the house.
func _view() -> Rect2:
	var room := hud.area()
	return Rect2(0, room.position.y - 10.0, get_viewport().get_visible_rect().size.x, room.size.y - PAD)


## [name, place] of the buttons that can be pressed now.
func buttons() -> Array:
	var room := hud.area()
	var wide := minf(room.size.x, 700.0)
	var left := room.get_center().x - wide / 2.0
	var top := room.end.y - PAD + 52.0
	var third := (wide - 20.0) / 3.0
	var half := (wide - 10.0) / 2.0
	if phase == CHOOSE:
		return [["take", Rect2(left, top, half, 236)], ["deeper", Rect2(left + half + 10.0, top, half, 236)]]
	if not phase in [IN, OUT]:
		return []
	var list: Array = []
	var place := {
		"left": Rect2(left, top, third, 122), "ahead": Rect2(left + third + 10.0, top, third, 122),
		"right": Rect2(left + (third + 10.0) * 2.0, top, third, 122),
		"back": Rect2(left + half + 10.0, top + 132.0, half, 104),
	}
	for pair in [["ahead", 0], ["right", 1], ["back", 2], ["left", 3]]:
		if house.is_open(cell, (face + pair[1]) % 4):
			list.append([pair[0], place[pair[0]]])
	if phase == IN and house.ways(cell).size() > 2:
		list.append(["mark", Rect2(left, top + 132.0, half, 104)])
	return list


static func _yaw(way: int) -> float:
	return -way * PI / 2.0


func refresh() -> void:
	var view := get_viewport().get_visible_rect().size
	var turn := smoothstep(0.0, 1.0, _turning)
	var yaw := lerp_angle(_yaw(face), _from_yaw, turn)
	if (_yaw(face) - _from_yaw) != 0.0 and absf(angle_difference(_yaw(face), _from_yaw)) > 3.0:
		yaw = _yaw(face) + PI * turn
	var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
	var at := House.centre(cell).lerp(House.centre(_to), 1.0 - _walking if _walking > 0.0 else 0.0)
	var dark := 0.0
	match phase:
		FADE: dark = clampf(_time / FADING, 0.0, 1.0)
		OUT, LOST: dark = 1.0
	var now := [view, at, yaw, dark, phase, marks.size(), _cat, _left_near]
	if now != _placed:
		_placed = now
		_place(view, at, yaw, ahead, dark)
	var seen := [view, phase, cell, face, still(), chalk, oil, lives, level, over, phase == HOME and _time < 1.0 and int(_time * 30.0)]
	if seen != _drawn:
		_drawn = seen
		_over.queue_redraw()


func _place(view: Vector2, at: Vector3, yaw: float, ahead: Vector3, dark: float) -> void:
	var window := _view()
	# The horizon sits in the middle of the window, not of the screen.
	var wide := 2.0 * REST * tan(deg_to_rad(42.0))
	var drop := (window.get_center().y - 30.0 - view.y / 2.0) / view.x * wide
	_camera.set_frustum(wide, Vector2(0, drop), REST, 40.0)
	_camera.position = at - ahead * BACK + Vector3.UP * EYE
	_camera.rotation = Vector3(0, yaw, 0)
	_world.environment.fog_depth_begin = lerpf(5.0, 1.6, dark)
	_world.environment.fog_depth_end = lerpf(17.0, 4.6, dark)
	var low := phase == LOST
	for i in 2:
		var spot: int = [house.near, house.route.size() - 1][i]
		var lamp := _lamps[i]
		lamp.visible = not low and not (worth == [NEAR, DEEP][i])
		var way := House.way_between(house.route[spot - 1], house.route[spot])
		lamp.position = House.centre(house.route[spot]) + House.forward(way) * 0.35
		lamp.rotation.y = yaw
	var number := 0
	for mark in _arrows:
		mark.visible = number < marks.size()
		if mark.visible:
			var where: Vector2i = marks.keys()[number]
			mark.position = House.centre(where)
			mark.rotation.y = _yaw(marks[where])
		number += 1
	_place_cat(at, yaw)


## The cat trots ahead of the walker and waits at the next fork, on the side it
## means to go. On the way out it sits at the door.
func _place_cat(at: Vector3, yaw: float) -> void:
	var route := house.route
	var spot := House.centre(route[0])
	var looks := -1
	if phase in [IN, CHOOSE]:
		var next := House.way_between(route[_cat], route[_cat + 1]) if _cat + 1 < route.size() else -1
		var came := House.way_between(route[_cat - 1], route[_cat]) if _cat > 0 else next
		spot = House.centre(route[_cat]) + House.forward(came) * 0.45
		if next >= 0:
			spot += House.forward(next) * (0.35 if next != came else 0.2)
		else:
			spot += House.forward((came + 1) % 4) * 0.5
		if phase == CHOOSE:
			spot += House.forward((came + 1) % 4) * 0.5
		looks = next if next >= 0 else came
		if _walking > 0.0 or _turning > 0.0:
			var from := route.find(cell)
			if from >= 0 and from + 1 < route.size() and route[from + 1] == _to and from < _cat:
				var along := from + (1.0 - _walking) + 1.0
				if along < _cat:
					var one := int(along)
					looks = House.way_between(route[one], route[one + 1])
					spot = House.centre(route[one]).lerp(House.centre(route[one + 1]), along - one)
					spot.y = absf(sin(along * PI * 2.0)) * 0.07
				elif along < _cat + 1.0 and _cat > 0:
					var before := House.centre(route[_cat])
					spot = before.lerp(spot, minf(1.0, along - _cat + 0.3))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var side := House.forward(looks).dot(right) if looks >= 0 else 0.0
	var turned := absf(side) > 0.5
	_cat_side.visible = phase != LOST and (turned or looks < 0)
	_cat_back.visible = phase != LOST and not _cat_side.visible
	for node: MeshInstance3D in [_cat_side, _cat_back]:
		node.position = spot
		node.rotation.y = yaw
	_cat_side.scale.x = -1.0 if side > 0.0 else 1.0
	# It walks while it is on its way, two steps in turn.
	var step := int(Time.get_ticks_msec() / 140) % 2 if spot != _cat_was else 0
	_cat_was = spot
	_cat_side.material_override.uv1_offset.x = step * 0.25
	_cat_back.material_override.uv1_offset.x = 0.5 + step * 0.25


func _draw_over() -> void:
	var window := _view()
	var view := get_viewport().get_visible_rect().size
	_over.draw_rect(Rect2(0, 0, view.x, window.position.y), Color.BLACK)
	_over.draw_rect(Rect2(0, window.end.y, view.x, view.y - window.end.y), Color.BLACK)
	_over.draw_line(Vector2(0, window.position.y), Vector2(view.x, window.position.y), Color(0.5, 0.5, 0.5), 4.0)
	_over.draw_line(Vector2(0, window.end.y), Vector2(view.x, window.end.y), Color(0.5, 0.5, 0.5), 4.0)
	if phase == LOST:
		_over.draw_rect(window, Color.BLACK)
		_draw_plan(window.grow(-40.0))
	_draw_strip()
	if still() or phase == CHOOSE:
		for button in buttons():
			_draw_button(button[0], button[1])
	if phase == HOME:
		_text(window.get_center() - Vector2(0, 60 + minf(_time, 1.0) * 40.0), "+%d" % (worth + chalk), 110)


## Between the window and the buttons: spare lamps, and how long this one burns.
func _draw_strip() -> void:
	var room := hud.area()
	var wide := minf(room.size.x, 700.0)
	var left := room.get_center().x - wide / 2.0
	var y := room.end.y - PAD + 22.0
	for i in LIVES:
		_draw_lamp(Vector2(left + wide - 20.0 - i * 44.0, y + 13.0), 0.5, i < lives, 1)
	if phase in [FADE, OUT, HOME, LOST]:
		_draw_lamp(Vector2(left + 22.0, y + 13.0), 0.5, oil > 0, 1)
		var bar := Rect2(left + 52.0, y - 11.0, wide - 180.0, 22.0)
		_over.draw_rect(bar, Ui.DIM)
		var inside := bar
		inside.size.x *= float(oil) / oil_full
		_over.draw_rect(inside, Color.WHITE)
		# One notch for each step it still burns.
		for i in range(1, oil_full):
			var x := bar.position.x + bar.size.x * i / oil_full
			_over.draw_rect(Rect2(x - 1.5, bar.position.y, 3.0, bar.size.y), Color.BLACK)
	else:
		for i in CHALK:
			var at := Vector2(left + 20.0 + i * 40.0, y)
			_over.draw_line(at + Vector2(-8, 12), at + Vector2(8, -12), Ui.ACCENT if i < chalk else Ui.DIM, 12.0)
		_text(Vector2(left + wide / 2.0, y), "Night %d" % level, 28)


func _draw_lamp(foot: Vector2, by: float, lit: bool, flames: int) -> void:
	var ink := Color.WHITE if lit else Ui.DIM
	if flames == 1:
		_over.draw_rect(Rect2(foot + Vector2(-22, -9) * by, Vector2(44, 9) * by), ink)
		_over.draw_rect(Rect2(foot + Vector2(-22, -62) * by, Vector2(44, 9) * by), ink)
		for x: float in [-20.0, 15.0]:
			_over.draw_rect(Rect2(foot + Vector2(x, -60) * by, Vector2(5, 56) * by), ink)
		if lit:
			_flame(foot + Vector2(0, -28) * by, by * 1.1)
		return
	_over.draw_rect(Rect2(foot + Vector2(-4, -66) * by, Vector2(8, 66) * by), ink)
	_over.draw_rect(Rect2(foot + Vector2(-20, -8) * by, Vector2(40, 8) * by), ink)
	_over.draw_rect(Rect2(foot + Vector2(-38, -44) * by, Vector2(76, 7) * by), ink)
	for x: float in [-34.0, 0.0, 34.0]:
		_over.draw_rect(Rect2(foot + Vector2(x - 5, -68) * by, Vector2(10, 28) * by), ink)
		_flame(foot + Vector2(x, -80) * by, by * 0.8)


func _flame(at: Vector2, by: float) -> void:
	Shapes.disc(_over, at, 10.0 * by, Ui.ACCENT)
	_corner(at + Vector2(-9, -3) * by, at + Vector2(9, -3) * by, at + Vector2(0, -25) * by, Ui.ACCENT)


func _corner(a: Vector2, b: Vector2, c: Vector2, ink: Color) -> void:
	_over.draw_primitive(PackedVector2Array([a, b, c]), PackedColorArray([ink, ink, ink]), PackedVector2Array())


func _draw_button(what: String, box: Rect2) -> void:
	var at := box.get_center()
	var turn: int = {"ahead": 0, "right": 1, "back": 2, "left": 3}.get(what, -1)
	var marked: bool = turn >= 0 and phase == OUT and marks.has(cell) and marks[cell] == (face + turn) % 4
	Shapes.bar(_over, box, 24.0, Ui.ACCENT if marked else Color.WHITE)
	if not marked:
		Shapes.bar(_over, box.grow(-4.0), 21.0, Color.BLACK)
	var ink := Color.BLACK if marked else Color.WHITE
	if turn >= 0:
		var way := Vector2.UP.rotated(turn * PI / 2.0)
		var side := way.orthogonal()
		if turn == 2:
			at.x -= 50.0
			_over.draw_string(_font, at + Vector2(46, 11), "Back", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, ink)
		_over.draw_line(at - way * 34.0, at + way * 4.0, ink, 18.0)
		_corner(at + side * 32.0, at - side * 32.0, at + way * 40.0, ink)
		return
	match what:
		"mark":
			var used := marks.has(cell)
			var bright := Color.WHITE if used or chalk > 0 else Ui.DIM
			var tip := at - Vector2(94, 0)
			_over.draw_line(tip + Vector2(-14, 20), tip + Vector2(14, -20), Ui.ACCENT if used or chalk > 0 else Ui.DIM, 18.0)
			_over.draw_string(_font, at + Vector2(-56, 11), "Wipe off" if used else "Chalk arrow", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, bright)
		"take":
			_draw_lamp(at + Vector2(0, 14), 1.4, true, 1)
			_text(at + Vector2(0, 66), "Take it +%d" % NEAR, 36)
		"deeper":
			_draw_lamp(at + Vector2(0, 14), 1.2, true, 3)
			_text(at + Vector2(0, 66), "Deeper +%d" % DEEP, 36)


## The house from above, with the way that led to the door.
func _draw_plan(room: Rect2) -> void:
	var side := minf(room.size.x / house.size.x, room.size.y / house.size.y)
	var corner := room.get_center() - Vector2(house.size) * side / 2.0
	for at: Vector2i in house.links:
		var box := Rect2(corner + Vector2(at) * side, Vector2(side, side))
		for way in 4:
			if not house.is_open(at, way):
				var out := Vector2(House.WAYS[way])
				var middle := box.get_center() + out * side / 2.0
				var along := out.orthogonal() * (side / 2.0 + 2.0)
				_over.draw_line(middle - along, middle + along, Color(0.6, 0.6, 0.6), 4.0)
	var spot := func(at: Vector2i) -> Vector2: return corner + (Vector2(at) + Vector2(0.5, 0.5)) * side
	for i in range(1, walked.size()):
		var a: Vector2 = spot.call(walked[i - 1])
		var b: Vector2 = spot.call(walked[i])
		var off := (b - a).orthogonal().normalized() * side * 0.14
		_over.draw_line(a + off, b + off, Ui.DIM.lightened(0.25), 5.0)
	var from := walked[0]
	while _home[from] != from:
		_over.draw_line(spot.call(from), spot.call(_home[from]), Ui.ACCENT, 9.0)
		Shapes.disc(_over, spot.call(from), 4.5, Ui.ACCENT)
		from = _home[from]
	# The door, where the lamp was, and where it went out.
	var door: Vector2 = spot.call(house.route[0])
	Shapes.bar(_over, Rect2(door - Vector2(0.2, 0.32) * side, Vector2(0.4, 0.64) * side), 3.0, Ui.ACCENT)
	Shapes.disc(_over, door + Vector2(0.1, 0.02) * side, 3.5, Color.BLACK)
	_draw_lamp(spot.call(walked[0]) + Vector2(0, side * 0.3), side / 100.0, true, 1)
	var me: Vector2 = spot.call(cell)
	Shapes.disc(_over, me, side * 0.26, Color.BLACK)
	Shapes.disc(_over, me, side * 0.22, Color.WHITE)
	for x: float in [-0.08, 0.08]:
		Shapes.disc(_over, me + Vector2(x, -0.03) * side, side * 0.035, Color.BLACK)
	_over.draw_line(me + Vector2(-0.07, 0.1) * side, me + Vector2(0.07, 0.1) * side, Color.BLACK, 3.0)


func _text(at: Vector2, text: String, points: int) -> void:
	var wide := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var spot := at + Vector2(-wide / 2.0, points * 0.36)
	_over.draw_string_outline(_font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 14, Color.BLACK)
	_over.draw_string(_font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color.WHITE)
