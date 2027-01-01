extends "res://shared/menu_page.gd"
## Play together: phones on one Wi-Fi or hotspot. One starts a room, the others
## join it, and then all play the same game at the same time. The talking is done
## by shared/room.gd.

signal chosen(id: String)  ## the host picked this game: open it and start
signal go(id: String, start: Dictionary)
signal left

const Room := preload("res://shared/room.gd")
const Marks := preload("res://shared/marks.gd")
const Night := preload("res://shared/night.gd")
const Shapes := preload("res://shared/shapes.gd")
const Registry := preload("res://games/registry.gd")

enum Step { START, LOOK, CODE, CALLING, ROOM, CHOOSE, HELP }

const TINT := Color("5cc8ff")
const PATIENCE := 5.0  # seconds without a room before the code is explained
const WHY := {
	"full": "That room is full. Ten can play.",
	"version": "Your phones have different versions of Jubako. Install the same one on both.",
	"nobody": "No answer. Check that both phones are on the same Wi-Fi, and the number. Turn off mobile data and any VPN.",
	"lost": "The phone with the room is gone.",
	"bye": "The room was closed.",
}

var step := Step.START
var room := Room.new()

var _next_game := ""
var _typed := ""
var _was_playing := false
var _looked := 0.0
var _explained := false
var _note := ""  # what went wrong, told once
var _table: VBoxContainer
var _from := Step.START  # where HELP goes back to


## One person in the room.
class Line extends Control:
	var mark := 0
	var words := ""
	var right := ""
	var wins := 0
	var bright := false
	var faint := false

	func _init() -> void:
		custom_minimum_size = Vector2(0, 84)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var font := get_theme_default_font()
		var back := TINT if bright else Color(0.15, 0.15, 0.15)
		var ink := Color.BLACK if bright else Color(1, 1, 1, 0.45 if faint else 1.0)
		draw_style_box(Ui.box(back, back, 0, 22), Rect2(Vector2.ZERO, size))
		Marks.draw(self, mark, Vector2(48, size.y / 2.0), 21.0, ink, back)
		draw_string(font, Vector2(92, size.y / 2.0 + 12), words, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.45, 34, ink)
		draw_string(font, Vector2(size.x * 0.45, size.y / 2.0 + 11), right, HORIZONTAL_ALIGNMENT_RIGHT, size.x * 0.40, 30, ink)
		draw_string(font, Vector2(size.x * 0.86, size.y / 2.0 + 14), str(wins), HORIZONTAL_ALIGNMENT_CENTER, size.x * 0.13, 42, ink)


func _ready() -> void:
	_make(TINT)
	Room.now = room
	add_child(room)
	room.changed.connect(_changed)
	room.found.connect(func() -> void:
		if step == Step.LOOK:
			show_step(Step.LOOK))
	room.closed.connect(_closed)
	room.go.connect(func(id: String, start: Dictionary) -> void: go.emit(id, start))
	DisplayServer.screen_set_keep_on(true)
	show_step(Step.START)


func _exit_tree() -> void:
	Room.now = null
	Room.racing = false
	DisplayServer.screen_set_keep_on(ProjectSettings.get_setting("display/window/energy_saving/keep_screen_on", true))


## Out of the way while a game is played. The room goes on listening.
func rest(away: bool) -> void:
	visible = not away
	_scroll.process_mode = Node.PROCESS_MODE_DISABLED if away else Node.PROCESS_MODE_INHERIT
	Room.racing = away
	if not away:
		Ui.ACCENT = TINT


func back_from_game() -> void:
	if room.connected():
		_next_game = ""
		show_step(Step.ROOM)


# --- What happens -----------------------------------------------------------

func open_room() -> void:
	if room.host():
		_sfx.play("open")
		show_step(Step.ROOM)
	else:
		_sfx.play("bad")
		_note = "The room could not open. Is Jubako running twice?"
		show_step(Step.START)


func look() -> void:
	_sfx.play("open")
	_looked = 0.0
	_explained = false
	room.look()
	show_step(Step.LOOK)


func enter(address: String, port := 0) -> void:
	_sfx.play("open")
	room.join(address, port)
	show_step(Step.CALLING)


func type(sign: String) -> void:
	_sfx.play("tap")
	if sign == "<":
		_typed = _typed.left(-1)
	elif _typed.length() < 15:
		_typed += sign
	show_step(Step.CODE, sign)


func send_code() -> void:
	var list := Room.places(_typed)
	if list.is_empty():
		_sfx.play("bad")
		_note = "That is not a room number. Look at the phone with the room." if not Room.addresses().is_empty() else "This phone is not on a Wi-Fi yet."
		show_step(Step.CODE)
	else:
		enter(list[0])


func play() -> void:
	_sfx.play("open")
	chosen.emit(_next_game)


func other_game() -> void:
	_sfx.play("tap")
	_draw_game()
	show_step(Step.ROOM, "Another game")


func pick(id: String) -> void:
	_sfx.play("tap")
	_next_game = id
	show_step(Step.ROOM)


func _draw_game() -> void:
	var fresh := Registry.RACE.filter(func(id: String) -> bool: return id != _next_game and id != room.game and Registry.length(Registry.entry(id)) == 0)
	_next_game = fresh.pick_random()


func _changed() -> void:
	if step == Step.CALLING and room.connected():
		_sfx.play("great")
		show_step(Step.ROOM)
	elif step == Step.ROOM and visible:
		_fill_table()
		if room.playing != _was_playing:
			if not room.playing and room.winners.has(room.me):
				_sfx.play("win")
			show_step(Step.ROOM)


func _closed(why: String) -> void:
	_note = WHY[why]
	if visible:
		_sfx.play("bad")
	show_step(Step.CODE if why == "nobody" and _typed != "" else Step.START)


func go_back() -> void:
	_sfx.play("back")
	match step:
		Step.START:
			left.emit()
		Step.CODE:
			_typed = ""
			look()
		Step.CHOOSE:
			show_step(Step.ROOM)
		Step.HELP:
			if _from == Step.LOOK:
				look()
			else:
				show_step(_from)
		_:
			room.leave()
			show_step(Step.START)


func _process(delta: float) -> void:
	if step == Step.LOOK and not _explained and room.rooms.is_empty():
		_looked += delta
		if _looked > PATIENCE:
			_explained = true
			show_step(Step.LOOK)


# --- What is shown ----------------------------------------------------------

func show_step(to: Step, focus := "") -> void:
	if to != step:
		_scroll.scroll_vertical = 0
	step = to
	_clear()
	_table = null
	_head("Play together", {Step.START: "Home", Step.ROOM: "Leave"}.get(step, "Back"), go_back)
	if _note != "":
		_say(_note, 34, 1.0).add_theme_color_override("font_color", TINT)
		_note = ""
	match step:
		Step.START:
			_show_start()
		Step.LOOK:
			_show_look()
		Step.CODE:
			_show_code()
		Step.CALLING:
			_say("Joining...", 44, 1.0)
		Step.ROOM:
			_show_room()
		Step.CHOOSE:
			_show_choose()
		Step.HELP:
			_show_help()
	_focus(focus)


func _show_start() -> void:
	_say("Everybody plays the same game on their own phone. The best one wins the round.")
	_gap(10)
	_row([_button("Start a room", open_room, Ui.Kind.ACCENT, true)])
	_row([_button("Join a room", look, Ui.Kind.PLAIN)])
	_gap(10)
	_say("All phones must be on the same Wi-Fi. No internet is needed.")
	_row([_button("No Wi-Fi here?", _help, Ui.Kind.OUTLINE)])


func _help() -> void:
	_sfx.play("tap")
	_from = step
	show_step(Step.HELP)


func _show_help() -> void:
	_say("One phone can make a Wi-Fi for everybody", 44, 1.0)
	for line in [
		"1. On one Android phone, open Settings and turn on the hotspot.",
		"2. On the other phones, open Wi-Fi and choose that hotspot. If a phone says there is no internet, stay connected.",
		"3. Come back here. The phone with the hotspot starts the room, the others join.",
	]:
		_say(line, 34, 1.0).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_say("Does a phone not find the room? Turn off its mobile data. The hotspot of an iPhone often does not work for this.")
	_row([_button("Got it", go_back, Ui.Kind.ACCENT, true)])


func _show_look() -> void:
	if room.rooms.is_empty():
		_say("Looking for rooms...", 44, 1.0)
		if Room.addresses().is_empty():
			_say("This phone is not on a Wi-Fi yet.")
		elif _explained:
			_say("Nothing yet. Type the number that the phone with the room shows.")
	else:
		_say("Tap the room with the right number", 40, 1.0)
	for address: String in room.rooms:
		var one: Dictionary = room.rooms[address]
		var text := "Room %s, %d inside%s" % [address.get_slice(".", 3), one.people, ", playing" if one.playing else ""]
		if not one.fits:
			text = "Another version of Jubako"
		var button := _button(text, enter.bind(address, one.port), Ui.Kind.ACCENT, true)
		button.disabled = not one.fits
		_row([button])
	_gap(10)
	_row([_button("Type the number", func() -> void:
		_sfx.play("tap")
		_typed = ""
		show_step(Step.CODE), Ui.Kind.PLAIN if _explained else Ui.Kind.OUTLINE, room.rooms.is_empty())])
	_row([_button("No Wi-Fi here?", _help, Ui.Kind.OUTLINE)])


func _show_code() -> void:
	_say("The number is on the phone with the room")
	_say(_typed if _typed != "" else "- - -", 100, 1.0)
	for line in [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], [".", "0", "<"]]:
		_row(line.map(func(sign: String) -> Button:
			var key := _button(sign, type.bind(sign), Ui.Kind.OUTLINE)
			key.add_theme_font_size_override("font_size", 50)
			key.accessibility_name = {".": "Dot", "<": "Delete"}.get(sign, sign)
			return key))
	_row([_button("Join", send_code, Ui.Kind.ACCENT, true)])


func _show_room() -> void:
	_was_playing = room.playing
	if room.hosting and not room.playing:
		_show_code_of_room()
	if room.playing:
		_say("Playing %s" % _name(room.game), 44, 1.0)
	elif room.rounds > 0:
		_say(_headline(), 44, 1.0)
	_table = VBoxContainer.new()
	_table.add_theme_constant_override("separation", 10)
	_list.add_child(_table)
	_fill_table()
	if not room.hosting:
		_say("Waiting for the others to finish." if room.playing else "%s picks the next game." % _who(1))
		return
	if room.playing:
		_say("Waiting for the others to finish.")
		_row([_button("End the round now", room.stop_waiting, Ui.Kind.OUTLINE, true)])
		return
	if _next_game == "":
		_draw_game()
	_card()
	_row([_button("Play", play, Ui.Kind.ACCENT, true)])
	_row([_button("Another game", other_game, Ui.Kind.OUTLINE), _button("All games", func() -> void:
		_sfx.play("tap")
		show_step(Step.CHOOSE), Ui.Kind.OUTLINE)])
	_gap(20)


func _show_code_of_room() -> void:
	var code := room.code()
	if code == "":
		_say("This phone is not on a Wi-Fi yet, so nobody can join.", 34, 1.0)
		_row([_button("What to do", _help, Ui.Kind.PLAIN)])
		return
	_say("The others choose Join a room. This is your room number:", 30)
	_say(code, 88, 1.0)
	if room.people.size() == 1:
		_say("In full: %s" % "  or  ".join(Room.addresses().slice(0, 2)), 26, 0.7)


func _name(id: String) -> String:
	return Registry.entry(id)[1] if id in Registry.ids() else ""


func _who(key: int) -> String:
	return Night.NAMES[room.people[key].mark] if room.people.has(key) else "The host"


func _headline() -> String:
	if room.winners.is_empty():
		return "Nobody won this round"
	if room.winners.size() == 1:
		return "You win the round!" if room.winners[0] == room.me else "%s wins the round" % _who(room.winners[0])
	return "%s share the round" % " and ".join(room.winners.map(_who))


func _fill_table() -> void:
	if _table == null:
		return
	for old in _table.get_children():
		_table.remove_child(old)
		old.queue_free()
	var keys := room.people.keys()
	keys.sort_custom(func(a: int, b: int) -> bool:
		var one: Dictionary = room.people[a]
		var two: Dictionary = room.people[b]
		return one.wins > two.wins if one.wins != two.wins else a < b)
	for key: int in keys:
		var one: Dictionary = room.people[key]
		var line := Line.new()
		line.mark = one.mark
		line.wins = one.wins
		line.words = _who(key) + (" (you)" if key == room.me else "")
		line.right = _state(one)
		line.bright = not room.playing and key in room.winners
		line.faint = one.state == "gone"
		line.accessibility_name = "%s, %s, %d won" % [line.words, line.right, one.wins]
		Shapes.prepare(line)
		_table.add_child(line)


func _state(one: Dictionary) -> String:
	match one.state:
		"gone":
			return "away"
		"play":
			return "playing, %d" % one.live if one.live > 0 else "playing"
		"done":
			if one.points[0] == Room.CLEARED:
				return "%.1f s" % (-one.points[1] / 1000.0)
			return str(one.points[1]) if one.points[0] == Room.SCORE else "gave up"
	return "waits" if room.playing else ""


func _card() -> void:
	var entry := Registry.entry(_next_game)
	var tray := PanelContainer.new()
	var look := Ui.box(Registry.GROUPS[entry[2]][0], Color.BLACK, 0, 30)
	look.set_content_margin_all(18)
	tray.add_theme_stylebox_override("panel", look)
	_list.add_child(tray)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	tray.add_child(row)
	row.add_child(_picture(_next_game, 170))
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	for line in [["Next game", 28], [entry[1], 50]]:
		var node := Ui.label(line[0], line[1])
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		node.add_theme_color_override("font_color", Color.BLACK)
		words.add_child(node)


func _picture(id: String, side: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = load(Registry.thumb_path(id))
	picture.custom_minimum_size = Vector2(side, side)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


func _show_choose() -> void:
	_say("Games for everybody at once", 44, 1.0)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	_list.add_child(grid)
	for id: String in Registry.RACE:
		var entry := Registry.entry(id)
		var tint: Color = Registry.GROUPS[entry[2]][0]
		var card := Ui.button("")
		for state in ["normal", "hover", "pressed"]:
			card.add_theme_stylebox_override(state, Ui.box(tint.darkened(0.12) if state == "pressed" else tint, tint, 0, 22))
		card.custom_minimum_size = Vector2((WIDE - GAP * 2) / 3.0, 252)
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.accessibility_name = entry[1]
		card.pressed.connect(pick.bind(id))
		grid.add_child(card)
		var picture := _picture(id, 186)
		picture.position = Vector2((card.custom_minimum_size.x - 186) / 2.0, 12)
		card.add_child(picture)
		var label := Ui.label(entry[1], 26)
		label.add_theme_color_override("font_color", Color.BLACK)
		label.position = Vector2(0, 204)
		label.size = Vector2(card.custom_minimum_size.x, 40)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(label)
