extends Node2D
## What level puzzles share: a row of buttons under the board, their keys, and
## one to three stars that pop up in place of the buttons at the end. Also a few
## cheap ways to draw. Used by the six games of batch 33.

signal finished  # the stars have been looked at

const Ui := preload("res://shared/ui.gd")
const Shapes := preload("res://shared/shapes.gd")

const BAR := 96.0
const GAP := 14.0
const LONG := 1.7  # seconds the solved picture is shown before the panel

var stars := 0

var _hud: CanvasLayer
var _buttons: Array[Button] = []
var _keys: Array[int] = []
var _age := -1.0
var _middle := Vector2.ZERO
var _placed := Rect2()


## `entries` holds [text, action, key] for each button.
func setup(hud: CanvasLayer, entries: Array) -> void:
	Shapes.prepare(self)
	_hud = hud
	for entry in entries:
		var node := Ui.button(entry[0], Ui.Kind.OUTLINE)
		node.focus_mode = Control.FOCUS_NONE
		node.custom_minimum_size = Vector2.ZERO
		node.pressed.connect(entry[1])
		add_child(node)
		_buttons.append(node)
		_keys.append(entry[2])


## Puts the buttons at the foot of `space` and returns what is left above.
func place(space: Rect2) -> Rect2:
	if space != _placed:
		_placed = space
		var wide := minf(space.size.x, 700.0)
		var each := (wide - GAP * (_buttons.size() - 1)) / _buttons.size()
		for i in _buttons.size():
			_buttons[i].size = Vector2(each, BAR)
			_buttons[i].position = Vector2(space.get_center().x - wide / 2.0 + i * (each + GAP), space.end.y - BAR)
		_middle = Vector2(space.get_center().x, space.end.y - BAR / 2.0)
		queue_redraw()
	return space.grow_side(SIDE_BOTTOM, -BAR - 20.0)


## True when the event was one of the buttons' keys.
func key(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo:
		return false
	var code: int = KEY_Z if event.keycode == KEY_BACKSPACE else event.keycode
	var at := _keys.find(code)
	if at < 0 or _age >= 0.0:
		return false
	_buttons[at].pressed.emit()
	return true


func label(at: int, text: String) -> void:
	if _buttons[at].text != text:
		_buttons[at].text = text


func reset() -> void:
	stars = 0
	_age = -1.0
	for node in _buttons:
		node.visible = true
	queue_redraw()


func celebrate(count: int) -> void:
	stars = count
	_age = 0.0
	for node in _buttons:
		node.visible = false
	_hud.play("great", 1.0)
	_hud.buzz(30)


func advance(delta: float) -> void:
	if _age < 0.0 or _age >= LONG:
		return
	for i in stars:
		var due := 0.35 + i * 0.25
		if _age < due and _age + delta >= due:
			_hud.play("good", 1.0 + i * 0.2)
			_hud.burst(_middle + Vector2((i - 1) * 104.0, 0), Ui.ACCENT, 8)
	_age += delta
	queue_redraw()
	if _age >= LONG:
		finished.emit()


func _draw() -> void:
	if _age < 0.0:
		return
	for i in 3:
		var at := _middle + Vector2((i - 1) * 104.0, 0)
		star(self, at, 40.0, Ui.DIM)
		star(self, at, 31.0, Color.BLACK)
		var pop := clampf((_age - 0.35 - i * 0.25) / 0.25, 0.0, 1.0)
		if i < stars and pop > 0.0:
			star(self, at, 44.0 * (pop + sin(pop * PI) * 0.4), Ui.ACCENT)


static func star(canvas: CanvasItem, at: Vector2, r: float, ink: Color) -> void:
	for i in 5:
		var way := -PI / 2.0 + TAU * i / 5.0
		four(canvas, at, at + Vector2.from_angle(way - PI / 5.0) * r * 0.5, at + Vector2.from_angle(way) * r, at + Vector2.from_angle(way + PI / 5.0) * r * 0.5, ink)


## A quad without dents, corners in order.
static func four(canvas: CanvasItem, a: Vector2, b: Vector2, c: Vector2, d: Vector2, ink: Color) -> void:
	canvas.draw_primitive(PackedVector2Array([a, b, c, d]), PackedColorArray([ink, ink, ink, ink]), PackedVector2Array())


static func three(canvas: CanvasItem, a: Vector2, b: Vector2, c: Vector2, ink: Color) -> void:
	canvas.draw_primitive(PackedVector2Array([a, b, c]), PackedColorArray([ink, ink, ink]), PackedVector2Array())


static func write(canvas: CanvasItem, at: Vector2, text: String, points: int, ink: Color) -> void:
	var font := ThemeDB.fallback_font
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	canvas.draw_string(font, at + Vector2(-wide / 2.0, points * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, ink)


## Two dots and a mouth: `mood` is 1 for glad, 0 for calm, -1 for worried.
static func face(canvas: CanvasItem, at: Vector2, r: float, mood: float, ink: Color) -> void:
	for side: float in [-1.0, 1.0]:
		Shapes.disc(canvas, at + Vector2(side * r * 0.42, -r * 0.14), r * 0.15, ink)
	var from := at + Vector2(-r * 0.32, r * (0.38 - mood * 0.12))
	for i in range(1, 5):
		var x := -1.0 + i * 0.5
		var to := at + Vector2(x * r * 0.32, r * (0.38 + mood * (0.16 - 0.28 * x * x)))
		canvas.draw_line(from, to, ink, maxf(2.0, r * 0.11))
		from = to


## The way pressed on a pad or keyboard, or zero.
static func way(event: InputEvent) -> Vector2i:
	for pair in [["ui_left", Vector2i.LEFT], ["ui_right", Vector2i.RIGHT], ["ui_up", Vector2i.UP], ["ui_down", Vector2i.DOWN]]:
		if event.is_action_pressed(pair[0], true):
			return pair[1]
	return Vector2i.ZERO


## Lists end, levels do not: after the last one the later half comes back,
## turned and mirrored in seven other ways. Returns [index, way 0 to 7].
static func pick(number: int, count: int) -> Array:
	if number <= count:
		return [number - 1, 0]
	var half := count / 2
	var past := number - 1 - count
	return [count - half + past % half, 1 + past / half % 7]


## Where a square of a board goes when the board is turned one of eight ways.
static func turned(at: Vector2i, side: int, how: int) -> Vector2i:
	if how & 1:
		at.x = side - 1 - at.x
	if how & 2:
		at.y = side - 1 - at.y
	return Vector2i(at.y, at.x) if how & 4 else at


## How the end panel reads.
static func verdict(count: int) -> String:
	return ["Solved", "Solved", "Well done", "Three stars"][count]
