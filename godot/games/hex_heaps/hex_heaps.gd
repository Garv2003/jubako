extends Node2D
## Hex Heaps: lay one of three heaps on an empty place. Like tops that touch flow
## together, tile by tile, and ten alike go. It ends when no place is empty.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Signs := preload("res://shared/signs.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/hex_heaps/logic.gd")
const Stamp := preload("res://games/hex_heaps/stamp.gd")

const SQUASH := 0.8  # the board is seen a little from the front
const THICK := 0.16  # of a tile, in radii
const STAGGER := 0.05  # seconds between two tiles that flow
const FLIGHT := 0.26
const VANISH := 0.035  # seconds between two tiles that go
const LIFT := 96.0  # a dragged heap floats above the finger
const DRAG := 14.0
const NONE := -1
const WORDS := ["Drag a heap next to its own sign", "Ten alike on one heap, and they go", "Like tops flow to each other"]

var heaps: Array = []
var offer: Array = []
var score := 0
var laid := 0
var over := false

var rng := RandomNumberGenerator.new()
var hud := Hud.new()

var _seen: Array = []  # the heaps as shown, while tiles still flow
var _story: Array = []  # what is still to be shown
var _clock := 0.0  # seconds into the first part of it
var _shown_score := 0
var _combo := 0
var _before := {}  # everything before the last laying, for undo
var _pick := NONE
var _held := NONE
var _finger := NONE
var _drag := false
var _from := Vector2.ZERO
var _at := Vector2.ZERO
var _hint: Array = []  # [heap, place]
var _fresh := 1.0  # seconds since three new heaps came
var _landed := NONE
var _land_for := 0.0
var _cursor := 9
var _slot := 1
var _show_cursor := false
var _ending := 0.0

var _seen_room := Rect2()
var _r := 76.0
var _centre := Vector2.ZERO
var _tray := Rect2()
var _moving := true
var _body: Array = []  # one stamp for each sign: a tile without its sign
var _face: Array = []  # and only the sign
var _tiles: Array = []  # whole tiles as meshes, for those in flight
var _shade: ArrayMesh
var _mark: ArrayMesh
var _slate: ArrayMesh  # the board and the tray
var _meshes := {}  # slot -> [heap, mesh]
var _ground := Node2D.new()
var _kit := Kit.new()


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_ground)
	_ground.show_behind_parent = true
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	hud.setup(self, "hex_heaps", "HEX HEAPS", WORDS[0])
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", restart, KEY_R]])
	add_child(_kit)
	restart()
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	heaps = Logic.bare()
	# Something to join lies there from the start.
	var signs := [0, 1, 2]
	for at: int in [4, 11, 13]:
		for i in 3:
			heaps[at].append(signs[[4, 11, 13].find(at)])
	score = 0
	laid = 0
	over = false
	_before = {}
	_story = []
	_clock = 0.0
	_shown_score = 0
	_ending = 0.0
	_seen = _copy(heaps)
	offer = Logic.deal(heaps, score, rng)
	_fresh = 0.0
	_cursor = 9
	_slot = 1
	_landed = NONE
	_let_go()
	hud.message.text = "0"
	hud.show_hint(WORDS[0], 9999.0)
	_moving = true


static func _copy(list: Array) -> Array:
	return list.map(func(heap: PackedInt32Array) -> PackedInt32Array: return heap.duplicate())


# --- Rules ----------------------------------------------------------------------

## Lays heap `which` on place `at`.
func lay(which: int, at: int) -> bool:
	if over or which < 0 or at < 0 or offer[which].is_empty():
		return false
	if not heaps[at].is_empty():
		hud.play("hit", 0.8)
		hud.show_hint("Lay it on an empty place", 4.0)
		return false
	_hurry()
	_before = {"heaps": _copy(heaps), "offer": _copy(offer), "score": score, "laid": laid, "random": [rng.seed, rng.state]}
	heaps[at] = offer[which].duplicate()
	_seen[at] = heaps[at].duplicate()
	offer[which] = PackedInt32Array()
	laid += 1
	_landed = at
	_land_for = 0.0
	_story = Logic.settle(heaps, at)
	_clock = -0.12
	_combo = 0
	var combo := 0
	for event: Array in _story:
		if event[0] == Logic.GO:
			combo += 1
			score += event[2] * combo
	if offer.all(func(heap: PackedInt32Array) -> bool: return heap.is_empty()):
		offer = Logic.deal(heaps, score, rng)
		_fresh = 0.0
	hud.play("tap", 0.8)
	hud.buzz(14)
	hud.show_hint(WORDS[laid] if laid < WORDS.size() else "", 9999.0)
	_hint = []
	over = Logic.full(heaps)
	_ending = 0.9
	_moving = true
	return true


## Takes back the last laying, once.
func undo() -> void:
	_let_go()
	if over:
		return
	if _before.is_empty():
		hud.play("tick", 0.7)
		hud.show_hint("Only the last heap can be taken back", 4.0)
		return
	heaps = _before.heaps
	offer = _before.offer
	score = _before.score
	laid = _before.laid
	rng.seed = _before.random[0]
	rng.state = _before.random[1]
	_before = {}
	_story = []
	_seen = _copy(heaps)
	_shown_score = score
	_landed = NONE
	_hint = []
	hud.message.text = str(score)
	hud.play("whoosh", 1.1)
	_moving = true


## Shows a good place first, and lays the heap when asked again.
func hint() -> void:
	if over:
		return
	_let_go()
	if not _hint.is_empty():
		lay(_hint[0], _hint[1])
		return
	_hint = Logic.best(heaps, offer)
	hud.play("tick", 1.3)
	hud.show_hint("This heap goes well here. Hint again to lay it", 9999.0)
	_moving = true


func _let_go() -> void:
	_pick = NONE
	_held = NONE
	_finger = NONE
	_drag = false
	_moving = true


# --- What is shown after a laying ------------------------------------------------

func _length(event: Array) -> float:
	return event[3] * STAGGER + FLIGHT if event[0] == Logic.FLOW else event[2] * VANISH + 0.22


func _start(event: Array) -> void:
	if event[0] == Logic.FLOW:
		_seen[event[1]] = _seen[event[1]].slice(0, -event[3])


func _finish(event: Array) -> void:
	if event[0] == Logic.FLOW:
		for i in event[3]:
			_seen[event[2]].append(event[4])
		return
	_seen[event[1]] = _seen[event[1]].slice(0, -event[2])
	_combo += 1
	_shown_score += event[2] * _combo
	hud.score(_shown_score)
	hud.play("great", 0.9 + _combo * 0.15)
	hud.buzz(35)
	hud.burst(_top_of(event[1]), Ui.ACCENT, 12 + _combo * 4)
	if _combo > 1:
		hud.show_hint("%d heaps at once: points times %d" % [_combo, _combo], 4.0)


## Shows the rest at once, as the next heap is already being laid.
func _hurry() -> void:
	while not _story.is_empty():
		var event: Array = _story.pop_front()
		if _clock <= 0.0:
			_start(event)
		_finish(event)
		_clock = 0.0


func advance(delta: float) -> void:
	if _fresh < 0.5:
		_fresh += delta
		_moving = true
	if _landed != NONE and _land_for < 0.3:
		_land_for += delta
		_moving = true
	if not _story.is_empty():
		_moving = true
		var event: Array = _story[0]
		var was := _clock
		_clock += delta
		if was <= 0.0 and _clock > 0.0:
			_start(event)
		if event[0] == Logic.FLOW:
			for i in event[3]:  # a click for every tile that lands
				var due: float = i * STAGGER + FLIGHT
				if was < due and _clock >= due:
					hud.play("tick", 0.9 + minf(_seen[event[2]].size() + i, 12) * 0.05)
		if _clock >= _length(event):
			_story.pop_front()
			_finish(event)
			_clock = 0.0
			# The next part starts in the same frame, so nothing flickers.
			if not _story.is_empty():
				_clock = 0.0001
				_start(_story[0])
	elif over and _ending > 0.0:
		_ending -= delta
		if _ending <= 0.0:
			hud.finish(score)


func resumed() -> void:
	if _finger != NONE:
		_let_go()
	_meshes.clear()
	_ground.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _finger != NONE:  # no finger stays on the glass
		_let_go()


# --- Input ----------------------------------------------------------------------

func _slot_at(point: Vector2) -> int:
	if not _tray.grow(20.0).has_point(point):
		return NONE
	return clampi(int((point.x - _tray.position.x) / _tray.size.x * 3.0), 0, 2)


func _cell_at(point: Vector2, reach := 1.05) -> int:
	var best := NONE
	var least := _r * reach
	for at in heaps.size():
		var off := (point - _middle(at)) * Vector2(1, 1.0 / SQUASH)
		if off.length() < least:
			least = off.length()
			best = at
	return best


## The empty place under a dragged heap.
func _target() -> int:
	var best := NONE
	var least := _r * 1.25
	for at in heaps.size():
		if heaps[at].is_empty():
			var far := ((_hand() - _middle(at)) * Vector2(1, 1.0 / SQUASH)).length()
			if far < least:
				least = far
				best = at
	return best


func _hand() -> Vector2:
	return _at - Vector2(0, LIFT * clampf(_at.distance_to(_from) / 70.0, 0.0, 1.0))


func tap_slot(which: int) -> void:
	if over:
		return
	if offer[which].is_empty():
		hud.play("tick", 0.7)
		return
	_pick = NONE if _pick == which else which
	hud.play("tick", 1.2 if _pick != NONE else 0.9)
	if _pick != NONE:
		hud.show_hint("Now tap an empty place", 5.0)
	_moving = true


func tap_cell(at: int) -> void:
	if over:
		return
	if _pick == NONE:
		hud.play("tick", 0.7)
		hud.show_hint("Take one of the three heaps first", 4.0)
	elif lay(_pick, at):
		_pick = NONE


func _unhandled_input(event: InputEvent) -> void:
	if _kit.key(event):
		return
	if event is InputEventScreenTouch:
		_show_cursor = false
		_moving = true
		if event.pressed:
			if _finger != NONE or over:
				return
			_from = event.position
			_at = event.position
			_held = _slot_at(event.position)
			var at := _cell_at(event.position)
			if _held != NONE:
				_finger = event.index
			elif at != NONE:
				tap_cell(at)
			elif _pick != NONE:
				_pick = NONE
				hud.play("tick", 0.9)
		elif event.index == _finger:
			_at = event.position
			if _drag:
				var which := _pick
				var at := _target()
				_let_go()
				if at == NONE or not lay(which, at):
					hud.play("tick", 0.8)
			else:
				_finger = NONE
				tap_slot(_held)
		return
	if event is InputEventScreenDrag:
		if event.index == _finger:
			_at = event.position
			_moving = true
			if not _drag and _at.distance_to(_from) > DRAG and not offer[_held].is_empty():
				_drag = true
				_pick = _held
				hud.play("tick", 1.2)
		return
	if _finger != NONE or over:
		return
	if event.is_action_pressed("ui_accept"):
		_show_cursor = true
		if _pick == NONE:
			tap_slot(_slot)
		else:
			tap_cell(_cursor)
			_slot = _next_slot(0)
		return
	var way := Kit.way(event)
	if way == Vector2i.ZERO:
		return
	_show_cursor = true
	_moving = true
	hud.play("tick", 1.0)
	if _pick == NONE:
		_slot = _next_slot(way.x + way.y)
	else:
		_move_cursor(Vector2(way))


## The next heap on that side that is still there.
func _next_slot(way: int) -> int:
	for i in range(0 if way == 0 else 1, 4):
		var which := posmod(_slot + i * (way if way != 0 else 1), 3)
		if not offer[which].is_empty():
			return which
	return _slot


func _move_cursor(way: Vector2) -> void:
	var best := _cursor
	var least := INF
	for at in heaps.size():
		var gap := _middle(at) - _middle(_cursor)
		var along := gap.dot(way)
		if at == _cursor or along < 8.0:
			continue
		var cost := along + 1.8 * absf(gap.dot(way.orthogonal()))
		if cost < least:
			least = cost
			best = at
	_cursor = best


# --- Places ---------------------------------------------------------------------

func refresh() -> void:
	var room := hud.area()
	if room != _seen_room:
		_seen_room = room
		room = _kit.place(room)
		var tray := clampf(room.size.y * 0.235, 190.0, 250.0)
		var space := Rect2(room.position, room.size - Vector2(0, tray + 14.0))
		# Five places across, and room above for what is heaped up.
		_r = minf(space.size.x / 8.15, (space.size.y - 30.0) / (5.0 * sqrt(3.0) * SQUASH + 0.75))
		_centre = space.get_center() + Vector2(0, 0.3 * _r)
		_tray = Rect2(room.position.x, room.end.y - tray, room.size.x, tray)
		if _tray.size.x > 700.0:
			_tray = Rect2(room.get_center().x - 350.0, _tray.position.y, 700.0, tray)
		_make_stamps()
		_ground.queue_redraw()
		_moving = true
	if _moving:
		_moving = false
		queue_redraw()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func _middle(at: int) -> Vector2:
	var cell: Vector2i = Logic.cells[at]
	return _centre + Vector2(cell.x * 1.5, (cell.y + cell.x * 0.5) * sqrt(3.0) * SQUASH) * _r


func _slot_middle(which: int) -> Vector2:
	return _tray.position + Vector2((which + 0.5) / 3.0 * _tray.size.x, _tray.size.y * 0.66)


## How far a tile lies above the one below it. Tall heaps are pressed together.
func _step(many: int) -> float:
	return minf(THICK, 1.5 / maxf(many, 1.0)) * _r


## The middle of the top face of the tile number `k` of a heap of `many`.
func _level(k: int, many: int) -> Vector2:
	return Vector2(0, -(k + 1) * _step(many))


func _top_of(at: int) -> Vector2:
	return _middle(at) + _level(_seen[at].size() - 1, _seen[at].size())


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	var next := Logic.best(heaps, offer)
	if over or next.is_empty():
		return []
	return [PackedVector2Array([_slot_middle(next[0]), _middle(next[1]) + Vector2(0, LIFT)])]


# --- Drawing --------------------------------------------------------------------

static func _hexagon(r: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in 6:
		line.append(Vector2.from_angle(TAU * i / 6.0) * r * Vector2(1, SQUASH))
	return Stamp.rounded(line, r * 0.16, 3)


## Tiles of glazed clay: white, greys and black, each with a sign of its own.
func _make_stamps() -> void:
	_body.clear()
	_face.clear()
	_tiles.clear()
	_meshes.clear()
	var line := _hexagon(_r * 0.93)
	var deep := Vector2(0, THICK * _r)
	for sign in Signs.COUNT:
		var paper: Color = Signs.PAPER[sign]
		var body := Stamp.new()
		# The side: what of the outline faces us, pulled down.
		for i in line.size():
			var j := (i + 1) % line.size()
			var out := (line[j] - line[i]).normalized().orthogonal()
			if out.y < 0.02:
				continue
			var lit := Stamp.tone(paper, 0.5 - 0.22 * out.x + 0.08 * out.y)
			if paper.r < 0.3:
				lit = lit.lightened(0.04)
			body.four(line[i], line[j], line[j] + deep, line[i] + deep, lit, lit, Stamp.tone(lit, 0.55), Stamp.tone(lit, 0.55))
		body.fill(line, paper.darkened(0.05), 0.14)
		var edge := paper.lightened(0.3) if paper.r < 0.5 else paper
		body.bevel(line, _r * 0.07, edge, 0.4, Color(paper.darkened(0.05), 0.0))
		_body.append(body)
		var face := Stamp.new()
		var r := _r * 0.37
		var at := Vector2(0, -_r * 0.02)
		face.sign(sign, at + Vector2(1.4, 1.8), r, paper.lightened(0.35), SQUASH)
		face.sign(sign, at, r, Signs.INK[sign], SQUASH)
		_face.append(face)
		var both := Stamp.new()
		both.add(body, Transform2D.IDENTITY)
		both.add(face, Transform2D.IDENTITY)
		_tiles.append(both.mesh())
	var dark := Stamp.new()
	dark.shadow(_hexagon(_r * 1.04), _r * 0.34, 0.62)
	_shade = dark.mesh()
	var ring := Stamp.new()
	var outer := _hexagon(_r * 0.97)
	ring.bevel(Stamp.grown(outer, 3.0), 13.0, Color.BLACK, 0.0)
	ring.bevel(outer, 7.0, Color.WHITE, 0.0)
	_mark = ring.mesh()


## One mesh for a heap, made again when it changes. Slots 19 to 21 are the offer.
func _heap(slot: int, heap: PackedInt32Array) -> ArrayMesh:
	if _meshes.has(slot) and _meshes[slot][0] == heap:
		return _meshes[slot][1]
	var all := Stamp.new()
	for k in heap.size():
		var place := Transform2D(0.0, _level(k, heap.size()))
		all.add(_body[heap[k]], place)
		if k == heap.size() - 1:
			all.add(_face[heap[k]], place)
	var made := all.mesh()
	_meshes[slot] = [heap.duplicate(), made]
	return made


func _draw_ground() -> void:
	var stamp := Stamp.new()
	# A board of slate with a hollow for every heap.
	var line := PackedVector2Array()
	for i in 6:
		line.append(_centre + Vector2.from_angle(TAU * i / 6.0 + PI / 6.0) * Vector2(1, SQUASH) * _r * 4.72)
	line = Stamp.rounded(line, _r * 0.5)
	var low := PackedVector2Array()
	for at in line:
		low.append(at + Vector2(0, _r * 0.22))
	stamp.shadow(Stamp.grown(low, 10.0), 46.0, 0.7)
	stamp.fill(low, Color(0.05, 0.05, 0.05))
	stamp.fill(line, Color(0.155, 0.155, 0.155), 0.25)
	stamp.bevel(line, 5.0, Color(0.34, 0.34, 0.34), 0.6)
	var hollow := _hexagon(_r * 0.96)
	for at in Logic.cells.size():
		var here := Transform2D(0.0, _middle(at)) * hollow
		stamp.fill(here, Color(0.075, 0.075, 0.075), -0.35)
		stamp.bevel(here, 4.0, Color(0.16, 0.16, 0.16), -0.85)
	# The tray with three places.
	var tray := Stamp.rounded(Stamp.box(_tray), 26.0)
	stamp.shadow(Stamp.grown(Transform2D(0.0, Vector2(0, 8)) * tray, 8.0), 30.0, 0.6)
	stamp.fill(tray, Color(0.1, 0.1, 0.1), 0.2)
	stamp.bevel(tray, 4.0, Color(0.34, 0.34, 0.34), 0.6)
	for which in 3:
		var here := Transform2D(0.0, _slot_middle(which)) * hollow
		stamp.fill(here, Color(0.06, 0.06, 0.06), -0.3)
		stamp.bevel(here, 4.0, Color(0.15, 0.15, 0.15), -0.85)
	_slate = stamp.mesh()
	_ground.draw_mesh(_slate, null)


func _draw() -> void:
	if _body.is_empty():
		return
	var target := _target() if _drag else NONE
	if not _hint.is_empty():
		target = _hint[1]
	if target != NONE:
		draw_mesh(_mark, null, Transform2D(0.0, _middle(target)), Ui.ACCENT)
	elif _pick != NONE and not _drag:
		for at in heaps.size():  # all that can be tapped now
			if heaps[at].is_empty():
				Shapes.disc(self, _middle(at), _r * 0.1, Ui.ACCENT)
	if _show_cursor and not over:
		draw_mesh(_mark, null, Transform2D(0.0, _middle(_cursor) if _pick != NONE else _slot_middle(_slot)), Ui.ACCENT)
	for at in _seen.size():
		if not _seen[at].is_empty():
			draw_mesh(_shade, null, Transform2D(0.0, _middle(at) + Vector2(0.1, 0.13) * _r))
	var going := 0
	if not _story.is_empty() and _clock > 0.0 and _story[0][0] == Logic.GO:
		going = mini(int(_clock / VANISH), _story[0][2])
	for at in _seen.size():
		var heap: PackedInt32Array = _seen[at]
		if heap.is_empty():
			continue
		var here := _middle(at)
		var left := going if going > 0 and _story[0][1] == at else 0
		if left > 0:
			_draw_going(at, heap, left)
			continue
		var drop := 0.0
		if at == _landed and _land_for < 0.3:
			drop = -sin(clampf(_land_for / 0.3, 0.0, 1.0) * PI) * _r * 0.12
		draw_mesh(_heap(at, heap), null, Transform2D(0.0, here + Vector2(0, drop)))
		_draw_count(here + Vector2(0, drop), heap)
	if not _story.is_empty() and _clock > 0.0 and _story[0][0] == Logic.FLOW:
		_draw_flow(_story[0])
	_draw_offer()


## Tiles turn over one after the other, over the edge between the two heaps.
func _draw_flow(event: Array) -> void:
	var many: int = event[3]
	var from := _middle(event[1])
	var to := _middle(event[2])
	var low: int = _seen[event[1]].size()
	var high: int = _seen[event[2]].size()
	var way := (to - from).normalized()
	for i in many:  # those that have landed, then those that wait, then those in the air
		var t := (_clock - i * STAGGER) / FLIGHT
		if t >= 1.0:
			draw_mesh(_tiles[event[4]], null, Transform2D(0.0, to + _level(high + i, high + many)))
	for i in range(many - 1, -1, -1):
		var t := (_clock - i * STAGGER) / FLIGHT
		if t <= 0.0:
			draw_mesh(_tiles[event[4]], null, Transform2D(0.0, from + _level(low + many - 1 - i, low + many)))
	for i in range(many - 1, -1, -1):
		var t := (_clock - i * STAGGER) / FLIGHT
		if t <= 0.0 or t >= 1.0:
			continue
		var a := from + _level(low + many - 1 - i, low + many)
		var b := to + _level(high + i, high + many)
		var at := a.lerp(b, smoothstep(0.0, 1.0, t)) - Vector2(0, sin(t * PI) * _r * 0.85)
		var thin := maxf(absf(cos(t * PI)), 0.12)
		# Pressed flat along its way, as if it turned over.
		var x := Vector2.RIGHT - way * way.x * (1.0 - thin)
		var y := Vector2.DOWN - way * way.y * (1.0 - thin)
		var light := 0.72 + 0.28 * thin
		draw_mesh(_tiles[event[4]], null, Transform2D(x, y, at), Color(light, light, light))


## Alike tiles leave from the top, each a little puff.
func _draw_going(at: int, heap: PackedInt32Array, left: int) -> void:
	var here := _middle(at)
	var rest := heap.slice(0, heap.size() - left)
	for k in rest.size():
		draw_mesh(_tiles[rest[k]], null, Transform2D(0.0, here + _level(k, heap.size())))
	for i in left:
		var age := clampf((_clock - i * VANISH) / 0.22, 0.0, 1.0)
		if age < 1.0:
			var size := 1.0 - age
			var side := (1.0 if i % 2 else -1.0) * age * _r * 0.5
			var place := here + _level(heap.size() - 1 - i, heap.size()) + Vector2(side, -age * _r * 0.9)
			draw_mesh(_tiles[heap[-1]], null, Transform2D(side * 0.01, Vector2(size, size), 0.0, place), Ui.ACCENT if heap[-1] in [0, 2, 4] else Color.WHITE)


## How many alike lie on top, and how near ten that is.
func _draw_count(here: Vector2, heap: PackedInt32Array) -> void:
	var many := Logic.run(heap)
	if many < 2:
		return
	var at := here + _level(heap.size() - 1, heap.size()) + Vector2(0.5, 0.36) * _r
	var r := maxf(21.0, _r * 0.3)
	Shapes.disc(self, at, r + 3.0, Color(0.45, 0.45, 0.45))
	Shapes.disc(self, at, r, Color.BLACK)
	if many >= 5:
		draw_arc(at, r - 2.5, -PI / 2.0, -PI / 2.0 + TAU * minf(many / 10.0, 1.0), 24, Ui.ACCENT, 5.0)
	Kit.write(self, at, str(many), int(r * 1.16), Color.WHITE)


func _draw_offer() -> void:
	for which in 3:
		var heap: PackedInt32Array = offer[which]
		if heap.is_empty() or _drag and which == _pick:
			continue
		var here := _slot_middle(which)
		var t := clampf(_fresh / 0.3 - which * 0.22, 0.0, 1.0)
		here.x += (1.0 - ease(t, 0.35)) * 500.0
		if which == _pick or not _hint.is_empty() and _hint[0] == which:
			draw_mesh(_mark, null, Transform2D(0.0, here).scaled_local(Vector2(1.06, 1.06)), Ui.ACCENT)
			if which == _pick:
				here.y -= 12.0
		draw_mesh(_shade, null, Transform2D(0.0, here + Vector2(0.1, 0.13) * _r))
		draw_mesh(_heap(19 + which, heap), null, Transform2D(0.0, here))
		_draw_count(here, heap)
	if _drag:
		var heap: PackedInt32Array = offer[_pick]
		draw_mesh(_shade, null, Transform2D(0.0, _hand() + Vector2(0.25, 0.55) * _r), Color(1, 1, 1, 0.7))
		draw_mesh(_heap(19 + _pick, heap), null, Transform2D(0.0, _hand()))
		_draw_count(_hand(), heap)
