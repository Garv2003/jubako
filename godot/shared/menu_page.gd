extends CanvasLayer
## A page of text and buttons under each other, in the middle of the screen.
## Party night and Play together are made of these.

const Ui := preload("res://shared/ui.gd")
const Sfx := preload("res://shared/sfx.gd")
const HomeSky := preload("res://shared/home_sky.gd")
const Settings := preload("res://shared/settings.gd")

const WIDE := 672.0
const GAP := 14

var _sky := HomeSky.new()
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _sfx := Sfx.new()


func _make(tint: Color) -> void:
	Settings.load_once()
	Ui.ACCENT = tint
	add_child(_sfx)
	_sky.modulate = Color.WHITE.lerp(tint, 0.45) * Color(0.62, 0.62, 0.62)
	add_child(_sky)
	_scroll.get_v_scroll_bar().value_changed.connect(_sky.place)
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.follow_focus = true
	add_child(_scroll)
	var centre := HBoxContainer.new()
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(centre)
	centre.add_child(_list)
	_list.custom_minimum_size.x = WIDE
	_list.add_theme_constant_override("separation", 20)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var inset := Ui.insets(get_viewport())
	_scroll.offset_top = inset.position.y
	_scroll.offset_bottom = -inset.size.y
	_sky.place(_scroll.scroll_vertical)


func _clear() -> void:
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()


## Gives the focus to the button with this text, or to the one marked as first.
func _focus(text := "") -> void:
	var first: Button = null
	for button: Button in _list.find_children("*", "Button", true, false):
		if text != "" and button.text == text or text == "" and button.has_meta("first"):
			first = button
	if first != null:
		first.grab_focus(true)


func _head(text: String, way_out: String, back: Callable) -> void:
	_gap(12)
	var row := HBoxContainer.new()
	_list.add_child(row)
	var title := Ui.label(text, 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var home := _button(way_out, back, Ui.Kind.OUTLINE)
	home.custom_minimum_size = Vector2(150, Ui.TOUCH)
	home.size_flags_horizontal = Control.SIZE_SHRINK_END
	home.add_theme_font_size_override("font_size", 30)
	row.add_child(home)


func _gap(tall: float) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = tall
	_list.add_child(space)


func _button(text: String, action: Callable, kind: Ui.Kind, first := false) -> Button:
	var node := Ui.button(text, kind)
	node.custom_minimum_size.x = 0
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.pressed.connect(action)
	if first:
		node.set_meta("first", true)
	return node


func _row(buttons: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	for button: Button in buttons:
		row.add_child(button)
	_list.add_child(row)


func _say(text: String, size := 32, alpha := 0.85) -> Label:
	var node := Ui.label(text, size, alpha)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.custom_minimum_size.x = WIDE
	_list.add_child(node)
	return node
