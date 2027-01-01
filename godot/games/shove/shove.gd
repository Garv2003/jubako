extends Node2D
## Shove: push every box onto a mark. You can push but never pull. A box stuck in
## a corner turns grey, and undo takes back one push at a time.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const Worker := preload("res://shared/stage/worker.gd")
const GridInput := preload("res://shared/grid_input.gd")
const Save := preload("res://shared/save.gd")

const HINT := "SWIPE TO PUSH THE BOX ONTO THE MARK"
const HINT_TAP := "TAP A FREE SPOT TO WALK THERE"
const BAR := 96.0
const SPEED := 13.0  # tiles a second
const WAYS := {"U": Vector2i.UP, "D": Vector2i.DOWN, "L": Vector2i.LEFT, "R": Vector2i.RIGHT}

var level := 1
var par := 0
## Fewest pushes as [box place, way]. The bot uses it.
var answer: Array = []
var size := Vector2i.ONE
var walls := {}
var marks: Array[Vector2i] = []
var boxes: Array[Vector2i] = []
var at := Vector2i.ZERO
var won := false

var hud := Hud.new()

var _levels: Array = JSON.parse_string(FileAccess.get_file_as_string("res://games/shove/levels.json"))
## Undo list, one entry per push: [box, player before, way].
var _trail: Array = []
var _shown := Vector2.ZERO
var _path: Array[Vector2i] = []  # tiles the player still has to be drawn walking
var _boxes_shown: Array[Vector2] = []
var _facing := Vector2i.DOWN
var _bump := 0.0
var _ending := -1.0
var _landed := -1  # the box that just came to rest
var _land := 0.0
var _push := 0.0  # above 0 while leaning into a box
var _walked := 0.0
var _held := 0.0  # seconds undo has been held
var _moving := true
var _input := GridInput.new()
var _stage := Stage.new()
var _worker := Worker.new()
var _crates: Array[Node3D] = []
var _rings: Array[Node3D] = []
var _crate: ArrayMesh
var _sign: ArrayMesh
var _ring: ArrayMesh
var _light: ShaderMaterial
var _undo := _make_button("Undo", undo)
var _reset := _make_button("Start over", restart)


func _ready() -> void:
	hud.setup(self, "shove", "SHOVE", HINT)
	hud.next.connect(func() -> void: deal(level + 1))
	_input.arrows_swipe = true
	_input.swiped.connect(move)
	_input.tapped.connect(tap)
	_input.finder = _stage.tile_at
	add_child(_input)
	add_child(_stage)
	_stage.add_child(_worker)
	_worker.setup(_stage, Ui.ACCENT)
	_model()
	deal(Save.best("shove") + 1)
	refresh()


func restart() -> void:
	deal(level)


## The shipped rooms in order. After the last one the harder half comes back
## turned round, three ways in turn.
func deal(number: int) -> void:
	level = number
	var index := level - 1
	var turn := 0
	if index >= _levels.size():
		var half := _levels.size() / 2
		turn = (index - _levels.size()) / half % 3 + 1
		index = half + (index - _levels.size()) % half
	var rows: PackedStringArray = _levels[index][0].split("/")
	size = Vector2i(rows[0].length(), rows.size())
	walls.clear()
	marks.clear()
	boxes.clear()
	for y in size.y:
		for x in size.x:
			var tile := _turned(Vector2i(x, y), turn)
			var letter := rows[y][x]
			if letter == "#":
				walls[tile] = true
			if letter in "o*+":
				marks.append(tile)
			if letter in "$*":
				boxes.append(tile)
			if letter in "@+":
				at = tile
	answer.clear()
	var text: String = _levels[index][1]
	for i in range(0, text.length(), 3):
		var way: Vector2i = WAYS[text[i + 2]]
		if turn & 1:
			way.x = -way.x
		if turn & 2:
			way.y = -way.y
		answer.append([_turned(Vector2i(int(text[i]), int(text[i + 1])), turn), way])
	par = answer.size()
	won = false
	_ending = -1.0
	_bump = 0.0
	_trail.clear()
	_facing = Vector2i.DOWN
	_settle()
	_furnish()
	_input.cells = size
	hud.title.text = "LEVEL %d     GOAL: %d PUSH%s" % [level, par, "" if par == 1 else "ES"]
	hud.show_hint(HINT if level <= 2 else HINT_TAP if level <= 4 else "", 9999.0)
	_count()


func _turned(tile: Vector2i, turn: int) -> Vector2i:
	return Vector2i(size.x - 1 - tile.x if turn & 1 else tile.x, size.y - 1 - tile.y if turn & 2 else tile.y)


## Puts the picture where the pieces really are.
func _settle() -> void:
	_path.clear()
	_shown = at
	_boxes_shown.clear()
	for box in boxes:
		_boxes_shown.append(Vector2(box))
	_moving = true


func pushes() -> int:
	return _trail.size()


## One step, pushing a box that has a free tile behind it.
func move(way: Vector2i) -> void:
	if won:
		return
	_facing = way
	_moving = true
	var to := at + way
	var box := boxes.find(to)
	if walls.has(to) or (box >= 0 and (walls.has(to + way) or to + way in boxes)):
		_bump = 0.12
		hud.play("hit", 1.8)
		return
	if box >= 0:
		_trail.append([box, at, way])
		boxes[box] = to + way
		hud.play("good" if to + way in marks else "tap", 1.0 + 0.1 * _done())
		hud.buzz()
	else:
		hud.play("tick", 0.8)
	at = to
	_path.append(at)
	if box >= 0:
		_count()
		if _done() == marks.size():
			won = true
			_ending = 0.9
		elif stuck(box):
			hud.show_hint("THAT BOX IS STUCK, SO TAP UNDO", 6.0)


## A tap walks to a free tile, or pushes the box right beside you.
func tap(tile: Vector2i) -> void:
	if won or walls.has(tile) or tile == at:
		return
	if tile in boxes:
		if (tile - at).length_squared() == 1:
			move(tile - at)
		else:
			hud.play("hit", 1.8)
		return
	var route := route_to(tile)
	if route.is_empty():
		hud.play("hit", 1.8)
		return
	_facing = route[-1] - (route[-2] if route.size() > 1 else at)
	at = tile
	_path.append_array(route)
	_moving = true
	hud.play("tick")


## Shortest walk to a tile without pushing, or nothing.
func route_to(goal: Vector2i) -> Array[Vector2i]:
	var came := {goal: goal}
	var queue: Array[Vector2i] = [goal]
	var i := 0
	while i < queue.size() and not came.has(at):
		for way in WAYS.values():
			var next: Vector2i = queue[i] + way
			if not came.has(next) and not walls.has(next) and next not in boxes and Rect2i(Vector2i.ZERO, size).has_point(next):
				came[next] = queue[i]
				queue.append(next)
		i += 1
	var route: Array[Vector2i] = []
	if came.has(at):
		var tile := at
		while tile != goal:
			tile = came[tile]
			route.append(tile)
	return route


## True for a box off its mark that can never move to one.
func stuck(box: int) -> bool:
	var tile := boxes[box]
	var across := walls.has(tile + Vector2i.LEFT) or walls.has(tile + Vector2i.RIGHT)
	var along := walls.has(tile + Vector2i.UP) or walls.has(tile + Vector2i.DOWN)
	if tile in marks:
		return false
	if across and along:
		return true
	# Four walls and boxes in a square never move again.
	for x in 2:
		for y in 2:
			var full := true
			for i in 4:
				var near := tile + Vector2i(i % 2 - x, i / 2 - y)
				full = full and (walls.has(near) or near in boxes)
			if full:
				return true
	return false


## Goes back to just before the last push.
func undo() -> void:
	if won or _trail.is_empty():
		return
	var last: Array = _trail.pop_back()
	boxes[last[0]] -= last[2]
	at = last[1]
	_facing = last[2]
	_settle()
	hud.play("tick", 0.7)
	hud.show_hint("", 0.0)
	_count()


func _done() -> int:
	var total := 0
	for box in boxes:
		total += int(box in marks)
	return total


func _count() -> void:
	hud.message.text = "%d push%s" % [pushes(), "" if pushes() == 1 else "es"]


func advance(delta: float) -> void:
	if not _path.is_empty():
		_moving = true
		var step := delta * SPEED * maxf(1.0, _path.size() * 0.7)
		_shown = _shown.move_toward(_path[0], step)
		if _shown == Vector2(_path[0]):
			_path.remove_at(0)
	for box in boxes.size():
		var gap := Vector2(boxes[box]) - _boxes_shown[box]
		# A box waits until the player reaches it.
		if gap != Vector2.ZERO and _path.size() <= 1:
			_boxes_shown[box] = _boxes_shown[box].move_toward(boxes[box], delta * SPEED * maxf(1.0, gap.length()))
			_push = 0.12
			if _boxes_shown[box] == Vector2(boxes[box]):
				_landed = box
				_land = 0.14
			_moving = true
	if not _path.is_empty():
		_walked += delta
	for left: StringName in [&"_land", &"_push"]:
		if get(left) > 0.0:
			set(left, maxf(0.0, get(left) - delta))
			_moving = true
	if _bump > 0.0:
		_bump = maxf(0.0, _bump - delta)
		_moving = true
	if _ending > 0.0:
		var before := _ending
		_ending -= delta
		_moving = true
		if before > 0.75 and _ending <= 0.75:
			hud.play("great")
			hud.buzz(30)
			for mark in marks:
				hud.burst(_centre(mark), Ui.ACCENT, 12)
		if _ending <= 0.0:
			var headline := "PERFECT" if pushes() <= par else "GREAT" if pushes() <= par * 1.3 + 1 else "SOLVED"
			hud.cleared(level, headline, "%d PUSH%s     GOAL %d" % [pushes(), "" if pushes() == 1 else "ES", par])


func _process(delta: float) -> void:
	# Holding undo runs the whole thing backwards.
	_held = _held + delta if _undo.button_pressed else 0.0
	if _held > 0.45:
		_held -= 0.09
		undo()
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var room := hud.area()
	var half := (minf(room.size.x, 700.0) - 16.0) / 2.0
	_undo.position = Vector2(room.get_center().x - half - 8.0, room.end.y - BAR)
	_reset.position = Vector2(room.get_center().x + 8.0, room.end.y - BAR)
	_undo.size = Vector2(half, BAR)
	_reset.size = _undo.size
	room.size.y -= BAR + 16.0
	_stage.fit(room, get_viewport_rect().size)
	if _moving:
		_moving = false
		_show()


func _centre(tile: Vector2) -> Vector2:
	return _stage.project(_stage.spot(tile))


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	if answer.is_empty():
		return []
	# Swipes that walk round to the far side of the first box, then the push.
	var push: Vector2i = answer[0][1]
	var behind: Vector2i = answer[0][0] - push
	var steps: Array = []
	var from := at
	for to: Vector2i in [Vector2i(behind.x, at.y), behind]:
		if to != from and not walls.has(to) and not to in boxes:
			steps.append(PackedVector2Array([_centre(Vector2(from)), _centre(Vector2(to))]))
			from = to
	steps.append(PackedVector2Array([_centre(Vector2(behind)), _centre(Vector2(behind + push))]))
	return steps


func _show() -> void:
	for i in boxes.size():
		var node := _crates[i]
		var home := boxes[i] in marks and _boxes_shown[i].distance_to(boxes[i]) < 0.3
		var is_stuck := stuck(i)
		node.position = _stage.spot(_boxes_shown[i])
		node.scale = Vector3.ONE
		if won and _ending > 0.0 and _ending < 0.75:
			node.scale *= 1.0 + 0.1 * sin((0.75 - _ending) / 0.75 * PI)
		elif i == _landed and _land > 0.0:
			# It gives a little as it stops, and keeps its size.
			var give := 0.13 * sin(PI * _land / 0.14)
			node.scale = Vector3(1.0 - give, 1.0 + give, 1.0) if _facing.x != 0 else Vector3(1.0, 1.0 + give, 1.0 - give)
		var wood: ShaderMaterial = node.get_child(0).material_override
		wood.set_shader_parameter("tint", Color(0.30, 0.30, 0.30) if is_stuck else Color(0.66, 0.66, 0.66))
		var sign: ShaderMaterial = node.get_child(1).material_override
		sign.set_shader_parameter("tint", Ui.ACCENT.darkened(0.8) if home else Color(0.10, 0.10, 0.10))
		sign.set_shader_parameter("glow", Ui.ACCENT.darkened(0.08) if home else Color.BLACK)
	var nudge := Vector2(_facing) * 0.12 * sin(PI * _bump / 0.12)
	_worker.position = _stage.spot(_shown + nudge)
	var push := maxf(sin(PI * _bump / 0.12), _push / 0.12)
	_worker.pose(Vector2(_facing), push, 0.0 if _path.is_empty() else sin(_walked * 22.0))


## The pieces of an unfinished game.
func resumed() -> void:
	_furnish()
	_moving = true


## Crates and marks for a new level.
func _furnish() -> void:
	for node: Node3D in _crates + _rings:
		node.queue_free()
	_crates.clear()
	_rings.clear()
	_stage.build(size, walls)
	for box in boxes:
		var node := Node3D.new()
		_stage.add_child(node)
		_stage.put(_crate, Stage.paint(Color.WHITE, 0.16, 0.5, true), node)
		_stage.put(_sign, Stage.paint(Color.WHITE, 0.10, 0.4, true), node)
		_stage.contact(node, 1.3)
		_crates.append(node)
	for mark in marks:
		var node := Node3D.new()
		_stage.add_child(node)
		node.position = _stage.spot(mark)
		_stage.put(_ring, _light, node).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.halo(node, 1.5, Ui.ACCENT)
		_rings.append(node)


func _model() -> void:
	var white := Color.WHITE
	var wood := Clay.new()
	wood.box(Vector3(0, 0.40, 0), Vector3(0.74, 0.72, 0.74), 0.04, Color(0.72, 0.72, 0.72))
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			wood.box(Vector3(0.345 * a, 0.40, 0.345 * b), Vector3(0.15, 0.80, 0.15), 0.035, white)
			wood.box(Vector3(0, 0.40 + 0.325 * a, 0.35 * b), Vector3(0.78, 0.15, 0.14), 0.035, white)
			wood.box(Vector3(0.35 * b, 0.40 + 0.325 * a, 0), Vector3(0.14, 0.15, 0.78), 0.035, white)
	for turn in 4:
		var side := Basis(Vector3.UP, turn * PI / 2.0)
		# A plank across each side, and nails at the corners.
		wood.add(Clay.rounded(Vector3(0.72, 0.11, 0.03), 0.01), Transform3D(side * Basis(Vector3.BACK, 0.72), side * Vector3(0, 0.40, 0.378)), Color(0.86, 0.86, 0.86))
		for x: float in [-0.345, 0.345]:
			for y: float in [0.10, 0.70]:
				wood.ball(side * Vector3(x, y, 0.42), Vector3.ONE * 0.022, Color(0.25, 0.25, 0.25))
	_crate = wood.mesh()
	# The sign lies on top of the crate.
	var top := Clay.new()
	top.box(Vector3(0, 0.77, 0), Vector3(0.44, 0.06, 0.44), 0.025, white)
	_sign = top.mesh()
	var ring := Clay.new()
	for a: float in [-1.0, 1.0]:
		ring.box(Vector3(0.24 * a, 0.02, 0), Vector3(0.08, 0.05, 0.56), 0.02, white)
		ring.box(Vector3(0, 0.02, 0.24 * a), Vector3(0.56, 0.05, 0.08), 0.02, white)
	_ring = ring.mesh()
	_light = Stage.paint(Ui.ACCENT.darkened(0.8), 0.0, 0.9)
	_light.set_shader_parameter("glow", Ui.ACCENT.darkened(0.08))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_Z, KEY_BACKSPACE]:
			undo()
		elif event.keycode == KEY_R:
			restart()


func _make_button(text: String, action: Callable) -> Button:
	var node := Ui.button(text, Ui.Kind.OUTLINE)
	node.focus_mode = Control.FOCUS_NONE
	node.custom_minimum_size = Vector2.ZERO
	node.pressed.connect(action)
	add_child(node)
	return node
