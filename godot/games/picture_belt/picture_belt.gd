extends Node2D
## Picture Belt: a picture made of small squares, with a belt round it. Send
## out a cart: on its trip it takes squares with its own sign that lie open,
## as many as its number says. Carts that come back with room wait in one of
## five places and can be sent again. A bar under a cart says it would come back
## full.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Signs := preload("res://shared/signs.gd")
const Stage := preload("res://shared/stage/lamp_stage.gd")
const Yard := preload("res://games/picture_belt/yard.gd")
const Belt := preload("res://games/picture_belt/belt.gd")

const HINT := "SEND A CART TO TAKE ITS SIGN"
const BAR := 96.0
const SIDE := Belt.SIDE
const LANE := 64.0  # width of the belt
const PACE := 30.0  # steps of the belt in a second
const CART := 96.0
const HIGH := 990.0
const SHOW := 1.4  # seconds the finished picture is shown

var level := 1
var cells := PackedInt32Array()
var lines: Array = []  # carts still in line, [sign, room, number]
var places: Array = []  # five of [sign, room, number] or []
var stuck := false
var won := false
var answer: Array[int] = []
var line_of: Array[int] = []
var hinted := false

var hud := Hud.new()

var _trail: Array = []  # what undo goes back to
var _good := 0  # trips so far that follow the answer
var _seen_cells := PackedInt32Array()  # the picture on screen, behind while a cart is out
var _trip: Array = []  # what the cart on the belt takes
var _step := -1.0  # where it is
var _cart: Array = []  # it, with the number it shows
var _park := -1  # the place it goes to
var _pops: Array = []  # [place, sign, seconds]
var _useful: Array = []  # whether each of the eight carts would take anything
var _ending := -1.0
var _whole := PackedInt32Array()  # the picture as it was
var _took := 0  # squares on this trip
var _time := 0.0
var _no := -1
var _no_for := 0.0
var _cursor := 0
var _show_cursor := false
var _box := Rect2()
var _moving := true
var _picture := Node2D.new()
var _yard := Node2D.new()
var _undo := _make_button("Undo", undo)
var _hint := _make_button("Hint", hint)
var _reset := _make_button("Start over", restart)
var _font: Font
var _stage := Stage.new()
var _blocks: Yard.Blocks
var _flying: Yard.Blocks  # those just taken, and the picture at the end
var _carts: Yard.Carts
var _sent: Yard.Carts
var _band: MeshInstance3D
var _list := []  # of carts to show
var _pads: MultiMeshInstance3D


func _ready() -> void:
	_stage.lit = 0.85
	add_child(_stage)
	_stage.floor_paint.set_shader_parameter("tint", Color(0.14, 0.14, 0.14))
	_blocks = Yard.Blocks.new(_stage, SIDE * SIDE)
	_flying = Yard.Blocks.new(_stage, SIDE * SIDE + 8)
	_carts = Yard.Carts.new(_stage, 20)
	_sent = Yard.Carts.new(_stage, 1)
	var metal := Stage.paint(Color.WHITE, 0.3, 0.5, true)
	_band = _stage.put(null, metal)
	_pads = _stage.copies(Yard.pad(), metal, Belt.PLACES)
	_pads.multimesh.visible_instance_count = Belt.PLACES
	for node: Node2D in [self, _picture, _yard]:
		Shapes.prepare(node)
	_picture.show_behind_parent = true
	_yard.show_behind_parent = true
	_picture.draw.connect(_draw_picture)
	_yard.draw.connect(_draw_yard)
	add_child(_picture)
	add_child(_yard)
	hud.setup(self, "picture_belt", "PICTURE BELT", HINT)
	hud.next.connect(func() -> void: deal(level + 1))
	_font = hud.title.get_theme_font(&"font")
	deal(Save.best("picture_belt") + 1)
	refresh()


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var made := Belt.make(level)
	cells = made.cells
	_whole = cells.duplicate()
	lines = made.lines
	answer = made.answer
	line_of = made.line_of
	places = [[], [], [], [], []]
	won = false
	_trail.clear()
	_good = 0
	hinted = false
	_ending = -1.0
	_cursor = 1
	hud.title.text = "LEVEL %d" % level
	hud.show_hint(HINT if level <= 2 else "CARTS WITH ROOM LEFT WAIT" if level == 3 else "A BAR UNDER A CART: IT WILL BE FULL" if level <= 6 else "", 9999.0)
	_settled()


func _settled() -> void:
	stuck = false
	_trip = []
	_step = -1.0
	_pops.clear()
	_seen_cells = cells.duplicate()
	_changed()


func _changed() -> void:
	var left := cells.size() - cells.count(-1)
	hud.message.text = "%d left" % left
	_useful.clear()
	for spot in Belt.LINES + Belt.PLACES:
		var cart := cart_at(spot)
		_useful.append(0 if cart.is_empty() else Belt.trip(cells, cart[0], cart[1]).size())
	_picture.queue_redraw()
	_yard.queue_redraw()
	_moving = true


## Spots 0 to 2 are the fronts of the lines, 3 to 7 the waiting places.
func cart_at(spot: int) -> Array:
	if spot >= Belt.LINES:
		return places[spot - Belt.LINES]
	return [] if lines[spot].is_empty() else lines[spot][0]


func undo() -> void:
	if won or _trail.is_empty():
		return
	var was: Array = _trail.pop_back()
	_good = mini(_good, _trail.size())
	cells = was[0]
	lines = was[1]
	places = was[2]
	hud.play("tick", 0.8)
	hud.show_hint("", 0.0)
	_settled()


## Makes the next move of the kept answer. Off that way it first goes back to
## the last move that was on it.
func hint() -> void:
	if won:
		return
	hinted = true
	if _good == _trail.size():
		_send_number(answer[_good])
		return
	while _trail.size() > _good:
		undo()
	hud.show_hint("BACK ON TRACK. HINT SHOWS THE NEXT MOVE", 4.0)


func _send_number(number: int) -> void:
	for spot in Belt.LINES + Belt.PLACES:
		var cart := cart_at(spot)
		if not cart.is_empty() and cart[2] == number:
			send(spot)
			return


## Sends a cart round. False when it has to stay.
func send(spot: int) -> bool:
	var cart := cart_at(spot)
	if won or cart.is_empty():
		return false
	_finish_trip()
	var found := Belt.trip(cells, cart[0], cart[1])
	var place := spot - Belt.LINES if spot >= Belt.LINES else places.find([])
	if found.is_empty() or (found.size() < cart[1] and place < 0):
		_no = spot
		_no_for = 0.3
		hud.play("hit", 1.3)
		hud.buzz()
		hud.show_hint("Its sign is not open yet" if found.is_empty() else "It needs a free place", 2.0)
		return false
	if _good == _trail.size() and answer[_good] == cart[2]:
		_good += 1
	_trail.append([cells.duplicate(), lines.duplicate(true), places.duplicate(true)])
	_seen_cells = cells.duplicate()
	Belt.take(cells, found)
	if spot >= Belt.LINES:
		places[place] = []
	else:
		lines[spot].pop_front()
	_cart = cart.duplicate()
	_trip = found
	_step = -1.5
	_took = 0
	_park = -1
	if found.size() < cart[1]:
		places[place] = [cart[0], cart[1] - found.size(), cart[2]]
		_park = place
	hud.play("whoosh", 0.9)
	hud.buzz()
	won = cells.count(-1) == cells.size()
	_changed()
	return true


## Shows the end of a trip at once, so nobody has to wait for a cart.
func _finish_trip() -> void:
	if _step < -1.4 and _trip.is_empty() or _cart.is_empty():
		return
	for pair in _trip:
		_seen_cells[pair[1]] = -1
	_trip = []
	_arrive()


func _arrive() -> void:
	if _cart.is_empty():
		return
	var full: bool = _cart[1] == 0 or _park < 0
	_cart = []
	_step = -1.0
	_picture.queue_redraw()
	_yard.queue_redraw()
	_moving = true
	if won:
		_ending = SHOW
		hud.play("great", 1.2)
		hud.burst(_box.get_center(), Ui.ACCENT, 40)
		return
	hud.play("good" if full else "tap", 1.0 + (_trail.size() % 6) * 0.06 if full else 0.8)
	_look_if_stuck()


func _look_if_stuck() -> void:
	if places.has([]):
		return
	for spot in Belt.LINES + Belt.PLACES:
		if _useful[spot] > 0 and (spot >= Belt.LINES or _useful[spot] == cart_at(spot)[1]):
			return
	stuck = true
	hud.play("bad")
	hud.buzz(40)
	hud.show_hint("All places are full. Undo or start over", 9999.0)


func advance(delta: float) -> void:
	_time += delta
	if places.count([]) == 1 and not won:
		_moving = true  # the last place breathes
	if _no_for > 0.0:
		_no_for -= delta
		if _no_for <= 0.0:
			_no = -1
		_yard.queue_redraw()
	for i in range(_pops.size() - 1, -1, -1):
		_pops[i][2] += delta
		_moving = true
		if _pops[i][2] > 0.16:
			_pops.remove_at(i)
	if not _cart.is_empty():
		_moving = true
		# Quicker once it has all it wants.
		_step += delta * PACE * (1.0 if not _trip.is_empty() else 3.0)
		while not _trip.is_empty() and _step >= _trip[0][0]:
			var cell: int = _trip.pop_front()[1]
			_pops.append([cell, _seen_cells[cell], 0.0])
			_seen_cells[cell] = -1
			_cart[1] -= 1
			_picture.queue_redraw()
			_took += 1
			hud.play("tick", 0.8 + mini(_took, 10) * 0.1)
		if _trip.is_empty() and (_step >= SIDE * 4 + 1.0 or _cart[1] == 0):
			if _cart[1] == 0:
				hud.burst(_belt_at(_step), Ui.ACCENT, 14)
			_arrive()
	if _ending > 0.0:
		_ending -= delta
		_moving = true
		if _ending <= 0.0:
			hud.cleared(level, "SOLVED WITH HINTS" if hinted else "ALL PACKED", "%d carts sent" % _trail.size())


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	if _stage.backdrop(get_viewport_rect().size):
		_box = Rect2()
	var room := hud.area()
	var tile := floorf(minf((minf(room.size.x, 640.0) - LANE * 2.0) / SIDE, (room.size.y - 376.0 - LANE * 2.0) / SIDE))
	var top := room.position.y + maxf(0.0, (room.size.y - HIGH) / 2.0)
	var box := Rect2(room.get_center().x - tile * SIDE / 2.0, top + LANE, tile * SIDE, tile * SIDE)
	if box != _box:
		_box = box
		_lay_out()
		_picture.queue_redraw()
		_yard.queue_redraw()
		_moving = true
	var corner := Vector2(room.get_center().x + 50.0, _spot(0).position.y)
	_undo.position = corner
	_hint.position = corner + Vector2(138, 0)
	_reset.position = corner + Vector2(0, BAR + 14.0)
	_undo.size = Vector2(126, BAR)
	_hint.size = _undo.size
	_reset.size = Vector2(264, BAR)
	if _moving:
		_moving = false
		queue_redraw()


## Where a cart stands that can be tapped.
func _spot(which: int) -> Rect2:
	var middle := hud.area().get_center().x
	var y := _box.end.y + LANE + 16.0
	if which >= Belt.LINES:
		return Rect2(middle + (which - Belt.LINES - 2) * 116.0 - CART / 2.0, y, CART, CART)
	return Rect2(middle - 280.0 + which * 106.0, y + CART + 28.0, CART, CART)


## The cart's middle on the belt, which has round corners.
func _belt_at(step: float) -> Vector2:
	var tile := _box.size.x / SIDE
	var out := LANE / 2.0
	var side := clampi(floori(step / SIDE), 0, 3)
	var along := (step - side * SIDE + 0.5) * tile
	match side:
		0:
			return Vector2(_box.position.x + along, _box.end.y + out)
		1:
			return Vector2(_box.end.x + out, _box.end.y - along)
		2:
			return Vector2(_box.end.x - along, _box.position.y - out)
	return Vector2(_box.position.x - out, _box.position.y + along)


## Puts the belt and the pads where the layout of the screen wants them.
func _lay_out() -> void:
	var px := _stage.tile_px()
	_band.mesh = Yard.belt(Vector2(_box.size.x, _box.size.y / sin(Stage.TILT)) / px, LANE / px)
	_band.position = _stage.under(_box.get_center())
	for i in Belt.PLACES:
		var rect := _spot(Belt.LINES + i)
		_pads.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * CART / px), _stage.under(Vector2(rect.get_center().x, rect.end.y + 2.0))))
		_pads.multimesh.set_instance_color(i, Color.WHITE)


func _draw_picture() -> void:
	var tile := _box.size.x / SIDE
	for i in 8:
		var step := i * 5 + 2.0
		var at := _belt_at(step)
		var way := (_belt_at(step + 0.1) - at).normalized()
		var side := way.orthogonal()
		_picture.draw_polyline(PackedVector2Array([at - way * 7.0 + side * 12.0, at + way * 7.0, at - way * 7.0 - side * 12.0]), Color(0.5, 0.5, 0.5), 5.0)
	var list := []
	for i in cells.size():
		if _seen_cells[i] >= 0:
			list.append([_centre(i), tile - 3.0, Signs.PAPER[_seen_cells[i]].srgb_to_linear()])
	_blocks.show(list)
	for sign in Signs.COUNT:
		for i in cells.size():
			if _seen_cells[i] == sign:
				Signs.draw(_picture, sign, _centre(i), tile * 0.31, Signs.INK[sign])


func _centre(cell: int) -> Vector2:
	return _box.position + (Vector2(cell % SIDE, cell / SIDE) + Vector2(0.5, 0.5)) * _box.size.x / SIDE


## Five waiting places and three lines. Carts that would take nothing are grey.
func _draw_yard() -> void:
	_list = []
	for spot in Belt.LINES + Belt.PLACES:
		var rect := _spot(spot)
		var cart := cart_at(spot)
		if spot >= Belt.LINES:
			if cart.is_empty() or (spot - Belt.LINES == _park and not _cart.is_empty()):
				Shapes.ring(_yard, rect.get_center() + Vector2(0, 14), 24.0, 0.1, Ui.DIM)
				continue
		if cart.is_empty():
			continue
		var at := rect.get_center()
		if spot == _no:
			at.x += sin(_no_for * 60.0) * 6.0
		_draw_cart(_yard, at, CART, cart, Color.WHITE if _useful[spot] > 0 else Color(0.46, 0.46, 0.46))
		if _useful[spot] == cart[1]:
			Shapes.bar(_yard, Rect2(at + Vector2(-32, CART / 2.0 - 7.0), Vector2(64, 7)), 3.0, Color.BLACK)
			Shapes.bar(_yard, Rect2(at + Vector2(-30, CART / 2.0 - 5.0), Vector2(60, 10)), 3.0, Ui.ACCENT)
	for line in Belt.LINES:
		var under := _spot(line).get_center() + Vector2(0, CART / 2.0 + 36.0)
		for i in range(1, mini(lines[line].size(), 3)):
			_draw_cart(_yard, under, 62.0, lines[line][i], Color(0.5, 0.5, 0.5))
			under.y += 66.0
		if lines[line].size() > 3:
			_yard.draw_string(_font, under + Vector2(-35, -11), "+%d" % (lines[line].size() - 3), HORIZONTAL_ALIGNMENT_CENTER, 70, 24, Color(0.8, 0.8, 0.8))
	_carts.show(_list)


func _draw_cart(canvas: CanvasItem, at: Vector2, side: float, cart: Array, color: Color) -> void:
	_list.append([at, side, color])
	Signs.draw(canvas, cart[0], at - Vector2(0, side * 0.2), side * 0.21, Color.BLACK)
	var size := maxi(24, int(side * 0.4))
	canvas.draw_string(_font, at + Vector2(-side / 2.0, side * 0.4), str(cart[1]), HORIZONTAL_ALIGNMENT_CENTER, side, size, Color.BLACK)


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	return [_spot(0).get_center(), _spot(1).get_center()]


func _draw() -> void:
	var tile := _box.size.x / SIDE
	var flying := []
	if won and _ending > 0.0:
		# The picture comes back for a moment, from below, as a prize.
		for i in _whole.size():
			var part := clampf((SHOW - _ending) * 2.6 - (SIDE - i / SIDE) * 0.13, 0.0, 1.0)
			if part > 0.0:
				var big := tile * (part + 0.25 * sin(part * PI))
				flying.append([_centre(i), big - 3.0, Ui.ACCENT.darkened(0.3) if _whole[i] == _whole[0] else Signs.PAPER[_whole[i]].srgb_to_linear()])
	if places.count([]) == 1 and not won:
		var last := _spot(Belt.LINES + places.find([])).get_center()
		Shapes.ring(self, last + Vector2(0, 14), 26.0 + 5.0 * sin(_time * 5.0), 0.2, Color.WHITE)
	for pop in _pops:
		var share: float = 1.0 - pop[2] / 0.16
		if flying.size() < SIDE * SIDE + 8:
			flying.append([_centre(pop[0]) - Vector2(0, share * 14.0), tile * (1.1 - share * 0.6), Ui.ACCENT.darkened(0.35)])
	_flying.show(flying)
	_list = []
	if not _cart.is_empty():
		var at := _belt_at(clampf(_step, -0.5, SIDE * 4 - 0.5))
		_draw_cart(self, at - Vector2(0, 8), 66.0, _cart, Ui.ACCENT)
	_sent.show(_list)
	if _show_cursor:
		draw_rect(_spot(_cursor).grow(5.0), Ui.ACCENT, false, 6.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_show_cursor = false
		_moving = true
		if event.pressed:
			for spot in Belt.LINES + Belt.PLACES:
				if _spot(spot).grow(6.0).has_point(event.position):
					send(spot)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_Z, KEY_BACKSPACE]:
		undo()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		restart()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		hint()
	elif event.is_action_pressed("ui_accept"):
		_show_cursor = true
		_moving = true
		send(_cursor)
	else:
		var lower := _cursor < Belt.LINES
		for way in [["ui_left", -1], ["ui_right", 1]]:
			if event.is_action_pressed(way[0], true):
				_cursor = posmod(_cursor + way[1], Belt.LINES) if lower else posmod(_cursor - Belt.LINES + way[1], Belt.PLACES) + Belt.LINES
				_show_cursor = true
		if event.is_action_pressed("ui_up") and lower:
			_cursor += Belt.LINES
			_show_cursor = true
		elif event.is_action_pressed("ui_down") and not lower:
			_cursor = mini(_cursor - Belt.LINES, Belt.LINES - 1)
			_show_cursor = true
		_moving = true


func _make_button(text: String, action: Callable) -> Button:
	var node := Ui.button(text, Ui.Kind.OUTLINE)
	node.focus_mode = Control.FOCUS_NONE
	node.custom_minimum_size = Vector2.ZERO
	node.pressed.connect(action)
	add_child(node)
	return node
