extends Node2D
## Patchwork: cut the cloth into rectangles. Each holds one number, and the
## number says how many squares it has.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/patch_by_patch/logic.gd")
const Prints := preload("res://games/patch_by_patch/prints.gd")

const RULES := ["DRAG FROM CORNER TO CORNER", "A 6 WANTS A PATCH OF 6 SQUARES", "TAP A PATCH TO TAKE IT OFF", "ONE NUMBER IN EVERY PATCH"]
const NONE := Vector2i(-1, -1)

static var _list: PackedStringArray

var level := 1
var wide := 4
var tall := 4
var spots: Array = []  # the square of each number
var sizes: Array = []
var answer: Array = []  # the patch of each number
var patches: Array = []  # as laid so far, without area when not
var won := false
var hinted := 0

var hud := Hud.new()

var _looks := PackedInt32Array()  # which print each patch has
var _trail: Array = []
var _from := NONE  # the corner where the patch under the finger began
var _to := NONE
var _finger := -1
var _shown := -1  # the patch a hint shows
var _wrong := false  # and whether it has to go
var _pop := {}  # patch -> seconds since it was laid
var _fall := Rect2i()  # a patch that did not fit, and since when
var _fell := 1.0
var _glow := -1.0
var _cursor := Vector2i.ZERO
var _show_cursor := false
var _board := Rect2()
var _moving := true
var _cloth := Node2D.new()
var _kit := Kit.new()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/patch_by_patch/cloths.txt").replace("\r", "").split("\n", false)
	return _list


## The cloth of a level. After the last one the harder half comes back mirrored.
static func cloth(number: int) -> Dictionary:
	var count := list().size()
	if number <= count:
		return Logic.read(list()[number - 1])
	var half := count / 2
	var past := number - count - 1
	return Logic.read(list()[count - half + past % half], 1 + past / half % 3)


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_cloth)
	_cloth.show_behind_parent = true
	_cloth.draw.connect(_draw_cloth)
	add_child(_cloth)
	hud.setup(self, "patch_by_patch", "PATCHWORK", RULES[0])
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("patch_by_patch") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var made := cloth(level)
	wide = made.wide
	tall = made.tall
	spots = made.spots
	sizes = made.sizes
	answer = made.patches
	patches = _bare()
	# Neighbours get different prints.
	_looks.resize(answer.size())
	for k in answer.size():
		var look := (k * 3 + level) % Prints.COUNT
		for go in Prints.COUNT:
			if not range(k).any(func(other: int) -> bool: return _looks[other] == look and answer[other].grow(1).intersects(answer[k])):
				break
			look = (look + 1) % Prints.COUNT
		_looks[k] = look
	won = false
	hinted = 0
	_trail.clear()
	_from = NONE
	_to = NONE
	_finger = -1
	_shown = -1
	_pop.clear()
	_fell = 1.0
	_glow = -1.0
	_cursor = Vector2i.ZERO
	_kit.reset()
	hud.title.text = "CLOTH %d" % level
	hud.show_hint(RULES[level - 1] if level <= RULES.size() else "", 9999.0)
	_cloth.queue_redraw()
	_changed()


func _bare() -> Array:
	return answer.map(func(_patch: Rect2i) -> Rect2i: return Rect2i())


func laid() -> int:
	return patches.filter(func(patch: Rect2i) -> bool: return patch.has_area()).size()


func patch_at(square: Vector2i) -> int:
	for k in patches.size():
		if patches[k].has_point(square):
			return k
	return -1


## The numbers inside a rectangle.
func inside(rect: Rect2i) -> Array:
	return range(spots.size()).filter(func(k: int) -> bool: return rect.has_point(spots[k]))


## The number whose patch this could be, or -1.
func owner_of(rect: Rect2i) -> int:
	var found := inside(rect)
	return found[0] if found.size() == 1 and sizes[found[0]] == rect.get_area() else -1


func _changed() -> void:
	hud.message.text = "%d of %d patches" % [laid(), patches.size()]
	_moving = true
	# Patches never overlap and each is as big as its number: all of them fill the cloth.
	if won or laid() < patches.size():
		return
	won = true
	_glow = 0.0
	hud.message.text = "All sewn up!"
	hud.show_hint("", 0.0)
	_kit.celebrate(rating())


func rating() -> int:
	return 3 if hinted == 0 else 2 if hinted <= 2 else 1


func _finish() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "Every patch, and no hints" if _kit.stars == 3 else "Three stars: no hints")


func _keep() -> void:
	_trail.append(patches.duplicate())
	_unshow()


func _unshow() -> void:
	if _shown >= 0:
		_shown = -1
		hud.show_hint("", 0.0)


## The rectangle under the finger.
func draft() -> Rect2i:
	return Rect2i() if _from == NONE else Rect2i(_from, Vector2i.ONE).merge(Rect2i(_to, Vector2i.ONE))


func grab(square: Vector2i) -> void:
	if won or _from != NONE or square == NONE:
		return
	_from = square
	_to = square
	_cursor = square
	hud.play("tap", 0.9)
	_moving = true


func reach(square: Vector2i) -> void:
	if _from == NONE or square == NONE or square == _to:
		return
	_to = square
	_cursor = square
	_moving = true
	# It rises with the size, and is clear when the size is right.
	if owner_of(draft()) >= 0:
		hud.play("tap", 1.4)
		hud.buzz()
	else:
		hud.play("tick", 0.8 + draft().get_area() * 0.04)


func release() -> void:
	if _from == NONE:
		return
	var rect := draft()
	_from = NONE
	_moving = true
	if rect.get_area() == 1:
		take_off(rect.position)
	else:
		lay(rect)


func lay(rect: Rect2i) -> bool:
	if won:
		return false
	var k := owner_of(rect)
	if k < 0:
		_fall = rect
		_fell = 0.0
		hud.play("hit", 0.8)
		var held := inside(rect)
		hud.show_hint("No number in this patch" if held.is_empty() else "%d numbers in one patch" % held.size() if held.size() > 1
			else "%d squares, but the number says %d" % [rect.get_area(), sizes[held[0]]], 5.0)
		_shown = -1
		_moving = true
		return false
	if patches[k] == rect:
		hud.play("tick", 1.0)
		return true
	_keep()
	for other in patches.size():
		if patches[other].intersects(rect):
			patches[other] = Rect2i()
	patches[k] = rect
	_pop[k] = 0.0
	if level > RULES.size():
		hud.show_hint("", 0.0)
	if laid() < patches.size():
		hud.play("good", 0.85 + laid() * 0.05)
	hud.buzz(15)
	_changed()
	return true


func take_off(square: Vector2i) -> void:
	var k := patch_at(square)
	if won:
		return
	if k < 0:
		hud.play("tick", 0.7)
		hud.show_hint("Drag to cut a patch", 4.0)
		return
	_keep()
	patches[k] = Rect2i()
	_pop.erase(k)
	hud.play("whoosh", 1.2)
	_changed()


func undo() -> void:
	_from = NONE
	_moving = true
	if won or _trail.is_empty():
		return
	patches = _trail.pop_back()
	_pop.clear()
	_unshow()
	hud.play("tick", 0.7)
	_changed()


func clear() -> void:
	_from = NONE
	_moving = true
	if won or laid() == 0:
		return
	_keep()
	patches = _bare()
	_pop.clear()
	hud.play("whoosh", 0.8)
	_changed()


## The first press shows a patch, the second lays it or takes it off.
func hint() -> void:
	if won or _finger != -1:
		return
	_from = NONE
	if _shown >= 0:
		var k := _shown
		if _wrong:
			take_off(patches[k].position)
		else:
			lay(answer[k])
			hud.show_hint("", 0.0)
		return
	hinted += 1
	_moving = true
	hud.play("tick", 1.3)
	_wrong = false
	for k in patches.size():
		if patches[k].has_area() and patches[k] != answer[k]:
			_shown = k
			_wrong = true
			hud.show_hint("This patch is not right. Hint again to take it off", 9999.0)
			return
	# The number with the fewest ways left is the one to think about.
	var fits := Logic.fits(wide, tall, spots, sizes)
	var least := 999
	for k in patches.size():
		if patches[k].has_area():
			continue
		var ways: int = fits[k].filter(func(rect: Rect2i) -> bool:
			return not patches.any(func(other: Rect2i) -> bool: return other.intersects(rect))).size()
		if ways < least:
			least = ways
			_shown = k
	hud.show_hint("Only one patch fits this %d. Hint again to lay it" % sizes[_shown] if least == 1 else "The %d goes here. Hint again to lay it" % sizes[_shown], 9999.0)


## Draws the broadest patch that is still missing.
func show_how() -> Array:
	var best := -1
	for k in answer.size():
		if not patches[k].has_area() and (best < 0 or mini(answer[k].size.x, answer[k].size.y) > mini(answer[best].size.x, answer[best].size.y)):
			best = k
	if best < 0:
		return []
	return [PackedVector2Array([_centre(answer[best].position), _centre(answer[best].end - Vector2i.ONE)])]


func advance(delta: float) -> void:
	for k: int in _pop.keys():
		_pop[k] += delta
		_moving = true
		if _pop[k] > 0.3:
			_pop.erase(k)
	if _fell < 0.35:
		_fell += delta
		_moving = true
	if _glow >= 0.0 and _glow < 2.0:
		_glow += delta
		_moving = true
	_kit.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	# Room above for the number that tells the size of a patch.
	var space := _kit.place(hud.area()).grow_individual(-10.0, -36.0, -10.0, -10.0)
	var unit := minf(minf(space.size.x / wide, space.size.y / tall), 138.0)
	var size := Vector2(wide, tall) * unit
	var rect := Rect2(space.get_center() - size / 2.0, size)
	if rect != _board:
		_board = rect
		_moving = true
		_cloth.queue_redraw()
	if _moving:
		_moving = false
		queue_redraw()


func _unit() -> float:
	return _board.size.x / wide


func _centre(square: Vector2i) -> Vector2:
	return _board.position + (Vector2(square) + Vector2(0.5, 0.5)) * _unit()


func _place(rect: Rect2i) -> Rect2:
	return Rect2(_board.position + Vector2(rect.position) * _unit(), Vector2(rect.size) * _unit())


## `loose` keeps a finger that slides off the cloth on its edge.
func _square_at(point: Vector2, loose := false) -> Vector2i:
	if not loose and not _board.grow(14.0).has_point(point):
		return NONE
	return Vector2i(((point - _board.position) / _unit()).floor()).clamp(Vector2i.ZERO, Vector2i(wide - 1, tall - 1))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_show_cursor = false
		_moving = true
		if event.pressed and _finger == -1:
			_from = NONE  # a patch held with the keys
			grab(_square_at(event.position))
			if _from != NONE:
				_finger = event.index
		elif not event.pressed and event.index == _finger:
			_finger = -1
			release()
	elif event is InputEventScreenDrag and event.index == _finger:
		reach(_square_at(event.position, true))
	elif _finger != -1 or _kit.key(event):
		pass
	elif event.is_action_pressed("ui_accept"):
		_show_cursor = true
		if _from == NONE:
			grab(_cursor)
		else:
			release()
	else:
		var way := Kit.way(event)
		if way != Vector2i.ZERO and not won:
			_show_cursor = true
			_moving = true
			var to := (_cursor + way).clamp(Vector2i.ZERO, Vector2i(wide - 1, tall - 1))
			if _from != NONE:
				reach(to)
			else:
				_cursor = to
				hud.play("tick", 1.0)


# --- Drawing ---

func _draw_cloth() -> void:
	var unit := _unit()
	Shapes.bar(_cloth, _board.grow(13.0), 18.0, Color(0.5, 0.5, 0.5))
	Shapes.bar(_cloth, _board.grow(8.0), 14.0, Color(0.115, 0.115, 0.115))
	# The weave, and a chalk line for every square.
	var weave := PackedVector2Array()
	for i in int(_board.size.y / 9.0):
		var y := _board.position.y + 4.5 + i * 9.0
		weave.append_array([Vector2(_board.position.x, y), Vector2(_board.end.x, y)])
	_cloth.draw_multiline(weave, Color(0.155, 0.155, 0.155), 3.0)
	var chalk := PackedVector2Array()
	for x in range(1, wide):
		chalk.append_array([_board.position + Vector2(x * unit, 0), _board.position + Vector2(x * unit, _board.size.y)])
	for y in range(1, tall):
		chalk.append_array([_board.position + Vector2(0, y * unit), _board.position + Vector2(_board.size.x, y * unit)])
	_cloth.draw_multiline(chalk, Color(0.37, 0.37, 0.37), 2.5)


func _draw() -> void:
	var unit := _unit()
	for k in patches.size():
		if patches[k].has_area():
			var rect := _place(patches[k]).grow(-2.5)
			if _pop.has(k):
				rect = rect.grow(sin(_pop[k] / 0.3 * PI) * unit * 0.07)
			var thread := Color.WHITE
			if won and _glow * 1.2 > float(patches[k].position.x + patches[k].position.y) / (wide + tall):
				thread = Ui.ACCENT
			Prints.draw(self, _looks[k], rect, unit, thread)
	for k in spots.size():
		_draw_number(k, unit, patches[k].has_area())
	if _fell < 0.35:
		var late := _fell / 0.35
		var rect := _place(_fall).grow(-unit * 0.25 * late)
		rect.position.y += unit * 0.3 * late * late
		draw_rect(rect, Color(0.8, 0.8, 0.8, 1.0 - late), false, 5.0)
	if _shown >= 0:
		_frame(_place(patches[_shown] if _wrong else answer[_shown]), unit)
		if _wrong:
			var at := _place(patches[_shown]).get_center()
			for ink: Array in [[Color.BLACK, 20.0], [Ui.ACCENT, 9.0]]:
				draw_line(at - Vector2(28, 28), at + Vector2(28, 28), ink[0], ink[1])
				draw_line(at + Vector2(28, -28), at + Vector2(-28, 28), ink[0], ink[1])
	if _from != NONE:
		_draw_draft(unit)
	elif _show_cursor and not won:
		_frame(_place(Rect2i(_cursor, Vector2i.ONE)), unit)


func _draw_number(k: int, unit: float, covered: bool) -> void:
	var at := _centre(spots[k])
	if covered:
		# A button sewn on the patch.
		Shapes.disc(self, at, unit * 0.3, Color(0.03, 0.03, 0.03))
		Shapes.ring(self, at, unit * 0.27, 0.1, Color(0.55, 0.55, 0.55))
	Kit.write(self, at, str(sizes[k]), int(clampf(unit * (0.36 if covered else 0.48), 30.0, 60.0)), Color.WHITE)


## A running stitch round a rectangle.
func _frame(rect: Rect2, unit: float) -> void:
	draw_rect(rect.grow(-4.0), Color.BLACK, false, 14.0)
	draw_multiline(Prints.stitches(rect.grow(-4.0), unit * 0.17), Ui.ACCENT, 7.0)


func _draw_draft(unit: float) -> void:
	var rect := draft()
	var fits := owner_of(rect) >= 0
	var place := _place(rect)
	if fits:
		draw_rect(place.grow(-3.0), Color(Ui.ACCENT, 0.4))
		draw_rect(place.grow(-4.0), Color.BLACK, false, 16.0)
		draw_rect(place.grow(-4.0), Ui.ACCENT, false, 8.0)
	else:
		draw_rect(place.grow(-3.0), Color(Ui.ACCENT, 0.18))
		_frame(place, unit)
	if rect.get_area() == 1:
		return
	# How many squares, above the patch where no finger hides it.
	var at := Vector2(place.get_center().x, maxf(place.position.y - 6.0, _board.position.y - 6.0))
	var r := 34.0
	Shapes.disc(self, at, r + 5.0, Color.BLACK)
	Shapes.disc(self, at, r, Ui.ACCENT)
	if not fits:
		Shapes.disc(self, at, r - 5.0, Color.BLACK)
	Kit.write(self, at, str(rect.get_area()), 36, Color.BLACK if fits else Color.WHITE)
