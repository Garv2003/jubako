extends Node2D
## Bus Queue: tap somebody who can walk out of the crowd. They board when their
## sign is on the bus that waits, otherwise they sit on the bench until their
## own bus comes. The bench has five seats. In some levels a few people hide their
## sign until they can walk out.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const Street := preload("res://games/bus_queue/street.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const GridInput := preload("res://shared/grid_input.gd")
const Signs := preload("res://shared/signs.gd")
const Crowd := preload("res://games/bus_queue/crowd.gd")

const HINT := "FILL THE BUS WITH ITS OWN SIGN"
const BAR := 96.0
const WALK := 1500.0  # units a second
const DRIVE := 0.4
const DIP := 0.16  # seconds the bus gives under somebody who boards
const SHY := 10  # from this level on, every third one has hidden signs

var level := 1
var size := Vector2i.ONE
var cells := PackedInt32Array()
var buses: Array[int] = []
var bus := 0
var aboard := 0
var bench: Array[int] = []  # signs, -1 for a free seat
var stuck := false
var won := false
var answer: Array[int] = []
var hinted := false

var hud := Hud.new()

var _free: Array[int] = []
var _trail: Array = []  # what undo goes back to
var _good := 0  # moves so far that follow the answer
var _walkers: Array = []  # {sign, at, path, bus or seat}
var _shown := 0  # the bus on screen; it waits for those still walking
var _seated := 0  # people seen inside it
var _drive := 0.0  # above 0 while one bus leaves and the next comes
var _no := -1  # who shakes their head
var _no_for := 0.0
var _ending := -1.0
var _dip := 0.0
var _time := 0.0
var _shy := {}  # cells whose sign is not shown yet
var _seen := []
var _moving := true
var _crowd := Node2D.new()
var _grid := GridInput.new()
var _undo := _make_button("Undo", undo)
var _hint := _make_button("Hint", hint)
var _reset := _make_button("Start over", restart)
var _font: Font
var _stage := Stage.new()
var _waiting: Street.People
var _going: Street.People
var _bus_3d := Street.Bus.new()
var _next_3d := Street.Bus.new()
var _tubs: MultiMeshInstance3D
var _stools: MultiMeshInstance3D
var _fence: Array[MeshInstance3D] = []
var _road: MeshInstance3D
var _kerb: MeshInstance3D


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_crowd)
	_furnish()
	_crowd.show_behind_parent = true
	_crowd.draw.connect(_draw_crowd)
	add_child(_crowd)
	hud.setup(self, "bus_queue", "BUS QUEUE", HINT)
	hud.next.connect(func() -> void: deal(level + 1))
	_font = hud.title.get_theme_font(&"font")
	_grid.tapped.connect(func(at: Vector2i) -> void: tap(at.y * size.x + at.x))
	add_child(_grid)
	deal(Save.best("bus_queue") + 1)
	refresh()


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var board := Crowd.make(level)
	size = board.size
	cells = board.cells
	buses = board.buses
	answer = board.answer
	bus = 0
	aboard = 0
	bench.assign([-1, -1, -1, -1, -1])
	won = false
	_trail.clear()
	_good = 0
	hinted = false
	_ending = -1.0
	_grid.cells = size
	_grid.cursor = Vector2i(size.x / 2, 0)
	hud.title.text = "LEVEL %d" % level
	_shy.clear()
	if level >= SHY and (level - SHY) % 3 == 0:
		var hide := RandomNumberGenerator.new()
		hide.seed = hash("shy %d" % level)
		for cell in cells.size():
			if cells[cell] >= 0 and hide.randf() < 0.3:
				_shy[cell] = true
	hud.show_hint(HINT if level <= 2 else "OTHERS WAIT ON THE BENCH" if level <= 4 else "Who shows a ? shows a sign once free to go" if not _shy.is_empty() and level < SHY + 7 else "", 9999.0)
	_settled()


## After undo or a new board: nobody walks and the bus is where it should be.
func _settled() -> void:
	stuck = false
	_walkers.clear()
	_shown = bus
	_seated = aboard
	_drive = 0.0
	_changed()


func _changed() -> void:
	_free = Crowd.reachable(cells, size)
	for cell in _free:
		_shy.erase(cell)
	var left := buses.size() - bus
	hud.message.text = "%d bus%s" % [left, "" if left == 1 else "es"]
	_crowd.queue_redraw()
	_moving = true


func undo() -> void:
	if won or _trail.is_empty():
		return
	var was: Array = _trail.pop_back()
	_good = mini(_good, _trail.size())
	cells = was[0]
	bench.assign(was[1])
	bus = was[2]
	aboard = was[3]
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
		tap(answer[_good])
		return
	while _trail.size() > _good:
		undo()
	hud.show_hint("BACK ON TRACK. HINT SHOWS THE NEXT MOVE", 4.0)


## Sends somebody off. False when they have to stay.
func tap(cell: int) -> bool:
	if won or cells[cell] < 0:
		return false
	var sign := cells[cell]
	var seat := bench.find(-1)
	if not cell in _free or (sign != buses[bus] and seat < 0):
		_no = cell
		_no_for = 0.3
		hud.play("hit", 1.3)
		hud.buzz()
		hud.show_hint("Somebody is in the way" if not cell in _free else "No seat is free", 2.0)
		return false
	if _good == _trail.size() and answer[_good] == cell:
		_good += 1
	_trail.append([cells.duplicate(), bench.duplicate(), bus, aboard])
	var path := PackedVector2Array()
	for step in Crowd.way_out(cell, Crowd.walkable(cells, size), size):
		path.append(_grid.cell_rect(Vector2i(step % size.x, step / size.x)).get_center())
	path.append(Vector2(path[-1].x, _grid.rect.position.y - 14.0))
	var walker := {"sign": sign, "at": path[0], "path": path, "bus": -1, "seat": -1}
	_walkers.append(walker)
	cells[cell] = Crowd.EMPTY
	if sign == buses[bus]:
		_board(walker)
		hud.play("tick", 1.0)
	else:
		bench[seat] = sign
		walker.seat = seat
		walker.path.append(_seat_at(seat))
		hud.play("tick", 0.8)
	hud.buzz()
	_next_bus()
	_changed()
	_look_if_stuck()
	return true


func _board(walker: Dictionary) -> void:
	walker.seat = -1
	walker.bus = bus
	walker.path.append(_door())
	aboard += 1


## A full bus leaves, and those on the bench board the next by themselves.
func _next_bus() -> void:
	while aboard == Crowd.SEATS:
		if bus == buses.size() - 1:
			won = true
			return
		bus += 1
		aboard = 0
		for seat in bench.size():
			if bench[seat] == buses[bus] and aboard < Crowd.SEATS:
				bench[seat] = -1
				var walker := {}
				for other in _walkers:
					if other.seat == seat:
						walker = other
				if walker.is_empty():
					walker = {"sign": buses[bus], "at": _seat_at(seat), "path": PackedVector2Array(), "bus": -1, "seat": -1}
					_walkers.append(walker)
				_board(walker)


func _look_if_stuck() -> void:
	if won or -1 in bench:
		return
	for cell in _free:
		if cells[cell] == buses[bus]:
			return
	stuck = true
	hud.play("bad")
	hud.buzz(40)
	hud.show_hint("The bench is full. Undo or start over", 9999.0)


func advance(delta: float) -> void:
	_time += delta
	if _dip > 0.0:
		_dip = maxf(0.0, _dip - delta)
		_moving = true
	if bench.count(-1) <= 1 and not won:
		_moving = true  # the last seat breathes
	if _no_for > 0.0:
		_no_for -= delta
		if _no_for <= 0.0:
			_no = -1
		_crowd.queue_redraw()
	if _drive > 0.0:
		_moving = true
		_drive -= delta
		if _drive <= DRIVE / 2.0 and _seated > 0:
			_seated = 0
			_shown += 1
	var waiting := false
	for i in range(_walkers.size() - 1, -1, -1):
		var walker: Dictionary = _walkers[i]
		_moving = true
		var far := WALK * delta
		while far > 0.0 and not walker.path.is_empty():
			# The last step into a bus waits until that bus is there.
			if walker.path.size() == 1 and walker.bus >= 0 and (walker.bus != _shown or _drive > 0.0):
				break
			var gap: float = walker.at.distance_to(walker.path[0])
			walker.at = walker.at.move_toward(walker.path[0], far)
			far -= gap
			if far >= 0.0:
				walker.path.remove_at(0)
		if not walker.path.is_empty():
			continue
		if walker.bus < 0:
			hud.play("tick", 0.7)
			_walkers.remove_at(i)
			continue
		_walkers.remove_at(i)
		_seated += 1
		_dip = DIP
		hud.play("tap", 0.9 + _seated * 0.25)
		if _seated == Crowd.SEATS:
			_leave()
	if _ending > 0.0:
		_ending -= delta
		_moving = true
		if _ending <= 0.0:
			hud.cleared(level, "SOLVED WITH HINTS" if hinted else "ALL ABOARD", "%d people on their way" % (buses.size() * Crowd.SEATS))


func _leave() -> void:
	var last := _shown == buses.size() - 1
	hud.play("great" if last else "good", 0.9 + (_shown % 6) * 0.08)
	hud.buzz(20)
	hud.burst(_bus_box().get_center(), Ui.ACCENT, 24 if last else 12)
	if last:
		_ending = 0.6
	_drive = DRIVE


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	if _stage.backdrop(get_viewport_rect().size):
		_seen = []
	var room := hud.area()
	var third := (minf(room.size.x, 700.0) - 28.0) / 3.0
	for i in 3:
		var button: Button = [_undo, _hint, _reset][i]
		button.size = Vector2(third, BAR)
		button.position = Vector2(room.get_center().x + (i - 1.5) * (third + 14.0) + 7.0, room.end.y - BAR)
	var crowd := Rect2(room.position.x, room.position.y + 290.0, room.size.x, room.size.y - 290.0 - BAR - 20.0)
	var side := minf(minf(crowd.size.x / size.x, crowd.size.y / size.y), 124.0)
	var rect := Rect2(crowd.get_center().x - side * size.x / 2.0, crowd.position.y, side * size.x, side * size.y)
	var now := [rect, _grid.cursor, _grid.show_cursor]
	if now != _seen:
		if not _seen.is_empty() and _seen[0] != rect:
			_walkers = _walkers.filter(func(walker: Dictionary) -> bool: return walker.bus >= 0)
		_seen = now
		_grid.rect = rect
		_moving = true
		_crowd.queue_redraw()
		_lay_out()
	if _moving:
		_moving = false
		queue_redraw()


func _bus_box() -> Rect2:
	var room := hud.area()
	return Rect2(room.get_center().x - 300.0, room.position.y, 380.0, 128.0)


func _door() -> Vector2:
	return _bus_box().position + Vector2(330.0, 90.0)


func _seat_at(seat: int) -> Vector2:
	var room := hud.area()
	return Vector2(room.get_center().x + (seat - 2) * 112.0, room.position.y + 206.0)


func _furnish() -> void:
	_stage.lit = 0.8
	add_child(_stage)
	_stage.floor_paint.set_shader_parameter("tint", Color(0.15, 0.15, 0.15))
	_waiting = Street.People.new(_stage, 36)
	_going = Street.People.new(_stage, 12)
	_stage.add_child(_bus_3d)
	_bus_3d.setup(_stage, Ui.ACCENT.darkened(0.25), Crowd.SEATS)
	_stage.add_child(_next_3d)
	_next_3d.setup(_stage, Color(0.72, 0.72, 0.72), Crowd.SEATS)
	var stone := Stage.paint(Color.WHITE, 0.5, 0.85)
	stone.set_shader_parameter("spots", 0.5)
	_tubs = _stage.copies(Street.tub(), stone, 36)
	_stools = _stage.copies(Street.stool(), stone, 5)
	_stools.multimesh.visible_instance_count = 5
	var bar := Clay.new()
	bar.box(Vector3(0, 0.5, 0), Vector3.ONE, 0.0, Color(0.55, 0.55, 0.55))
	for i in 3:
		_fence.append(_stage.put(bar.mesh(), stone))
	_kerb = _stage.put(bar.mesh(), stone)
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE
	_road = _stage.put(flat, Stage.paint(Color(0.05, 0.05, 0.05), 0.4, 0.7))
	_road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Puts what stands still where the layout of the screen wants it.
func _lay_out() -> void:
	var px := _stage.tile_px()
	var wide := get_viewport_rect().size.x / px + 2.0
	var kerb := _stage.under(Vector2(get_viewport_rect().size.x / 2.0, _bus_box().end.y + 24.0))
	_kerb.position = kerb
	_kerb.scale = Vector3(wide, 0.10, 0.16)
	var top := _stage.under(Vector2(0, _bus_box().position.y - 30.0)).z
	_road.position = Vector3(kerb.x, 0.004, (kerb.z + top) / 2.0)
	_road.scale = Vector3(wide, 1.0, kerb.z - top)
	var rect := _grid.rect.grow(6.0)
	var low := _stage.under(rect.position)
	var far := _stage.under(rect.end)
	for i in 2:
		_fence[i].position = Vector3([low.x, far.x][i], 0, (low.z + far.z) / 2.0)
		_fence[i].scale = Vector3(0.09, 0.24, far.z - low.z)
	_fence[2].position = Vector3((low.x + far.x) / 2.0, 0, far.z)
	_fence[2].scale = Vector3(far.x - low.x + 0.09, 0.24, 0.09)
	for seat in 5:
		_stools.multimesh.set_instance_transform(seat, Transform3D(Basis.from_scale(Vector3.ONE * 100.0 / px), _stage.under(_seat_at(seat) + Vector2(0, 42))))


## Bright people can walk out, dark ones cannot yet.
func _draw_crowd() -> void:
	var side := _grid.rect.size.x / size.x
	var list: Array = []
	var tubs := 0
	for cell in cells.size():
		var at := _grid.cell_rect(Vector2i(cell % size.x, cell / size.x)).get_center()
		if cells[cell] == Crowd.POST:
			_tubs.multimesh.set_instance_transform(tubs, Transform3D(Basis.from_scale(Vector3.ONE * side / _stage.tile_px()), _stage.under(at + Vector2(0, side * 0.1))))
			_tubs.multimesh.set_instance_color(tubs, Color.WHITE)
			tubs += 1
		elif cells[cell] == Crowd.EMPTY:
			Shapes.disc(_crowd, at, 4.0, Ui.DIM)
		else:
			if cell == _no:
				at.x += sin(_no_for * 60.0) * 6.0
			list.append([at, -1 if _shy.has(cell) else cells[cell], Color.WHITE if cell in _free else Color(0.44, 0.44, 0.44), cell * 7 + level])
	_tubs.multimesh.visible_instance_count = tubs
	_waiting.show(list, side * 0.98)
	_signs(_crowd, list, side)


## The signs on their plates, sign by sign, which takes few draw calls.
func _signs(canvas: CanvasItem, list: Array, side: float) -> void:
	for one in list:
		if one[1] < 0:
			canvas.draw_string(_font, one[0] + Vector2(-side * 0.3, side * 0.35), "?", HORIZONTAL_ALIGNMENT_CENTER, side * 0.6, int(side * 0.38), Color.BLACK)
	for sign in Signs.COUNT:
		for one in list:
			if one[1] == sign:
				Signs.draw(canvas, sign, one[0] + Vector2(0, side * 0.205), side * 0.145, Color.BLACK)


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	var steps: Array = []
	for i in range(_good, mini(_good + 2, answer.size())):
		steps.append(_grid.cell_rect(Vector2i(answer[i] % size.x, answer[i] / size.x)).get_center())
	return steps


func _draw() -> void:
	var room := hud.area()
	var box := _bus_box()
	var slide := 0.0
	if _drive > DRIVE / 2.0:
		# It leans back a little before it goes.
		var part := 1.0 - (_drive - DRIVE / 2.0) / (DRIVE / 2.0)
		slide = 22.0 * sin(part / 0.35 * PI) if part < 0.35 else -pow((part - 0.35) / 0.65, 2.0) * 720.0
	elif _drive > 0.0:
		slide = pow(_drive / (DRIVE / 2.0), 2.0) * 720.0
	_bus_3d.visible = _shown < buses.size() and not (_ending > 0.0 and _drive <= 0.0)
	if _bus_3d.visible:
		var side := Rect2(box.position + Vector2(slide, 7.0 * sin(PI * _dip / DIP)), box.size)
		_bus_3d.park(side, _seated)
		Signs.draw(self, buses[_shown], side.position + Vector2(68, 60), 33.0, Color.WHITE)
	# The next bus, small.
	var corner := Vector2(room.get_center().x + 130.0, room.position.y)
	draw_string(_font, corner + Vector2(0, 26), "Next", HORIZONTAL_ALIGNMENT_CENTER, 170, 28, Color(0.8, 0.8, 0.8))
	_next_3d.visible = _shown + 1 < buses.size()
	if _next_3d.visible:
		var small := Rect2(corner + Vector2(-5, 72), Vector2(180, 56))
		_next_3d.park(small, 0)
		Shapes.disc(self, small.position + Vector2(34, 20), 27.0, Color.BLACK)
		Signs.draw(self, buses[_shown + 1], small.position + Vector2(34, 20), 19.0, Color.WHITE)
	var coming := {}
	for walker in _walkers:
		if walker.seat >= 0:
			coming[walker.seat] = true
	var sitting: Array = []
	var few := bench.count(-1) == 1
	for seat in bench.size():
		var at := _seat_at(seat)
		_stools.multimesh.set_instance_color(seat, Ui.ACCENT if stuck else Color.WHITE)
		if bench[seat] >= 0 and not coming.has(seat):
			sitting.append([at, bench[seat], Color.WHITE, seat])
		elif bench[seat] < 0:
			if few:
				Shapes.ring(self, at + Vector2(0, 10), 28.0 + 5.0 * sin(_time * 5.0), 0.2, Color.WHITE)
			else:
				Shapes.ring(self, at + Vector2(0, 10), 26.0, 0.1, Ui.DIM)
	for walker in _walkers:
		# Small hops, so they walk and do not slide.
		var hop := 6.0 * absf(sin((walker.at.x + walker.at.y) / 26.0)) if not walker.path.is_empty() else 0.0
		sitting.append([walker.at - Vector2(0, hop), walker.sign, Ui.ACCENT if walker.bus >= 0 else Color.WHITE, walker.get("seat", 0)])
	_going.show(sitting, 96.0)
	_signs(self, sitting, 96.0)
	_grid.draw_cursor(self)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_Z, KEY_BACKSPACE]:
			undo()
		elif event.keycode == KEY_H:
			hint()
		elif event.keycode == KEY_R:
			restart()


func _make_button(text: String, action: Callable) -> Button:
	var node := Ui.button(text, Ui.Kind.OUTLINE)
	node.focus_mode = Control.FOCUS_NONE
	node.custom_minimum_size = Vector2.ZERO
	node.pressed.connect(action)
	add_child(node)
	return node
