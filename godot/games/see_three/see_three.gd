extends Node3D
## See Three: build a small city. No row or column has two towers of the same
## height, and a number at the edge says how many towers can be seen from
## there, because tall ones hide short ones. Whoever is not sure can go down to
## the street and look.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/see_three/logic.gd")

const RULES := ["A number tells how many towers you see", "Tall towers hide the short ones", "Never two alike in a row or column"]
const HIGH := 68.0  # degrees down in the plan
const LOW := 2.5  # and in the street, so low that nothing peeps over a taller tower
const TOWER := 0.74  # width, where a plot is 1
const WALK := 0.45  # seconds from one view to the next
const RISE := 0.22
const PAD := 104.0
const FREE := 3  # looking costs no star in the first levels

static var _list: PackedStringArray
static var _meshes := {}  # [height, floor] -> mesh

var level := 1
var side := 4
var answer := PackedInt32Array()
var clues := PackedInt32Array()
var stands := PackedInt32Array()  # towers that were there before
var towers := PackedInt32Array()
var notes := PackedInt32Array()  # a bit for each height that may go there
var picked := -1
var looking := false
var corner := 0  # the side looked from: 0 front, 1 right, 2 back, 3 left
var noting := false
var won := false
var hinted := 0
var looks := 0

var hud := Hud.new()

var _trail: Array = []  # [towers, notes]
var _shown := {}
var _camera := Camera3D.new()
var _over := Node2D.new()
var _kit := Kit.new()
var _ground := MeshInstance3D.new()
var _plots: Array[MeshInstance3D] = []
var _blocks: Array[MeshInstance3D] = []
var _rise := PackedFloat32Array()
var _white := Ui.lit(Color(0.50, 0.50, 0.50))
var _grey := Ui.lit(Color(0.17, 0.17, 0.17))
var _glow := Ui.lit(Color.WHITE)
var _dark := Ui.paint(Color(0.05, 0.05, 0.06))
var _awake := Ui.paint(Color(0.92, 0.86, 0.72))  # a window where somebody is up
var _lamp := Ui.paint(Color.WHITE)
var _yaw := 0.0  # quarter turns, as seen
var _pitch := HIGH
var _finger := -1
var _from := Vector2.ZERO
var _party := -1.0
var _show_cursor := false
var _keys: Array[Rect2] = []
var _space := Rect2()
var _seen_area := Rect2()
var _pixels := 100.0  # for one plot
var _moving := true


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/see_three/cities.txt").replace("\r", "").split("\n", false)
	return _list


## [heights, numbers round it, towers that stand already] of a level.
static func city(number: int) -> Array:
	var found := Kit.pick(number, list().size())
	var bits := list()[found[0]].split(" ")
	var wide := int(sqrt(bits[0].length()))
	var how: int = found[1]
	var tall := PackedInt32Array()
	var stand := PackedInt32Array()
	for i in wide * wide:
		var at := Kit.turned(Vector2i(i % wide, i / wide), wide, how)
		tall.append(int(bits[0][at.y * wide + at.x]))
		stand.append(int(bits[2][at.y * wide + at.x]))
	# A number moves with the lane it looks along.
	var edge := PackedInt32Array()
	for i in wide * 4:
		var squares := Logic.lane(wide, i)
		var ends := []
		for square: int in [squares[0], squares[1]]:
			var at := Kit.turned(Vector2i(square % wide, square / wide), wide, how)
			ends.append(at.y * wide + at.x)
		for k in wide * 4:
			var other := Logic.lane(wide, k)
			if other[0] == ends[0] and other[1] == ends[1]:
				edge.append(int(bits[1][k]))
	return [tall, edge, stand]


func _ready() -> void:
	Ui.light_scene(self)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.near = 0.1
	_camera.far = 60.0
	add_child(_camera)
	_glow.albedo_color = Ui.ACCENT
	_lamp.albedo_color = Ui.ACCENT
	_ground.mesh = BoxMesh.new()
	_ground.material_override = Ui.lit(Color(0.2, 0.2, 0.2))
	add_child(_ground)
	var plot := BoxMesh.new()
	plot.size = Vector3(0.9, 0.04, 0.9)
	var paint := Ui.lit(Color(0.34, 0.34, 0.34))
	for i in 36:
		var tile := MeshInstance3D.new()
		tile.mesh = plot
		tile.material_override = paint
		add_child(tile)
		_plots.append(tile)
		var block := MeshInstance3D.new()
		add_child(block)
		_blocks.append(block)
	Shapes.prepare(_over)
	_over.draw.connect(_draw_over)
	add_child(_over)
	hud.setup(self, "see_three", "SEE THREE", RULES[0])
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Look", look, KEY_L], ["Hint", hint, KEY_H], ["Clear", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("see_three") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var made := city(level)
	answer = made[0]
	clues = made[1]
	stands = made[2]
	towers = stands.duplicate()
	side = int(sqrt(answer.size()))
	Logic.prepare(side)
	notes.resize(answer.size())
	notes.fill(0)
	_rise.resize(answer.size())
	_rise.fill(1.0)
	picked = towers.find(0)
	looking = false
	corner = 0
	noting = false
	won = false
	hinted = 0
	looks = 0
	_trail.clear()
	_shown = {}
	_finger = -1
	_party = -1.0
	_yaw = 0.0
	_pitch = HIGH
	_seen_area = Rect2()
	_kit.reset()
	_kit.label(1, "Look")
	_ground.mesh.size = Vector3(side + 0.1, 0.1, side + 0.1)
	_ground.position.y = -0.09
	for i in 36:
		_plots[i].visible = i < side * side
		_blocks[i].visible = false
		if i < side * side:
			_plots[i].position = _place(i)
			_blocks[i].position = _place(i)
	hud.title.text = "CITY %d" % level
	_tell()
	_changed()


func _tell() -> void:
	hud.show_hint(RULES[level - 1] if level <= RULES.size() else "", 9999.0)


# --- What can be seen ---

## -1 when the number cannot be right any more, 1 when it is, 0 while it is open.
func state_of(number: int) -> int:
	if clues[number] == 0:
		return 1
	var row := Array(Logic.lane(side, number)).map(func(square: int) -> int: return towers[square])
	if 0 in row:
		return 0
	return 1 if Logic.seen(row) == clues[number] else -1


func alike(square: int) -> bool:
	for other in towers.size():
		if other != square and towers[other] == towers[square] and towers[square] > 0 and (other % side == square % side or other / side == square / side):
			return true
	return false


func _floor() -> float:
	return 0.32 if side <= 4 else 0.26 if side == 5 else 0.23


func _place(square: int) -> Vector3:
	return Vector3(square % side - (side - 1) / 2.0, 0.0, square / side - (side - 1) / 2.0)


func _changed() -> void:
	_moving = true
	var full := not towers.has(0)
	hud.message.text = "%d of %d towers" % [towers.size() - towers.count(0), towers.size()]
	_paint()
	if won or not full:
		return
	for number in side * 4:
		if state_of(number) < 0:
			hud.show_hint("Count again at the marked numbers", 6.0)
			return
	for square in towers.size():
		if alike(square):
			return
	won = true
	looking = false
	_finger = -1
	_party = 0.0
	_shown = {}
	hud.show_hint("", 0.0)
	hud.message.text = "Lights on"
	_kit.celebrate(rating())


## The pieces of an unfinished game.
func resumed() -> void:
	_moving = true
	_paint()


## Gives every tower its mesh and its paint. In the street the towers that can
## be seen from this side shine.
func _paint() -> void:
	var shining := {}
	if looking:
		for number in clues.size():
			if number / side == [2, 1, 0, 3][corner]:
				var top := 0
				for square in Logic.lane(side, number):
					if towers[square] > top:
						top = towers[square]
						shining[square] = true
	for i in towers.size():
		var block := _blocks[i]
		block.visible = towers[i] > 0
		if towers[i] > 0:
			block.mesh = tower_mesh(towers[i], _floor())
			block.set_surface_override_material(0, _glow if shining.has(i) else _grey if stands[i] else _white)
			block.set_surface_override_material(1, _lamp if won else _dark)
			block.set_surface_override_material(2, _lamp if won else _awake)


## A house in town, made once for each height: three windows on every floor and
## side, a few of them lit, a ledge over each floor, and a wall round the roof
## with a hatch and a chimney in the corners.
static func tower_mesh(tall: int, storey: float) -> ArrayMesh:
	var key := [tall, storey]
	if _meshes.has(key):
		return _meshes[key]
	var mesh := ArrayMesh.new()
	var half := TOWER / 2.0
	var high := tall * storey
	var parts: Array[SurfaceTool] = []
	for i in 3:
		parts.append(SurfaceTool.new())
		parts[i].begin(Mesh.PRIMITIVE_TRIANGLES)
	var walls := parts[0]
	var inner := half - 0.055
	var deep := 0.06  # the roof lies this much below its edge
	for turn in 4:
		var out := Vector3.BACK.rotated(Vector3.UP, turn * PI / 2.0)
		var on := Vector3.RIGHT.rotated(Vector3.UP, turn * PI / 2.0)
		_quad(walls, out * half - on * half, on * TOWER, Vector3.UP * high, out)
		for y in tall:
			for x in 3:
				var lit := (turn * 7 + y * 5 + x * 3 + tall * 2) % 5 == 0
				_quad(parts[2 if lit else 1], out * (half + 0.004) + on * ((x - 1) * 0.225 - 0.062) + Vector3.UP * (y + 0.26) * storey, on * 0.124, Vector3.UP * storey * 0.46, out)
			var ledge := half + 0.022
			var up := Vector3.UP * ((y + 1) * storey - 0.03)
			_quad(walls, out * ledge - on * ledge + up, on * ledge * 2.0, Vector3.UP * 0.03, out)
			_quad(walls, out * ledge - on * ledge + up + Vector3.UP * 0.03, on * ledge * 2.0, -out * 0.03, Vector3.UP)
		# The wall round the roof: its top, and its side to the inside.
		_quad(walls, out * half - on * half + Vector3.UP * high, on * TOWER, -out * 0.055, Vector3.UP)
		_quad(walls, out * inner + on * inner + Vector3.UP * (high - deep), -on * inner * 2.0, Vector3.UP * deep, -out)
	_quad(walls, Vector3(-inner, high - deep, inner), Vector3.RIGHT * inner * 2.0, Vector3.FORWARD * inner * 2.0, Vector3.UP)
	for thing: Array in [[Vector3(0.235, 0, -0.235), 0.085, 0.10], [Vector3(-0.245, 0, -0.245), 0.055, 0.16]]:
		for turn in 4:
			var out := Vector3.BACK.rotated(Vector3.UP, turn * PI / 2.0)
			var on := Vector3.RIGHT.rotated(Vector3.UP, turn * PI / 2.0)
			_quad(walls, thing[0] + out * thing[1] - on * thing[1] + Vector3.UP * (high - deep), on * thing[1] * 2.0, Vector3.UP * thing[2], out)
		_quad(walls, thing[0] + Vector3(-thing[1], high - deep + thing[2], thing[1]), Vector3.RIGHT * thing[1] * 2.0, Vector3.FORWARD * thing[1] * 2.0, Vector3.UP)
	for part in parts:
		part.commit(mesh)
	_meshes[key] = mesh
	return mesh


static func _quad(to: SurfaceTool, at: Vector3, on: Vector3, up: Vector3, out: Vector3) -> void:
	for corner_of: Vector3 in [at, at + up, at + on, at + on, at + up, at + up + on]:
		to.set_normal(out)
		to.add_vertex(corner_of)


# --- Moves ---

func pick(square: int) -> void:
	if won or looking or square < 0:
		return
	picked = square
	hud.play("tick", 1.1)
	_moving = true


## Puts a tower on the picked plot, or takes the same one away again.
func build(tall: int) -> void:
	if won or looking or picked < 0 or stands[picked]:
		if picked >= 0 and stands[picked]:
			hud.play("bad", 1.2)
		return
	_trail.append([towers.duplicate(), notes.duplicate()])
	_shown = {}
	if noting and tall > 0:
		towers[picked] = 0
		notes[picked] ^= 1 << tall
		hud.play("tick", 1.4)
		_changed()
		return
	_raise(picked, 0 if towers[picked] == tall else tall)


func _raise(square: int, tall: int) -> void:
	towers[square] = tall
	notes[square] = 0
	_rise[square] = 0.0
	hud.play("tap" if tall else "tick", 1.25 - tall * 0.08)
	hud.buzz()
	_changed()
	if tall and not won:
		if alike(square):
			hud.play("hit", 0.9)
			hud.show_hint("Two alike in one line", 3.0)
			return
		for number in clues.size():
			if clues[number] and square in Logic.lane(side, number) and state_of(number) == 1:
				hud.play("good", 0.9 + tall * 0.05)
				return


func undo() -> void:
	if won or looking or _trail.is_empty():
		return
	var kept: Array = _trail.pop_back()
	towers = kept[0]
	notes = kept[1]
	_shown = {}
	hud.play("tick", 0.7)
	_tell()
	_changed()


func clear() -> void:
	if won or looking or towers == stands:
		return
	_trail.append([towers.duplicate(), notes.duplicate()])
	towers = stands.duplicate()
	notes.fill(0)
	_shown = {}
	hud.play("whoosh", 0.7)
	_tell()
	_changed()


## Down to the street, and up again.
func look() -> void:
	if won:
		return
	looking = not looking
	corner = 0
	if looking:
		looks += 1
		hud.show_hint("Swipe to walk round. You see the bright ones", 9999.0)
	else:
		_tell()
	_kit.label(1, "Back" if looking else "Look")
	hud.play("whoosh", 1.1)
	_shown = {}
	_changed()


## Walks round a corner.
func walk(by: int) -> void:
	if not looking:
		return
	corner = posmod(corner + by, 4)
	# The short way round.
	while _yaw - corner > 2.0:
		_yaw -= 4.0
	while _yaw - corner < -2.0:
		_yaw += 4.0
	hud.play("whoosh", 1.2)
	_changed()


## The first press shows the next certain tower, the second builds it.
func hint() -> void:
	if won:
		return
	if looking:
		look()
	if not _shown.is_empty():
		var step := _shown
		_trail.append([towers.duplicate(), notes.duplicate()])
		_shown = {}
		_raise(step.square, step.tall)
		if not won:
			_tell()
		return
	hinted += 1
	for square in towers.size():
		if towers[square] and towers[square] != answer[square]:
			_shown = {"square": square, "tall": 0, "lane": -1, "text": "This tower cannot stay"}
			break
	if _shown.is_empty():
		_shown = Logic.next(side, clues, towers)
		_shown.text = "Only a %d fits here%s" % [_shown.tall, "" if _shown.lane < 0 else ": see the marked number"]
	picked = _shown.square
	hud.play("tick", 1.3)
	hud.show_hint(_shown.text, 9999.0)
	_moving = true


func rating() -> int:
	var spent := hinted + (0 if level <= FREE else looks)
	return 3 if spent == 0 else 2 if spent <= 2 else 1


func _finish() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "Worked out without looking" if _kit.stars == 3 and level > FREE else "Every number is right" if _kit.stars == 3 else "Three stars: no hints, and no look from the street")


func advance(delta: float) -> void:
	for i in _rise.size():
		if _rise[i] < 1.0:
			_rise[i] = minf(1.0, _rise[i] + delta / RISE)
			_moving = true
	var pitch := LOW if looking else HIGH
	var yaw := float(corner) if looking else roundf(_yaw / 4.0) * 4.0
	if _pitch != pitch or _yaw != yaw:
		_pitch = move_toward(_pitch, pitch, delta / WALK * (HIGH - LOW))
		_yaw = move_toward(_yaw, yaw, delta / WALK * maxf(1.0, absf(_yaw - yaw)))
		_moving = true
	if _party >= 0.0 and _party < 1.6:
		_party += delta
		_moving = true
	_kit.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var area := hud.area()
	if area != _seen_area:
		_seen_area = area
		_moving = true
		_space = _kit.place(area)
		var count := side + (1 if side > 4 else 0)
		var wide := minf(_space.size.x, 700.0)
		var each := minf((wide - 8.0 * (count - 1)) / count, 150.0)
		_keys.clear()
		for i in count:
			_keys.append(Rect2(_space.get_center().x + (i - count / 2.0) * (each + 8.0) + 4.0, _space.end.y - PAD, each, PAD))
		_space = _space.grow_side(SIDE_BOTTOM, -PAD - 16.0)
	if not _moving:
		return
	_moving = false
	_over.queue_redraw()
	for i in towers.size():
		if _blocks[i].visible:
			var tall := maxf(0.05, _rise[i])
			if _party >= 0.0:
				tall = 1.0 + sin(clampf((_party - (i % side + i / side) * 0.07) / 0.4, 0.0, 1.0) * PI) * 0.35
			if _blocks[i].scale.y != tall:
				_blocks[i].scale = Vector3(1, tall, 1)
	# The plan has to fit with the numbers round it.
	var view := get_viewport().get_visible_rect().size
	_pixels = minf(_space.size.x / (side + 1.9), _space.size.y / (side + 2.3))
	_camera.size = view.x / _pixels
	var turn := Basis(Vector3.UP, _yaw * PI / 2.0) * Basis(Vector3.RIGHT, -deg_to_rad(_pitch))
	var up := (_space.get_center().y - view.y / 2.0) / _pixels + (side * _floor() * 0.3 if _pitch < HIGH else 0.0)
	_camera.transform = Transform3D(turn, turn * Vector3(0, up, 20.0))


## To the screen, without waiting for the camera to be drawn.
func to_screen(at: Vector3) -> Vector2:
	var seen := _camera.transform.affine_inverse() * at
	return get_viewport().get_visible_rect().size / 2.0 + Vector2(seen.x, -seen.y) * _pixels


## The plot under a finger. A tower in front counts before what it hides.
func square_at(point: Vector2) -> int:
	for y in range(side - 1, -1, -1):
		for x in side:
			var square := y * side + x
			var at := _place(square)
			var low := to_screen(at + Vector3(0, 0, 0.5))
			var top := to_screen(at + Vector3(0, towers[square] * _floor(), -0.4 if towers[square] else -0.5))
			if absf(point.x - low.x) <= _pixels / 2.0 and point.y <= low.y and point.y >= top.y:
				return square
	return -1


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_show_cursor = false
		if event.pressed and _finger == -1:
			_finger = event.index
			_from = event.position
			if looking or won:
				return
			for i in _keys.size():
				if _keys[i].grow(4.0).has_point(event.position):
					if i == side:
						toggle_notes()
					else:
						build(i + 1)
					return
			var square := square_at(event.position)
			if square >= 0 and square == picked and not stands[square] and not noting:
				# Again on the same plot: one floor more.
				build((towers[square] + 1) % (side + 1))
			else:
				pick(square)
		elif not event.pressed and event.index == _finger:
			_finger = -1
			var by: float = event.position.x - _from.x
			if looking and absf(by) > 50.0:
				walk(-1 if by > 0.0 else 1)
	elif _kit.key(event):
		pass
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode >= KEY_1 and event.keycode < KEY_1 + side:
		build(event.keycode - KEY_0)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_N and side > 4:
		toggle_notes()
	elif event.is_action_pressed("ui_accept"):
		if looking:
			look()
		elif picked >= 0:
			build((towers[picked] + 1) % (side + 1))
	else:
		var way := Kit.way(event)
		if way == Vector2i.ZERO:
			return
		if looking:
			walk(way.x)
		else:
			_show_cursor = true
			var at := (Vector2i(maxi(picked, 0) % side, maxi(picked, 0) / side) + way + Vector2i(side, side)) % side
			pick(at.y * side + at.x)


func toggle_notes() -> void:
	noting = not noting
	hud.play("tick", 1.3)
	hud.show_hint("Small numbers: what may go here" if noting else "", 6.0)
	_moving = true


# --- Drawing: all that is written ---

func _draw_over() -> void:
	var flat := (_pitch - LOW) / (HIGH - LOW)
	if flat > 0.6 and not won:
		_draw_marks()
	for number in clues.size():
		if clues[number] == 0:
			continue
		var edge := number / side
		# In the street only the numbers in front can be read.
		if flat < 0.6 and edge != [2, 1, 0, 3][corner]:
			continue
		var from := _place(Logic.lane(side, number)[0])
		var at := to_screen(from + [Vector3(0, 0, -0.84 - side * _floor() * 0.28 * flat), Vector3(0.84, 0, 0), Vector3(0, 0, 0.84), Vector3(-0.84, 0, 0)][edge])
		if flat < 0.6:
			at.y += _pixels * 0.32
		_draw_number(at, number)
	if flat > 0.6:
		for square in towers.size():
			if towers[square] and _rise[square] >= 0.6:
				_draw_roof(square)
			elif notes[square]:
				for tall in range(1, side + 1):
					if notes[square] >> tall & 1:
						Kit.write(_over, to_screen(_place(square)) + Vector2(((tall - 1) % 3 - 1) * 0.27, ((tall - 1) / 3 - 0.5) * 0.34) * _pixels, str(tall), maxi(24, int(_pixels * 0.27)), Color.WHITE)
	if not looking and not won:
		_draw_keys()


## The picked plot, and what a hint talks about.
func _draw_marks() -> void:
	if not _shown.is_empty() and _shown.lane >= 0:
		for square in Logic.lane(side, _shown.lane):
			_frame(square, Color.WHITE, 4.0)
	if picked >= 0:
		_frame(picked, Ui.ACCENT, 8.0)
	if not _shown.is_empty() and _shown.tall > 0:
		Kit.write(_over, to_screen(_place(_shown.square)), str(_shown.tall), int(_pixels * 0.5), Ui.ACCENT)


func _frame(square: int, ink: Color, wide: float) -> void:
	var at := _place(square)
	# Round the whole tower, when one stands there.
	var a := to_screen(at + Vector3(-0.46, 0, -0.46))
	a.y = minf(a.y, to_screen(at + Vector3(0, towers[square] * _floor(), -0.42)).y)
	var b := to_screen(at + Vector3(0.46, 0, 0.46))
	_over.draw_rect(Rect2(a, b - a), Color.BLACK, false, wide + 7.0)
	_over.draw_rect(Rect2(a, b - a), ink, false, wide)


## A lookout: a round head with the number, that turns grey when it is right
## and into a pointed sign when it cannot be.
func _draw_number(at: Vector2, number: int) -> void:
	var r := minf(_pixels * 0.31, 40.0)
	var how := state_of(number)
	var ink := Color.BLACK
	if how < 0:
		var reach := r * 1.35
		Kit.four(_over, at + Vector2(0, -reach), at + Vector2(reach, 0), at + Vector2(0, reach), at + Vector2(-reach, 0), Color.WHITE)
	elif how > 0:
		Shapes.disc(_over, at, r, Color(0.3, 0.3, 0.3))
		ink = Color(0.75, 0.75, 0.75)
	else:
		Shapes.disc(_over, at, r, Color.WHITE)
	if not _shown.is_empty() and _shown.lane == number:
		Shapes.ring(_over, at, r + 11.0, 0.15, Ui.ACCENT)
	Kit.write(_over, at, str(clues[number]), int(r * 1.25), ink)


func _draw_roof(square: int) -> void:
	var at := to_screen(_place(square) + Vector3(0, towers[square] * _floor(), 0))
	var points := int(_pixels * 0.42)
	if alike(square):
		# A black sign on the white roof.
		var reach := _pixels * 0.36
		Kit.four(_over, at + Vector2(0, -reach), at + Vector2(reach, 0), at + Vector2(0, reach), at + Vector2(-reach, 0), Color.BLACK)
		Kit.write(_over, at, str(towers[square]), points, Color.WHITE)
	else:
		Kit.write(_over, at + Vector2(0, _pixels * 0.04), str(towers[square]), points, Color.WHITE if stands[square] else Color.BLACK)


## A key for every height, with its number and a small tower.
func _draw_keys() -> void:
	for i in _keys.size():
		var box := _keys[i]
		var on: bool = i < side and picked >= 0 and towers[picked] == i + 1 or i == side and noting
		Shapes.bar(_over, box, 20.0, Ui.ACCENT if on else Color.WHITE)
		if not on:
			Shapes.bar(_over, box.grow(-4.0), 17.0, Color.BLACK)
		var ink := Color.BLACK if on else Color.WHITE
		var middle := box.get_center()
		if i == side:
			_draw_pencil(middle, ink)
			continue
		if not on and picked >= 0 and _used(i + 1):
			ink = Color(0.45, 0.45, 0.45)
		Kit.write(_over, middle + Vector2(-17, 0), str(i + 1), 46, ink)
		for floor_of in i + 1:
			_over.draw_rect(Rect2(middle.x + 13, middle.y + 32 - (floor_of + 1) * 11.0, 20, 9), ink)


## Whether this height stands in the row or column of the picked plot.
func _used(tall: int) -> bool:
	for other in towers.size():
		if other != picked and towers[other] == tall and (other % side == picked % side or other / side == picked / side):
			return true
	return false


func _draw_pencil(at: Vector2, ink: Color) -> void:
	var way := Vector2(1, -1).normalized()
	var out := way.orthogonal() * 9.0
	Kit.four(_over, at - way * 16 + out, at + way * 32 + out, at + way * 32 - out, at - way * 16 - out, ink)
	Kit.three(_over, at - way * 21 + out, at - way * 38, at - way * 21 - out, ink)
