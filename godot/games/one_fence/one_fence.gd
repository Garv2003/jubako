extends Node2D
## One Long Fence: put up a single ring of fence. A number says how many of the
## four sides of its field are fence. Tap a side for fence, again for a cross;
## or draw the fence from post to post.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/one_fence/logic.gd")

const RULES := ["TAP A SIDE TO PUT UP FENCE", "A 3 HAS FENCE ON THREE SIDES", "THE FENCE IS ONE CLOSED RING", "TAP TWICE FOR A CROSS: NO FENCE", "YOU CAN DRAW FROM POST TO POST"]
const WHY := ["This number has all its fence", "This number needs all that is left", "Fence here would stop dead", "Two pieces already meet here",
	"The fence must go on here", "This would close the ring too soon", "Think one step on: only this works"]
const SHEEP := 5

static var _list: PackedStringArray

var level := 1
var wide := 4
var clues := PackedInt32Array()
var inside := ""
var answer := PackedByteArray()  # FENCE where the fence belongs
var sides := PackedByteArray()  # OPEN, FENCE or GAP
var won := false
var hinted := 0
var slips := 0  # fence put where it does not belong

var hud := Hud.new()

var _at := {}
var _trail: Array[PackedByteArray] = []
var _shown := {}
var _fresh := {}  # side -> seconds since its fence went up
var _finger := -1
var _from := Vector2.ZERO
var _post := -1  # the last post of a drawn fence
var _brush := -1
var _cursor := Vector2i(1, 0)  # in half fields
var _show_cursor := false
var _graze := -1.0  # seconds since the sheep came
var _board := Rect2()
var _moving := true
var _grass := Node2D.new()
var _kit := Kit.new()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/one_fence/meadows.txt").replace("\r", "").split("\n", false)
	return _list


## [numbers, inside] of a level.
static func meadow(number: int) -> Array:
	var found := Kit.pick(number, list().size())
	var bits := list()[found[0]].split(" ")
	var side := int(sqrt(bits[0].length()))
	var clues := PackedInt32Array()
	var within := ""
	for i in side * side:
		var at := Kit.turned(Vector2i(i % side, i / side), side, found[1])
		var letter := bits[0][at.y * side + at.x]
		clues.append(-1 if letter == "." else int(letter))
		within += bits[1][at.y * side + at.x]
	return [clues, within]


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_grass)
	_grass.show_behind_parent = true
	_grass.draw.connect(_draw_grass)
	add_child(_grass)
	hud.setup(self, "one_fence", "ONE LONG FENCE", RULES[0])
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("one_fence") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var made := meadow(level)
	clues = made[0]
	inside = made[1]
	wide = int(sqrt(clues.size()))
	_at = Logic.grid(wide)
	answer = Logic.fence(_at, inside)
	sides.resize(answer.size())
	sides.fill(Logic.OPEN)
	won = false
	hinted = 0
	slips = 0
	_trail.clear()
	_shown = {}
	_fresh.clear()
	_finger = -1
	_graze = -1.0
	_cursor = Vector2i(1, 0)
	_kit.reset()
	hud.title.text = "MEADOW %d" % level
	hud.show_hint(RULES[level - 1] if level <= RULES.size() else "", 9999.0)
	_grass.queue_redraw()
	_changed()


## 0 for a number still open, 1 when it is right, -1 when it cannot be.
func state_of(field: int) -> int:
	var on := Logic.count(_at, sides, field)
	var open := 0
	for edge: int in _at.sides[field]:
		if sides[edge] == Logic.OPEN:
			open += 1
	return 1 if on == clues[field] else -1 if on > clues[field] or on + open < clues[field] else 0


func _changed() -> void:
	var right := 0
	var all := 0
	for field in clues.size():
		if clues[field] >= 0:
			all += 1
			right += int(state_of(field) == 1)
	hud.message.text = "%d of %d right" % [right, all]
	_moving = true
	if won or right < all:
		return
	if Logic.solved(_at, clues, sides):
		won = true
		_finger = -1
		_graze = 0.0
		hud.message.text = "All safe inside"
		hud.show_hint("", 0.0)
		_kit.celebrate(rating())
	else:
		hud.show_hint("Now close it to one ring", 6.0)


func rating() -> int:
	return 3 if hinted == 0 and slips <= 1 else 2 if hinted <= 2 and slips <= 4 else 1


func _finish() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "No hints, and sure of every fence" if _kit.stars == 3 else "Three stars: no hints, and only fence you are sure of")


func _keep() -> void:
	_trail.append(sides.duplicate())
	if not _shown.is_empty():
		_shown = {}
		hud.show_hint("", 0.0)


## One tap: open, fence, cross, open.
func tap(edge: int) -> void:
	if won or edge < 0:
		return
	_keep()
	put(edge, (sides[edge] + 1) % 3)


func put(edge: int, what: int) -> void:
	if won or sides[edge] == what:
		return
	sides[edge] = what
	if what == Logic.FENCE:
		_fresh[edge] = 0.0
		if answer[edge] != Logic.FENCE:
			slips += 1
		hud.play("tap", 0.9 + sides.count(Logic.FENCE) * 0.02)
	else:
		hud.play("tick", 1.2 if what == Logic.GAP else 0.8)
	hud.buzz()
	for field: int in _at.nodes[edge]:
		if field < clues.size() and clues[field] >= 0 and state_of(field) < 0:
			hud.play("hit", 0.9)
	_changed()


func undo() -> void:
	if won or _trail.is_empty():
		return
	sides = _trail.pop_back()
	_shown = {}
	hud.play("tick", 0.7)
	_changed()


func clear() -> void:
	if won or sides.count(Logic.OPEN) == sides.size():
		return
	_keep()
	sides.fill(Logic.OPEN)
	hud.play("whoosh", 0.8)
	_changed()


## The first press shows the next certain step and why, the second does it.
func hint() -> void:
	if won:
		return
	if not _shown.is_empty():
		var step := _shown
		_keep()
		for edge: int in step.edges:
			put(edge, step.put)
		return
	hinted += 1
	_shown = _next()
	hud.play("tick", 1.3)
	hud.show_hint(_shown.text, 9999.0)
	_moving = true


## Mistakes come first; thinking on from them would go wrong.
func _next() -> Dictionary:
	for edge in sides.size():
		if sides[edge] == Logic.FENCE and answer[edge] != Logic.FENCE:
			return {"edges": [edge], "put": Logic.OPEN, "node": -1, "text": "This fence is in the wrong place"}
		if sides[edge] == Logic.GAP and answer[edge] == Logic.FENCE:
			return {"edges": [edge], "put": Logic.OPEN, "node": -1, "text": "This cross is in the wrong place"}
	var step := Logic.next(_at, clues, sides)
	step.text = WHY[step.kind]
	return step


func advance(delta: float) -> void:
	for edge: int in _fresh.keys():
		_fresh[edge] += delta
		_moving = true
		if _fresh[edge] > 0.2:
			_fresh.erase(edge)
	if _graze >= 0.0 and _graze < 2.4:
		_graze += delta
		_moving = true
	_kit.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var space := _kit.place(hud.area())
	var side := minf(minf(space.size.x, space.size.y) - 36.0, wide * 150.0)
	var rect := Rect2(space.get_center() - Vector2(side, side) / 2.0, Vector2(side, side))
	if rect != _board:
		_board = rect
		_moving = true
		_grass.queue_redraw()
	if _moving:
		_moving = false
		queue_redraw()


# --- Places ---

func _unit() -> float:
	return _board.size.x / wide


func _post_at(post: int) -> Vector2:
	var i := post - clues.size()
	return _board.position + Vector2(i % (wide + 1), i / (wide + 1)) * _unit()


func _middle(edge: int) -> Vector2:
	var ends := Logic.posts(_at, edge)
	return (_post_at(ends[0]) + _post_at(ends[1])) / 2.0


## The place with its middle in this half field, or -1.
func _place(half: Vector2i) -> int:
	if half.x < 0 or half.y < 0 or half.x > wide * 2 or half.y > wide * 2 or (half.x + half.y) % 2 == 0:
		return -1
	if half.x % 2:
		return half.y / 2 * wide + half.x / 2
	return wide * (wide + 1) + half.y / 2 * (wide + 1) + half.x / 2


## The side nearest to a finger.
func edge_at(point: Vector2) -> int:
	if not _board.grow(_unit() * 0.45).has_point(point):
		return -1
	var best := -1
	var near := _unit() * 0.62
	for edge in sides.size():
		var ends := Logic.posts(_at, edge)
		var off := Geometry2D.get_closest_point_to_segment(point, _post_at(ends[0]), _post_at(ends[1])).distance_to(point)
		off += _middle(edge).distance_to(point) * 0.2
		if off < near:
			near = off
			best = edge
	return best


func _near_post(point: Vector2) -> int:
	var at := Vector2i(((point - _board.position) / _unit()).round()).clampi(0, wide)
	return clues.size() + at.y * (wide + 1) + at.x


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_show_cursor = false
		_moving = true
		if event.pressed and _finger == -1 and not won and _board.grow(_unit() * 0.45).has_point(event.position):
			_finger = event.index
			_from = event.position
			_post = -1
			_brush = -1
		elif not event.pressed and event.index == _finger:
			_finger = -1
			if _post < 0:
				tap(edge_at(_from))
	elif event is InputEventScreenDrag and event.index == _finger:
		_drag(event.position)
	elif _kit.key(event):
		pass
	elif event.is_action_pressed("ui_accept"):
		_show_cursor = true
		tap(_place(_cursor))
	else:
		var way := Kit.way(event)
		if way != Vector2i.ZERO:
			_show_cursor = true
			_moving = true
			# Half a field on, to the side that crosses the way.
			var lean := -1 if _cursor.x % 2 else 1
			for turn: int in [lean, -lean]:
				var to := _cursor + way + Vector2i(absi(way.y), absi(way.x)) * (turn if way.x == 0 else -turn)
				if _place(to) >= 0:
					_cursor = to
					break


## Draws from post to post. A finger that only trembles is still a tap.
func _drag(point: Vector2) -> void:
	if _post < 0:
		if point.distance_to(_from) < _unit() * 0.4:
			return
		_post = _near_post(_from)
	for go in wide * 2:
		var here := _post_at(_post)
		var off := (point - here) / _unit()
		if maxf(absf(off.x), absf(off.y)) < 0.65:
			return
		var way := Vector2i(int(signf(off.x)), 0) if absf(off.x) > absf(off.y) else Vector2i(0, int(signf(off.y)))
		var i := _post - clues.size()
		var to := Vector2i(i % (wide + 1), i / (wide + 1)) + way
		if to != to.clampi(0, wide):
			return
		var edge := _place(to * 2 - way)
		if _brush < 0:
			_brush = Logic.OPEN if sides[edge] == Logic.FENCE else Logic.FENCE
			_keep()
		put(edge, _brush)
		if won:
			return
		_post = clues.size() + to.y * (wide + 1) + to.x


# --- Drawing ---

func _draw_grass() -> void:
	var unit := _unit()
	Shapes.bar(_grass, _board.grow(16.0), 22.0, Color(0.1, 0.1, 0.1))
	for field in clues.size():
		var at := _board.position + Vector2(field % wide, field / wide) * unit
		for i in 3:
			var foot := at + Vector2(0.16 + (field * 29 + i * 47) % 61 / 90.0, 0.24 + (field * 43 + i * 23) % 59 / 86.0) * unit
			for x: float in [-6.0, 0.0, 6.0]:
				_grass.draw_line(foot, foot + Vector2(x, -10.0 + absf(x) * 0.4), Color(0.27, 0.27, 0.27), 2.5)


func _draw() -> void:
	var unit := _unit()
	if won:
		for field in inside.length():
			if inside[field] == "1":
				var at := _board.position + Vector2(field % wide, field / wide) * unit
				var late := clampf((_graze - (field % wide + field / wide) * 0.05) / 0.3, 0.0, 1.0)
				draw_rect(Rect2(at, Vector2(unit, unit)), Color(Ui.ACCENT.darkened(0.62), late))
	if not _shown.is_empty() and _shown.node >= 0:
		if _shown.node < clues.size():
			draw_rect(_field(_shown.node).grow(-unit * 0.12), Color.WHITE, false, 4.0)
		else:
			Shapes.ring(self, _post_at(_shown.node), unit * 0.24, 0.15, Color.WHITE)
	for field in clues.size():
		if clues[field] < 0:
			continue
		var middle := _field(field).get_center()
		var how := state_of(field)
		var ink := Color.WHITE
		if won:
			if inside[field] == "1":
				continue
			ink = Color(0.42, 0.42, 0.42)
		elif how < 0:
			Shapes.tile(self, middle, unit * 0.6, 0.25, Color.WHITE)
			ink = Color.BLACK
		elif how > 0:
			ink = Color(0.5, 0.5, 0.5)
		Kit.write(self, middle, str(clues[field]), int(clampf(unit * 0.5, 40.0, 64.0)), ink)
	var small := minf(unit, 130.0)
	for edge in sides.size():
		if sides[edge] == Logic.GAP and not won:
			var at := _middle(edge)
			var arm := small * 0.08
			draw_line(at - Vector2(arm, arm), at + Vector2(arm, arm), Color(0.75, 0.75, 0.75), 4.0)
			draw_line(at + Vector2(arm, -arm), at + Vector2(-arm, arm), Color(0.75, 0.75, 0.75), 4.0)
		elif sides[edge] == Logic.OPEN and not won:
			Shapes.disc(self, _middle(edge), 3.5, Color(0.45, 0.45, 0.45))
	for edge in sides.size():
		if sides[edge] == Logic.FENCE:
			_draw_fence(edge, small)
	if not _shown.is_empty():
		for edge: int in _shown.edges:
			_mark(edge, unit)
			if _shown.put == Logic.GAP:
				var at := _middle(edge)
				var arm := unit * 0.1
				draw_line(at - Vector2(arm, arm), at + Vector2(arm, arm), Ui.ACCENT, 6.0)
				draw_line(at + Vector2(arm, -arm), at + Vector2(-arm, arm), Ui.ACCENT, 6.0)
	for post in range(clues.size(), _at.sides.size()):
		var at := _post_at(post)
		Shapes.disc(self, at, small * 0.095, Color.BLACK)
		Shapes.disc(self, at, small * 0.07, Color.WHITE if Logic.count(_at, sides, post) else Color(0.62, 0.62, 0.62))
	if won:
		_draw_flock(unit)
	if _show_cursor and not won:
		_mark(_place(_cursor), unit)


func _field(field: int) -> Rect2:
	var unit := _unit()
	return Rect2(_board.position + Vector2(field % wide, field / wide) * unit, Vector2(unit, unit))


## A frame round a side.
func _mark(edge: int, unit: float) -> void:
	var ends := Logic.posts(_at, edge)
	var box := Rect2(_post_at(ends[0]), Vector2.ZERO).expand(_post_at(ends[1])).grow(unit * 0.17)
	draw_rect(box, Color.BLACK, false, 11.0)
	draw_rect(box, Ui.ACCENT, false, 5.0)


## Two rails and a slat, that drop into place.
func _draw_fence(edge: int, unit: float) -> void:
	var ends := Logic.posts(_at, edge)
	var a := _post_at(ends[0])
	var b := _post_at(ends[1])
	var drop := 1.0 - clampf(_fresh.get(edge, 1.0) / 0.2, 0.0, 1.0)
	var up := Vector2(0, -unit * 0.25 * drop)
	var way := (b - a).normalized()
	var out := way.orthogonal() * unit * 0.055
	draw_line(a, b, Color.BLACK, unit * 0.24)
	for turn: float in [-1.0, 1.0]:
		draw_line(a + out * turn + up, b + out * turn + up, Ui.ACCENT, unit * 0.055)
	for share: float in [0.3, 0.7]:
		var at := a.lerp(b, share) + up
		draw_line(at - out * 1.9, at + out * 1.9, Ui.ACCENT, unit * 0.06)


## The sheep hop in and look pleased.
func _draw_flock(unit: float) -> void:
	var fields := []
	for field in inside.length():
		if inside[field] == "1":
			fields.append(field)
	var count := mini(SHEEP, fields.size() / 2)
	for i in count:
		var field: int = fields[(i * 2 + 1) * fields.size() / (count * 2)]
		var time := _graze - 0.25 - i * 0.12
		if time <= 0.0:
			continue
		var hop := absf(sin(minf(time, 1.5) * TAU)) * unit * 0.16 * maxf(0.0, 1.0 - time / 1.5)
		var grow := minf(1.0, time / 0.2)
		sheep(self, _field(field).get_center() + Vector2(0, -hop), minf(unit, 120.0) * 0.4 * grow, i % 2 == 0)


static func sheep(canvas: CanvasItem, at: Vector2, r: float, left: bool) -> void:
	var way := -1.0 if left else 1.0
	for x: float in [-0.42, -0.15, 0.2, 0.45]:
		canvas.draw_line(at + Vector2(x, 0.3) * r, at + Vector2(x, 0.88) * r, Color(0.75, 0.75, 0.75), r * 0.13)
	for i in 7:
		Shapes.disc(canvas, at + Vector2.from_angle(TAU * i / 7.0) * Vector2(0.55, 0.32) * r, r * 0.33, Color.WHITE)
	Shapes.disc(canvas, at, r * 0.45, Color.WHITE)
	var head := at + Vector2(way * 0.72, -0.28) * r
	Shapes.disc(canvas, head + Vector2(-way * 0.3, -0.08) * r, r * 0.15, Color.BLACK)
	Shapes.disc(canvas, head, r * 0.33, Color.BLACK)
	Shapes.disc(canvas, head, r * 0.28, Color(0.7, 0.7, 0.7))
	Shapes.disc(canvas, head + Vector2(0, -0.27) * r, r * 0.17, Color.WHITE)
	Shapes.disc(canvas, head + Vector2(way * 0.08, -0.04) * r, r * 0.065, Color.BLACK)
