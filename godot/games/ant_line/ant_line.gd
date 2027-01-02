extends Node2D
## Ant Line: a picture made of crumbs. Send a row of ants from a nest: each ant
## takes one crumb of its sign that lies open and carries it home. Ants that find
## none wait on a leaf, and there are only a few leaves.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Signs := preload("res://shared/signs.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/ant_line/logic.gd")
const Ants := preload("res://games/ant_line/ants.gd")
const Stamp := preload("res://games/hex_heaps/stamp.gd")

const NONE := -1
const BACK := -2  # a hint to undo
const PACE := 620.0  # pixels an ant walks in a second
const APART := 0.075  # seconds between two ants
const NESTS := 196.0  # height of the nests and their stones
const LEAVES := 84.0
const WORDS := ["Tap a nest. Its ants fetch their own sign", "They come from below, to crumbs that lie open", "Ants without a crumb wait on a leaf", "A frame means: all of them find a crumb", "The small stone shows who comes next"]

var level := 1
var board := {}
var state := {}
var won := false
var hinted := 0

var hud := Hud.new()

var _trail: Array = []
var _seen := PackedInt32Array()  # the picture as shown: crumbs go when an ant has them
var _walkers: Array = []  # see _launch()
var _clock := 0.0
var _last_start := 0.0
var _last_pick := 0.0
var _finds: Array = []  # for each nest how many of its front row find a crumb
var _pop := PackedFloat32Array()  # seconds since a nest sent a row
var _no := NONE
var _no_for := 0.0
var _hint := NONE
var _mind := {}
var _ending := 0.0
var _cursor := 0
var _show_cursor := false

var _seen_room := Rect2()
var _cell := 47.0
var _rect := Rect2()
var _nests := PackedVector2Array()  # the hole of each
var _leaves := PackedVector2Array()
var _moving := true
var _crumbs: Array = []  # stamps, by sign and kind
var _small: Array = []  # a crumb on the move, as a mesh
var _rows: Array = []  # a mesh for each row of the picture, or null
var _heap: Array = []
var _stone: ArrayMesh
var _dull: ArrayMesh
var _little: ArrayMesh
var _frame: ArrayMesh
var _leaf: ArrayMesh
var _patch: ArrayMesh
var _ground := Node2D.new()
var _kit := Kit.new()


func _ready() -> void:
	Shapes.prepare(self)
	_ground.show_behind_parent = true
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	hud.setup(self, "ant_line", "ANT LINE", WORDS[0])
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("ant_line") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	board = Logic.make(level)
	state = Logic.start(board)
	won = false
	hinted = 0
	_trail = []
	_cursor = 0
	_kit.reset()
	_still()
	hud.title.text = "PICTURE %d" % level
	hud.show_hint(WORDS[level - 1] if level <= WORDS.size() else "", 9999.0)
	_seen_room = Rect2()  # another picture has another size
	refresh()


## Shows everything as it is, with no ant on its way.
func _still() -> void:
	_seen = state.cells.duplicate()
	_walkers = []
	_clock = 0.0
	_last_start = 0.0
	_last_pick = 0.0
	_pop.resize(board.nests.size())
	_pop.fill(1.0)
	_no = NONE
	_hint = NONE
	_mind = {}
	_rows = []
	_rows.resize(board.tall)
	_count()


func _count() -> void:
	hud.message.text = "All carried home!" if state.left == 0 else "1 crumb left" if state.left == 1 else "%d crumbs left" % state.left
	_finds = []
	for nest: int in board.nests.size():
		var row := Logic.front(board, state, nest)
		var found := []
		if not row.is_empty() and not Logic.open_crumbs(board, state, row[0]).is_empty():
			Logic._gather(board, Logic.copy(state), [row[0], row[1], NONE, nest], found)
		_finds.append(found.size())
	_moving = true


# --- Rules ----------------------------------------------------------------------

## Sends the front row of a nest. False when it has none, or no leaf is free.
func send(nest: int) -> bool:
	if won or nest < 0:
		return false
	var row := Logic.front(board, state, nest)
	if row.is_empty():
		hud.play("tick", 0.7)
		hud.show_hint("This nest is empty", 4.0)
		return false
	var before := Logic.copy(state)
	var story: Variant = Logic.send(board, state, nest)
	if story == null:
		_no = nest
		_no_for = 0.35
		hud.play("bad", 1.2)
		hud.buzz(40)
		hud.show_hint("Not all find a crumb, and no leaf is free", 6.0)
		_moving = true
		return false
	_trail.append(before)
	_hint = NONE
	_mind = {}
	_pop[nest] = 0.0
	_launch(story, nest, before)
	hud.play("tap", 1.1)
	hud.buzz(14)
	_count()
	if level > WORDS.size():
		hud.show_hint("", 0.0)
	if state.left == 0:
		won = true
		_ending = 0.25
		hud.show_hint("", 0.0)
	elif not range(board.nests.size()).any(_can_go):
		hud.show_hint("No row can go now. Undo a few", 9999.0)
	return true


func _can_go(nest: int) -> bool:
	var row := Logic.front(board, state, nest)
	return not row.is_empty() and (state.waiting.size() < board.leaves or Logic.send(board, Logic.copy(state), nest) != null)


func undo() -> void:
	if won:
		return
	if _trail.is_empty():
		hud.play("tick", 0.7)
		return
	state = _trail.pop_back()
	_still()
	hud.play("whoosh", 1.2)
	hud.show_hint("", 0.0)


func clear() -> void:
	if won or _trail.is_empty():
		return
	_trail.append(Logic.copy(state))
	state = Logic.start(board)
	_still()
	hud.play("whoosh", 0.8)
	hud.show_hint("", 0.0)


## The first press shows what to do, the second does it.
func hint() -> void:
	if won or not _mind.is_empty():
		return
	if _hint == BACK:
		undo()
		return
	if _hint != NONE:
		send(_hint)
		return
	hinted += 1
	hud.play("tick", 1.3)
	_mind = Logic.thought(board, state)


func _ponder() -> void:
	Logic.ponder(board, _mind)
	if not _mind.done and _mind.seen.size() < 500:
		return
	_hint = BACK if _mind.path.is_empty() else _mind.path[0]
	_mind = {}
	_moving = true
	hud.show_hint("This will not work out. Hint again to undo" if _hint == BACK else "Send this row. Hint again to do it", 9999.0)


func rating() -> int:
	return 3 if hinted == 0 else 2 if hinted <= 2 else 1


func _finish() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "%d rows of ants, and no hints" % board.answer.size() if _kit.stars == 3 else "Three stars: no hints")


# --- Ants on their way ------------------------------------------------------------

## Gives every crumb in `story` an ant: {start, pick, home: seconds, cell, out and
## back: the way there and home, far_out, far_back: lengths}. Ants that will wait
## walk to their leaf and have no cell.
func _launch(story: Array, nest: int, before: Dictionary) -> void:
	var cells: PackedInt32Array = before.cells.duplicate()
	for one: Array in story:
		var inside := _way_in(cells, one[0])
		var back := inside.duplicate()
		back.reverse()
		back.append(_nests[one[2]])
		var out := PackedVector2Array([_nests[one[2]] if one[1] == NONE else _leaves[one[1]]])
		out.append_array(inside)
		cells[one[0]] = NONE
		var far := _length(out)
		_last_start = maxf(_clock, _last_start + APART)
		# Nobody walks over a crumb that the one in front has not taken yet.
		_last_pick = maxf(_last_start + far / PACE, _last_pick + 0.03)
		_last_start = _last_pick - far / PACE
		var long := _length(back)
		_walkers.append({"start": _last_start, "pick": _last_pick, "home": _last_pick + long / PACE, "cell": one[0], "sign": before.cells[one[0]], "out": out, "back": back, "far_out": far, "far_back": long})
	for group: Array in state.waiting:
		if group[3] == nest and not before.waiting.any(func(old: Array) -> bool: return old[2] == group[2]):
			for i in mini(group[1], 4):
				var out := PackedVector2Array([_nests[nest], _leaves[group[2]]])
				var from := _clock + (story.size() + i) * APART
				_walkers.append({"start": from, "pick": from + _length(out) / PACE, "home": 0.0, "cell": NONE, "sign": group[0], "out": out, "back": out, "far_out": _length(out), "far_back": 1.0})


## From the open side below, through empty places, to a crumb.
func _way_in(cells: PackedInt32Array, to: int) -> PackedVector2Array:
	var wide: int = board.wide
	var from := {to: NONE}
	var open := [to]
	var end := to
	while not open.is_empty():
		var at: int = open.pop_front()
		if at + wide >= cells.size():
			end = at
			break
		for next: int in [at + wide, at - 1 if at % wide > 0 else NONE, at + 1 if at % wide < wide - 1 else NONE, at - wide]:
			if next >= 0 and not from.has(next) and cells[next] == NONE:
				from[next] = at
				open.append(next)
	var line := PackedVector2Array([_middle(end) + Vector2(0, _cell * 0.9)])
	while end != NONE:
		line.append(_middle(end))
		end = from[end]
	# It stops in front of the crumb, not on it.
	line[-1] = line[-1].move_toward(line[-2], _cell * 0.45)
	return line


static func _length(line: PackedVector2Array) -> float:
	var far := 0.0
	for i in line.size() - 1:
		far += line[i].distance_to(line[i + 1])
	return far


func advance(delta: float) -> void:
	if not _mind.is_empty():
		_ponder()
	if _no_for > 0.0:
		_no_for -= delta
		_moving = true
	for nest in _pop.size():
		if _pop[nest] < 0.3:
			_pop[nest] += delta
			_moving = true
	if not _walkers.is_empty():
		_clock += delta
		_moving = true
		for one: Dictionary in _walkers.duplicate():
			if one.cell != NONE and _clock >= one.pick and _seen[one.cell] != NONE:
				_seen[one.cell] = NONE
				_rows[one.cell / board.wide] = null
				hud.play("tick", 1.0 + 0.5 * (1.0 - float(one.cell) / _seen.size()))
			if _clock >= maxf(one.pick, one.home):
				_walkers.erase(one)
				if _walkers.is_empty():
					hud.play("good", 1.0)
	elif won and _ending > 0.0:
		_ending -= delta
		if _ending <= 0.0:
			_kit.celebrate(rating())
	_kit.advance(delta)


func resumed() -> void:
	var was := _moving
	_place(_kit.place(hud.area()), false)
	_moving = was  # it is drawn again anyway


# --- Input ----------------------------------------------------------------------

func _nest_at(point: Vector2) -> int:
	if point.y < _nests[0].y - 60.0 or point.y > _nests[0].y + NESTS - 40.0:
		return NONE
	var gap := _nests[1].x - _nests[0].x
	var at := roundi((point.x - _nests[0].x) / gap)
	return at if at >= 0 and at < _nests.size() else NONE


func _unhandled_input(event: InputEvent) -> void:
	if _kit.key(event) or won:
		return
	if event is InputEventScreenTouch:
		if not event.pressed:
			return
		_show_cursor = false
		_moving = true
		var nest := _nest_at(event.position)
		if nest != NONE:
			send(nest)
		elif _rect.grow(20.0).has_point(event.position) or event.position.y > _rect.end.y and event.position.y < _nests[0].y:
			hud.play("tick", 0.7)
			hud.show_hint("Tap a nest to send its ants", 4.0)
	elif event.is_action_pressed("ui_accept"):
		_show_cursor = true
		_moving = true
		send(_cursor)
	else:
		var way := Kit.way(event)
		if way != Vector2i.ZERO:
			_show_cursor = true
			_moving = true
			_cursor = posmod(_cursor + way.x + way.y, board.nests.size())
			hud.play("tick", 1.0)


# --- Places ---------------------------------------------------------------------

func refresh() -> void:
	var room := hud.area()
	if room != _seen_room:
		var first := _seen_room == Rect2()
		_seen_room = room
		if not first and not _walkers.is_empty():  # their ways are for the old screen
			_walkers = []
			_seen = state.cells.duplicate()
		_place(_kit.place(room))
	if _moving:
		_moving = false
		queue_redraw()


func _place(room: Rect2, fresh := true) -> void:
	var space := Rect2(room.position, room.size - Vector2(0, NESTS + LEAVES + 30.0))
	_cell = minf(minf((space.size.x - 56.0) / board.wide, (space.size.y - 30.0) / board.tall), 66.0)
	var size := Vector2(board.wide, board.tall) * _cell
	var spare := room.size.y - size.y - NESTS - LEAVES - 54.0
	_rect = Rect2(Vector2(room.get_center().x - size.x / 2.0, room.position.y + 26.0 + spare * 0.45), size)
	var wide := minf(room.size.x, 760.0)
	var many: int = board.nests.size()
	_nests.clear()
	for nest in many:
		_nests.append(Vector2(room.get_center().x + (nest - (many - 1) / 2.0) * wide / many, room.end.y - NESTS + 44.0))
	_leaves.clear()
	var each := minf(wide / board.leaves, 190.0)
	var high := lerpf(_rect.end.y, _nests[0].y - 40.0, 0.5)
	for leaf: int in board.leaves:
		_leaves.append(Vector2(room.get_center().x + (leaf - (board.leaves - 1) / 2.0) * each, high))
	_crumbs = []
	_small = []
	for sign in Signs.COUNT:
		if not board.cells.has(sign):
			_crumbs.append([])
			_small.append(null)
			continue
		_crumbs.append(range(Ants.KINDS).map(func(kind: int) -> Stamp: return Ants.crumb(sign, kind, _cell)))
		_small.append(Ants.crumb(sign, 0, _cell * 0.72).mesh())
	_rows = []
	_rows.resize(board.tall)
	while _heap.size() < many:  # they look the same on every level
		_heap.append(Ants.nest(50.0, _heap.size()))
	var stone := Vector2(wide / many - 14.0, 66.0).min(Vector2(140, 66))
	_stone = Ants.stone(stone, Color(0.9, 0.9, 0.9))
	_dull = Ants.stone(stone, Color(0.36, 0.36, 0.36))
	_little = Ants.stone(Vector2(88, 40), Color(0.24, 0.24, 0.24))
	_frame = Ants.frame(stone + Vector2(12, 14))
	_leaf = Ants.leaf(Vector2(each - 16.0, 84.0))
	_patch = Ants.patch(_rect, _cell)
	_ground.queue_redraw()
	if fresh:
		_moving = true


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func _middle(at: int) -> Vector2:
	return _rect.position + Vector2(at % board.wide + 0.5, at / board.wide + 0.5) * _cell


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	var best := NONE
	for nest: int in _finds.size():
		if _finds[nest] > 0 and (best == NONE or _finds[nest] > _finds[best]):
			best = nest
	return [] if best == NONE else [_nests[best] + Vector2(0, 70)]


# --- Drawing --------------------------------------------------------------------

func _draw_ground() -> void:
	if _patch == null:
		return
	_ground.draw_mesh(_patch, null)
	for at in _leaves:
		_ground.draw_mesh(_leaf, null, Transform2D(0.0, at))
	for nest in _nests.size():
		_ground.draw_mesh(_heap[nest], null, Transform2D(0.0, _nests[nest]))


## The crumbs of one row as one mesh, made again when one of them goes.
func _row(y: int) -> ArrayMesh:
	if _rows[y] == null:
		var all := Stamp.new()
		for x: int in board.wide:
			var at: int = y * board.wide + x
			if _seen[at] != NONE:
				all.add(_crumbs[_seen[at]][(x * 7 + y * 5 + x * y) % Ants.KINDS], Transform2D(0.0, _middle(at)))
		_rows[y] = all.mesh()
	return _rows[y]


func _draw() -> void:
	if _patch == null:
		return
	for y: int in board.tall:
		var made := _row(y)
		if made.get_surface_count() > 0:
			draw_mesh(made, null)
	for group: Array in state.waiting:
		_draw_waiting(group)
	for nest: int in board.nests.size():
		_draw_nest(nest)
	for one: Dictionary in _walkers:
		if _clock >= one.start:
			_draw_walker(one)


func _draw_waiting(group: Array) -> void:
	var at := _leaves[group[2]]
	# A few of them sit there, feelers moving while anything moves.
	for i in mini(group[1], 3):
		Ants.draw(self, at + Vector2(-38.0 + i * 38.0, 20.0 if i % 2 else -22.0), -1.2 + i * 0.5, 0.0, 34.0)
	Shapes.bar(self, Rect2(at - Vector2(42, 21), Vector2(84, 42)), 20.0, Color(0.02, 0.02, 0.02))
	Signs.draw(self, group[0], at - Vector2(18, 0), 15.0, Color.WHITE)
	Kit.write(self, at + Vector2(19, 0), str(group[1]), 32, Color.WHITE)


func _draw_nest(nest: int) -> void:
	var at := _nests[nest]
	if nest == _no and _no_for > 0.0:
		at.x += sin(_no_for * 50.0) * 6.0
	var row := Logic.front(board, state, nest)
	if row.is_empty():
		return
	# Two guards look out while somebody is at home.
	Ants.draw(self, at + Vector2(-15, -8), -2.0, 0.0, 30.0)
	Ants.draw(self, at + Vector2(17, -4), -0.9, 0.0, 30.0)
	var stone := at + Vector2(0, 72)
	var bright: bool = _finds[nest] > 0
	if _pop[nest] < 0.3:
		stone.y -= sin(_pop[nest] / 0.3 * PI) * 10.0
	draw_mesh(_stone if bright else _dull, null, Transform2D(0.0, stone))
	if _finds[nest] == row[1] or _hint == nest or _show_cursor and _cursor == nest:
		var big := 1.0 if _hint != nest and not (_show_cursor and _cursor == nest) else 1.07
		draw_mesh(_frame, null, Transform2D(0.0, Vector2(big, big), 0.0, stone + Vector2(0, 2)), Ui.ACCENT)
	var ink := Color.BLACK if bright else Color.WHITE
	Signs.draw(self, row[0], stone - Vector2(26, 0), 20.0, ink)
	Kit.write(self, stone + Vector2(25, 0), str(row[1]), 40, ink)
	var next := Logic.front(board, state, nest, 1)
	if not next.is_empty():
		var below := at + Vector2(0, 128)
		draw_mesh(_little, null, Transform2D(0.0, below))
		Signs.draw(self, next[0], below - Vector2(17, 0), 12.0, Color(0.9, 0.9, 0.9))
		Kit.write(self, below + Vector2(17, 0), str(next[1]), 26, Color(0.9, 0.9, 0.9))
	if _hint == nest:
		var tip := at + Vector2(0, -38)
		for part: Array in [[30.0, Color.BLACK], [20.0, Ui.ACCENT]]:
			Kit.three(self, tip + Vector2(-part[0], -part[0] * 0.9 - 6), tip + Vector2(part[0], -part[0] * 0.9 - 6), tip + Vector2(0, part[0] * 0.5 - 6), part[1])


func _draw_walker(one: Dictionary) -> void:
	var there: bool = _clock < one.pick
	var far: float = (_clock - one.start) / (one.pick - one.start) * one.far_out if there else (_clock - one.pick) / maxf(one.home - one.pick, 0.01) * one.far_back
	var line: PackedVector2Array = one.out if there else one.back
	var i := 0
	var at := line[0]
	var rest := far
	while i < line.size() - 2 and rest > line[i].distance_to(line[i + 1]):
		rest -= line[i].distance_to(line[i + 1])
		i += 1
	at = line[i].move_toward(line[i + 1], rest)
	var way := line[i + 1] - line[i]
	# Not one straight file: each keeps a little to its side.
	var side := way.normalized().orthogonal() * (sin(one.start * 91.0) * 7.0)
	Ants.draw(self, at + side, way.angle(), far / 46.0, 46.0)
	if not there and one.cell != NONE:
		draw_mesh(_small[one.sign], null, Transform2D(0.0, at + side + way.normalized() * 24.0))
