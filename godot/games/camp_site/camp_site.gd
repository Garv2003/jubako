extends Node2D
## Camp Site: every tree gets one tent beside it, tents never touch, and the
## numbers say how many stand in each row and column. Tap once for trodden
## grass, where no tent goes, twice for a tent. Dragging marks grass.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/camp_site/logic.gd")

const OPEN := Logic.OPEN
const GRASS := Logic.GRASS
const TENT := Logic.TENT
const HINT := "TAP FOR GRASS, TWICE FOR A TENT"
const RULES := [HINT, "ONE TENT BESIDE EACH TREE", "TENTS NEVER TOUCH, NOT EVEN AT CORNERS", "DRAG TO MARK GRASS", "TAP A NUMBER TO FILL ITS LINE"]
const GUTTER := 0.82  # room for the numbers, in squares

static var _list: PackedStringArray

var level := 1
var side := 5
var camp := {}
var marks := PackedByteArray()
var won := false
var hinted := 0

var hud := Hud.new()

var _trail: Array = []  # marks before each move
var _wrong := {}  # tent -> true, when it breaks a rule
var _stand := PackedInt32Array()  # tents in each row and column
var _shown := {}  # the step a hint explains
var _fresh := {}  # square -> seconds since its tent was put up
var _finger := -1
var _from := -1
var _brush := -1  # what a drag draws, -1 before it starts
var _last := -1
var _cursor := Vector2i.ZERO
var _show_cursor := false
var _board := Rect2()
var _moving := true
var _warned := false  # a warning is on the screen
var _ground := Node2D.new()
var _kit := Kit.new()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/camp_site/camps.txt").replace("\r", "").split("\n", false)
	return _list


static func ground(number: int) -> String:
	var found := Kit.pick(number, list().size())
	var text := list()[found[0]].get_slice(" ", 1)
	var wide := int(sqrt(text.length()))
	var made := ""
	for at in text.length():
		var from := Kit.turned(Vector2i(at % wide, at / wide), wide, found[1])
		made += text[from.y * wide + from.x]
	return made


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_ground)
	_ground.show_behind_parent = true
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	hud.setup(self, "camp_site", "CAMP SITE", HINT)
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("camp_site") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	camp = Logic.read(ground(level))
	side = camp.side
	marks.resize(side * side)
	marks.fill(OPEN)
	won = false
	hinted = 0
	_warned = false
	_trail.clear()
	_fresh.clear()
	_shown = {}
	_finger = -1
	_cursor = Vector2i(side / 2, side / 2)
	_kit.reset()
	hud.title.text = "CAMP %d" % level
	hud.show_hint(RULES[level - 1] if level <= RULES.size() else "", 9999.0)
	_changed()
	_ground.queue_redraw()


func tents() -> Array:
	return range(marks.size()).filter(func(at: int) -> bool: return marks[at] == TENT)


func _changed() -> void:
	_stand.resize(side * 2)
	_stand.fill(0)
	_wrong.clear()
	var placed := tents()
	for at: int in placed:
		_stand[at / side] += 1
		_stand[side + at % side] += 1
		if Logic.around(at, side).any(func(to: int) -> bool: return marks[to] == TENT):
			_wrong[at] = true
		if not Logic.beside(at, side).any(func(to: int) -> bool: return camp.trees.has(to)):
			_wrong[at] = true
	hud.message.text = "%d of %d tents" % [placed.size(), camp.tents.size()]
	_moving = true
	if placed == camp.tents and not won:
		won = true
		_finger = -1
		_shown = {}
		hud.show_hint("", 0.0)
		_kit.celebrate(rating())
		for i in placed.size():
			_fresh[placed[i]] = -0.05 * i
			hud.burst(_centre(placed[i]), Ui.ACCENT, 5)


func rating() -> int:
	return 3 if hinted == 0 else 2 if hinted <= 2 else 1


func _finish() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "No hints used" if hinted == 0 else "%d hint%s. Three stars need none" % [hinted, "" if hinted == 1 else "s"])


func _keep() -> void:
	_trail.append(marks.duplicate())
	if not _shown.is_empty():
		_shown = {}
		hud.show_hint("", 0.0)


## One tap: nothing, grass, tent, nothing.
func tap(at: int) -> void:
	if won or camp.trees.has(at):
		return
	_keep()
	put(at, (marks[at] + 1) % 3)


func put(at: int, what: int) -> void:
	marks[at] = what
	if what == TENT:
		_fresh[at] = 0.0
	_changed()
	if won:
		return
	if _warned:
		_warned = false
		hud.show_hint("", 0.0)
	if what == TENT:
		if _wrong.has(at):
			hud.play("hit", 0.9)
			var alone := not Logic.beside(at, side).any(func(to: int) -> bool: return camp.trees.has(to))
			hud.show_hint("A tent needs a tree beside it" if alone else "Tents may not touch, not even at corners", 3.0)
			_warned = true
		elif _stand[at / side] > camp.counts[at / side] or _stand[side + at % side] > camp.counts[side + at % side]:
			hud.play("hit", 1.1)
			hud.show_hint("That is one tent too many in this line", 3.0)
			_warned = true
		else:
			hud.play("good", 0.85 + tents().size() * 0.06)
		hud.buzz(15)
	else:
		hud.play("tick", 1.2 if what == GRASS else 0.8)
		hud.buzz()


## A number whose tents all stand fills the rest of its line with grass.
func fill(which: int) -> void:
	if won:
		return
	var left := Logic.line(which, side).filter(func(at: int) -> bool: return marks[at] == OPEN and not camp.trees.has(at))
	if left.is_empty() or _stand[which] != camp.counts[which]:
		hud.play("tick", 0.7)
		if not left.is_empty():
			hud.show_hint("This line still needs %d" % (camp.counts[which] - _stand[which]) if _stand[which] < camp.counts[which] else "Too many tents in this line", 3.0)
		return
	_keep()
	for at: int in left:
		marks[at] = GRASS
	hud.play("whoosh", 1.2)
	hud.buzz()
	_changed()


func undo() -> void:
	if won or _trail.is_empty():
		return
	marks = _trail.pop_back()
	_shown = {}
	hud.play("tick", 0.8)
	hud.show_hint("", 0.0)
	_changed()


func clear() -> void:
	if won or marks.count(OPEN) == marks.size():
		return
	_keep()
	marks.fill(OPEN)
	hud.play("whoosh", 0.8)
	_changed()


## The first press shows the next certain step and why, the second does it.
func hint() -> void:
	if won:
		return
	if not _shown.is_empty():
		var step := _shown
		_keep()
		for at: int in step.cells:
			marks[at] = step.put
			if step.put == TENT:
				_fresh[at] = 0.0
		hud.play("good" if step.put == TENT else "tap", 1.1)
		_changed()
		return
	hinted += 1
	_shown = next_step()
	hud.play("tick", 1.3)
	hud.show_hint(_shown.text, 9999.0)
	_moving = true


## A mistake comes first; reasoning from it would go wrong.
func next_step() -> Dictionary:
	for at in marks.size():
		var right: bool = at in camp.tents
		if marks[at] == TENT and not right:
			return {"put": OPEN, "cells": [at], "why": [], "line": -1, "text": "This tent cannot stay here"}
		if marks[at] == GRASS and right:
			return {"put": OPEN, "cells": [at], "why": [], "line": -1, "text": "This grass mark is not certain"}
	return Logic.next_step(camp, marks)


func show_how() -> Array:
	for at: int in camp.tents:
		if marks[at] == OPEN:
			return [_centre(at), _centre(at)]
		if marks[at] == GRASS:
			return [_centre(at)]
	return []


func advance(delta: float) -> void:
	for at: int in _fresh.keys():
		_fresh[at] += delta
		_moving = true
		if _fresh[at] > 0.3:
			_fresh.erase(at)
	_kit.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var space := _kit.place(hud.area()).grow(-4.0)
	var cell := minf(minf(space.size.x, space.size.y) / (side + GUTTER), 112.0)
	var all := Vector2(side + GUTTER, side + GUTTER) * cell
	var rect := Rect2(space.get_center() - all / 2.0 + Vector2(GUTTER, GUTTER) * cell, Vector2(side, side) * cell)
	if rect != _board:
		_board = rect
		_ground.queue_redraw()
		_moving = true
	if _moving:
		_moving = false
		queue_redraw()


func _centre(at: int) -> Vector2:
	return _board.position + (Vector2(at % side, at / side) + Vector2(0.5, 0.5)) * _board.size.x / side


## Where the number of a row or column stands.
func _number(which: int) -> Vector2:
	var cell := _board.size.x / side
	if which < side:
		return _board.position + Vector2(-GUTTER * 0.55, which + 0.5) * cell
	return _board.position + Vector2(which - side + 0.5, -GUTTER * 0.55) * cell


func _cell_at(point: Vector2) -> int:
	if not _board.has_point(point):
		return -1
	var at := Vector2i((point - _board.position) / _board.size * side).clampi(0, side - 1)
	return at.y * side + at.x


func _number_at(point: Vector2) -> int:
	for which in side * 2:
		var off := (point - _number(which)).abs()
		if maxf(off.x, off.y) < _board.size.x / side * 0.5:
			return which
	return -1


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_show_cursor = false
		_moving = true
		if event.pressed and _finger == -1 and not won:
			_from = _cell_at(event.position)
			if _from >= 0:
				_finger = event.index
				_brush = -1
				_last = _from
			elif _number_at(event.position) >= 0:
				fill(_number_at(event.position))
		elif not event.pressed and event.index == _finger:
			_finger = -1
			if _brush < 0:
				tap(_from)
	elif event is InputEventScreenDrag and event.index == _finger:
		_drag(_cell_at(event.position), event.position)
	elif _kit.key(event):
		pass
	elif event.is_action_pressed("ui_accept"):
		_show_cursor = true
		tap(_cursor.y * side + _cursor.x)
		_moving = true
	else:
		var way := Kit.way(event)
		if way != Vector2i.ZERO:
			_cursor = (_cursor + way + Vector2i(side, side)) % side
			_show_cursor = true
			_moving = true


## Marks grass, or wipes it when the drag starts on some. A finger that only
## trembles over an edge is still a tap.
func _drag(at: int, point: Vector2) -> void:
	if at < 0 or at == _last:
		return
	if _brush < 0:
		if point.distance_to(_centre(_from)) < _board.size.x / side * 0.7:
			return
		_keep()
		_brush = OPEN if marks[_from] == GRASS else GRASS
		_paint(_from)
	# A quick finger skips squares.
	var a := Vector2i(_last % side, _last / side)
	var b := Vector2i(at % side, at / side)
	var many := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in range(1, many + 1):
		var to := Vector2i((Vector2(a).lerp(Vector2(b), float(i) / many)).round())
		_paint(to.y * side + to.x)
	_last = at


func _paint(at: int) -> void:
	if marks[at] != TENT and marks[at] != _brush and not camp.trees.has(at):
		put(at, _brush)


# --- Drawing ---

func _draw_ground() -> void:
	var cell := _board.size.x / side
	Shapes.bar(_ground, _board.grow(9.0), 22.0, Color(0.45, 0.45, 0.45))
	Shapes.bar(_ground, _board.grow(4.0), 18.0, Color.BLACK)
	for at in side * side:
		Shapes.tile(_ground, _centre(at), cell - 4.0, 0.14, Color(0.13, 0.13, 0.13) if (at % side + at / side) % 2 else Color(0.165, 0.165, 0.165))
	for tree: int in camp.trees:
		_draw_tree(_centre(tree), cell, tree % 2 == 0)


## A fir with three skirts, lighter on the side of the lamp.
func _draw_tree(at: Vector2, cell: float, small: bool) -> void:
	var s := cell * (0.4 if small else 0.43)
	var foot := at + Vector2(0, cell * 0.42)
	Shapes.bar(_ground, Rect2(foot + Vector2(-s * 0.62, -s * 0.2), Vector2(s * 1.24, s * 0.26)), s * 0.13, Color(0.06, 0.06, 0.06))
	_ground.draw_rect(Rect2(foot + Vector2(-s * 0.13, -s * 0.42), Vector2(s * 0.26, s * 0.38)), Color(0.5, 0.5, 0.5))
	for i in 3:
		var low := foot.y - s * (0.36 + i * 0.48)
		var wide := s * (0.84 - i * 0.2)
		var top := Vector2(at.x, low - s * (0.86 - i * 0.07))
		Kit.three(_ground, Vector2(at.x - wide, low), top, Vector2(at.x, low + s * 0.08), Color.WHITE)
		Kit.three(_ground, Vector2(at.x, low + s * 0.08), top, Vector2(at.x + wide, low), Color(0.62, 0.62, 0.62))
		if i < 2:  # the shadow of the skirt above
			var dark := low - s * 0.44
			Kit.three(_ground, Vector2(at.x - wide * 0.5, dark), Vector2(at.x, dark + s * 0.16), Vector2(at.x + wide * 0.5, dark), Color(0.34, 0.34, 0.34))


func _draw() -> void:
	var cell := _board.size.x / side
	for which in side * 2:
		_draw_number(which, cell)
	if not _shown.is_empty():
		if _shown.line >= 0:
			var span := Logic.line(_shown.line, side)
			var half := Vector2(cell, cell) * 0.5
			draw_rect(Rect2(_centre(span[0]) - half, Vector2.ZERO).expand(_centre(span[-1]) + half).grow(-2.0), Color.WHITE, false, 5.0)
		for at: int in _shown.why:
			draw_rect(_square(at, cell * 0.47), Color.WHITE, false, 5.0)
		for at: int in _shown.cells:
			draw_rect(_square(at, cell * 0.42), Color.BLACK, false, 13.0)
			draw_rect(_square(at, cell * 0.42), Ui.ACCENT, false, 6.0)
	for at in marks.size():
		if marks[at] == GRASS:
			_draw_grass(at, cell)
	for at in marks.size():
		if marks[at] == TENT:
			_draw_tent(at, cell)
	if _show_cursor and not won:
		var frame := _square(_cursor.y * side + _cursor.x, cell * 0.5 - 4.0)
		draw_rect(frame, Color.BLACK, false, 12.0)
		draw_rect(frame, Ui.ACCENT, false, 6.0)


func _square(at: int, half: float) -> Rect2:
	return Rect2(_centre(at) - Vector2(half, half), Vector2(half, half) * 2.0)


## White while tents are missing, quiet with a tick when they all stand, and
## black on white when there are too many.
func _draw_number(which: int, cell: float) -> void:
	var at := _number(which)
	var points := int(maxf(30.0, cell * 0.46))
	var left: int = camp.counts[which] - _stand[which]
	if left < 0:
		Shapes.tile(self, at, cell * 0.66, 0.24, Color.WHITE)
		Kit.write(self, at, str(camp.counts[which]), points, Color.BLACK)
	elif left == 0:
		Kit.write(self, at, str(camp.counts[which]), points, Color(0.5, 0.5, 0.5))
		var tick := at + (Vector2(cell * 0.02, cell * 0.31) if which < side else Vector2(cell * 0.32, 0.0))
		draw_polyline(PackedVector2Array([tick + Vector2(-0.08, 0.0) * cell, tick + Vector2(-0.02, 0.06) * cell, tick + Vector2(0.1, -0.07) * cell]), Color(0.75, 0.75, 0.75), 4.0)
	else:
		Kit.write(self, at, str(camp.counts[which]), points, Color.WHITE)


## Two tufts, a little different on every square.
func _draw_grass(at: int, cell: float) -> void:
	var lean := (at * 37 % 11 - 5) * 0.012
	for tuft: Vector2 in [Vector2(-0.14 + lean, 0.16), Vector2(0.15, 0.02 + lean)]:
		var foot := _centre(at) + tuft * cell
		for blade: Vector2 in [Vector2(-0.12, -0.15), Vector2(lean, -0.24), Vector2(0.12, -0.16)]:
			var root := foot + Vector2(blade.x * 0.35, 0) * cell
			Kit.three(self, root - Vector2(cell * 0.03, 0), root + Vector2(cell * 0.03, 0), foot + blade * cell, Color(0.55, 0.55, 0.55))


## A ridge tent seen from the front and a little from the side. One that breaks
## a rule falls in: white, with its roof bent.
func _draw_tent(at: int, cell: float) -> void:
	var age: float = clampf(_fresh.get(at, 1.0) / 0.3, 0.0, 1.0)
	var s := cell * 0.42
	var up := 1.0 + 0.25 * sin(age * PI)
	var middle := _centre(at) + Vector2(0, s * 0.66)
	var bad := _wrong.has(at)
	var place := func(x: float, y: float) -> Vector2: return middle + Vector2(x, y * up) * s
	var left: Vector2 = place.call(-0.94, 0.0)
	var right: Vector2 = place.call(0.3, 0.12)
	var top: Vector2 = place.call(-0.34, -1.36)
	var back: Vector2 = place.call(0.5, -1.2)
	var foot: Vector2 = place.call(0.96, -0.2)
	if bad:
		Shapes.tile(self, _centre(at), cell * 0.9, 0.16, Color.WHITE)
		top = place.call(-0.5, -0.95)
		back = place.call(0.56, -1.3)
	else:
		draw_polyline(PackedVector2Array([left, top, back, foot, right, left, top]), Color.BLACK, cell * 0.11)
	var ink := Color.BLACK if bad else Ui.ACCENT
	Kit.four(self, top, back, foot, right, Color(0.3, 0.3, 0.3) if bad else ink.darkened(0.38))
	Kit.three(self, left, top, right, ink)
	# The door, with a light in it once the camp is done.
	var sill := left.lerp(right, 0.5)
	var wide := (right - left) * 0.2
	Kit.three(self, sill - wide, top.lerp(sill, 0.3), sill + wide, Color.WHITE if bad or won else Color(0.04, 0.04, 0.04))
	# Poles that cross over the roof, and a line to a peg.
	var thin := maxf(2.5, cell * 0.035)
	var pole := Color.BLACK if bad else Color.WHITE
	draw_line(top, top + (top - right) * 0.13, pole, thin)
	draw_line(top, top + (top - left) * 0.13, pole, thin)
	if not bad:
		draw_line(back, place.call(1.1, -0.52), Color(0.7, 0.7, 0.7), 2.0)
