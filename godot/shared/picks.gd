extends Control
## Real buttons laid over things a party game draws itself, so fingers, the
## mouse, Tab, the arrow keys and Enter all work on them. They lie below the
## curtain of pass.gd. Call setup() once and lay() whenever they change.

const Ui := preload("res://shared/ui.gd")
const Pass := preload("res://shared/pass.gd")

const GUARD := 0.25  # presses this soon after other buttons appeared are stray

var _laid: Array = []
var _pass: Pass
var _calls: Array[Callable] = []
var _age := 0.0
var _hidden := true


func setup(pass_round: Pass) -> void:
	_pass = pass_round
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pass_round.add_child(self)
	pass_round.move_child(self, 0)


## Each is [Rect2, what to call, name for screen readers]. As many as before
## keep the focus where it was. An empty list takes them all away.
func lay(list: Array) -> void:
	_laid = list
	var fresh := list.size() != get_child_count()
	if fresh:
		_age = 0.0
		for old in get_children():
			remove_child(old)
			old.queue_free()
	_calls.clear()
	for i in list.size():
		_calls.append(list[i][1])
		if fresh:
			add_child(_button(i))
		var button: Button = get_child(i)
		button.position = list[i][0].position
		button.size = list[i][0].size
		button.accessibility_name = list[i][2]
	if fresh and not list.is_empty() and is_inside_tree() and not _pass._hud.is_open():
		get_child(0).grab_focus(true)


## The buttons of an unfinished game.
func resumed() -> void:
	var age := _age
	lay(_laid)
	_age = age


func _button(index: int) -> Button:
	var button := Button.new()
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("pressed", Ui.box(Color(1, 1, 1, 0.25), Color.TRANSPARENT, 0, 20))
	var focus := Ui.box(Color.TRANSPARENT, Color.WHITE, 6, 26)
	focus.draw_center = false
	focus.set_expand_margin_all(4)
	button.add_theme_stylebox_override("focus", focus)
	button.pressed.connect(press.bind(index))
	return button


func press(index: int) -> void:
	if index < _calls.size() and _age >= GUARD and not _pass.covering and not _pass.waiting and not _pass._hud.is_open():
		_calls[index].call()


func advance(delta: float) -> void:
	_age += delta


## The keyboard goes back to where it was after pass.gd offered new buttons.
## The outline stays hidden for people who play with a finger.
func focused() -> int:
	for i in get_child_count():
		if get_child(i).has_focus():
			_hidden = not get_child(i).has_focus(true)
			return i
	return -1


func focus(index: int) -> void:
	if index >= 0 and index < get_child_count():
		get_child(index).grab_focus(_hidden)


## Boxes for `count` things, at most `across` in a row, each row in the middle.
static func grid(room: Rect2, count: int, across: int, most: Vector2, gap := 12.0) -> Array[Rect2]:
	var rows := ceili(float(count) / across)
	var columns := mini(count, across)
	var size := Vector2((room.size.x - gap * (columns - 1)) / columns, (room.size.y - gap * (rows - 1)) / rows).min(most)
	var left := room.get_center().x - (size.x * columns + gap * (columns - 1)) / 2.0
	var boxes: Array[Rect2] = []
	for i in count:
		boxes.append(Rect2(Vector2(left + (i % columns) * (size.x + gap), room.position.y + (i / columns) * (size.y + gap)), size))
	return boxes
