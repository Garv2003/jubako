extends Node3D
## Little Island: twenty-five tiles come one by one, and each is worth more
## beside the right neighbours. A touch shows what a place is worth, a second
## touch builds there. A pull turns the island.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/little_island/logic.gd")
const Pieces := preload("res://games/little_island/pieces.gd")

const HINT := "Tap a place, tap again to build"
const MODELS := ["field", "mill", "wood", "house", "harbour"]
const PITCH := 57.0
const PANEL := 176.0
const RISE := 0.3
const SPIN := 2.6  # seconds the sails turn after a tile
const NAMES := [[0, "A quiet place"], [50, "A fine village"], [68, "A proud town"], [80, "A happy island"], [90, "A dream of an island"]]
const LIFT := 1.6  # seconds from the last tile to the end panel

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
var _mark := MeshInstance3D.new()
var _ghost := MeshInstance3D.new()  # the tile, shown where it may go
var _paint := Pieces.paint()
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
	var sea := MeshInstance3D.new()
	sea.mesh = CylinderMesh.new()
	sea.mesh.top_radius = 6.9
	sea.mesh.bottom_radius = 6.9
	sea.mesh.height = 0.02
	sea.mesh.radial_segments = 48
	sea.mesh.rings = 1
	sea.position.y = -0.22
	sea.material_override = Ui.paint(Color(0.07, 0.07, 0.07))
	add_child(sea)
	_bright.albedo_color = Ui.ACCENT
	_bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in Logic.LAND:
		for list: Array[MeshInstance3D] in [_lands, _models]:
			var node := MeshInstance3D.new()
			node.material_override = _paint
			_isle.add_child(node)
			list.append(node)
		_lands[i].mesh = Pieces.mesh("land")
	for i: int in Logic.BAG[1]:
		var node := MeshInstance3D.new()
		node.mesh = Pieces.mesh("sails")
		node.material_override = _paint
		_isle.add_child(node)
		_sails.append(node)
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
	hud.setup(self, "little_island", "LITTLE ISLAND", HINT)
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Turn", turn, KEY_T]])
	add_child(_kit)
	restart()
	refresh()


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
	_age = 9.0
	_last = -1
	_finish = -1.0
	_finger = -1
	_kit.reset()
	for i in land.size():
		_lands[i].position = place_of(i)
		_models[i].visible = false
	hud.score(0)
	hud.show_hint(HINT, 9999.0)
	_changed()


## The middle of a piece of land; the island turns as a whole.
func place_of(square: int) -> Vector3:
	var at := land[square]
	return Vector3(sqrt(3.0) * (at.x + at.y / 2.0), 0.0, 1.5 * at.y)


func _changed() -> void:
	_moving = true
	_desk.queue_redraw()
	var mills := 0
	for i in land.size():
		var node := _models[i]
		node.visible = tiles[i] >= 0
		if tiles[i] >= 0:
			_dress(node, i, tiles[i])
			if tiles[i] == 1:
				_sails[mills].visible = true
				_sails[mills].position = place_of(i) + Vector3(0, Pieces.TOP + 0.84, 0.32)
				mills += 1
	for i in range(mills, _sails.size()):
		_sails[i].visible = false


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
	hud.play("bad" if _gained < 0 else "tap" if _gained < 3 else "good" if _gained < 9 else "great", 1.0 + clampi(_gained, 0, 12) * 0.04)
	hud.buzz()
	hud.show_hint(HINT if next < 2 else "", 9999.0)
	_changed()
	if next >= Logic.TILES:
		over = true
		_finish = 0.0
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
	if _yaw != _aim:
		_yaw = lerpf(_yaw, _aim, 1.0 - exp(-12.0 * delta))
		if absf(_yaw - _aim) < 0.003:
			_yaw = _aim
		_moving = true
	if _age < SPIN:
		_age += delta
		_moving = true
	if _finish >= 0.0:
		var before := _finish
		_finish += delta
		_moving = true
		# The island glows once from house to house.
		for i in tiles.size():
			var due := 0.2 + i * 0.03
			if tiles[i] == 3 and before < due and _finish >= due:
				hud.play("good", 0.9 + i * 0.02)
				hud.burst(to_screen(place_of(i) + Vector3(0, 0.6, 0)), Ui.ACCENT, 6)
		if _finish >= LIFT:
			_finish = -1.0
			hud.finish(score, verdict())
	_kit.advance(delta)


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
	if not _moving:
		return
	_moving = false
	var view := get_viewport().get_visible_rect().size
	_pixels = minf(_space.size.x / 12.6, _space.size.y / (12.0 * sin(deg_to_rad(PITCH)) + 0.6))
	_camera.size = view.x / _pixels
	var way := Basis(Vector3.RIGHT, -deg_to_rad(PITCH))
	var up := (_space.get_center().y - view.y / 2.0) / _pixels + 0.2
	_camera.transform = Transform3D(way, way * Vector3(0, up, 25.0))
	_isle.rotation.y = _yaw
	if _last >= 0:
		var part := clampf(_age / RISE, 0.0, 1.0)
		var tall := maxf(0.05, sin(part * PI * 0.5) + sin(part * PI) * 0.25)
		_models[_last].scale = Vector3(1, tall, 1)
	for node in _sails:
		if node.visible:
			# They always face the viewer, and run down slowly.
			node.rotation = Vector3(0, -_yaw, 0)
			var left := maxf(0.0, SPIN - _age)
			node.rotation.z = left * left * 1.2
			node.position = _sail_place(node.position)
	_mark.visible = picked >= 0
	_ghost.visible = picked >= 0
	if picked >= 0:
		_dress(_ghost, picked, kind())
		_mark.position = place_of(picked) + Vector3(0, Pieces.TOP + 0.03, 0)
	_over.queue_redraw()


## Sails hang in front of their mill, wherever the front is now.
func _sail_place(at: Vector3) -> Vector3:
	for i in tiles.size():
		if tiles[i] == 1:
			var middle := place_of(i)
			if Vector2(at.x - middle.x, at.z - middle.z).length() < 0.6:
				return middle + Vector3(0, Pieces.TOP + 0.84, 0) + Vector3(0, 0, 0.32).rotated(Vector3.UP, -_yaw)
	return at


func to_screen(at: Vector3) -> Vector2:
	var seen := _camera.transform.affine_inverse() * at.rotated(Vector3.UP, _yaw)
	return get_viewport().get_visible_rect().size / 2.0 + Vector2(seen.x, -seen.y) * _pixels


## The nearest land to a finger.
func square_at(point: Vector2) -> int:
	var best := -1
	var least := _pixels * 0.98
	for i in land.size():
		var far := (to_screen(place_of(i) + Vector3(0, Pieces.TOP, 0)) - point) / Vector2(1.0, sin(deg_to_rad(PITCH)))
		if far.length() < least:
			least = far.length()
			best = i
	return best


func _unhandled_input(event: InputEvent) -> void:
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
			if square < 0 or over:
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
		_tag(to_screen(place_of(picked) + Vector3(0, 2.75, 0)), "%+d" % points if points != 0 else "0", _pixels * 0.56)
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
		if tiles[other] == 3 and Logic.has_beside(tiles, near, other, now) or now == 3 and tiles[other] in counted:
			continue
		counted.append(tiles[other])
		var worth := _between(now, tiles[other])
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
		return
	var now := kind()
	var card := Rect2(_panel.position, Vector2(156, PANEL))
	Shapes.bar(_desk, card, 24.0, Ui.ACCENT)
	_sign(card.get_center() - Vector2(0, 18), now, 92.0, Color.BLACK)
	Kit.write(_desk, Vector2(card.get_center().x, card.end.y - 26), Logic.NAMES[now], 30, Color.BLACK)
	var middle := Rect2(card.end.x + 14, _panel.position.y, _panel.size.x - 156 - 14 - 118, PANEL)
	Shapes.bar(_desk, middle, 24.0, Color(0.13, 0.13, 0.13))
	var rules: Array = Logic.RULES[now]
	Kit.write(_desk, Vector2(middle.get_center().x, middle.position.y + 24), "Every wood it joins" if now == 2 else "Each new kind beside it" if now == 3 else "Likes beside it", 26, Color(0.8, 0.8, 0.8))
	for i in rules.size():
		var x := middle.position.x + middle.size.x * (i + 0.5) / rules.size()
		var bad: bool = rules[i][1] < 0
		_sign(Vector2(x, middle.position.y + 78), rules[i][0], 58.0, Color(0.62, 0.62, 0.62) if bad else Color.WHITE)
		Kit.write(_desk, Vector2(x, middle.end.y - 34), "%+d" % rules[i][1], 36, Color(0.75, 0.75, 0.75) if bad else Color.WHITE)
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
