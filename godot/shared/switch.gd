extends Button
## One line of settings: its name on the left, a switch on the right. The whole
## line can be pressed. Drawn in white, for the dark trays of pop-ups.

const Ui := preload("res://shared/ui.gd")
const Shapes := preload("res://shared/shapes.gd")
const Settings := preload("res://shared/settings.gd")

const PILL := Vector2(100, 56)

var on := false
var _slide := 0.0  # 0 is off, 1 is on
var _name := ""
var _tint := Color.WHITE


func _init(words: String, now: bool, tint := Color.WHITE) -> void:
	_tint = tint
	_name = words
	text = words
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	custom_minimum_size = Vector2(0, Ui.TOUCH)
	add_theme_font_size_override("font_size", 34)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(state, Color.WHITE)
	for state in ["normal", "hover", "pressed"]:
		var look := Ui.box({"normal": Color(0, 0, 0, 0), "hover": Color(1, 1, 1, 0.06), "pressed": Color(1, 1, 1, 0.12)}[state], Color.BLACK, 0, 16)
		look.content_margin_left = 10
		add_theme_stylebox_override(state, look)
	var focus := Ui.box(Color.TRANSPARENT, Color.WHITE, 6, 18)
	focus.draw_center = false
	add_theme_stylebox_override("focus", focus)
	Shapes.prepare(self)
	on = now
	_slide = float(on)
	_say()


func _say() -> void:
	accessibility_name = "%s, %s" % [_name, "on" if on else "off"]


func turn(now: bool) -> void:
	on = now
	_say()
	if Settings.effects and is_inside_tree():
		create_tween().tween_method(_show, _slide, float(on), 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_show(float(on))


func _show(value: float) -> void:
	_slide = value
	queue_redraw()


## On is a filled pill with an open knob on the right, off is an outline with a
## solid knob on the left, so it reads without colour.
func _draw() -> void:
	var pill := Rect2(Vector2(size.x - PILL.x - 10.0, (size.y - PILL.y) / 2.0), PILL)
	var look := Ui.box(Color(_tint, _slide), Color(0.55, 0.55, 0.55).lerp(_tint, _slide), 5, int(PILL.y / 2.0))
	draw_style_box(look, pill)
	var knob := pill.position + Vector2(lerpf(PILL.y / 2.0, PILL.x - PILL.y / 2.0, _slide), PILL.y / 2.0)
	Shapes.disc(self, knob, lerpf(14.0, 18.0, _slide), Color(0.75, 0.75, 0.75).lerp(Color.BLACK, _slide))
