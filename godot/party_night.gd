extends CanvasLayer
## A party night: say who is there, play several games in a row, tap who won, and
## see who wins the night. What it knows is kept in shared/night.gd.

signal chosen(id: String)
signal left

const Ui := preload("res://shared/ui.gd")
const Fx := preload("res://shared/fx.gd")
const Sfx := preload("res://shared/sfx.gd")
const Marks := preload("res://shared/marks.gd")
const Night := preload("res://shared/night.gd")
const Mascot := preload("res://shared/mascot.gd")
const Shapes := preload("res://shared/shapes.gd")
const Settings := preload("res://shared/settings.gd")
const Registry := preload("res://games/registry.gd")

enum Step { WHO_PLAYS, NEXT, WHO_WON, END }

const WIDE := 672.0
const GAP := 14
const ACROSS := 5  # people in a row
const BEGINNING := 3  # games before it is worth saying who leads
## Two people sit beside each other here, not opposite.
const BESIDE := ["over_net", "hill_and_wind"]

var step := Step.WHO_PLAYS
var picked: Array[int] = []  # marked as winners

var _count := 4
var _length := 1  # which of Night.LENGTHS
var _seen: Array[String] = []  # offered and not wanted
var _last := ""  # game counted just before
var _tint: Color = Registry.GROUPS["Party"][0]
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _cells: Array[Button] = []
var _count_button: Button
var _fx := Fx.new()
var _sfx := Sfx.new()


## One person: mark, number, and games won.
class Cell extends Control:
	var who := 0
	var wins := -1  # not shown below 0
	var ink := Color.WHITE
	var back := Color.BLACK
	var jump := 0.0:
		set(value):
			jump = value
			queue_redraw()

	func _draw() -> void:
		var font := get_theme_default_font()
		var middle := size.x / 2.0
		Marks.draw(self, who, Vector2(middle, 48), 26.0 * (1.0 + jump * 0.3), ink, back)
		draw_string(font, Vector2(0, 108), "Player %d" % (who + 1), HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, ink)
		if wins >= 0:
			var tall := int(48 * (1.0 + jump * 0.4))
			draw_string(font, Vector2(0, 160), str(wins), HORIZONTAL_ALIGNMENT_CENTER, size.x, tall, ink)


func _ready() -> void:
	Settings.load_once()
	Ui.ACCENT = _tint
	add_child(_sfx)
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
	add_child(_fx)
	get_viewport().size_changed.connect(_fit)
	_fit()
	if Night.going:
		_count = Night.people
		show_step(Step.END if Night.over() else Step.NEXT)
	else:
		show_step(Step.WHO_PLAYS)


func _fit() -> void:
	var inset := Ui.insets(get_viewport())
	_scroll.offset_top = inset.position.y
	_scroll.offset_bottom = -inset.size.y


## Out of the way while a game is played.
func rest(away: bool) -> void:
	visible = not away
	process_mode = Node.PROCESS_MODE_DISABLED if away else Node.PROCESS_MODE_INHERIT
	Night.on = away
	if not away:
		Ui.ACCENT = _tint


# --- What happens -----------------------------------------------------------

func change(by: int) -> void:
	var before := _count
	_count = clampi(_count + by, Night.FEWEST, Night.MOST)
	_sfx.play("tick" if _count != before else "bad", 0.8 + _count * 0.06)
	show_step(Step.WHO_PLAYS, "+" if by > 0 else "-")


func begin() -> void:
	_sfx.play("open")
	Night.begin(_count, Night.LENGTHS[_length])
	_seen.clear()
	_last = ""
	show_step(Step.NEXT)


func _draw_game() -> void:
	Night.game = Registry.night_pick(Night.people, Night.played + _seen, _last)
	Night.store()


func other_game() -> void:
	_sfx.play("tap")
	_seen.append(Night.game)
	# All have been offered: start again, but not with the one just refused.
	if Registry.night_games(Night.people).all(func(item: Array) -> bool: return item[0] in _seen or item[0] in Night.played):
		_seen.assign([Night.game])
	_draw_game()
	show_step(Step.NEXT, "Another game")


func play() -> void:
	_sfx.play("open")
	Settings.opened(Night.game)
	Night.enter()
	chosen.emit(Night.game)


## A game that somebody left before its end does not count.
func back_from_game() -> void:
	if Night.ended:
		picked.assign(Night.winners)
		show_step(Step.WHO_WON)
	else:
		show_step(Step.NEXT)


func mark(who: int) -> void:
	if step != Step.WHO_WON:
		return
	if who in picked:
		picked.erase(who)
	else:
		picked.append(who)
	_sfx.play("tap", 1.0 + who * 0.06)
	_paint_cells()


func count() -> void:
	if step != Step.WHO_WON:
		return
	var who := picked.duplicate()
	_last = Night.game
	Night.count(who)
	_seen.clear()
	_sfx.play("great" if not who.is_empty() else "tap")
	if Night.over():
		Night.store()
		show_step(Step.END)
		return
	show_step(Step.NEXT)
	if Settings.effects:
		for one in who:
			var cell: Cell = _cells[one].get_child(0)
			cell.jump = 1.0
			create_tween().tween_property(cell, "jump", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)


func end_now() -> void:
	_sfx.play("open")
	show_step(Step.END)


## After the end, for a tie or because it was fun.
func one_more() -> void:
	_sfx.play("open")
	Night.rounds = maxi(Night.rounds, Night.played.size() + 1)
	show_step(Step.NEXT)


func again() -> void:
	_sfx.play("open")
	Night.going = false
	Night.store()
	show_step(Step.WHO_PLAYS)


## The night waits, unless it is over.
func go_back() -> void:
	_sfx.play("back")
	if step == Step.WHO_WON:
		count()
		if step == Step.END:  # nobody should miss who won the night
			return
	if step == Step.END and Night.over():
		Night.going = false
	if step != Step.WHO_PLAYS:
		Night.store()
	left.emit()


# --- What is shown ----------------------------------------------------------

## Builds the screen again. `focus` names the button that keeps the focus.
func show_step(to: Step, focus := "") -> void:
	step = to
	if step == Step.NEXT and Night.game == "":
		_draw_game()
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	_cells.clear()
	_count_button = null
	_scroll.scroll_vertical = 0
	_top()
	match step:
		Step.WHO_PLAYS:
			_show_start()
		Step.NEXT:
			_show_next()
		Step.WHO_WON:
			_show_who_won()
		Step.END:
			_show_end()
	var buttons := _list.find_children("*", "Button", true, false)
	var first: Button = null
	for button: Button in buttons:
		if focus != "" and button.text == focus or focus == "" and button.has_meta("first"):
			first = button
	if first != null:
		first.grab_focus(true)


func _top() -> void:
	var space := Control.new()
	space.custom_minimum_size.y = 12
	_list.add_child(space)
	var row := HBoxContainer.new()
	_list.add_child(row)
	var title := Ui.label("Party night", 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var home := _button("Home", go_back, Ui.Kind.OUTLINE)
	home.custom_minimum_size = Vector2(150, Ui.TOUCH)
	home.size_flags_horizontal = Control.SIZE_SHRINK_END
	home.add_theme_font_size_override("font_size", 30)
	row.add_child(home)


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


## Everybody with their mark. They are buttons only while the winner is asked for.
func _people(many: int, with_wins: bool) -> void:
	var grid := GridContainer.new()
	grid.columns = many if many <= ACROSS else ceili(many / 2.0)
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	_list.add_child(grid)
	for who in many:
		var button := Ui.button("", Ui.Kind.OUTLINE)
		button.custom_minimum_size = Vector2((WIDE - GAP * (grid.columns - 1)) / grid.columns, 184 if with_wins else 128)
		button.pressed.connect(mark.bind(who))
		if step != Step.WHO_WON:
			button.focus_mode = Control.FOCUS_NONE
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cell := Cell.new()
		cell.who = who
		cell.wins = Night.wins[who] if with_wins else -1
		cell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Shapes.prepare(cell)
		button.add_child(cell)
		grid.add_child(button)
		_cells.append(button)
	_paint_cells()


func _paint_cells() -> void:
	var bright: Array[int] = []
	if step == Step.WHO_WON:
		bright = picked
	elif step == Step.END:
		bright = Night.leaders()
	for who in _cells.size():
		var on := who in bright
		Ui.style(_cells[who], Ui.Kind.ACCENT if on else Ui.Kind.OUTLINE)
		if step != Step.WHO_WON and not on:
			_cells[who].add_theme_stylebox_override("normal", Ui.box(Color(0.15, 0.15, 0.15), Color.BLACK, 0, 24))
		var cell: Cell = _cells[who].get_child(0)
		cell.ink = Color.BLACK if on else Color.WHITE
		cell.back = _tint if on else Color.BLACK if step == Step.WHO_WON else Color(0.15, 0.15, 0.15)
		cell.queue_redraw()
		var words := "Player %d, %s" % [who + 1, Night.NAMES[who]]
		if cell.wins >= 0:
			words += ", %d won" % cell.wins
		_cells[who].accessibility_name = words + (", winner" if on else "")
	if step == Step.WHO_WON and _count_button != null:
		_count_button.text = "Nobody won" if picked.is_empty() else "Count it"


func _show_start() -> void:
	_say("Several games in a row. Each win counts, and the most wins take the night.")
	_people(_count, false)
	_say("%d people. Remember your mark!" % _count, 36, 1.0)
	_row([_button("-", change.bind(-1), Ui.Kind.OUTLINE), _button("+", change.bind(1), Ui.Kind.OUTLINE)])
	var names := ["Fewer people", "More people"]
	for i in 2:
		var sign: Button = _list.get_child(-1).get_child(i)
		sign.accessibility_name = names[i]
		sign.add_theme_font_size_override("font_size", 60)
	_say("How many games?", 36, 1.0)
	var lengths := []
	for i in Night.LENGTHS.size():
		var button := _button(str(Night.LENGTHS[i]), func() -> void:
			_length = i
			_sfx.play("tap")
			show_step(Step.WHO_PLAYS, str(Night.LENGTHS[i])), Ui.Kind.PLAIN if i == _length else Ui.Kind.OUTLINE)
		button.accessibility_name = "%d games%s" % [Night.LENGTHS[i], ", chosen" if i == _length else ""]
		lengths.append(button)
	_row(lengths)
	_row([_button("Start the night", begin, Ui.Kind.ACCENT, true)])


func _show_next() -> void:
	var line := "Game %d of %d" % [Night.played.size() + 1, Night.rounds]
	var best := Night.leaders()
	if Night.played.size() >= BEGINNING and best.size() == 1:
		line += ". %s leads" % Night.NAMES[best[0]]
	_say(line, 36, 1.0)
	_people(Night.people, true)
	_card()
	_say(_seats(), 30)
	_row([_button("Play", play, Ui.Kind.ACCENT, true)])
	var row := [_button("Another game", other_game, Ui.Kind.OUTLINE)]
	if not Night.played.is_empty():
		row.append(_button("End the night", end_now, Ui.Kind.OUTLINE))
	_row(row)


## The game that comes next, in the colour of its tray.
func _card() -> void:
	var entry := Registry.entry(Night.game)
	var tray := PanelContainer.new()
	var look := Ui.box(Registry.GROUPS[entry[2]][0], Color.BLACK, 0, 30)
	look.set_content_margin_all(20)
	tray.add_theme_stylebox_override("panel", look)
	_list.add_child(tray)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	tray.add_child(row)
	var picture := TextureRect.new()
	picture.texture = load(Registry.thumb_path(Night.game))
	picture.custom_minimum_size = Vector2(230, 230)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	row.add_child(picture)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	for line in [["Next game", 30], [entry[1], 52], ["About ten minutes" if Registry.length(entry) == 1 else "A few minutes", 30]]:
		var node := Ui.label(line[0], line[1])
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		node.add_theme_color_override("font_color", Color.BLACK)
		words.add_child(node)


## Where to sit, so that the game knows who is who.
func _seats() -> String:
	var kind: String = Registry.entry(Night.game)[2]
	if kind == "Party":
		return "Pass the device round. Your number stays the same."
	if Night.people > 2:
		return "Your number and your mark stay the same."
	if Night.game in BESIDE:
		return "Player 1 sits on the left, player 2 on the right."
	return "Player 1 sits below, player 2 above."


func _show_who_won() -> void:
	_say("Who won %s?" % Registry.entry(Night.game)[1], 44, 1.0)
	_people(Night.people, true)
	_say("Tap everybody who won." if picked.is_empty() else "Not right? Tap to change it.")
	_count_button = _button("", count, Ui.Kind.ACCENT, true)
	_row([_count_button])
	_paint_cells()


func _show_end() -> void:
	var space := Control.new()
	space.custom_minimum_size.y = 20
	_list.add_child(space)
	var box := Mascot.new(220.0)
	box.mood = Mascot.Mood.BEAMING
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_list.add_child(box)
	_say(Night.headline(), 56, 1.0)
	_say("After %d game%s" % [Night.played.size(), "" if Night.played.size() == 1 else "s"])
	_people(Night.people, true)
	_row([_button("One more game", one_more, Ui.Kind.ACCENT, true)])
	_row([_button("New night", again, Ui.Kind.OUTLINE)])
	if Night.leaders().is_empty():
		return
	_sfx.play("win")
	if Settings.effects:
		var party := create_tween()
		party.tween_callback(box.hop)
		for i in 5:
			party.tween_interval(0.22)
			party.tween_callback(_cheer.bind(i))


func _cheer(number: int) -> void:
	if step != Step.END:
		return
	var view := get_viewport().get_visible_rect().size
	var at := Vector2(view.x / 2.0 + (number - 2) * 130.0, 190.0 + (number % 2) * 130.0)
	_fx.burst(at, _tint if number % 2 == 0 else Color.WHITE, 22)
