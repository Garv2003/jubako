extends ScrollContainer
## Cards beside each other inside a list that goes up and down. A drag sideways
## moves the row, and a drag or the wheel up and down moves the list.

enum Way { OPEN, SIDEWAYS, UPRIGHT }

const SURE := 10.0  # how far a finger moves before its way is clear

var outer: ScrollContainer
var _moved := Vector2.ZERO
var _way := Way.OPEN


func _init() -> void:
	vertical_scroll_mode = SCROLL_MODE_DISABLED
	horizontal_scroll_mode = SCROLL_MODE_SHOW_NEVER
	follow_focus = true
	mouse_filter = MOUSE_FILTER_PASS


## A drag keeps the way it starts in, because no finger moves quite straight.
## And without this the wheel would move the row while the list stands still.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_moved = Vector2.ZERO
		_way = Way.OPEN
	elif event is InputEventScreenDrag:
		_moved += event.relative
		if _way == Way.OPEN and _moved.length() >= SURE:
			_way = Way.SIDEWAYS if absf(_moved.x) > absf(_moved.y) else Way.UPRIGHT
		event.relative *= [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN][_way]
	if event is InputEventMouseButton and event.pressed and not event.shift_pressed \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var way := -1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
		var much: float = event.factor if event.factor > 0.0 else 1.0
		outer.scroll_vertical += int(way * much * outer.size.y / 8.0)
		accept_event()
