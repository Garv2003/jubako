extends Button
## The heart that makes a game a favourite. Filled when it is one.

const Ui := preload("res://shared/ui.gd")
const Settings := preload("res://shared/settings.gd")
const SIDE := 100.0

var _id: String


func _init(id: String) -> void:
	_id = id
	custom_minimum_size = Vector2(SIDE, SIDE)
	size = custom_minimum_size
	pivot_offset = size / 2.0
	for state in ["normal", "hover", "pressed"]:
		add_theme_stylebox_override(state, Ui.box(Color.BLACK, Color.WHITE, 4, 50))
	var focus := Ui.box(Color.TRANSPARENT, Color.WHITE, 6, 58)
	focus.draw_center = false
	focus.set_expand_margin_all(9)
	add_theme_stylebox_override("focus", focus)
	_name_it()


func turn() -> void:
	Settings.favour(_id)
	_name_it()
	queue_redraw()
	if Settings.effects:
		scale = Vector2(1.25, 1.25)
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _name_it() -> void:
	accessibility_name = "Take out of favourites" if _id in Settings.favourites else "Add to favourites"
	tooltip_text = accessibility_name


func _draw() -> void:
	paint(self, size / 2.0, 52.0, Color.WHITE, _id in Settings.favourites)


## A heart `wide` across with its middle at `at`.
static func paint(on: CanvasItem, at: Vector2, wide: float, color: Color, full: bool) -> void:
	var points := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		points.append(at + Vector2(16.0 * pow(sin(a), 3.0),
			-(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) - 2.0) * wide / 32.0)
	if full:
		on.draw_colored_polygon(points.slice(0, 32), color)
	on.draw_polyline(points, color, maxf(2.0, wide * 0.1), true)
