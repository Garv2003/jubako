extends Node2D
## Twenty-six big letter keys in three rows, for any game with letters. Set
## `place` and the marks, listen to `pressed`. A real keyboard works too: hand
## its events to `typed()`.

signal pressed(letter: String)

const Ui := preload("res://shared/ui.gd")
const Shapes := preload("res://shared/shapes.gd")

enum { PLAIN, QUIET, BRIGHT }  # QUIET keys still work, they only look dim
const ROWS := ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]
const HIGH := 104.0  # one row
const GAP := 5.0

var place := Rect2():  # give it at least 640 x 312
	set(value):
		if value != place:
			place = value
			queue_redraw()
var marks := {}  # letter -> PLAIN, QUIET or BRIGHT

var _down := ""
var _down_for := 0.0
var _font: Font


func _ready() -> void:
	Shapes.prepare(self)
	_font = ThemeDB.fallback_font
	set_process(false)


func mark(new_marks: Dictionary) -> void:
	if new_marks != marks:
		marks = new_marks
		queue_redraw()


func key_rect(letter: String) -> Rect2:
	var wide := minf(place.size.x / 10.0, 84.0)
	for row in 3:
		var at: int = ROWS[row].find(letter)
		if at >= 0:
			var from: float = place.get_center().x - ROWS[row].length() * wide / 2.0
			return Rect2(from + at * wide, place.position.y + row * place.size.y / 3.0, wide, place.size.y / 3.0)
	return Rect2()


func letter_at(point: Vector2) -> String:
	for row in ROWS:
		for letter in row:
			if key_rect(letter).has_point(point):
				return letter
	return ""


## Touches and typed letters. True when the event was a letter.
func typed(event: InputEvent) -> bool:
	var letter := ""
	if event is InputEventScreenTouch and event.pressed:
		letter = letter_at(event.position)
	elif event is InputEventKey and event.pressed and not event.echo and not event.ctrl_pressed:
		if event.keycode >= KEY_A and event.keycode <= KEY_Z:
			letter = char(event.keycode)
	if letter == "":
		return false
	_down = letter
	_down_for = 0.12
	set_process(true)
	queue_redraw()
	pressed.emit(letter)
	return true


func _process(delta: float) -> void:
	_down_for -= delta
	if _down_for <= 0.0:
		_down = ""
		set_process(false)
		queue_redraw()


func _draw() -> void:
	for row in ROWS:
		for letter in row:
			var kind: int = marks.get(letter, PLAIN)
			var rect := key_rect(letter).grow(-GAP / 2.0)
			var fill := Color(0.12, 0.12, 0.12) if kind == QUIET else Color(0.3, 0.3, 0.3)
			if letter == _down:
				fill = Ui.ACCENT
			elif kind == BRIGHT:
				fill = Color.WHITE
			Shapes.bar(self, rect, 12.0, fill)
	for row in ROWS:
		for letter in row:
			var kind: int = marks.get(letter, PLAIN)
			var ink := Color.WHITE if kind == PLAIN else Color(0.5, 0.5, 0.5) if kind == QUIET else Color.BLACK
			if letter == _down:
				ink = Color.BLACK
			var rect := key_rect(letter)
			draw_string(_font, Vector2(rect.position.x, rect.get_center().y + 15.0), letter, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 42, ink)
