extends Node3D
## Pile of 3: a heap of things in a box. Tap one and it goes to the tray; three alike
## leave it. The tray holds seven. What is buried cannot be tapped until it is free,
## and the heap really falls in when something is pulled out of it.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Place := preload("res://shared/stage/place.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Kit := preload("res://shared/level_kit.gd")
const Save := preload("res://shared/save.gd")
const Kinds := preload("res://games/three_of_a_pile/kinds.gd")
const Heap := preload("res://games/three_of_a_pile/heap.gd")
const Pit := preload("res://games/three_of_a_pile/pit.gd")

const ID := "three_of_a_pile"
const NONE := -1
enum {LIES, HELD, GONE}
const TRAY_AT := Vector3(0, 0.34, 5.25)
const SEAT := 1.06  # from one place on the tray to the next
const SMALL := 0.60  # size of a thing on the tray
const FLY := 0.30
const FALL := 0.55  # seconds a thing falls at the start
const POP := 0.32
const MARK := 6.0
const AT_ONCE := 8  # things a hint looks at in one frame
const TRIES := 4  # before it says that there is no way from here
const AROUND := 16.0  # a finger that just misses still takes the thing

var level := 1
var kinds := PackedByteArray()
var at: Array = []  # where each thing lies in the box
var there := PackedByteArray()  # LIES, HELD or GONE
var tray: Array = []
var won := false
var costs := 0  # hints, and times the tray was full
var hud := Hud.new()

var _trail: Array = []
var _plan: Array = []  # an order that clears the heap, while nothing else is taken
var _shown: Array = []  # things on the tray as it is drawn, with those about to go
var _fly := {}  # thing -> [from, seconds]
var _pose := {}  # thing on the tray -> where it is drawn
var _sets: Array = []  # [three things, seconds], seconds below 0 while they still fly
var _drop := 0.0  # seconds since the heap began to fall, or -1 when it lies
var _marks: Array = []
var _mark_for := 0.0
var _search := {}  # a hint on its way: what was seen so far
var _went_back := 0
var _down := Vector2.INF
var _finger := -1
var _cursor := NONE
var _show_cursor := false
var _ending := 0.0
var _streak := 0
var _seen := Rect2()
var _box := Rect2()  # the box on the screen
var _dirty := true  # things are drawn again
var _ink_dirty := true
var _kit := Kit.new()
var _ink := Node2D.new()
var _camera := Camera3D.new()
var _pit := Pit.new()
var _things := Node3D.new()  # a MultiMesh for each kind
var _think := RandomNumberGenerator.new()


func _ready() -> void:
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.basis = Heap.camera()
	_camera.near = 4.0
	_camera.far = 34.0
	add_child(_camera)
	_build()
	add_child(_pit)
	add_child(_things)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.albedo_color = Color(0.68, 0.68, 0.68)
	paint.roughness = 0.42
	paint.metallic_specular = 0.45
	paint.set_meta("real", true)  # shared/stage/place.gd leaves it as it is
	for kind in Kinds.COUNT:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = Kinds.make(kind, Ui.ACCENT)
		many.instance_count = 48
		many.visible_instance_count = 0
		many.custom_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 14, 14))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = paint
		_things.add_child(node)
	Shapes.prepare(_ink)
	_ink.draw.connect(_draw_ink)
	add_child(_ink)
	hud.setup(self, ID, "PILE OF 3", "Tap three alike")
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", restart, KEY_R]])
	_kit.finished.connect(_done)
	add_child(_kit)
	deal(Save.best(ID) + 1)
	Scenes.set_up(self)
	for node in get_children():  # sharper shadows, as all is small and near
		if node is DirectionalLight3D:
			node.directional_shadow_max_distance = 34.0
			node.shadow_normal_bias = 1.0
			node.shadow_bias = 0.04


## The table, the box and the tray, all of wood.
func _build() -> void:
	var table := MeshInstance3D.new()
	table.mesh = PlaneMesh.new()
	table.mesh.size = Vector2(60, 60)
	table.material_override = _wood(0.13, false, 2.3)
	table.position.y = -0.22
	table.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(table)
	var half: Vector2 = Pit.HALF
	var felt := _wood(0.15, false, 0.0, true)
	var rim := _wood(0.42, false)
	var pale := _wood(0.46, true)
	_block(Vector3(half.x * 2.0 + 0.4, 0.2, half.y * 2.0 + 0.4), Vector3(0, -0.1, 0), felt).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s: float in [-1.0, 1.0]:
		_block(Vector3(0.34, 1.1, half.y * 2.0 + 0.96), Vector3(s * (half.x + 0.17), 0.33, 0.14), rim)
	_block(Vector3(half.x * 2.0, 1.1, 0.34), Vector3(0, 0.33, -half.y - 0.17), pale)
	# Low and broad in front, to see in over it; the number left is written on it.
	_block(Vector3(half.x * 2.0, 0.72, 0.62), Vector3(0, 0.14, half.y + 0.31), pale)
	# The tray has a hollow for each of the seven.
	_block(Vector3(SEAT * Heap.SEATS + 0.34, 0.34, 1.52), Vector3(0, -0.05, TRAY_AT.z), pale)
	for i in Heap.SEATS:
		_block(Vector3(SEAT - 0.12, 0.06, 1.22), Vector3(_seat(i).x, 0.13, TRAY_AT.z), felt).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _wood(tint: float, along_x: bool, board := 0.0, cloth := false) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://games/three_of_a_pile/planks.gdshader")
	paint.set_shader_parameter("relief", Place.Relief)
	paint.set_shader_parameter("drifts", Place.Drifts)
	paint.set_shader_parameter("tint", tint)
	paint.set_shader_parameter("along_x", along_x)
	paint.set_shader_parameter("board", board)
	paint.set_shader_parameter("cloth", 1.0 if cloth else 0.0)
	return paint


func _block(size: Vector3, place: Vector3, paint: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = Kinds.rounded(size, 0.05)
	node.material_override = paint
	node.position = place
	add_child(node)
	return node


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var heap := Heap.deal(level)
	kinds = heap.kinds
	at = heap.at
	there = PackedByteArray()
	there.resize(kinds.size())
	tray = []
	won = false
	costs = 0
	_think.seed = level
	_trail.clear()
	_plan = []
	_ending = 0.0
	_streak = 0
	_cursor = NONE
	_snap()
	_drop = 0.0
	_pit.clear()
	_kit.reset()
	hud.message.text = "Heap %d" % level
	hud.show_hint(_words(), 999.0)


func _words() -> String:
	match level:
		1:
			return "Tap three alike"
		2:
			return "The tray holds seven things"
		4:
			return "Take the top ones to see what is below"
		6:
			return "Undo is free when the tray gets full"
	return ""


## Draws everything where it belongs, with nothing on its way.
func _snap() -> void:
	_shown = tray.duplicate()
	_fly.clear()
	_pose.clear()
	_sets.clear()
	_marks = []
	_mark_for = 0.0
	_search = {}
	_finger = -1
	_drop = -1.0
	for i in _shown.size():
		_pose[_shown[i]] = _home(i, kinds[_shown[i]])
	_dirty = true
	_ink_dirty = true


## Bodies for all that lies in the box, asleep.
func _lay() -> void:
	_drop = -1.0
	_pit.clear()
	for i in kinds.size():
		if there[i] == LIES:
			_pit.put(i, kinds[i], at[i])
	_dirty = true


# --- Rules ----------------------------------------------------------------------

func stars_now() -> int:
	return clampi(3 - costs, 1, 3)


func left() -> int:
	return there.count(LIES)


func full() -> bool:
	return tray.size() >= Heap.SEATS


## Takes a thing out of the box. The caller has made sure that it can be seen.
func take(i: int) -> bool:
	if won or i < 0 or there[i] != LIES:
		return false
	if full():
		hud.play("hit", 0.8)
		hud.show_hint("The tray is full. Undo is free", 999.0)
		return false
	if _drop >= 0.0:
		_lay()
	_trail.append([_written(), there.duplicate(), tray.duplicate(), _plan.duplicate()])
	if not _plan.is_empty() and _plan[0] == i:
		_plan.pop_front()
	else:
		_plan = []
	_marks.erase(i)
	_search = {}
	there[i] = HELD
	_fly[i] = [at[i], 0.0]
	_pit.take(i)
	# It goes beside those like it.
	var to := tray.size()
	for k in tray.size():
		if kinds[tray[k]] == kinds[i]:
			to = k + 1
	var before: int = tray[to] if to < tray.size() else NONE
	tray.insert(to, i)
	var shown := _shown.find(before) if before != NONE else -1
	_shown.insert(shown if shown >= 0 else _shown.size(), i)
	var alike: Array = tray.filter(func(one: int) -> bool: return kinds[one] == kinds[i])
	hud.buzz(10)
	if alike.size() == 3:
		for one: int in alike:
			tray.erase(one)
			there[one] = GONE
		_sets.append([alike, -FLY - 0.06])
		_streak += 1
		hud.play("good", 0.95 + 0.06 * mini(_streak, 10))
	else:
		hud.play("tap", 0.95 + 0.12 * alike.size())
	_dirty = true
	_ink_dirty = true
	if left() == 0 and tray.is_empty():
		won = true
		_ending = FLY + POP + 0.25
		hud.show_hint("", 0.0)
	elif full():
		costs += 1
		_streak = 0
		hud.play("bad", 1.0)
		hud.buzz(40)
		hud.show_hint("The tray is full. Undo is free", 999.0)
	elif tray.size() == Heap.SEATS - 1:
		hud.show_hint("Only one place is left on the tray", 4.0)
	elif level > 1 or there.count(GONE) > 0:
		hud.show_hint("", 0.0)
	return true


## Where all lie, in few bytes, for undo.
func _written() -> PackedFloat32Array:
	var all := PackedFloat32Array()
	for i in kinds.size():
		if there[i] == LIES:
			var pose: Transform3D = at[i]
			var turn := pose.basis.get_rotation_quaternion()
			all.append_array([i, pose.origin.x, pose.origin.y, pose.origin.z, turn.x, turn.y, turn.z, turn.w])
	return all


func undo() -> void:
	if won:
		return
	if _trail.is_empty():
		hud.play("tick", 0.7)
		return
	_back()
	hud.play("tick", 0.8)
	hud.show_hint("", 0.0)


func _back() -> void:
	var last: Array = _trail.pop_back()
	var all: PackedFloat32Array = last[0]
	for n in range(0, all.size(), 8):
		at[int(all[n])] = Transform3D(Basis(Quaternion(all[n + 4], all[n + 5], all[n + 6], all[n + 7]).normalized()), Vector3(all[n + 1], all[n + 2], all[n + 3]))
	there = last[1]
	tray = last[2]
	_plan = last[3]
	_streak = 0
	_snap()
	_lay()


## The thing to take next on a way that clears the heap, or NONE.
func next_step(tries := 6) -> int:
	if won or full():
		return NONE
	if _plan.is_empty():
		_plan = Heap.solve(kinds, at, there, tray, _think, tries)
	return _plan[0] if not _plan.is_empty() else NONE


## Shows what to take. From a dead end it goes back first.
func hint() -> void:
	if won:
		return
	if _drop >= 0.0:
		_lay()
	hud.play("good", 0.9)
	if not _search.is_empty() or not _marks.is_empty():
		return
	costs += 1
	_ink_dirty = true
	_went_back = 0
	_begin_search()


## Looking through a big heap takes too long for one frame.
func _begin_search() -> void:
	while full():
		_back()
		_went_back += 1
	_search = {"found": {}, "next": 0, "tries": 0}


func _look_on() -> void:
	if _search.next < kinds.size():
		Heap.add_looks(_search.found, kinds, at, there, _search.next, mini(_search.next + AT_ONCE, kinds.size()))
		_search.next += AT_ONCE
		if _search.next >= kinds.size():
			Heap.sort_looks(_search.found)
		return
	_plan = Heap.solve_looks(_search.found, kinds, there, tray, _think, 1)
	_search.tries += 1
	if _plan.is_empty():
		if _search.tries >= TRIES:
			_search = {}
			if not _trail.is_empty():
				_back()
				_went_back += 1
				_begin_search()
		return
	var seen := {}
	for key: Vector2i in _search.found:
		var top: int = _search.found[key][0][1]
		seen[top] = seen.get(top, 0) + 1
	_search = {}
	_marks = [_plan[0]]
	for i: int in _plan.slice(1, 3):
		if kinds[i] != kinds[_plan[0]] or seen.get(i, 0) < Heap.SEEN:
			break
		_marks.append(i)
	_mark_for = MARK
	_ink_dirty = true
	hud.show_hint("Went back %d. Now take this" % _went_back if _went_back > 0 else "Take these" if _marks.size() > 1 else "Take this one", 5.0)


## The thing under a point of the screen, or NONE.
func pick(point: Vector2) -> int:
	for way: Vector2 in [Vector2.ZERO, Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var from := _camera.project_ray_origin(point + way * AROUND)
		var line := -_camera.basis.z
		var near := INF
		var found := NONE
		for i in kinds.size():
			if there[i] != LIES:
				continue
			var pose: Transform3D = at[i]
			var away := from - pose.origin
			if (away - line * away.dot(line)).length() > Kinds.reach(kinds[i]):
				continue
			var t := Kinds.meet(kinds[i], away * pose.basis, line * pose.basis)
			if t < near:
				near = t
				found = i
		if found != NONE:
			return found
	return NONE


func advance(delta: float) -> void:
	_kit.advance(delta)
	if not _search.is_empty():
		_look_on()
	if _drop >= 0.0:
		_drop += delta
		_dirty = true
		if _drop > FALL + 0.55:
			_lay()
			hud.play("hit", 0.6)
	if _pit.follow(at, delta):
		_dirty = true
		_ink_dirty = _ink_dirty or not _marks.is_empty() or _show_cursor
	for i: int in _fly.keys():
		_fly[i][1] += delta
		_dirty = true
		if _fly[i][1] >= FLY:
			_pose[i] = _home(_shown.find(i), kinds[i])
			_fly.erase(i)
	# Those on the tray move up when others go.
	for k in _shown.size():
		var i: int = _shown[k]
		if _pose.has(i) and not _fly.has(i):
			var home := _home(k, kinds[i])
			if _pose[i].origin.distance_squared_to(home.origin) > 0.00001:
				_pose[i].origin = _pose[i].origin.lerp(home.origin, 1.0 - exp(-delta * 18.0))
				_dirty = true
	for n in range(_sets.size() - 1, -1, -1):
		var before: float = _sets[n][1]
		_sets[n][1] += delta
		_dirty = true
		if before < 0.0 and _sets[n][1] >= 0.0:
			hud.play("great", 0.9 + 0.05 * mini(_streak, 10))
			hud.buzz(25)
			hud.burst(_camera.unproject_position(_seat(_shown.find(_sets[n][0][1]))), Ui.ACCENT, 18)
		if _sets[n][1] >= POP:
			for i: int in _sets[n][0]:
				_shown.erase(i)
				_pose.erase(i)
				_fly.erase(i)
			_sets.remove_at(n)
	if _mark_for > 0.0:
		_mark_for -= delta
		_ink_dirty = true
		if _mark_for <= 0.0:
			_marks = []
	if _ending > 0.0:
		_ending -= delta
		if _ending <= 0.0:
			_kit.celebrate(stars_now())


func _done() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "%d things%s" % [kinds.size(), "" if _kit.stars == 3 else ". Three stars: no hints, and never a full tray"])


# --- Input ----------------------------------------------------------------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_finger = -1


func resumed() -> void:
	_finger = -1
	_seen = Rect2()
	_dirty = true
	_ink_dirty = true
	if _drop < 0.0:
		_lay()


func _unhandled_input(event: InputEvent) -> void:
	if _kit.key(event):
		return
	if event is InputEventScreenTouch:
		if _show_cursor:
			_show_cursor = false
			_ink_dirty = true
		if event.pressed:
			if _finger < 0 and not won:
				_finger = event.index
				_down = event.position
		elif event.index == _finger:
			_finger = -1
			if event.position.distance_to(_down) < 40.0:
				touch(_down)
		return
	if won:
		return
	if event.is_action_pressed("ui_accept"):
		if _cursor == NONE or there[_cursor] != LIES:
			_walk(Vector2.ZERO)
		elif _show_cursor:
			var old := _camera.unproject_position(at[_cursor].origin)
			if take(_cursor):
				_cursor = _near(old, Vector2.ZERO)
		_show_cursor = true
		_ink_dirty = true
		return
	var way := Kit.way(event)
	if way != Vector2i.ZERO:
		_walk(Vector2(way))
		_show_cursor = true
		_ink_dirty = true
		hud.play("tick", 1.0)


func touch(point: Vector2) -> void:
	var i := pick(point)
	if i != NONE:
		take(i)


func _walk(way: Vector2) -> void:
	var from := _box.get_center()
	if _cursor != NONE and there[_cursor] == LIES:
		from = _camera.unproject_position(at[_cursor].origin)
	var to := _near(from, way)
	if to != NONE:
		_cursor = to


## The thing that can be seen nearest to a point, in one direction.
func _near(from: Vector2, way: Vector2) -> int:
	var open: Array = []
	for i in kinds.size():
		if there[i] != LIES or way != Vector2.ZERO and i == _cursor:
			continue
		var off := _camera.unproject_position(at[i].origin) - from
		var far := off.length()
		if way != Vector2.ZERO:
			var along := off.dot(way)
			if along < 8.0:
				continue
			far = along + absf(off.dot(way.orthogonal())) * 2.2
		open.append([far, i])
	open.sort()
	for one: Array in open:
		if _spot(one[1]) != Vector2.INF:
			return one[1]
	return NONE


# --- Drawing --------------------------------------------------------------------

func _seat(k: int) -> Vector3:
	return TRAY_AT + Vector3((k - (Heap.SEATS - 1) / 2.0) * SEAT, 0, 0)


## How a thing stands on the tray, so that it is known at once.
func _home(k: int, kind: int) -> Transform3D:
	var turn := Basis(Vector3.RIGHT, -0.75)  # upright ones lean back to be seen
	match kind:
		Kinds.STAR:
			turn = Basis(Vector3.RIGHT, 0.35)
		Kinds.FISH:
			turn = Basis(Vector3.RIGHT, -1.1) * Basis(Vector3.BACK, 0.45)
		Kinds.KEY, Kinds.CRAYON:
			turn = Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.UP, 1.0)
		Kinds.DIE:
			turn = Basis(Vector3.RIGHT, 0.1) * Basis(Vector3.UP, 0.5)
		Kinds.CUP:
			turn = Basis(Vector3.RIGHT, -0.6) * Basis(Vector3.UP, 0.3)
	var long := kind in [Kinds.KEY, Kinds.CRAYON, Kinds.FISH]
	return Transform3D(turn.scaled(Vector3.ONE * SMALL * (0.84 if long else 1.0)), _seat(k) + Vector3(0, 0.22, 0.18))


func refresh() -> void:
	_fit_camera()
	if _dirty:
		_dirty = false
		_draw_things()
	if _ink_dirty:
		_ink_dirty = false
		_ink.queue_redraw()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func _draw_things() -> void:
	var counts := PackedInt32Array()
	counts.resize(Kinds.COUNT)
	var many: Array = _things.get_children().map(func(node: Node) -> MultiMesh: return node.multimesh)
	for i in kinds.size():
		if there[i] != LIES:
			continue
		var pose: Transform3D = at[i]
		if _drop >= 0.0:  # low ones land first
			var t := clampf((_drop - pose.origin.y * 0.09 - (i % 7) * 0.02) / FALL, 0.0, 1.0)
			pose.origin.y += 11.0 * (1.0 - t * t)
			pose.basis = Basis(Vector3(1, 0, 0.5).normalized(), (1.0 - t) * 1.8) * pose.basis
		many[kinds[i]].set_instance_transform(counts[kinds[i]], pose)
		counts[kinds[i]] += 1
	for k in _shown.size():
		var i: int = _shown[k]
		var pose: Transform3D
		if _fly.has(i):
			var t: float = clampf(_fly[i][1] / FLY, 0.0, 1.0)
			var ease := t * t * (3.0 - 2.0 * t)
			pose = _fly[i][0].interpolate_with(_home(k, kinds[i]), ease)
			pose.origin.y += sin(t * PI) * 2.2
		else:
			pose = _pose.get(i, _home(k, kinds[i]))
		for one: Array in _sets:
			if one[1] > 0.0 and one[0].has(i):
				var t: float = one[1] / POP
				var big := (1.0 + 0.5 * sin(minf(t * 1.6, 1.0) * PI)) * (1.0 - smoothstep(0.55, 1.0, t))
				pose.basis = Basis(Vector3.UP, t * 2.0) * pose.basis.scaled(Vector3.ONE * maxf(big, 0.01))
				pose.origin.y += sin(t * PI * 0.5) * 1.0
		many[kinds[i]].set_instance_transform(counts[kinds[i]], pose)
		counts[kinds[i]] += 1
	for kind in Kinds.COUNT:
		many[kind].visible_instance_count = counts[kind]


## The box and the tray fill the room between the bar and the buttons.
func _fit_camera() -> void:
	var room := hud.area()
	if room == _seen:
		return
	_seen = room
	var space := _kit.place(room)
	var view := get_viewport().get_visible_rect().size
	var box := Rect2()
	for i in 8:
		var corner := Vector3(3.95 if i & 1 else -3.95, 1.9 if i & 2 else -0.2, 6.05 if i & 4 else -3.85) * _camera.basis
		var flat := Vector2(corner.x, corner.y)
		box = Rect2(flat, Vector2.ZERO) if i == 0 else box.expand(flat)
	var unit := maxf(box.size.x / space.size.x, box.size.y / space.size.y)
	var off := (space.get_center() - view / 2.0) * unit
	var middle := box.get_center() + Vector2(-off.x, off.y)
	_camera.size = view.x * unit
	_camera.position = _camera.basis * Vector3(middle.x, middle.y, 24.0)
	_camera.force_update_transform()
	var high := _camera.unproject_position(Vector3(-3.84, 0.95, -3.74))
	_box = Rect2(high, _camera.unproject_position(Vector3(3.84, 0.95, 3.74)) - high)
	_ink_dirty = true


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	# The first three alike that can be tapped, from the top.
	var high: Array = range(kinds.size()).filter(func(i: int) -> bool: return there[i] == LIES)
	high.sort_custom(func(a: int, b: int) -> bool: return at[a].origin.y > at[b].origin.y)
	var points := {}
	for i: int in high:
		var point := _spot(i)
		if point == Vector2.INF:
			continue
		if not points.has(kinds[i]):
			points[kinds[i]] = []
		points[kinds[i]].append(point)
		if points[kinds[i]].size() + tray.filter(func(one: int) -> bool: return kinds[one] == kinds[i]).size() >= 3:
			return points[kinds[i]]
	return []


## A point of the screen where a thing can be tapped.
func _spot(i: int) -> Vector2:
	var middle := _camera.unproject_position(at[i].origin)
	var unit := get_viewport().get_visible_rect().size.x / _camera.size
	for far: float in [0.0, 0.25, 0.45, 0.65, 0.85]:
		for k in 8:
			var point := middle + Vector2.from_angle(TAU * k / 8.0) * far * unit
			if pick(point) == i:
				return point
	return Vector2.INF


func _draw_ink() -> void:
	if not _box.has_area() or kinds.is_empty():
		return
	# On the front of the box: how many are left, and the stars.
	var front := _camera.unproject_position(Vector3(0, 0.5, Pit.HALF.y + 0.31)).y
	var black := Color(0.03, 0.03, 0.03)
	_ink.draw_string(ThemeDB.fallback_font, Vector2(_box.position.x + 48.0, front + 12.0), "%d left" % (left() + tray.size()), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, black)
	for i in 3:
		Kit.star(_ink, Vector2(_box.end.x - 140.0 + i * 40.0, front), 18.0, black if i < stars_now() else Color(0, 0, 0, 0.22))
	var unit := get_viewport().get_visible_rect().size.x / _camera.size
	for i: int in _marks:
		_ring(_camera.unproject_position(at[i].origin), unit * (0.86 + 0.07 * sin(_mark_for * 7.0)), Ui.ACCENT)
	if _show_cursor and _cursor != NONE and there[_cursor] == LIES:
		_ring(_camera.unproject_position(at[_cursor].origin), unit * 0.8, Color.WHITE)


func _ring(middle: Vector2, r: float, ink: Color) -> void:
	Shapes.ring(_ink, middle, r + 4.0, 0.24, Color.BLACK)
	Shapes.ring(_ink, middle, r, 0.13, ink)
