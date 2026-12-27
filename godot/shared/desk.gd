extends Node
## The window on a computer: a good size for this screen at the first start, and
## later the size and place it had when it was closed. F11 or Alt and Enter fill
## the screen. Phones and tablets need none of this.

const Settings := preload("res://shared/settings.gd")

const PATH := "user://window.cfg"
const TALL := 0.86  # share of the height that is free on the screen
const SHAPE := 1.2  # wide enough for two trays side by side at home
const LEAST := Vector2i(360, 600)
const SHOWN := 120  # pixels of the window that must be on a screen to be found


## Only for the app itself, never when a test runs it.
static func wanted(tree: SceneTree) -> bool:
	return OS.has_feature("pc") and DisplayServer.get_name() != "headless" and tree.get_script() == null


static var _placed := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	place_window(get_window())
	if OS.has_feature("windows"):
		_show_icon()


## Windows may ask for the icon before the app can answer, and then keeps a blank
## one on the taskbar. It asks again when the title changes, so a space comes
## and goes at the end of it.
func _show_icon() -> void:
	var title: String = ProjectSettings.get_setting("application/config/name")
	for wait in [0.6, 1.0, 2.0, 4.0]:
		await get_tree().create_timer(wait).timeout
		var window := get_window()
		window.title = title + " " if window.title == title else title


## Once, as early as possible, so that nobody sees the window change its size.
static func place_window(window: Window) -> void:
	if _placed:
		return
	_placed = true
	var screen := DisplayServer.window_get_current_screen()
	var free := DisplayServer.screen_get_usable_rect(screen)
	window.min_size = least(free.size, DisplayServer.screen_get_dpi(screen))
	var file := ConfigFile.new()
	file.load(PATH)
	var place := Rect2i(file.get_value("window", "place", Rect2i()))
	var screens: Array[Rect2i] = []
	for i in DisplayServer.get_screen_count():
		screens.append(DisplayServer.screen_get_usable_rect(i))
	if not can_use(place, screens):
		place = first_place(free)
	window.size = place.size
	window.position = place.position
	if file.get_value("window", "large", false):
		window.mode = Window.MODE_MAXIMIZED
	Settings.load_once()
	Settings.fill_screen()


## In the middle, with room for the title bar.
static func first_place(free: Rect2i) -> Rect2i:
	var tall := roundi(free.size.y * TALL)
	var size := Vector2i(mini(roundi(tall * SHAPE), roundi(free.size.x * 0.94)), tall)
	return Rect2i(free.position + (free.size - size) / 2 + Vector2i(0, roundi(free.size.y * 0.02)), size)


## Bigger where a screen packs its pixels closely, but never bigger than half of it.
static func least(free: Vector2i, dpi: int) -> Vector2i:
	var by := clampf(dpi / 96.0, 1.0, 2.5)
	return Vector2i(Vector2(LEAST) * by).min(Vector2i(free.x / 2, free.y * 2 / 3))


## A screen may be gone since last time, or have become smaller.
static func can_use(place: Rect2i, screens: Array[Rect2i]) -> bool:
	for screen in screens:
		var seen := screen.intersection(place)
		if seen.size.x >= SHOWN and seen.size.y >= SHOWN and place.position.y >= screen.position.y \
				and place.size.x <= screen.size.x and place.size.y <= screen.size.y:
			return true
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event.keycode == KEY_F11 or event.keycode == KEY_ENTER and event.alt_pressed):
		get_viewport().set_input_as_handled()
		Settings.full_screen = not Settings.full_screen
		Settings.store()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		keep()


func keep() -> void:
	var window := get_window()
	var file := ConfigFile.new()
	file.load(PATH)
	# While it fills the screen, the size from before is the one to remember.
	if window.mode == Window.MODE_WINDOWED:
		file.set_value("window", "place", Rect2i(window.position, window.size))
	if window.mode in [Window.MODE_WINDOWED, Window.MODE_MAXIMIZED]:
		file.set_value("window", "large", window.mode == Window.MODE_MAXIMIZED)
	file.save(PATH)
