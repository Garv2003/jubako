extends CanvasLayer
## Home screen under a night sky: the game to go on with, other ways to start,
## and a row of cards for each group that moves sideways. A group opens as a page
## of its own, with its colour in the sky and all its games.

signal chosen(id: String)
signal night
signal together

const Ui := preload("res://shared/ui.gd")
const Going := preload("res://shared/going.gd")
const Save := preload("res://shared/save.gd")
const Night := preload("res://shared/night.gd")
const Settings := preload("res://shared/settings.gd")
const Sfx := preload("res://shared/sfx.gd")
const Registry := preload("res://games/registry.gd")
const Sheet := preload("res://shared/sheet.gd")
const Mascot := preload("res://shared/mascot.gd")
const Heart := preload("res://shared/heart.gd")
const Seats := preload("res://shared/seats.gd")
const Shapes := preload("res://shared/shapes.gd")
const Row := preload("res://shared/row.gd")

const MARGIN := 24
const PAD := 20
const GAP := 14
const PICTURE := 210.0  # three across fill a phone on a group's page
const EDGE := 14.0  # colour around the picture of a card at home
const CARD := PICTURE + EDGE * 2
const MOST := 1900.0  # wider than this the home screen is hard to take in
const TOGGLES := [
	["sound", "Sound"], ["vibration", "Vibration"], ["use_tilt", "Tilt to steer"],
	["full_screen", "Full screen"],
	["effects", "Movement and sparks"], ["show_fps", "Show frame rate"],
]
const TABS := 124.0  # height of the strip that opens the groups
const DARK := Color(0.15, 0.15, 0.15)
const HomeSky := preload("res://shared/home_sky.gd")
## Easy to understand at once, for somebody who has played nothing yet.
const FIRST := ["ludo", "one_more_room", "munch_maze", "spot_kick", "carrom", "two_flippers", "tippy_plate",
	"brick_breaker", "crossroads", "hand_cricket", "you_cut", "one_line_each", "long_rope"]
const ROUND := "shader_type canvas_item;
const float R = 0.09;
void fragment() {
	vec2 p = abs(UV - 0.5) - (0.5 - R);
	COLOR.a *= 1.0 - smoothstep(-0.007, 0.004, length(max(p, 0.0)) - R);
}"
## The picture of the game far out of focus, darker at the words, in round corners.
const FAR := "shader_type canvas_item;
uniform vec2 size = vec2(600.0, 300.0);
void fragment() {
	vec3 sum = vec3(0.0);
	vec2 at = (UV - 0.5) * size / max(size.x, size.y) + 0.5;
	for (int i = 0; i < 16; i++) {
		float a = float(i) * 2.4;
		sum += textureLod(TEXTURE, at + vec2(cos(a), sin(a)) * sqrt(float(i) + 0.5) * 0.022, 4.0).rgb;
	}
	vec2 p = abs(UV - 0.5) * size - (size * 0.5 - 36.0);
	float edge = length(max(p, 0.0)) - 36.0;
	vec3 ink = sum / 16.0 * mix(0.62, 0.34, UV.x) + 0.03;
	ink += 0.16 * smoothstep(-2.6, -1.4, edge);
	COLOR = vec4(ink, 1.0 - smoothstep(-0.7, 0.7, edge));
}"
const LIKED := "Favourites"  # the player's own tray, before all others
const PEOPLE := ["1", "2", "3", "4", "5+"]
const LENGTHS := ["Any time", "Quick", "10 min", "Longer"]
## Ways to narrow the list: name, fewest and most players that must fit.
const FILTERS := [["All games", 0, 0], ["1 player", 1, 1], ["2 players", 2, 2], ["Group", 3, 99]]

var _sky := HomeSky.new()
var _page_sky := HomeSky.new()
var _under := Control.new()  # the sky shows between the name and the cards
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _hero := PanelContainer.new()
var _hero_picture := TextureRect.new()
var _hero_far := TextureRect.new()
var _hero_name := Ui.label("", 52)
var _hero_best := Ui.label("", 30)
var _hero_id := ""
var _hero_room := 300.0  # width for its name
var _filter := 0
var _chips := HBoxContainer.new()
var _room := 0  # cards in a row before the one that leads to all
var _parts := {}  # category: {tray, grid, more}
var _bests := {}  # category: {id: the label under its card}
var _liked: Array = []  # the favourites on show
var _people := -1  # last answers to "Pick for me"
var _long := 0
var _picking := false  # "Pick for me" is open, not the settings
var _picks: HBoxContainer
var _opener: Button
var _play: Button
var _settings: Sheet
var _options := Ui.button("", Ui.Kind.OUTLINE)
var mark := Mascot.new(104.0)
var _first := GridContainer.new()  # the hero and the two tiles
var _hero_back := ColorRect.new()
var _doors := GridContainer.new()
var _party: Button  # leads to a party night
var _party_line := Ui.label("", 28)
var _near: Button  # leads to playing together
var _surprise: Button
var _lately := VBoxContainer.new()
var _lately_title := Ui.label("", 44)
var _lately_grid := HBoxContainer.new()
var _page := ColorRect.new()  # one group with all its games
var _page_scroll := ScrollContainer.new()
var _page_list := VBoxContainer.new()
var _page_name := Ui.label("", 76)
var _page_count := Ui.label("", 32)
var _page_grid := GridContainer.new()
var _page_back := Ui.button("", Ui.Kind.OUTLINE)
var _page_from: Control  # what opened it
var _bar := ColorRect.new()
var _tab_scroll := ScrollContainer.new()
var _tabs := {}  # category: its button in the strip
var _now := ""  # the group whose page is open
var _slide: Tween
var _rounded := ShaderMaterial.new()
var _sfx := Sfx.new()


func _ready() -> void:
	Settings.load_once()
	add_child(_sfx)
	_rounded.shader = Shader.new()
	_rounded.shader.code = ROUND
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
	_list.add_theme_constant_override("separation", 28)

	_space(30)
	var top := HBoxContainer.new()
	_list.add_child(top)
	top.add_theme_constant_override("separation", 16)
	top.add_child(mark)
	var name_label := Ui.label("Jubako", 88)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top.add_child(name_label)
	var options := _options
	options.custom_minimum_size = Vector2(Ui.TOUCH, Ui.TOUCH)
	options.accessibility_name = "Settings"
	options.tooltip_text = "Settings"
	options.draw.connect(_draw_sliders.bind(options))
	options.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	options.pressed.connect(_open_settings)
	top.add_child(options)

	_list.add_child(_under)
	_first.add_theme_constant_override("h_separation", 22)
	_first.add_theme_constant_override("v_separation", 22)
	_list.add_child(_first)
	_make_hero()
	_make_doors()
	_make_lately()
	_make_filters()
	_group(LIKED)
	for entry in Registry.LIST:
		if not _parts.has(entry[2]):
			_group(entry[2])
	_make_page()
	_make_tabs()
	_space(24)
	_fit()
	refresh()
	get_viewport().size_changed.connect(_fit)
	# The first button takes the focus before everything has its place.
	for i in 2:
		await get_tree().process_frame
	_scroll.scroll_vertical = 0
	var blinks := Timer.new()
	blinks.wait_time = 6.0
	blinks.timeout.connect(mark.blink)
	add_child(blinks)
	blinks.start()


## The lists follow the focus for keys and gamepads only. A finger that lands on
## a card gives it the focus too, and following it then would stop the drag and
## open the card.
func _input(event: InputEvent) -> void:
	var keys := event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion
	if not keys and not event is InputEventMouseButton and not event is InputEventScreenTouch:
		return
	if keys == _scroll.follow_focus:
		return
	for scroll: ScrollContainer in find_children("*", "ScrollContainer", true, false):
		scroll.follow_focus = keys


## Two sliders, the sign for settings, drawn like the pause bars in the games.
func _draw_sliders(on: Button) -> void:
	var middle := on.size / 2.0
	for i in 2:
		var y := middle.y + (i - 0.5) * 28.0
		var knob := middle.x + (12.0 if i == 0 else -12.0)
		on.draw_line(Vector2(middle.x - 24, y), Vector2(middle.x + 24, y), Color.WHITE, 6.0)
		on.draw_circle(Vector2(knob, y), 11.0, Color.WHITE, true, -1.0, true)
		on.draw_circle(Vector2(knob, y), 5.0, Color.BLACK, true, -1.0, true)


## A strip at the thumb with one tab for each group, to open any of them at once.
func _make_tabs() -> void:
	_bar.color = Color.BLACK
	_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	add_child(_bar)
	_tab_scroll.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_tab_scroll.offset_top = 14
	_tab_scroll.offset_bottom = TABS
	_tab_scroll.offset_left = MARGIN
	_tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_tab_scroll.follow_focus = true
	_bar.add_child(_tab_scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_tab_scroll.add_child(row)
	for group in _parts:
		var tab := Button.new()
		tab.text = group
		tab.custom_minimum_size = Vector2(118, Ui.TOUCH)
		tab.mouse_filter = Control.MOUSE_FILTER_PASS
		tab.add_theme_font_size_override("font_size", 30)
		tab.pressed.connect(func() -> void:
			_sfx.play("tap")
			open_group(group, tab))
		row.add_child(tab)
		_tabs[group] = tab
		_paint_tab(group, false)
		tab.visible = _parts[group].tray.visible


func _tint(group: String) -> Color:
	return Color.WHITE if group == LIKED else Registry.GROUPS[group][0]


func _paint_tab(group: String, here: bool) -> void:
	var tint := _tint(group)
	var tab: Button = _tabs[group]
	for state in ["normal", "hover", "pressed"]:
		var look := Ui.box(tint if here else DARK.lightened(0.1) if state == "hover" else DARK, Color.BLACK, 0, 24)
		look.content_margin_left = 24
		look.content_margin_right = 24
		tab.add_theme_stylebox_override(state, look)
	var focus := Ui.box(Color.TRANSPARENT, Color.WHITE, 5, 24)
	focus.draw_center = false
	tab.add_theme_stylebox_override("focus", focus)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		tab.add_theme_color_override(state, Color.BLACK if here else tint)
	tab.accessibility_name = "%s games%s" % [group, ", open" if here else ""]


func _light(group: String) -> void:
	if group == _now:
		return
	if _now != "":
		_paint_tab(_now, false)
	_now = group
	if group != "":
		_paint_tab(group, true)
		_tab_scroll.ensure_control_visible(_tabs[group])


## Other ways to start: several games with one winner, a game picked by a few
## questions, or a game on every phone.
func _make_doors() -> void:
	_doors.add_theme_constant_override("h_separation", 22)
	_doors.add_theme_constant_override("v_separation", 22)
	_first.add_child(_doors)
	_party = _door("Party night", _party_line, func(on: Control) -> void:
		for i in 4:
			Seats.player(on, [3, 1, 0, 2][i], Vector2(30 + i * 62, 42 - (i % 2) * 6), 33.0))
	_party.pressed.connect(func() -> void:
		_opener = _party
		_sfx.play("open")
		night.emit())
	# Kept here: a picture loaded while drawing is gone before it is shown.
	var fan := ["swing_out", "stack", "chess"].map(func(id: String) -> Texture2D: return load(Registry.thumb_path(id)))
	var line := Ui.label("A game for right now", 28)
	_surprise = _door("Pick for me", line, func(on: Control) -> void:
		for i in 3:
			on.draw_set_transform(Vector2(40 + i * 54, 42 + absf(i - 1) * 5), (i - 1) * 0.20)
			on.draw_style_box(Ui.box(Color(0, 0, 0, 0.5), Color.BLACK, 0, 10), Rect2(-32, -34, 70, 78))
			on.draw_style_box(Ui.box(Color.WHITE, Color.WHITE, 0, 9), Rect2(-36, -40, 72, 80))
			on.draw_texture_rect(fan[i], Rect2(-31, -35, 62, 70), false)
		on.draw_set_transform(Vector2.ZERO))
	_surprise.pressed.connect(_open_picker.bind(_surprise))
	_near = _door("Play together", Ui.label("Every phone on one Wi-Fi", 28), func(on: Control) -> void:
		for i in 3:
			on.draw_style_box(Ui.box(Color(0.03, 0.03, 0.04), Color(0.62, 0.62, 0.64), 4, 13), Rect2(2 + i * 62, 0, 54, 88))
			Seats.player(on, [5, 6, 7][i], Vector2(29 + i * 62, 45), 18.0), _list)
	_near.pressed.connect(func() -> void:
		_opener = _near
		_sfx.play("open")
		together.emit())
	_tell_party()


func _door(title: String, line: Label, sign: Callable, alone: Container = null) -> Button:
	var door := Ui.button("")
	for state in ["normal", "hover", "pressed"]:
		door.add_theme_stylebox_override(state, Ui.slab(30, {"normal": 0.105, "hover": 0.14, "pressed": 0.075}[state]))
	door.custom_minimum_size = Vector2(200, 236 if alone == null else 140)
	door.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	door.size_flags_vertical = Control.SIZE_EXPAND_FILL
	door.mouse_filter = Control.MOUSE_FILTER_PASS
	door.accessibility_name = title
	(_doors if alone == null else alone).add_child(door)
	# With a row of its own the picture stands beside the words.
	var row: BoxContainer = VBoxContainer.new() if alone == null else HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, PAD)
	row.alignment = BoxContainer.ALIGNMENT_CENTER if alone == null else BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", 10 if alone == null else 30)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	door.add_child(row)
	var picture := Control.new()
	picture.custom_minimum_size = Vector2(0 if alone == null else 182, 88)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Shapes.prepare(picture)
	picture.draw.connect(func() -> void: sign.call(picture))
	row.add_child(picture)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -2)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	for text in [Ui.label(title, 44), line]:
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		words.add_child(text)
	line.add_theme_color_override("font_color", Color(1, 1, 1, 0.72))
	return door


func _tell_party() -> void:
	_party_line.text = "Games with one winner"
	if Night.going:
		_party_line.text = "%d of %d games played" % [Night.played.size(), Night.rounds]


func _make_lately() -> void:
	_lately.add_theme_constant_override("separation", 14)
	_list.add_child(_lately)
	_lately_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_lately.add_child(_lately_title)
	_lately.add_child(_row(_lately_grid))


## Games not played yet, the easy ones first and then others, new ones each day.
func _untried(saved: Dictionary) -> Array:
	var day := Time.get_date_string_from_system()
	var others := Registry.ids().filter(func(id: String) -> bool: return id not in FIRST)
	others.sort_custom(func(a: String, b: String) -> bool: return hash(a + day) < hash(b + day))
	return (FIRST + others).filter(func(id: String) -> bool: return saved.get(id, 0) <= 0 and id not in Settings.recent)


## Cards beside each other that a finger moves sideways.
func _row(cards: HBoxContainer) -> ScrollContainer:
	var row := Row.new()
	row.outer = _scroll
	cards.add_theme_constant_override("separation", GAP)
	row.add_child(cards)
	return row


func _fill_lately(saved: Dictionary) -> void:
	_clear(_lately_grid)
	var fits := func(id: String) -> bool:
		return id != _hero_id and id in Registry.ids() and _fits(Registry.entry(id), _filter)
	var ids: Array = Settings.recent.filter(fits)
	var known := ids.size() >= 3
	_lately_title.text = "Played lately" if known else "Good to start with"
	var fresh := []
	if not known:
		ids = FIRST.filter(fits)
	elif ids.size() < _room:
		fresh = _untried(saved).filter(fits).slice(0, _room - ids.size())
		_lately_title.text = "Played lately, and new ones"
		ids += fresh
	_lately.visible = not ids.is_empty()
	for id in ids.slice(0, _room):
		var entry := Registry.entry(id)
		var card := _card(entry, PICTURE, _tint(entry[2]))
		_lately_grid.add_child(card)
		var line := "New to you" if id in fresh else _best_text(id, saved)
		card.get_meta("best").text = line
		card.accessibility_name = "%s, %s" % [entry[1], line]


func _space(height: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	_list.add_child(gap)


## The next thing to play, big enough to hit without looking.
func _make_hero() -> void:
	_first.add_child(_hero)
	_hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero.size_flags_stretch_ratio = 1.5
	# The same picture, large and dim, makes the room around the sharp one.
	_hero_far.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_far.stretch_mode = TextureRect.STRETCH_SCALE  # the shader keeps its shape
	_hero_far.show_behind_parent = true
	_hero_far.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var soft := ShaderMaterial.new()
	soft.shader = Shader.new()
	soft.shader.code = FAR
	_hero_far.material = soft
	_hero_far.resized.connect(func() -> void: soft.set_shader_parameter("size", _hero_far.size))
	_hero.add_child(_hero_far)
	var rim := MarginContainer.new()
	for side_ in ["left", "top", "right", "bottom"]:
		rim.add_theme_constant_override("margin_" + side_, PAD)
	_hero.add_child(rim)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	rim.add_child(row)
	var back := _hero_back
	back.color = Color.BLACK
	back.material = _rounded
	_hero_picture.material = _rounded
	row.add_child(back)
	_hero_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.add_child(_hero_picture)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 4)
	row.add_child(side)
	for line in [_hero_name, _hero_best]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		side.add_child(line)
	_hero_best.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	_hero_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hero_name.add_theme_constant_override("line_spacing", -12)
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(push)
	var play := Ui.button("Play", Ui.Kind.ACCENT)
	play.custom_minimum_size = Vector2(200, 112)
	play.add_theme_font_size_override("font_size", 44)
	side.add_child(play)
	play.pressed.connect(func() -> void: _choose(_hero_id))
	_opener = play
	_play = play


func _fits(entry: Array, filter: int) -> bool:
	var need: Array = FILTERS[filter]
	var fits: Array = Registry.players(entry)
	return filter == 0 or fits[0] <= need[2] and fits[1] >= need[1]


func _make_filters() -> void:
	var row := _chips
	row.add_theme_constant_override("separation", 16)
	_list.add_child(row)
	var chips: Array[Button] = []
	for i in FILTERS.size():
		if not Registry.LIST.any(func(entry: Array) -> bool: return _fits(entry, i)):
			continue
		var chip := Ui.button(FILTERS[i][0], Ui.Kind.PLAIN if i == _filter else Ui.Kind.OUTLINE)
		chip.custom_minimum_size = Vector2(156, Ui.TOUCH)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_theme_font_size_override("font_size", 30)
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(chip)
		chips.append(chip)
		chip.accessibility_name = FILTERS[i][0] + (", chosen" if i == _filter else "")
		chip.pressed.connect(func() -> void:
			_filter = i
			_sfx.play("tap")
			for other in chips:
				Ui.style(other, Ui.Kind.PLAIN if other == chip else Ui.Kind.OUTLINE)
				other.accessibility_name = other.text + (", chosen" if other == chip else "")
			_fill_all()
			_fill_lately(Save.all()))


## A title, the way to all the games of this group, and a row of its cards.
func _group(group: String) -> void:
	var tray := VBoxContainer.new()
	tray.add_theme_constant_override("separation", 6)
	_list.add_child(tray)
	var head := HBoxContainer.new()
	tray.add_child(head)
	var title := Ui.label(group, 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var more := Ui.button("", Ui.Kind.OUTLINE)
	more.custom_minimum_size = Vector2(130, Ui.TOUCH)
	more.add_theme_font_size_override("font_size", 32)
	for state in ["normal", "hover", "pressed"]:
		more.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	more.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		more.add_theme_color_override(state, _tint(group))
	more.mouse_filter = Control.MOUSE_FILTER_PASS
	more.pressed.connect(func() -> void:
		_sfx.play("open")
		open_group(group, more))
	head.add_child(more)
	var grid := HBoxContainer.new()
	tray.add_child(_row(grid))
	_parts[group] = {"tray": tray, "grid": grid, "more": more}


func _make_page() -> void:
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.hide()
	add_child(_page)
	_page_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_page_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_page_scroll.follow_focus = true
	_page.add_child(_page_sky)
	_page_scroll.get_v_scroll_bar().value_changed.connect(_page_sky.place)
	_page.add_child(_page_scroll)
	var centre := HBoxContainer.new()
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_scroll.add_child(centre)
	centre.add_child(_page_list)
	_page_list.add_theme_constant_override("separation", 26)
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	_page_list.add_child(gap)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 22)
	_page_list.add_child(head)
	_page_back.custom_minimum_size = Vector2(Ui.TOUCH, Ui.TOUCH)
	_page_back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_page_back.accessibility_name = "Back"
	_page_back.tooltip_text = "Back"
	_page_back.draw.connect(func() -> void:
		var middle := _page_back.size / 2.0
		_page_back.draw_polyline([middle + Vector2(9, -20), middle + Vector2(-11, 0), middle + Vector2(9, 20)], Color.WHITE, 8.0, true))
	_page_back.pressed.connect(close_group)
	head.add_child(_page_back)
	_page_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_page_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_page_name)
	head.add_child(_page_count)
	_page_grid.add_theme_constant_override("h_separation", 21)
	_page_grid.add_theme_constant_override("v_separation", 18)
	_page_list.add_child(_page_grid)
	var end := Control.new()
	end.custom_minimum_size.y = 20
	_page_list.add_child(end)


func open_group(group: String, from: Control) -> void:
	if group == _now:
		return
	var new := _now == ""
	if new:
		_page_from = from
	_light(group)
	# Its colour lies over the sky.
	_page.color = Color.BLACK
	_page_sky.modulate = Color.WHITE.lerp(_tint(group), 0.55) * Color(0.8, 0.8, 0.8)
	_page_count.add_theme_color_override("font_color", _tint(group))
	_page_name.text = group
	_page_scroll.scroll_vertical = 0
	_fill_page()
	_page.show()
	_page_back.grab_focus.call_deferred(true)
	if _slide != null:
		_slide.kill()
	_page.position = Vector2.ZERO
	if not new or not Settings.effects:
		_scroll.hide()
		return
	_page.position.x = get_viewport().get_visible_rect().size.x
	_slide = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_slide.tween_property(_page, "position:x", 0.0, 0.28)
	_slide.tween_callback(_scroll.hide)


## Returns false when no page was open.
func close_group() -> bool:
	if _now == "":
		return false
	_sfx.play("back")
	_light("")
	_bests.erase("page")
	_scroll.show()
	if _slide != null:
		_slide.kill()
	var back: Control = _page_from if is_instance_valid(_page_from) and _page_from.is_visible_in_tree() else _play
	_opener = back
	back.grab_focus(true)
	if not Settings.effects:
		_page.hide()
		return true
	_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_slide.tween_property(_page, "position:x", get_viewport().get_visible_rect().size.x, 0.2)
	_slide.tween_callback(_page.hide)
	return true


## What Escape and the back button of a phone do. False when nothing is open.
func go_back() -> bool:
	return close_settings() or close_group()


func _fill_page() -> void:
	var saved := Save.all()
	_clear(_page_grid)
	var games := _games(_now)
	_page_count.text = "%d game%s" % [games.size(), "" if games.size() == 1 else "s"]
	if _filter > 0:
		_page_count.text += "\n" + FILTERS[_filter][0]
	_bests["page"] = {}
	for entry in games:
		var card := _card(entry)
		_page_grid.add_child(card)
		_bests["page"][entry[0]] = card.get_meta("best")
		_show_best("page", entry[0], saved)


func _clear(cards: Container) -> void:
	for card in cards.get_children():
		cards.remove_child(card)
		card.queue_free()


## The games of a group that fit the number of players asked for.
func _games(group: String) -> Array:
	if group == LIKED:
		var liked := Settings.favourites.filter(func(id: String) -> bool: return id in Registry.ids())
		return liked.map(Registry.entry).filter(_fits.bind(_filter))
	return Registry.LIST.filter(func(entry: Array) -> bool: return entry[2] == group and _fits(entry, _filter))


func _fill_all() -> void:
	var saved := Save.all()
	for group in _parts:
		_fill(group, saved)


## Only the first cards exist here, so a long list costs nothing.
func _fill(group: String, saved: Dictionary) -> void:
	var part: Dictionary = _parts[group]
	_clear(part.grid)
	var games := _games(group)
	if group == LIKED:
		_liked = Settings.favourites.duplicate()
	_bests[group] = {}
	part.tray.visible = not games.is_empty()
	if _tabs.has(group):
		_tabs[group].visible = part.tray.visible
	part.more.text = "All %d" % games.size()
	part.more.accessibility_name = "All %d %s games" % [games.size(), group]
	for entry in games.slice(0, _room):
		var card := _card(entry, PICTURE, _tint(entry[2]))
		part.grid.add_child(card)
		_bests[group][entry[0]] = card.get_meta("best")
		_show_best(group, entry[0], saved)
	if games.size() > _room:
		var rest := Ui.button("All %d" % games.size(), Ui.Kind.OUTLINE)
		rest.custom_minimum_size = Vector2(CARD, 0)
		rest.accessibility_name = part.more.accessibility_name
		rest.mouse_filter = Control.MOUSE_FILTER_PASS
		for state in ["normal", "hover", "pressed"]:
			rest.add_theme_stylebox_override(state, Ui.slab(30, {"normal": 0.105, "hover": 0.14, "pressed": 0.075}[state]))
		rest.pressed.connect(func() -> void:
			_sfx.play("open")
			open_group(group, rest))
		part.grid.add_child(rest)


## A picture with its name, on a slab of its own when `tile` is a colour, which the
## line under the name takes.
func _card(entry: Array, side := PICTURE, tile := Color.TRANSPARENT) -> Button:
	var card := Button.new()
	var ink := Color.WHITE
	var edge := EDGE if tile.a > 0.0 else 0.0
	var corner := Vector2(edge, edge)
	card.custom_minimum_size = Vector2(side, side + 80) + corner * Vector2(2.0, 1.5)
	card.mouse_filter = Control.MOUSE_FILTER_PASS  # lets a drag scroll the list
	for state in ["normal", "hover", "pressed"]:
		card.add_theme_stylebox_override(state, Ui.slab(30, {"normal": 0.105, "hover": 0.14, "pressed": 0.075}[state]) if edge > 0.0 else StyleBoxEmpty.new())
	# On a tile the ring stays inside, or the row would cut it off.
	var focus := Ui.box(Color.TRANSPARENT, Color.WHITE if edge > 0.0 else ink, 6, 30 if edge > 0.0 else 24)
	focus.draw_center = false
	focus.set_expand_margin_all(0 if edge > 0.0 else 8)
	card.add_theme_stylebox_override("focus", focus)
	card.pressed.connect(func() -> void:
		_opener = card
		_choose(entry[0]))
	# Pressing pushes the picture in, like a button in a tray.
	var picture := TextureRect.new()
	picture.size = Vector2(side, side)
	picture.position = corner
	picture.pivot_offset = picture.size / 2.0
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.material = _rounded
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.size = picture.size
	back.position = corner
	back.material = _rounded
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(back)
	card.add_child(picture)
	card.button_down.connect(func() -> void: picture.scale = Vector2(0.92, 0.92))
	card.button_up.connect(func() -> void: picture.scale = Vector2.ONE)
	if ResourceLoader.exists(Registry.thumb_path(entry[0])):
		picture.texture = load(Registry.thumb_path(entry[0]))
	var lines: Array[Label] = []
	for spec in [[entry[1], 30, side + 2, 1.0], ["", 28, side + 37, 0.75]]:
		var line := Ui.label(spec[0], spec[1])
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.position = corner + Vector2(0, spec[2])
		line.add_theme_color_override("font_color", tile if tile.a > 0.0 and spec[3] < 1.0 else Color(ink, spec[3]))
		card.add_child(line)
		lines.append(line)
	card.set_meta("best", lines[1])
	_mark_liked(picture, entry[0])
	return card


## A small heart in the corner of a favourite's picture.
func _mark_liked(picture: Control, id: String) -> void:
	var sign := Control.new()
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.visible = id in Settings.favourites
	sign.draw.connect(func() -> void:
		sign.draw_circle(Vector2.ZERO, 25.0, Color.BLACK, true, -1.0, true)
		Heart.paint(sign, Vector2.ZERO, 27.0, Color.WHITE, true))
	picture.add_child(sign)
	sign.position = Vector2(picture.size.x - 30.0, 30.0)
	sign.add_to_group("liked")
	sign.set_meta("game", id)


## Hero and tiles under each other on a phone, side by side with more room.
func _fit() -> void:
	var inset := Ui.insets(get_viewport())
	for scroll in [_scroll, _page_scroll]:
		scroll.offset_top = inset.position.y
		scroll.offset_bottom = -inset.size.y - TABS
	_bar.offset_top = -inset.size.y - TABS
	_bar.offset_bottom = 0.0
	var view := get_viewport().get_visible_rect().size.x
	var width := minf(view - MARGIN * 2, MOST)
	_list.custom_minimum_size.x = width
	_tab_scroll.offset_left = (view - width) / 2.0
	var beside := width > 1240.0
	_chips.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if beside else Control.SIZE_FILL
	_first.columns = 2 if beside else 1
	_doors.columns = 1 if beside else 2
	_doors.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tall := 386.0 if beside else 280.0
	_hero_back.custom_minimum_size = Vector2(tall, tall)
	var high := get_viewport().get_visible_rect().size.y
	_under.custom_minimum_size.y = clampf((high - 1180.0) * 0.45, 0.0, 190.0) if not beside else clampf((high - 900.0) * 0.5, 0.0, 120.0)
	# The castle stands right behind the edge of the first card.
	_sky.ground = inset.position.y + 30.0 + 28.0 * 3.0 + 104.0 + _under.custom_minimum_size.y + 22.0
	_page_sky.ground = inset.position.y + 380.0
	_sky.place(_scroll.scroll_vertical)
	_page_sky.place(_page_scroll.scroll_vertical)
	_hero_room = (width - 22.0) * 0.6 if beside else width
	_hero_room -= tall + PAD * 2 + 26.0
	_fit_name()
	_page_grid.columns = maxi(3, int((width + 21.0) / (PICTURE + 21.0)))
	var room := clampi(int(width / (CARD + GAP)) + 1, 5, 9)
	if room != _room:
		_room = room
		_fill_all()
	_fill_lately(Save.all())


## As big as its longest word allows, so that no word is broken.
func _fit_name() -> void:
	var font := _hero_name.get_theme_font("font")
	var size := 84 if _first.columns == 2 else 60
	for word in _hero_name.text.split(" "):
		while size > 36 and font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > _hero_room:
			size -= 4
	_hero_name.add_theme_font_size_override("font_size", size)


func _best_text(id: String, saved: Dictionary) -> String:
	if Going.has(id):
		return "Not finished"
	return Registry.entry(id)[3] % saved[id] if saved.get(id, 0) > 0 else _who(Registry.entry(id))


## How many can play, which helps more than nothing before the first go.
func _who(entry: Array) -> String:
	var fits: Array = Registry.players(entry)
	if fits[1] <= 1:
		return "1 player"
	return "%d-%d players" % fits if fits[0] < fits[1] else "%d players" % fits[0]


func _show_best(group: String, id: String, saved: Dictionary) -> void:
	var line: Label = _bests[group][id]
	line.text = _best_text(id, saved)
	line.get_parent().accessibility_name = "%s, %s%s" % [Registry.entry(id)[1], line.text,
		", favourite" if id in Settings.favourites else ""]


func refresh() -> void:
	_tell_party()
	var saved := Save.all()
	# Only this tray changes, so the list stays where the player left it.
	if _liked != Settings.favourites:
		_fill(LIKED, saved)
		if _now == LIKED and _parts[LIKED].tray.visible:
			_fill_page()
		elif _now == LIKED:
			close_group()
	for sign in get_tree().get_nodes_in_group("liked"):
		sign.visible = sign.get_meta("game") in Settings.favourites
	for group in _bests:
		for id in _bests[group]:
			_show_best(group, id, saved)
	_hero_id = Settings.last_game if Settings.last_game in Registry.ids() else "stack"
	var entry := Registry.entry(_hero_id)
	_hero.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_hero_far.texture = load(Registry.thumb_path(_hero_id))
	Ui.style(_play, Ui.Kind.ACCENT, _tint(entry[2]))
	_hero_picture.texture = load(Registry.thumb_path(_hero_id))
	_hero_name.text = entry[1]
	_fit_name()
	_play.text = "Continue" if Going.has(_hero_id) else "Play"
	_hero_best.text = _best_text(_hero_id, saved) if Settings.last_game != "" else "Start here"
	_fill_lately(saved)
	if is_instance_valid(_opener) and _opener.is_inside_tree():
		_opener.grab_focus.call_deferred(true)
	else:
		_play.grab_focus.call_deferred(true)


func _choose(id: String) -> void:
	if _settings != null:
		_settings.queue_free()
		_settings = null
		_picking = false
		_opener = _play
	_sfx.play("open")
	Settings.opened(id)
	chosen.emit(id)


## Two questions and three games that fit, new ones first.
func _open_picker(from: Button) -> void:
	if _settings != null:
		return
	_sfx.play("open")
	_opener = from
	_picking = true
	if _people < 0:
		_people = [0, 0, 1, 3][_filter]
	_settings = Sheet.new()
	add_child(_settings)
	_settings.open(Color("ffc83d"), "Pick for me")
	_settings.face(Mascot.Mood.HAPPY)
	_settings.text("How many people?", 32, 0.8)
	_settings.choice(PEOPLE, _people, func(to: int) -> void:
		_people = to
		_deal())
	_settings.text("How long?", 32, 0.8)
	_settings.choice(LENGTHS, _long, func(to: int) -> void:
		_long = to
		_deal())
	_picks = HBoxContainer.new()
	_picks.add_theme_constant_override("separation", 19)
	_settings.add(_picks)
	_settings.buttons([["Other games", _deal]], Ui.Kind.DARK)
	_settings.dismissed.connect(close_settings)
	_deal()
	_settings.first.grab_focus(true)


func _deal() -> void:
	_sfx.play("tap")
	var shown := _picks.get_children().map(func(card: Node) -> String: return card.get_meta("game"))
	for card in _picks.get_children():
		_picks.remove_child(card)
		card.queue_free()
	var saved := Save.all()
	# What was on show goes to the back, so "Other games" always brings others.
	var games := Registry.pick(_people + 1, _long - 1, saved, 9)
	var others := games.filter(func(entry: Array) -> bool: return entry[0] not in shown)
	for entry in (others + games.filter(func(one: Array) -> bool: return one[0] in shown)).slice(0, 3):
		var card := _card(entry, 190.0)
		card.set_meta("game", entry[0])
		card.get_meta("best").text = _best_text(entry[0], saved)
		card.accessibility_name = "%s, %s" % [entry[1], entry[2]]
		_picks.add_child(card)


func _open_settings() -> void:
	if _settings != null:
		return
	_sfx.play("open")
	_settings = Sheet.new()
	add_child(_settings)
	_settings.open(Color("ffc83d"), "Settings")
	_settings.face(Mascot.Mood.HAPPY)
	_settings.switches(TOGGLES, 1, _sfx.play.bind("tap"))
	var saved := Save.all()
	var tried: int = Registry.ids().filter(func(id: String) -> bool: return saved.get(id, 0) > 0).size()
	_settings.text("%d of %d games have a score" % [tried, Registry.LIST.size()], 28, 0.7)
	_settings.buttons([["Done", close_settings]], Ui.Kind.DARK)
	_settings.dismissed.connect(close_settings)
	_settings.first.grab_focus(true)


## Returns false when there was nothing to close.
func close_settings() -> bool:
	if _settings == null:
		return false
	_sfx.play("back")
	_settings.queue_free()
	_settings = null
	(_opener if _picking else _options).grab_focus(true)
	_picking = false
	return true
