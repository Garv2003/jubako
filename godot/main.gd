extends Node
## Shows the menu, opens one game at a time, and keeps the window sensible on
## phones, tablets and desktops.

const Going := preload("res://shared/going.gd")
const Resume := preload("res://shared/resume.gd")
const Hud := preload("res://shared/hud.gd")
const Menu := preload("res://menu.gd")
const Together := preload("res://together.gd")
const Save := preload("res://shared/save.gd")
const Room := preload("res://shared/room.gd")
const Countdown := preload("res://shared/countdown.gd")
const PartyNight := preload("res://party_night.gd")
const Desk := preload("res://shared/desk.gd")
const Night := preload("res://shared/night.gd")
const Splash := preload("res://shared/splash.gd")
const Quality := preload("res://shared/quality.gd")
const Ui := preload("res://shared/ui.gd")
const Sfx := preload("res://shared/sfx.gd")
const Settings := preload("res://shared/settings.gd")
const Registry := preload("res://games/registry.gd")
const BoardDuel := preload("res://shared/board_duel.gd")

const BASE := Vector2i(720, 1280)
const WIDE := Vector2i(960, 1280)  # play area used in landscape windows

var _menu := Menu.new()
var _night: PartyNight  # while it is on the screen, or a game of it is
var _together: Together  # the same
var _quality := Quality.new()
var _game: Node
var _curtain := CanvasLayer.new()
var _sheet := ColorRect.new()
var _list: Array[String] = []  # games still to open by themselves


func _ready() -> void:
	Going.on = true
	# Before the menu reads the scores.
	BoardDuel.renew_saved()
	Night.restore()
	if Desk.wanted(get_tree()):
		add_child(Desk.new())
	_add_keys()
	add_child(_quality)
	get_tree().root.size_changed.connect(_fit_window)
	_fit_window()
	_menu.chosen.connect(open_game)
	_menu.night.connect(open_night)
	_menu.together.connect(open_together)
	add_child(_menu)
	_curtain.layer = 10
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.hide()
	_curtain.add_child(_sheet)
	add_child(_curtain)
	if Settings.effects:
		var splash := Splash.new()
		add_child(splash)
		splash.fly.call_deferred(_menu.mark)
	# For showing some games to people: `jubako.exe -- --games=maze,shove` opens
	# them one after another.
	for word in OS.get_cmdline_user_args():
		if word.begins_with("--games="):
			for id in word.trim_prefix("--games=").split(",", false):
				if id in Registry.ids():
					_list.append(id)
	if not _list.is_empty():
		get_tree().create_timer(1.4).timeout.connect(_next_of_list)


## WASD works wherever the arrow keys do.
func _add_keys() -> void:
	for pair in [["ui_left", KEY_A], ["ui_right", KEY_D], ["ui_up", KEY_W], ["ui_down", KEY_S]]:
		var key := InputEventKey.new()
		key.physical_keycode = pair[1]
		InputMap.action_add_event(pair[0], key)


## Tall screens are filled. In a wide window a game keeps a centred portrait
## board with black sides, while the menu uses the full width.
func _fit_window() -> void:
	var root := get_tree().root
	var wide := root.size.x > root.size.y * 0.8
	root.content_scale_size = WIDE if wide else BASE
	root.content_scale_aspect = (
		Window.CONTENT_SCALE_ASPECT_KEEP if wide and _game != null
		else Window.CONTENT_SCALE_ASPECT_EXPAND
	)


func _next_of_list() -> void:
	if not _list.is_empty() and _game == null and _night == null and _together == null:
		open_game(_list.pop_front())


## `start` is the game as another phone dealt it.
func open_game(id: String, start := {}) -> void:
	if _game != null:
		return
	var group: Array = Registry.GROUPS[Registry.entry(id)[2]]
	Ui.ACCENT = group[0]
	Sfx.key = group[1]
	_rest_menu(true)
	if _night != null:
		_night.rest(true)
	if _together != null:
		_together.rest(true)
	var kept: Dictionary = start if _together != null else {} if _night != null else Going.pull(id)
	if kept.has("best"):
		Save.pretend = {id: kept.best}
	_start(id, kept)
	if not kept.is_empty():
		var wrong := Resume.put(_game, kept)
		Save.pretend = {}
		if wrong == "":
			if _together == null:
				_game.hud.carry_on()
		elif _together != null:
			push_warning("%s cannot be played together: %s" % [id, wrong])
			close_game()
			return
		else:
			push_warning("%s starts afresh: %s" % [id, wrong])
			_game.free()
			_start(id, {})
	_quality.set_playing(true, Registry.calm(id))
	if _together != null:
		if _together.room.hosting and _together.room.start(_game).is_empty():
			close_game()
			return
		_count_in()
	_lift_curtain()


func _count_in() -> void:
	var count := Countdown.new()
	_game.add_child(count)
	var hud: Node = _game.hud
	count.run(func() -> void:
		if not hud.is_open():
			get_tree().paused = false)


func _start(id: String, kept: Dictionary) -> void:
	Hud.start_random = kept.get("deal", {}).get("random", [])
	_game = load(Registry.script_path(id)).new()
	_fit_window()
	_game.exit_requested.connect(close_game)
	add_child(_game)
	Hud.start_random = []


## The tray's colour covers the screen and lifts away to show the game.
func _lift_curtain() -> void:
	if not Settings.effects:
		return
	var view := get_viewport().get_visible_rect().size
	_sheet.color = Ui.ACCENT
	_sheet.position = Vector2.ZERO
	_sheet.size = view
	_sheet.show()
	var move := create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	move.tween_property(_sheet, "position:y", -view.y, 0.3)
	move.tween_callback(_sheet.hide)


func close_game() -> void:
	if _game == null:
		return
	get_tree().paused = false
	if Room.racing:  # unless it came to its end before
		Room.now.ended(Room.LOST)
	_game.queue_free()
	_game = null
	_quality.set_playing(false)
	_fit_window()
	Sfx.key = 0
	if _night != null:
		_night.rest(false)
		_night.back_from_game()
	elif _together != null:
		_together.rest(false)
		_together.back_from_game()
	else:
		_rest_menu(false)
		if not _list.is_empty():
			get_tree().create_timer(0.5).timeout.connect(_next_of_list)


func _rest_menu(away: bool) -> void:
	_menu.visible = not away
	_menu.process_mode = Node.PROCESS_MODE_DISABLED if away else Node.PROCESS_MODE_INHERIT
	if not away:
		_menu.refresh()


func open_together() -> void:
	if _game != null or _night != null or _together != null:
		return
	_rest_menu(true)
	_together = Together.new()
	_together.chosen.connect(open_game)
	_together.go.connect(open_game)
	_together.left.connect(close_together)
	add_child(_together)


func close_together() -> void:
	_together.queue_free()
	_together = null
	_rest_menu(false)


func open_night() -> void:
	if _game != null or _night != null or _together != null:
		return
	_rest_menu(true)
	_night = PartyNight.new()
	_night.chosen.connect(open_game)
	_night.left.connect(close_night)
	add_child(_night)


func close_night() -> void:
	_night.queue_free()
	_night = null
	_rest_menu(false)


func _back() -> void:
	if _game != null:
		_game.hud.go_back()
	elif _night != null:
		_night.go_back()
	elif _together != null:
		_together.go_back()
	elif not _menu.go_back():
		get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


func _unhandled_input(event: InputEvent) -> void:
	if _game == null and event.is_action_pressed("ui_cancel"):
		if _night != null:
			_night.go_back()
		elif _together != null:
			_together.go_back()
		else:
			_menu.go_back()
