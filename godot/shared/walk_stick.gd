extends Node
## Walking with one finger: put it down anywhere and pull. A short touch without
## a pull, a second finger, or Space, is a tap. Keys walk too.

signal tapped

const REACH := 84.0  # pull for full speed
const STILL := 20.0  # less than this is no pull
const QUICK := 0.35  # seconds a tap may last

var value := Vector2.ZERO  # -1 to 1 each way
var from := Vector2.ZERO
var at := Vector2.ZERO
var held := false

var _finger := -1
var _pulled := false
var _time := 0.0


## Call every frame, before using `value`.
func read(delta: float) -> void:
	_time += delta
	var keys := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if keys != Vector2.ZERO:
		value = keys
	elif held and _pulled:
		var pull := (at - from) / REACH
		value = pull.normalized() * clampf((pull.length() - 0.12) / 0.88, 0.0, 1.0)
	else:
		value = Vector2.ZERO


func let_go() -> void:
	held = false
	_finger = -1
	value = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if held:
				tapped.emit()
				return
			held = true
			_finger = event.index
			_pulled = false
			_time = 0.0
			from = event.position
			at = from
		elif held and event.index == _finger:
			let_go()
			if not _pulled and _time < QUICK:
				tapped.emit()
	elif event is InputEventScreenDrag and held and event.index == _finger:
		at = event.position
		var pull := at - from
		if pull.length() > STILL:
			_pulled = true
		# The middle follows a finger that goes too far, so turning back is quick.
		if pull.length() > REACH * 1.25:
			from = at - pull.normalized() * REACH * 1.25
	elif event.is_action_pressed("ui_accept"):
		tapped.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		let_go()
