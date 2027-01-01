extends CanvasLayer
## 3, 2, 1 over a game that stands still, so that all phones start together.

const Ui := preload("res://shared/ui.gd")
const Sfx := preload("res://shared/sfx.gd")

static var hurry := false  # tests do not wait

var _sfx := Sfx.new()


## Call after adding this to the tree. `over` is called when the game may move.
func run(over: Callable) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 9
	add_child(_sfx)
	get_tree().paused = true
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var number := Ui.label("", 260)
	number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(number)
	for left in [] if hurry else [3, 2, 1]:
		number.text = str(left)
		_sfx.play("tick", 1.0)
		await get_tree().create_timer(0.8).timeout
	_sfx.play("open")
	over.call()
	queue_free()
