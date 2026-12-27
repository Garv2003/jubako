extends Control
## The first thing to open. Loading the whole app keeps the window too busy to
## answer Windows, which then puts a blank picture on the taskbar and may keep
## it. So there this small screen shows the box while the app loads behind it.

const APP := "res://main.tscn"
const MARK := preload("res://assets/mark.png")
const Desk := preload("res://shared/desk.gd")
const LEAST := 0.8  # seconds; Windows asked for the icon within 0.2 in tests, a busy PC needs more

var _time := 0.0


func _ready() -> void:
	if Desk.wanted(get_tree()):
		Desk.place_window(get_window())
	if OS.has_feature("windows") and ResourceLoader.load_threaded_request(APP) == OK:
		return
	set_process(false)
	get_tree().change_scene_to_file.call_deferred(APP)


func _process(delta: float) -> void:
	_time += minf(delta, 0.1)
	var state := ResourceLoader.load_threaded_get_status(APP)
	if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS or _time < LEAST:
		return
	set_process(false)
	if state == ResourceLoader.THREAD_LOAD_LOADED:
		get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(APP))
	else:
		get_tree().change_scene_to_file(APP)


## In real pixels, just as the system and the start animation draw it.
func _draw() -> void:
	var side := MARK.get_width() * size.x / maxf(DisplayServer.window_get_size().x, 1.0)
	draw_texture_rect(MARK, Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side)), false)
