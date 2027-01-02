extends Node3D
## Little Island: twenty-five tiles come one by one, and each is worth more
## beside the right neighbours. A touch shows what a place is worth, a second
## touch builds there. A pull turns the island.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/little_island/logic.gd")
const Pieces := preload("res://games/little_island/pieces.gd")

const HINT := "Tap a place, tap again to build"
const MODELS := ["field", "mill", "wood", "house", "harbour"]
const PITCH := 52.0
const LOW := 37.0  # the view sinks to this while the finished island turns
const PANEL := 176.0
const RISE := 0.3
const AWAKE := 14.0  # seconds the island lives on after a touch, then it rests
const NAMES := [[0, "A quiet place"], [55, "A fine village"], [85, "A proud town"], [115, "A happy island"], [150, "A dream of an island"]]
const LIFT := 5.2  # seconds from the last tile to the end panel
const SEA := -0.27
const WAVES := 26
const GULLS := 4
const PUFFS := 3  # over each chimney

var rng := RandomNumberGenerator.new()
var land: Array[Vector2i] = []
var near: Array[PackedInt32Array] = []
var stack := PackedInt32Array()
var tiles := PackedInt32Array()
var next := 0  # index in the stack
var score := 0
var over := false
var picked := -1

var hud := Hud.new()

var _trail: Array = []  # [square, points]
var _asked := false  # the picked place comes from a hint
var _camera := Camera3D.new()
var _over := Node2D.new()
var _desk := Node2D.new()  # the panel, drawn only when a tile is built
var _kit := Kit.new()
var _isle := Node3D.new()
var _lands: Array[MeshInstance3D] = []
var _models: Array[MeshInstance3D] = []
var _sails: Array[MeshInstance3D] = []
var _glows: Array[MeshInstance3D] = []  # lit windows of the happy houses
var _lamps: Array[MeshInstance3D] = []
var _boats: Array[MeshInstance3D] = []
var _gulls: Array[MeshInstance3D] = []
var _shore := MultiMeshInstance3D.new()
var _waves := MultiMeshInstance3D.new()
var _smoke := MultiMeshInstance3D.new()
var _sea := MeshInstance3D.new()
var _mills := PackedInt32Array()
var _chimneys := PackedVector3Array()
var _spots := PackedVector3Array()  # of the waves; y is when each is seen
var _coast := PackedFloat32Array()  # how far out the boats keep, by direction
var _life := 0.0  # the clock of the sea, the birds and the mills
var _awake := AWAKE
var _pitch := PITCH
var _was_happy := 0
var _mark := MeshInstance3D.new()
var _ghost := MeshInstance3D.new()  # the tile, shown where it may go
var _paint := _turf()
var _bright := Pieces.paint()
var _yaw := 0.0
var _aim := 0.0
var _age := 9.0  # since the last tile
var _last := -1
var _gained := 0
var _finish := -1.0
var _finger := -1
var _from := Vector2.ZERO
var _was := 0.0
var _turning := false
var _keys := false
var _space := Rect2()
var _panel := Rect2()
var _seen := Rect2()
var _pixels := 50.0
var _moving := true


func _ready() -> void:
	Ui.light_scene(self)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.near = 0.1
	_camera.far = 60.0
	add_child(_camera)
	add_child(_isle)
	_brighten()
	_sea.mesh = Pieces.mesh("sea")
	_sea.material_override = Pieces.flat()
	add_child(_sea)
	_bright.albedo_color = Ui.ACCENT
	_bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in Logic.LAND:
		_lands.append(_add(_isle, "land", _paint))
		_models.append(_add(_isle, "field", _paint))
	for i: int in Logic.BAG[1]:
		_sails.append(_add(_isle, "sails", Pieces.flat()))
	for i: int in Logic.BAG[3]:
		_glows.append(_add(_isle, "glow", _bright))
	for i: int in Logic.BAG[4]:
		_lamps.append(_add(_isle, "lamp", _bright))
		_boats.append(_add(_isle, "boat", _paint))
	for i in GULLS:
		_gulls.append(_add(self, "gull", Pieces.flat()))
	_many(_isle, _shore, "shore", Logic.LAND)
	_many(self, _waves, "wave", WAVES)
	_many(_isle, _smoke, "puff", Logic.BAG[3] * PUFFS)
	var chance := RandomNumberGenerator.new()
	chance.seed = 4
	for i in WAVES:
		var out := Vector2.from_angle(TAU * i * 0.382) * chance.randf_range(4.6, 6.9)
		_spots.append(Vector3(out.x, chance.randf() * TAU, out.y))
	_mark.mesh = Pieces.mesh("mark")
	_mark.material_override = _bright
	_isle.add_child(_mark)
	_ghost.material_override = _bright
	_isle.add_child(_ghost)
	Shapes.prepare(_over)
	_over.draw.connect(_draw_over)
	add_child(_over)
	Shapes.prepare(_desk)
	_desk.draw.connect(_draw_panel)
	add_child(_desk)
	hud.setup(self, "little_island", "MY ISLAND", HINT)
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Turn", turn, KEY_T]])
	add_child(_kit)
	restart()
	refresh()
	Scenes.set_up(self)


static func _turf() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://games/little_island/isle.gdshader")
	paint.set_shader_parameter("grass", preload("res://shared/stage/grass.png"))
	paint.set_shader_parameter("soil", preload("res://shared/stage/soil.png"))
	return paint


func _add(to: Node3D, what: String, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = Pieces.mesh(what)
	node.material_override = material
	to.add_child(node)
	return node


func _many(to: Node3D, node: MultiMeshInstance3D, what: String, count: int) -> void:
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = Pieces.mesh(what)
	node.multimesh.instance_count = count
	node.material_override = Pieces.flat()
	to.add_child(node)


## Here white is meant to look white: more of the same light, from the side.
func _brighten() -> void:
	for node in get_children():
		if node is DirectionalLight3D:
			node.light_energy = 1.0
			node.rotation_degrees = Vector3(-52, 58, 0)
		elif node is WorldEnvironment:
			node.environment.ambient_light_energy = 0.28


func restart() -> void:
	land = Logic.shape(rng)
	near = Logic.beside(land)
	stack = Logic.stack(rng)
	tiles.resize(land.size())
	tiles.fill(-1)
	next = 0
	score = 0
	over = false
	picked = -1
	_asked = false
	_trail.clear()
	_yaw = 0.0
	_aim = 0.0
	_pitch = PITCH
	_awake = AWAKE
	_was_happy = 0
	_age = 9.0
	_last = -1
	_finish = -1.0
	_finger = -1
	_kit.reset()
	_kit.show()
	for i in land.size():
		_lands[i].position = place_of(i)
		_models[i].visible = false
		_shore.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, place_of(i)))
	_find_coast()
	hud.score(0)
	hud.show_hint(HINT, 9999.0)
	_changed()


## The middle of a piece of land; the island turns as a whole.
func place_of(square: int) -> Vector3:
	var at := land[square]
	return Vector3(sqrt(3.0) * (at.x + at.y / 2.0), 0.0, 1.5 * at.y)


## How far a boat must keep from the middle in each of 48 directions.
func _find_coast() -> void:
	var raw := PackedFloat32Array()
	for i in 48:
		var way := Vector3(cos(TAU * i / 48.0), 0, sin(TAU * i / 48.0))
		var most := 0.0
		for square in land.size():
			var at := place_of(square)
			if (at - way * at.dot(way)).length() < 1.5:
				most = maxf(most, at.dot(way))
		raw.append(most + 1.65)
	_coast.resize(48)
	for i in 48:
		var sum := 0.0
		for by in range(-4, 5):
			sum += raw[posmod(i + by, 48)]
		_coast[i] = maxf(sum / 9.0, raw[i] - 0.25)


func _changed() -> void:
	_moving = true
	_awake = AWAKE
	_desk.queue_redraw()
	_mills.clear()
	_chimneys.clear()
	var harbours := 0
	for i in land.size():
		var node := _models[i]
		node.visible = tiles[i] >= 0
		if tiles[i] < 0:
			continue
		_dress(node, i, tiles[i])
		if tiles[i] == 1:
			_mills.append(i)
		elif tiles[i] == 3 and is_happy(i):
			_glows[_chimneys.size()].transform = node.transform
			_chimneys.append(node.transform * (Pieces.HOMES[0][0] + Vector3(0.17, 0.9, -0.12)))
		elif tiles[i] == 4:
			_lamps[harbours].position = node.transform * Pieces.LAMP
			harbours += 1
	for i in _sails.size():
		_sails[i].visible = i < _mills.size()
	for i in _glows.size():
		_glows[i].visible = i < _chimneys.size()
	for i in _lamps.size():
		_lamps[i].visible = i < harbours
		_boats[i].visible = i < harbours
	_smoke.multimesh.visible_instance_count = _chimneys.size() * PUFFS


## A house with three other kinds beside it: its windows are lit and its chimney
## smokes.
func is_happy(square: int) -> bool:
	return Logic.COUNT[Logic.kinds_at(tiles, near, square)] >= Logic.HAPPY


func _dress(node: MeshInstance3D, square: int, kind: int) -> void:
	node.mesh = Pieces.mesh(MODELS[kind])
	node.position = place_of(square)
	node.scale = Vector3.ONE
	var turned := (square * 7 % 6) * PI / 3.0
	if kind == 4:
		turned = _seaward(square)
	elif kind == 1:
		turned = 0.0
	node.rotation.y = turned


## A harbour looks to the middle of its longest stretch of sea.
func _seaward(square: int) -> float:
	var best := 0.0
	var most := -1.0
	for i in 6:
		if near[square][i] < 0:
			var open := 1.0
			for side: int in [1, 5]:
				open += 0.5 if near[square][(i + side) % 6] < 0 else 0.0
			var way := Logic.WAYS[i]
			var out := Vector3(sqrt(3.0) * (way.x + way.y / 2.0), 0.0, 1.5 * way.y)
			# The front of the island is seen best.
			open += out.normalized().z * 0.2
			if open > most:
				most = open
				best = atan2(out.x, out.z)
	return best


func kind() -> int:
	return stack[next] if next < stack.size() else -1


# --- Moves ---

func pick(square: int) -> void:
	if over or square < 0 or tiles[square] >= 0:
		return
	picked = square
	_asked = false
	hud.play("tick", 1.0 + Logic.gain(tiles, near, square, kind()) * 0.05)
	_moving = true


func build(square: int) -> bool:
	if over or square < 0 or tiles[square] >= 0:
		return false
	_gained = Logic.gain(tiles, near, square, kind())
	_trail.append([square, _gained])
	tiles[square] = kind()
	next += 1
	score += _gained
	_last = square
	_age = 0.0
	picked = -1
	_asked = false
	hud.score(score)
	hud.play("bad" if _gained < 0 else "tap" if _gained < 3 else "good" if _gained < 8 else "great", 1.0 + clampi(_gained, 0, 12) * 0.04)
	hud.buzz()
	hud.show_hint(HINT if next < 2 else "", 9999.0)
	_changed()
	if _chimneys.size() > _was_happy:
		hud.show_hint("A happy house: three kinds beside it" if _was_happy == 0 else "Another happy house", 5.0)
		hud.burst(to_screen(place_of(square) + Vector3(0, 0.8, 0)), Ui.ACCENT, 14)
	_was_happy = _chimneys.size()
	if next >= Logic.TILES:
		over = true
		_finish = 0.0
		_aim = roundf(_aim / (PI / 3.0)) * PI / 3.0
		_yaw = _aim
		_kit.hide()
		hud.show_hint("", 0.0)
		_kit.reset()
	return true


func undo() -> void:
	if over or _trail.is_empty():
		return
	var kept: Array = _trail.pop_back()
	tiles[kept[0]] = -1
	next -= 1
	score -= kept[1]
	picked = -1
	_asked = false
	_last = -1
	_age = 9.0
	hud.score(score)
	hud.play("tick", 0.7)
	_changed()
	_was_happy = _chimneys.size()


## The first press shows a good place, the second builds there.
func hint() -> void:
	if over:
		return
	if _asked and picked >= 0:
		build(picked)
		return
	picked = Logic.advise(tiles, near, kind(), stack[next + 1] if next + 1 < stack.size() else -1)
	_asked = true
	hud.play("tick", 1.3)
	hud.show_hint("A good place. Hint again builds it", 9999.0)
	_moving = true


func turn() -> void:
	_aim = roundf(_aim / (PI / 3.0) + 1.0) * PI / 3.0
	hud.play("whoosh", 1.1)
	_moving = true


func verdict() -> String:
	var found := ""
	for name: Array in NAMES:
		if score >= name[0]:
			found = name[1]
	return found


func advance(delta: float) -> void:
	if _yaw != _aim and _finish < 0.0:
		_yaw = lerpf(_yaw, _aim, 1.0 - exp(-12.0 * delta))
		if absf(_yaw - _aim) < 0.003:
			_yaw = _aim
		_moving = true
	if _age < 1.2:
		_age += delta
		_moving = true
	if _awake > 0.0:
		_awake -= delta
		# It falls asleep slowly, so nothing stops with a jerk.
		_life += delta * clampf(_awake / 3.0, 0.0, 1.0)
	if _finish >= 0.0:
		_celebrate(delta)
	_kit.advance(delta)


## The reward: the view sinks, the island turns once, and everything on it hops
## from the middle outwards. A tap goes on at once.
func _celebrate(delta: float) -> void:
	var before := _finish
	_finish += delta
	_moving = true
	_awake = AWAKE
	var part := clampf(_finish / (LIFT - 0.4), 0.0, 1.0)
	_yaw = _aim + TAU * smoothstep(0.0, 1.0, part)
	_pitch = lerpf(PITCH, LOW, smoothstep(0.0, 0.3, part))
	var rung := 0
	for i in tiles.size():
		var due := 0.5 + place_of(i).length() * 0.22 + (i % 6) * 0.03
		if tiles[i] >= 0 and before < due and _finish >= due:
			rung += 1
			if tiles[i] == 3 and is_happy(i):
				hud.play("good", 0.9 + due * 0.25)
				hud.burst(to_screen(place_of(i) + Vector3(0, 0.8, 0)), Ui.ACCENT, 12)
	if rung > 0:
		hud.play("tick", 0.8 + _finish * 0.35)
	for due: float in [2.5, 3.0, 3.5, 4.0]:
		if before < due and _finish >= due and score >= NAMES[2][0]:
			var at := Vector2(_space.position.x + _space.size.x * [0.2, 0.8, 0.35, 0.62][int((due - 2.5) * 2.0)], _space.position.y + 60.0 + fmod(due, 1.0) * 80.0)
			hud.burst(at, Ui.ACCENT if fmod(due, 1.0) == 0.0 else Color.WHITE, 26)
			hud.play("great", 0.8 + (due - 2.5) * 0.25)
	if _finish >= LIFT:
		_finish = -1.0
		_aim = _yaw
		hud.finish(score, verdict())


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var area := hud.area()
	if area != _seen:
		_seen = area
		_moving = true
		_desk.queue_redraw()
		_space = _kit.place(area)
		var wide := minf(_space.size.x, 700.0)
		_panel = Rect2(_space.get_center().x - wide / 2.0, _space.end.y - PANEL, wide, PANEL)
		_space = _space.grow_side(SIDE_BOTTOM, -PANEL - 10.0)
	if _awake > 0.0:
		_live()
	if not _moving:
		return
	_moving = false
	var view := get_viewport().get_visible_rect().size
	_pixels = minf(_space.size.x / 12.6, _space.size.y / (12.4 * sin(deg_to_rad(PITCH)) + 1.6))
	_camera.size = view.x / _pixels
	var way := Basis(Vector3.RIGHT, -deg_to_rad(_pitch))
	var up := (_space.get_center().y - view.y / 2.0) / _pixels + 0.3
	_camera.transform = Transform3D(way, way * Vector3(0, up, 25.0))
	_isle.rotation.y = _yaw
	if _last >= 0:
		var part := clampf(_age / RISE, 0.0, 1.0)
		var tall := maxf(0.05, sin(part * PI * 0.5) + sin(part * PI) * 0.25)
		_models[_last].scale = Vector3(1, tall, 1)
	if _finish >= 0.0:
		for i in tiles.size():
			if tiles[i] >= 0:
				var hop := clampf((_finish - 0.5 - place_of(i).length() * 0.22 - (i % 6) * 0.03) / 0.5, 0.0, 1.0)
				_models[i].scale = Vector3(1, 1.0 + sin(hop * PI) * 0.45, 1)
				_models[i].position.y = sin(hop * PI) * 0.35
	_turn_sails()
	_mark.visible = picked >= 0
	_ghost.visible = picked >= 0
	if picked >= 0:
		_dress(_ghost, picked, kind())
		_mark.position = place_of(picked) + Vector3(0, Pieces.TOP + 0.03, 0)
	_over.queue_redraw()


## Sails hang in front of their mill, wherever the front is now.
func _turn_sails() -> void:
	var out := Vector3(0, 0, Pieces.HUB.z).rotated(Vector3.UP, -_yaw)
	for i in _mills.size():
		var square := _mills[i]
		_sails[i].position = place_of(square) + Vector3(0, Pieces.HUB.y + _models[square].position.y, 0) + out
		_sails[i].rotation = Vector3(0, -_yaw, _life * -1.3 + i * 0.5)


## The small life round the island. It costs a few dozen positions, and stops
## when nobody has touched the screen for a while.
func _live() -> void:
	_sea.position.y = SEA + sin(_life * 1.1) * 0.022
	_turn_sails()
	for i in WAVES:
		var spot := _spots[i]
		var seen := maxf(0.0, sin(_life * 0.7 + spot.y))
		_waves.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.5 + seen * 0.7, 1, seen)), Vector3(spot.x + sin(_life * 0.35 + spot.y) * 0.25, SEA + 0.05, spot.z)))
	for i in _boats.size():
		if _boats[i].visible:
			var angle := _life * 0.1 + i * TAU / 3.0 + 0.9
			_boats[i].position = _on_water(angle)
			var ahead := _on_water(angle + 0.06) - _boats[i].position
			_boats[i].rotation = Vector3(0, atan2(ahead.x, ahead.z), sin(_life * 1.7 + i) * 0.07)
	for i in GULLS:
		var angle := -_life * 0.33 + (0.0 if i < 3 else 2.7) + i * 0.17
		var far := 4.1 + sin(_life * 0.21 + i) * 0.7 + i * 0.35
		_gulls[i].position = Vector3(cos(angle) * far, 2.5 + sin(_life * 0.6 + i * 2.0) * 0.25, sin(angle) * far)
		_gulls[i].rotation.y = PI - angle
		# They beat their wings for a while, then glide.
		var beat := clampf(sin(_life * 0.8 + i * 1.9) * 2.0 + 0.6, 0.0, 1.0)
		_gulls[i].scale.y = lerpf(0.7, sin(_life * 9.0 + i) * 1.6, beat)
	for i in _chimneys.size():
		for k in PUFFS:
			var part := fposmod(_life * 0.4 + float(k) / PUFFS + i * 0.37, 1.0)
			var size := (0.6 + part * 1.5) * minf(1.0, (1.0 - part) * 3.0) * minf(1.0, part * 6.0)
			var drift := Vector3(part * 0.3, 0, 0).rotated(Vector3.UP, -_yaw)
			_smoke.multimesh.set_instance_transform(i * PUFFS + k, Transform3D(Basis.from_scale(Vector3.ONE * maxf(size, 0.01)), _chimneys[i] + drift + Vector3(0, part * 0.85, 0)))


func _on_water(angle: float) -> Vector3:
	var place := fposmod(angle / TAU, 1.0) * 48.0
	var from := int(place) % 48
	var far := lerpf(_coast[from], _coast[(from + 1) % 48], place - floorf(place))
	return Vector3(cos(angle) * far, SEA + 0.03, sin(angle) * far)


func to_screen(at: Vector3) -> Vector2:
	var seen := _camera.transform.affine_inverse() * at.rotated(Vector3.UP, _yaw)
	return get_viewport().get_visible_rect().size / 2.0 + Vector2(seen.x, -seen.y) * _pixels


## The nearest land to a finger.
func square_at(point: Vector2) -> int:
	var best := -1
	var least := _pixels * 0.98
	for i in land.size():
		var far := (to_screen(place_of(i) + Vector3(0, Pieces.TOP, 0)) - point) / Vector2(1.0, sin(deg_to_rad(_pitch)))
		if far.length() < least:
			least = far.length()
			best = i
	return best


func _unhandled_input(event: InputEvent) -> void:
	if over:
		if _finish > 0.8 and Ui.is_tap(event):
			_finish = LIFT
		return
	_awake = AWAKE
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1:
			_finger = event.index
			_from = event.position
			_was = _aim
			_turning = false
			_keys = false
		elif not event.pressed and event.index == _finger:
			_finger = -1
			if _turning:
				return
			var square := square_at(event.position)
			if square < 0:
				return
			if tiles[square] >= 0:
				hud.play("tick", 0.7)
			elif square == picked:
				build(square)
			else:
				pick(square)
	elif event is InputEventScreenDrag and event.index == _finger:
		var by: float = event.position.x - _from.x
		if not _turning and absf(by) > 28.0 and _space.has_point(_from):
			_turning = true
		if _turning:
			_aim = _was + by / 260.0
			_moving = true
	elif _kit.key(event):
		pass
	elif event.is_action_pressed("ui_accept"):
		if picked < 0:
			_step(Vector2.ZERO)
		else:
			build(picked)
	else:
		var way := Kit.way(event)
		if way != Vector2i.ZERO and not over:
			_step(Vector2(way))


## Keys go to the nearest free land that way.
func _step(way: Vector2) -> void:
	var from := to_screen(place_of(picked)) if picked >= 0 else _space.get_center()
	var best := -1
	var least := INF
	for i in land.size():
		if tiles[i] >= 0 or i == picked:
			continue
		var by := to_screen(place_of(i)) - from
		var along := by.dot(way)
		var far := by.length() if way == Vector2.ZERO else along + absf(by.dot(way.orthogonal())) * 2.0
		if (way == Vector2.ZERO or along > 6.0) and far < least:
			least = far
			best = i
	pick(best)


# --- Drawing: what is written, and the panel ---

func _draw_over() -> void:
	if picked >= 0:
		var points := Logic.gain(tiles, near, picked, kind())
		_tag(to_screen(place_of(picked) + Vector3(0, 2.6, 0)), "%+d" % points if points != 0 else "0", _pixels * 0.56)
		_draw_links(to_screen(place_of(picked) + Vector3(0, Pieces.TOP, 0)))
	if _age < 1.1 and _last >= 0:
		var part := _age / 1.1
		_tag(to_screen(place_of(_last) + Vector3(0, 1.2 + part * 0.9, 0)), "%+d" % _gained if _gained != 0 else "0", _pixels * 0.6)


## Why it is worth that: small signs at the neighbours that count.
func _draw_links(at: Vector2) -> void:
	var now := kind()
	var counted := []
	for i in 6:
		var other := near[picked][i]
		if other < 0:
			if now == 4:
				var out := Logic.WAYS[i]
				var spot := at.lerp(to_screen(place_of(picked) + Vector3(sqrt(3.0) * (out.x + out.y / 2.0), 0.2, 1.5 * out.y)), 0.72)
				_badge(spot, 1)
			continue
		if tiles[other] < 0:
			continue
		# A house counts every kind only once.
		var worth := _between(now, tiles[other])
		if tiles[other] == 3 and now != 3:
			worth = 0 if Logic.kinds_at(tiles, near, other) & 1 << now else 1
		elif now == 3:
			worth = 0 if tiles[other] == 3 or tiles[other] in counted else 1
		counted.append(tiles[other])
		if worth != 0:
			_badge(at.lerp(to_screen(place_of(other) + Vector3(0, Pieces.TOP, 0)), 0.55), worth)


static func _between(a: int, b: int) -> int:
	for rule: Array in Logic.RULES[a]:
		if rule[0] == b:
			return rule[1]
	return 0


func _badge(at: Vector2, worth: int) -> void:
	Shapes.disc(_over, at, 16.0, Color.BLACK)
	Shapes.disc(_over, at, 13.0, Color.WHITE)
	_over.draw_rect(Rect2(at - Vector2(8, 2.5), Vector2(16, 5)), Color.BLACK)
	if worth > 0:
		_over.draw_rect(Rect2(at - Vector2(2.5, 8), Vector2(5, 16)), Color.BLACK)


func _tag(at: Vector2, text: String, r: float) -> void:
	Shapes.disc(_over, at, r + 5.0, Color.BLACK)
	Shapes.disc(_over, at, r, Ui.ACCENT)
	Kit.write(_over, at, text, int(r * 1.05), Color.BLACK)


## The tile to place, what it likes beside it, and what comes after it.
func _draw_panel() -> void:
	if over:
		var middle := _panel.get_center()
		Kit.write(_desk, middle - Vector2(0, 24), verdict(), 60, Color.WHITE)
		if not _chimneys.is_empty():
			Kit.write(_desk, middle + Vector2(0, 40), "%d happy house%s" % [_chimneys.size(), "" if _chimneys.size() == 1 else "s"], 32, Color(0.8, 0.8, 0.8))
		return
	var now := kind()
	var card := Rect2(_panel.position, Vector2(156, PANEL))
	Shapes.bar(_desk, card, 24.0, Ui.ACCENT)
	_sign(card.get_center() - Vector2(0, 18), now, 92.0, Color.BLACK)
	Kit.write(_desk, Vector2(card.get_center().x, card.end.y - 26), Logic.NAMES[now], 30, Color.BLACK)
	var middle := Rect2(card.end.x + 14, _panel.position.y, _panel.size.x - 156 - 14 - 118, PANEL)
	Shapes.bar(_desk, middle, 24.0, Color(0.13, 0.13, 0.13))
	var rules: Array = Logic.RULES[now]
	Kit.write(_desk, Vector2(middle.get_center().x, middle.position.y + 24), "Every wood it joins" if now == 2 else "Other kinds beside it" if now == 3 else "Likes beside it", 26, Color(0.8, 0.8, 0.8))
	for i in rules.size():
		var x := middle.position.x + middle.size.x * (i + 0.5) / rules.size()
		if now == 3:
			# How many kinds, as spots, and what they are worth.
			for k in i + 1:
				var spot := Vector2(k % 2 - 0.5, k / 2 - 0.5) if i == 3 else Vector2(k - i / 2.0, 0) if i < 2 else Vector2([-0.5, 0.5, 0.0][k], [0.45, 0.45, -0.45][k])
				Shapes.disc(_desk, Vector2(x, middle.position.y + 78) + spot * 27.0, 10.0, Color.WHITE)
			Kit.write(_desk, Vector2(x, middle.end.y - 34), "%+d" % Logic.HOUSE[i + 1], 36, Color.WHITE)
			continue
		var bad: bool = rules[i][1] < 0
		_sign(Vector2(x, middle.position.y + 78), rules[i][0], 58.0, Color(0.62, 0.62, 0.62) if bad else Color.WHITE)
		Kit.write(_desk, Vector2(x, middle.end.y - 34), "to +15" if rules[i][0] == 3 else "%+d" % rules[i][1], 30 if rules[i][0] == 3 else 36, Color(0.75, 0.75, 0.75) if bad else Color.WHITE)
		if bad:
			_desk.draw_line(Vector2(x - 26, middle.position.y + 104), Vector2(x + 26, middle.position.y + 52), Color(0.13, 0.13, 0.13), 12.0)
			_desk.draw_line(Vector2(x - 26, middle.position.y + 104), Vector2(x + 26, middle.position.y + 52), Color.WHITE, 5.0)
	var side := Rect2(middle.end.x + 14, _panel.position.y, 104, PANEL)
	var left := Logic.TILES - next - 1
	Kit.write(_desk, Vector2(side.get_center().x, side.position.y + 24), "Next", 26, Color(0.8, 0.8, 0.8))
	if left > 0:
		_sign(Vector2(side.get_center().x, side.position.y + 78), stack[next + 1], 58.0, Color.WHITE)
	Kit.write(_desk, Vector2(side.get_center().x, side.end.y - 34), "%d left" % left, 28, Color(0.8, 0.8, 0.8))


## Flat pictures of the five kinds and of the sea, `size` across.
func _sign(at: Vector2, what: int, size: float, ink: Color) -> void:
	_desk.draw_set_transform(at, 0.0, Vector2(size, size))
	match what:
		0:
			for i in 4:
				var x := -0.36 + i * 0.24
				_desk.draw_rect(Rect2(x - 0.025, -0.28, 0.05, 0.72), ink)
				for k in 3:
					for side: float in [-1.0, 1.0]:
						Kit.three(_desk, Vector2(x, -0.2 + k * 0.17), Vector2(x + side * 0.11, -0.34 + k * 0.17), Vector2(x, -0.36 + k * 0.17), ink)
		1:
			Kit.four(_desk, Vector2(-0.11, -0.12), Vector2(0.11, -0.12), Vector2(0.2, 0.45), Vector2(-0.2, 0.45), ink)
			for i in 4:
				var out := Vector2.from_angle(TAU * i / 4.0 + 0.6)
				_desk.draw_line(Vector2(0, -0.14), Vector2(0, -0.14) + out * 0.4, ink, 0.13)
		2:
			Kit.three(_desk, Vector2(-0.16, -0.45), Vector2(0.14, 0.28), Vector2(-0.46, 0.28), ink)
			Kit.three(_desk, Vector2(0.24, -0.2), Vector2(0.47, 0.28), Vector2(0.01, 0.28), ink)
			_desk.draw_rect(Rect2(-0.2, 0.28, 0.09, 0.17), ink)
			_desk.draw_rect(Rect2(0.2, 0.28, 0.08, 0.17), ink)
		3:
			Kit.three(_desk, Vector2(0, -0.45), Vector2(0.48, 0.0), Vector2(-0.48, 0.0), ink)
			for box: Rect2 in [Rect2(-0.34, 0.0, 0.24, 0.42), Rect2(0.1, 0.0, 0.24, 0.42), Rect2(-0.1, 0.0, 0.2, 0.12)]:
				_desk.draw_rect(box, ink)
		4:
			_desk.draw_rect(Rect2(-0.04, -0.2, 0.08, 0.6), ink)
			_desk.draw_rect(Rect2(-0.2, -0.14, 0.4, 0.08), ink)
			_desk.draw_arc(Vector2(0, -0.31), 0.1, 0, TAU, 16, ink, 0.07)
			_desk.draw_arc(Vector2(0, 0.04), 0.35, 0.25, PI - 0.25, 16, ink, 0.09)
			for side: float in [-1.0, 1.0]:
				Kit.three(_desk, Vector2(side * 0.45, 0.0), Vector2(side * 0.42, 0.26), Vector2(side * 0.22, 0.1), ink)
		5:
			for k in 3:
				for i in 3:
					_desk.draw_arc(Vector2(-0.3 + i * 0.3, -0.2 + k * 0.24), 0.17, 0.4, PI - 0.4, 8, ink, 0.07)
	_desk.draw_set_transform(Vector2.ZERO)
